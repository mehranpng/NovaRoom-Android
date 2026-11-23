import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

const String _shaderAsset = 'shaders/edge_blur.frag';
const int _curveSamples = 8;

const int _uBand = 2;
const int _uSigma = 6;
const int _uEdge = 7;
const int _uCurve = 8;
const int _uTint = 16;

ui.FragmentProgram? _program;
Future<ui.FragmentProgram>? _loading;

Future<ui.FragmentProgram> _loadProgram() {
  return _loading ??= ui.FragmentProgram.fromAsset(
    _shaderAsset,
  ).then((program) => _program = program);
}

enum BlurEdge { top, bottom, left, right }

/// A progressive backdrop blur whose strength tapers from [edge] to zero at
/// the opposite side, avoiding border-clamping smear on Impeller.
class EdgeBlur extends StatefulWidget {
  const EdgeBlur({
    super.key,
    this.edge = BlurEdge.top,
    this.sigma = 16,
    this.fadeExtent,
    this.curve = Curves.easeIn,
    this.tint,
    this.fallbackColor,
  })  : assert(sigma >= 0),
        assert(fadeExtent == null || fadeExtent > 0);

  final BlurEdge edge;
  final double sigma;
  final double? fadeExtent;
  final Curve curve;
  final Color? tint;
  final Color? fallbackColor;

  static bool get isSupported => ui.ImageFilter.isShaderFilterSupported;

  static Future<void> precache() async {
    if (isSupported) await _loadProgram();
  }

  @override
  State<EdgeBlur> createState() => _EdgeBlurState();
}

class _EdgeBlurState extends State<EdgeBlur> {
  @override
  void initState() {
    super.initState();
    if (EdgeBlur.isSupported && _program == null) {
      _loadProgram().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final program = _program;
    return IgnorePointer(
      child: !EdgeBlur.isSupported || program == null
          ? _FallbackGradient(
              edge: widget.edge,
              fadeExtent: widget.fadeExtent,
              curve: widget.curve,
              color: widget.fallbackColor,
            )
          : _EdgeBlurBackdrop(
              program: program,
              edge: widget.edge,
              sigma: widget.sigma,
              fadeExtent: widget.fadeExtent,
              curve: widget.curve,
              tint: widget.tint,
              devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
            ),
    );
  }
}

class _FallbackGradient extends StatelessWidget {
  const _FallbackGradient({
    required this.edge,
    required this.fadeExtent,
    required this.curve,
    required this.color,
  });

  final BlurEdge edge;
  final double? fadeExtent;
  final Curve curve;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color;
    if (color == null) return const SizedBox.expand();

    final (begin, end) = switch (edge) {
      BlurEdge.top => (Alignment.topCenter, Alignment.bottomCenter),
      BlurEdge.bottom => (Alignment.bottomCenter, Alignment.topCenter),
      BlurEdge.left => (Alignment.centerLeft, Alignment.centerRight),
      BlurEdge.right => (Alignment.centerRight, Alignment.centerLeft),
    };
    final colors = [
      for (var i = 0; i < _curveSamples; i++)
        color.withValues(
          alpha: color.a * curve.transform(1 - i / (_curveSamples - 1)),
        ),
    ];

    Widget buildGradient(double rampStart) => SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: begin,
            end: end,
            colors: colors,
            stops: rampStart <= 0
                ? null
                : [
                    for (var i = 0; i < _curveSamples; i++)
                      rampStart +
                          (1.0 - rampStart) * (i / (_curveSamples - 1)),
                  ],
          ),
        ),
      ),
    );

    final extent = fadeExtent;
    if (extent == null) return buildGradient(0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final axisLength = switch (edge) {
          BlurEdge.top || BlurEdge.bottom => constraints.maxHeight,
          BlurEdge.left || BlurEdge.right => constraints.maxWidth,
        };
        if (!axisLength.isFinite || axisLength <= 0) return buildGradient(0);
        final rampStart = (1.0 - (extent / axisLength)).clamp(0.0, 1.0);
        return buildGradient(rampStart);
      },
    );
  }
}

class _EdgeBlurBackdrop extends LeafRenderObjectWidget {
  const _EdgeBlurBackdrop({
    required this.program,
    required this.edge,
    required this.sigma,
    required this.fadeExtent,
    required this.curve,
    required this.tint,
    required this.devicePixelRatio,
  });

  final ui.FragmentProgram program;
  final BlurEdge edge;
  final double sigma;
  final double? fadeExtent;
  final Curve curve;
  final Color? tint;
  final double devicePixelRatio;

  @override
  RenderEdgeBlur createRenderObject(BuildContext context) {
    return RenderEdgeBlur(
      program: program,
      edge: edge,
      sigma: sigma,
      fadeExtent: fadeExtent,
      curve: curve,
      tint: tint,
      devicePixelRatio: devicePixelRatio,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderEdgeBlur renderObject) {
    renderObject
      ..edge = edge
      ..sigma = sigma
      ..fadeExtent = fadeExtent
      ..curve = curve
      ..tint = tint
      ..devicePixelRatio = devicePixelRatio;
  }
}

class RenderEdgeBlur extends RenderBox {
  RenderEdgeBlur({
    required ui.FragmentProgram program,
    required this._edge,
    required this._sigma,
    required this._fadeExtent,
    required this._curve,
    required this._tint,
    required this._devicePixelRatio,
  }) : _shader = program.fragmentShader();

  final ui.FragmentShader _shader;
  final LayerHandle<ClipRectLayer> _clipLayer = LayerHandle<ClipRectLayer>();
  final LayerHandle<BackdropFilterLayer> _backdropLayer =
      LayerHandle<BackdropFilterLayer>();

  Rect? _paintedRect;
  bool _watching = false;

  BlurEdge get edge => _edge;
  BlurEdge _edge;
  set edge(BlurEdge value) {
    if (value == _edge) return;
    _edge = value;
    markNeedsPaint();
  }

  double get sigma => _sigma;
  double _sigma;
  set sigma(double value) {
    if (value == _sigma) return;
    _sigma = value;
    markNeedsPaint();
  }

  double? get fadeExtent => _fadeExtent;
  double? _fadeExtent;
  set fadeExtent(double? value) {
    if (value == _fadeExtent) return;
    _fadeExtent = value;
    markNeedsPaint();
  }

  Curve get curve => _curve;
  Curve _curve;
  set curve(Curve value) {
    if (value == _curve) return;
    _curve = value;
    markNeedsPaint();
  }

  Color? get tint => _tint;
  Color? _tint;
  set tint(Color? value) {
    if (value == _tint) return;
    _tint = value;
    markNeedsPaint();
  }

  double get devicePixelRatio => _devicePixelRatio;
  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    assert(
      constraints.hasBoundedWidth && constraints.hasBoundedHeight,
      'EdgeBlur needs a bounded size. Wrap it in a SizedBox or Positioned.',
    );
    return constraints.biggest;
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _watching = true;
    _watchPosition();
  }

  @override
  void detach() {
    _watching = false;
    super.detach();
  }

  void _watchPosition() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_watching) return;
      if (hasSize && _paintedRect != null && _screenRect() != _paintedRect) {
        markNeedsPaint();
      }
      _watchPosition();
    });
  }

  Rect _screenRect() =>
      MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size);

  void _setUniforms(Rect band) {
    final tint = _tint ?? const Color(0x00000000);
    _shader
      ..setFloat(_uBand, band.left)
      ..setFloat(_uBand + 1, band.top)
      ..setFloat(_uBand + 2, band.width)
      ..setFloat(_uBand + 3, band.height)
      ..setFloat(_uSigma, _sigma * _devicePixelRatio)
      ..setFloat(_uEdge, _edge.index.toDouble())
      ..setFloat(_uTint, tint.r * tint.a)
      ..setFloat(_uTint + 1, tint.g * tint.a)
      ..setFloat(_uTint + 2, tint.b * tint.a)
      ..setFloat(_uTint + 3, tint.a);
    for (var i = 0; i < _curveSamples; i++) {
      _shader.setFloat(_uCurve + i, _curve.transform(i / (_curveSamples - 1)));
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    final screenRect = _screenRect();
    _paintedRect = screenRect;
    final fade = _fadeExtent;
    final bandRect = fade == null
        ? screenRect
        : switch (_edge) {
            BlurEdge.top => Rect.fromLTRB(
                screenRect.left,
                math.max(screenRect.top, screenRect.bottom - fade),
                screenRect.right,
                screenRect.bottom,
              ),
            BlurEdge.bottom => Rect.fromLTRB(
                screenRect.left,
                screenRect.top,
                screenRect.right,
                math.min(screenRect.bottom, screenRect.top + fade),
              ),
            BlurEdge.left => Rect.fromLTRB(
                math.max(screenRect.left, screenRect.right - fade),
                screenRect.top,
                screenRect.right,
                screenRect.bottom,
              ),
            BlurEdge.right => Rect.fromLTRB(
                screenRect.left,
                screenRect.top,
                math.min(screenRect.right, screenRect.left + fade),
                screenRect.bottom,
              ),
          };
    final band = Rect.fromLTRB(
      bandRect.left * _devicePixelRatio,
      bandRect.top * _devicePixelRatio,
      bandRect.right * _devicePixelRatio,
      bandRect.bottom * _devicePixelRatio,
    );
    _setUniforms(band);

    final backdrop = _backdropLayer.layer ??= BackdropFilterLayer();
    backdrop.filter = ui.ImageFilter.shader(_shader);

    _clipLayer.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) => context.pushLayer(backdrop, _paintNothing, offset),
      oldLayer: _clipLayer.layer,
    );
  }

  static void _paintNothing(PaintingContext context, Offset offset) {}

  @override
  void dispose() {
    _clipLayer.layer = null;
    _backdropLayer.layer = null;
    _shader.dispose();
    super.dispose();
  }
}
