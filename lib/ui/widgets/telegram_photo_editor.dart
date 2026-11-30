import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';

PageRoute<T> telegramPhotoEditorRoute<T>({
  required WidgetBuilder builder,
  bool visualEffects = true,
}) {
  return PageRouteBuilder<T>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration:
        visualEffects ? const Duration(milliseconds: 190) : Duration.zero,
    reverseTransitionDuration:
        visualEffects ? const Duration(milliseconds: 160) : Duration.zero,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (!visualEffects) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.035),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

enum TgBrushType { pen, arrow, marker, neon, eraser }

enum _EditorMode { crop, paint }

enum _CropGridType { none, major }

enum _CropHandle {
  none,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  top,
  left,
  bottom,
  right,
}

class _TgPaintStroke {
  final TgBrushType type;
  final Color color;
  final double width;
  final List<Offset> points;

  _TgPaintStroke({
    required this.type,
    required this.color,
    required this.width,
    required this.points,
  });
}

const List<Color> _tgPaletteColors = [
  Color(0xFFFF453A),
  Color(0xFFFF8A00),
  Color(0xFFFFD60A),
  Color(0xFF34C759),
  Color(0xFF0A84FF),
  Color(0xFFFFFFFF),
  Color(0xFF000000),
];

class TelegramPhotoEditorScreen extends StatefulWidget {
  final Uint8List? initialImageBytes;
  final bool squareCrop;

  const TelegramPhotoEditorScreen({
    super.key,
    this.initialImageBytes,
    this.squareCrop = false,
  });

  @override
  State<TelegramPhotoEditorScreen> createState() =>
      _TelegramPhotoEditorScreenState();
}

class _TelegramPhotoEditorScreenState extends State<TelegramPhotoEditorScreen>
    with TickerProviderStateMixin {
  ui.Image? _image;
  bool _decoding = false;
  bool _exporting = false;

  late _EditorMode _mode;

  double _cropZoom = 1.0;
  Offset _cropPan = Offset.zero;
  Rect _cropNorm = const Rect.fromLTWH(0, 0, 1, 1);
  double? _lockedAspect;
  int _selectedAspectIndex = 0;

  _CropGridType _gridType = _CropGridType.none;
  late final AnimationController _gridAnimCtrl;
  _CropHandle _activeHandle = _CropHandle.none;
  Rect _dragStartCropPx = Rect.zero;
  Offset _dragStartPoint = Offset.zero;
  double _pinchStartZoom = 1.0;
  Offset _pinchStartPan = Offset.zero;
  Offset _pinchStartFocal = Offset.zero;

  final List<_TgPaintStroke> _strokes = [];
  final List<_TgPaintStroke> _redoStack = [];
  TgBrushType _selectedBrush = TgBrushType.pen;
  Color _selectedColor = const Color(0xFFFF453A);
  double _brushWeightNorm = 0.28;
  bool _showWeightPreview = false;

  Size _canvasAreaSize = Size.zero;
  EdgeInsets _mediaSafeInsets = EdgeInsets.zero;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    _mode = widget.squareCrop ? _EditorMode.crop : _EditorMode.paint;
    if (widget.squareCrop) {
      _lockedAspect = 1.0;
      _selectedAspectIndex = 2;
    }
    _gridAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    if (widget.initialImageBytes != null) {
      _decoding = true;
      ui.decodeImageFromList(widget.initialImageBytes!, (img) {
        if (!mounted) {
          img.dispose();
          return;
        }
        setState(() {
          _image = img;
          _decoding = false;
          if (widget.squareCrop) {
            _applyAspectLock(1.0);
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _gridAnimCtrl.dispose();
    _image?.dispose();
    super.dispose();
  }

  Size _effectiveImageSize() {
    if (_image == null) return const Size(1000, 1000);
    return Size(_image!.width.toDouble(), _image!.height.toDouble());
  }

  Rect _fittedImageRect(Size viewport) {
    final imgSz = _effectiveImageSize();
    final availW = math.max(
        1.0, viewport.width - _mediaSafeInsets.left - _mediaSafeInsets.right);
    final availH = math.max(
        1.0, viewport.height - _mediaSafeInsets.top - _mediaSafeInsets.bottom);
    final s = math.min(availW / imgSz.width, availH / imgSz.height);
    final w = imgSz.width * s;
    final h = imgSz.height * s;
    final left = _mediaSafeInsets.left + (availW - w) / 2.0;
    final top = _mediaSafeInsets.top + (availH - h) / 2.0;
    return Rect.fromLTWH(left, top, w, h);
  }

  Rect _cropRectPx(Rect baseRect) {
    return Rect.fromLTRB(
      baseRect.left + _cropNorm.left * baseRect.width,
      baseRect.top + _cropNorm.top * baseRect.height,
      baseRect.left + _cropNorm.right * baseRect.width,
      baseRect.top + _cropNorm.bottom * baseRect.height,
    );
  }

  void _setGrid(_CropGridType type) {
    if (_gridType == type &&
        (type != _CropGridType.none || _gridAnimCtrl.value == 0)) {
      return;
    }
    setState(() => _gridType = type);
    if (type == _CropGridType.none) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted && _gridType == _CropGridType.none) {
          _gridAnimCtrl.reverse();
        }
      });
    } else {
      _gridAnimCtrl.forward();
    }
  }

  void _applyAspectLock(double? aspect) {
    _lockedAspect = aspect;
    if (aspect == null || _image == null) return;
    final oriented = _effectiveImageSize();
    final imgAspect = oriented.width / oriented.height;
    double nw;
    double nh;
    if (aspect > imgAspect) {
      nw = 1.0;
      nh = (imgAspect / aspect).clamp(0.15, 1.0);
    } else {
      nh = 1.0;
      nw = (aspect / imgAspect).clamp(0.15, 1.0);
    }
    _cropNorm = Rect.fromLTWH((1.0 - nw) / 2.0, (1.0 - nh) / 2.0, nw, nh);
  }

  void _resetCrop() {
    setState(() {
      _cropZoom = 1.0;
      _cropPan = Offset.zero;
      if (widget.squareCrop) {
        _applyAspectLock(1.0);
      } else {
        _lockedAspect = null;
        _selectedAspectIndex = 0;
        _cropNorm = const Rect.fromLTWH(0, 0, 1, 1);
      }
    });
  }

  _CropHandle _hitTestHandle(Offset p, Rect r) {
    const pad = 22.0;
    if ((p - r.topLeft).distance <= pad) return _CropHandle.topLeft;
    if ((p - r.topRight).distance <= pad) return _CropHandle.topRight;
    if ((p - r.bottomLeft).distance <= pad) return _CropHandle.bottomLeft;
    if ((p - r.bottomRight).distance <= pad) return _CropHandle.bottomRight;
    if (p.dx >= r.left + pad &&
        p.dx <= r.right - pad &&
        (p.dy - r.top).abs() <= pad) {
      return _CropHandle.top;
    }
    if (p.dx >= r.left + pad &&
        p.dx <= r.right - pad &&
        (p.dy - r.bottom).abs() <= pad) {
      return _CropHandle.bottom;
    }
    if (p.dy >= r.top + pad &&
        p.dy <= r.bottom - pad &&
        (p.dx - r.left).abs() <= pad) {
      return _CropHandle.left;
    }
    if (p.dy >= r.top + pad &&
        p.dy <= r.bottom - pad &&
        (p.dx - r.right).abs() <= pad) {
      return _CropHandle.right;
    }
    return _CropHandle.none;
  }

  void _onCropScaleStart(ScaleStartDetails details) {
    if (_canvasAreaSize.isEmpty) return;
    final baseRect = _fittedImageRect(_canvasAreaSize);
    final cropPx = _cropRectPx(baseRect);
    if (details.pointerCount == 1) {
      _activeHandle = _hitTestHandle(details.localFocalPoint, cropPx);
      if (_activeHandle != _CropHandle.none) {
        _dragStartCropPx = cropPx;
        _dragStartPoint = details.localFocalPoint;
        _setGrid(_CropGridType.major);
        return;
      }
    }
    _activeHandle = _CropHandle.none;
    _pinchStartZoom = _cropZoom;
    _pinchStartPan = _cropPan;
    _pinchStartFocal = details.localFocalPoint;
    _setGrid(_CropGridType.major);
  }

  void _onCropScaleUpdate(ScaleUpdateDetails details) {
    if (_canvasAreaSize.isEmpty) return;
    final baseRect = _fittedImageRect(_canvasAreaSize);

    if (_activeHandle != _CropHandle.none && details.pointerCount == 1) {
      final d = details.localFocalPoint - _dragStartPoint;
      const minPx = 48.0;
      var l = _dragStartCropPx.left;
      var t = _dragStartCropPx.top;
      var r = _dragStartCropPx.right;
      var b = _dragStartCropPx.bottom;

      switch (_activeHandle) {
        case _CropHandle.topLeft:
          l = (l + d.dx).clamp(baseRect.left, r - minPx);
          t = (t + d.dy).clamp(baseRect.top, b - minPx);
          break;
        case _CropHandle.topRight:
          r = (r + d.dx).clamp(l + minPx, baseRect.right);
          t = (t + d.dy).clamp(baseRect.top, b - minPx);
          break;
        case _CropHandle.bottomLeft:
          l = (l + d.dx).clamp(baseRect.left, r - minPx);
          b = (b + d.dy).clamp(t + minPx, baseRect.bottom);
          break;
        case _CropHandle.bottomRight:
          r = (r + d.dx).clamp(l + minPx, baseRect.right);
          b = (b + d.dy).clamp(t + minPx, baseRect.bottom);
          break;
        case _CropHandle.top:
          t = (t + d.dy).clamp(baseRect.top, b - minPx);
          break;
        case _CropHandle.bottom:
          b = (b + d.dy).clamp(t + minPx, baseRect.bottom);
          break;
        case _CropHandle.left:
          l = (l + d.dx).clamp(baseRect.left, r - minPx);
          break;
        case _CropHandle.right:
          r = (r + d.dx).clamp(l + minPx, baseRect.right);
          break;
        case _CropHandle.none:
          break;
      }

      final locked = _lockedAspect;
      if (locked != null && locked > 0) {
        final w = r - l;
        final h = w / locked;
        if (_activeHandle == _CropHandle.topLeft ||
            _activeHandle == _CropHandle.topRight ||
            _activeHandle == _CropHandle.top) {
          t = (b - h).clamp(baseRect.top, b - minPx);
          final actualW = (b - t) * locked;
          if (_activeHandle == _CropHandle.topLeft) {
            l = r - actualW;
          } else {
            r = l + actualW;
          }
        } else {
          b = (t + h).clamp(t + minPx, baseRect.bottom);
          final actualW = (b - t) * locked;
          if (_activeHandle == _CropHandle.bottomLeft) {
            l = r - actualW;
          } else {
            r = l + actualW;
          }
        }
        l = l.clamp(baseRect.left, baseRect.right - minPx);
        r = r.clamp(baseRect.left + minPx, baseRect.right);
      }

      setState(() {
        _cropNorm = Rect.fromLTRB(
          ((l - baseRect.left) / baseRect.width).clamp(0.0, 1.0),
          ((t - baseRect.top) / baseRect.height).clamp(0.0, 1.0),
          ((r - baseRect.left) / baseRect.width).clamp(0.0, 1.0),
          ((b - baseRect.top) / baseRect.height).clamp(0.0, 1.0),
        );
      });
      return;
    }

    final nextZoom = (_pinchStartZoom * details.scale).clamp(1.0, 4.0);
    final focalDelta = details.localFocalPoint - _pinchStartFocal;
    final maxPanX = math.max(0.0, (baseRect.width * (nextZoom - 1.0)) / 2.0);
    final maxPanY = math.max(0.0, (baseRect.height * (nextZoom - 1.0)) / 2.0);
    final nextPan = Offset(
      (_pinchStartPan.dx + focalDelta.dx).clamp(-maxPanX, maxPanX),
      (_pinchStartPan.dy + focalDelta.dy).clamp(-maxPanY, maxPanY),
    );
    setState(() {
      _cropZoom = nextZoom;
      _cropPan = nextPan;
    });
  }

  void _onCropScaleEnd(ScaleEndDetails details) {
    _activeHandle = _CropHandle.none;
    _setGrid(_CropGridType.none);
  }

  double get _activeStrokePx => 3.0 + _brushWeightNorm * 27.0;

  Offset _screenToImageNorm(Offset local, Rect baseRect) {
    final rel = (local - baseRect.center - _cropPan) / _cropZoom;
    return Offset(
      ((rel.dx / baseRect.width) + 0.5).clamp(0.0, 1.0),
      ((rel.dy / baseRect.height) + 0.5).clamp(0.0, 1.0),
    );
  }

  void _onPaintPanStart(
    DragStartDetails details,
    Rect baseRect,
    Rect paintRect,
  ) {
    final local = details.localPosition;
    if (!paintRect.contains(local)) return;
    final norm = _screenToImageNorm(local, baseRect);
    setState(() {
      _redoStack.clear();
      _strokes.add(
        _TgPaintStroke(
          type: _selectedBrush,
          color: _selectedColor,
          width: _activeStrokePx / math.max(1.0, baseRect.width * _cropZoom),
          points: [norm],
        ),
      );
    });
  }

  void _onPaintPanUpdate(
    DragUpdateDetails details,
    Rect baseRect,
  ) {
    if (_strokes.isEmpty) return;
    final norm = _screenToImageNorm(details.localPosition, baseRect);
    setState(() {
      _strokes.last.points.add(norm);
    });
  }

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(() {
      _redoStack.add(_strokes.removeLast());
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    setState(() {
      _strokes.add(_redoStack.removeLast());
    });
  }

  Future<void> _exportAndPop() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final oriented = _effectiveImageSize();
      final cropWNorm = _cropNorm.width.clamp(0.05, 1.0);
      final cropHNorm = _cropNorm.height.clamp(0.05, 1.0);
      var outW = oriented.width * cropWNorm;
      var outH = oriented.height * cropHNorm;
      const maxDim = 1600.0;
      if (outW > maxDim || outH > maxDim) {
        final scale = maxDim / math.max(outW, outH);
        outW *= scale;
        outH *= scale;
      }
      final int pxW = math.max(1, outW.round());
      final int pxH = math.max(1, outH.round());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, outW, outH));

      final fullW = outW / cropWNorm;
      final fullH = outH / cropHNorm;
      final offsetX = -_cropNorm.left * fullW;
      final offsetY = -_cropNorm.top * fullH;

      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, outW, outH));
      canvas.translate(offsetX + fullW / 2.0, offsetY + fullH / 2.0);
      if (_cropZoom != 1.0 || _cropPan != Offset.zero) {
        final fitted = _fittedImageRect(_canvasAreaSize);
        final panScaleX = fitted.width > 0 ? fullW / fitted.width : 1.0;
        final panScaleY = fitted.height > 0 ? fullH / fitted.height : 1.0;
        canvas.translate(_cropPan.dx * panScaleX, _cropPan.dy * panScaleY);
        canvas.scale(_cropZoom, _cropZoom);
      }

      if (_image == null) {
        canvas.drawRect(
          Rect.fromLTWH(-fullW / 2.0, -fullH / 2.0, fullW, fullH),
          Paint()..color = Colors.white,
        );
      } else {
        final imgW = _image!.width.toDouble();
        final imgH = _image!.height.toDouble();
        final drawScale = math.min(fullW / imgW, fullH / imgH);
        canvas.save();
        canvas.scale(drawScale, drawScale);
        canvas.drawImage(
          _image!,
          Offset(-imgW / 2.0, -imgH / 2.0),
          Paint()..filterQuality = FilterQuality.high,
        );
        canvas.restore();
      }

      if (_strokes.isNotEmpty) {
        canvas.save();
        canvas.translate(-fullW / 2.0, -fullH / 2.0);
        _drawStrokes(canvas, Size(fullW, fullH), _strokes);
        canvas.restore();
      }
      canvas.restore();

      final picture = recorder.endRecording();
      final outImg = await picture.toImage(pxW, pxH);
      final byteData = await outImg.toByteData(format: ui.ImageByteFormat.png);
      outImg.dispose();
      picture.dispose();
      if (!mounted) return;
      Navigator.of(context).pop(byteData?.buffer.asUint8List());
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _openTelegramColorPicker(NovaColors nova) async {
    final picked = await showModalBottomSheet<Color>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TelegramColorPickerSheet(
        initialColor: _selectedColor,
        nova: nova,
      ),
    );
    if (mounted && picked != null) {
      setState(() {
        _selectedColor = picked;
        if (_selectedBrush == TgBrushType.eraser) {
          _selectedBrush = TgBrushType.pen;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final screenH = MediaQuery.sizeOf(context).height;
    final isPaint = _mode == _EditorMode.paint;
    _mediaSafeInsets = EdgeInsets.fromLTRB(
      24,
      pad.top + 64,
      20,
      pad.bottom + (isPaint ? 182 : 124),
    );
    const chooserHeight = 210.0;
    final chooserTop =
        ((screenH - pad.top - pad.bottom - 120) - chooserHeight) / 2.0 +
            pad.top +
            24;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _canvasAreaSize =
                      Size(constraints.maxWidth, constraints.maxHeight);
                  if (_decoding) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    );
                  }

                  final baseRect = _fittedImageRect(_canvasAreaSize);
                  final cropPx = _cropRectPx(baseRect);
                  final paintRect =
                      _mode == _EditorMode.paint ? cropPx : baseRect;

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onScaleStart:
                        _mode == _EditorMode.crop ? _onCropScaleStart : null,
                    onScaleUpdate:
                        _mode == _EditorMode.crop ? _onCropScaleUpdate : null,
                    onScaleEnd:
                        _mode == _EditorMode.crop ? _onCropScaleEnd : null,
                    onPanStart: _mode == _EditorMode.paint
                        ? (d) => _onPaintPanStart(d, baseRect, paintRect)
                        : null,
                    onPanUpdate: _mode == _EditorMode.paint
                        ? (d) => _onPaintPanUpdate(d, baseRect)
                        : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _TgEditorCanvasPainter(
                            image: _image,
                            baseRect: baseRect,
                            cropRect: cropPx,
                            isPaintMode: _mode == _EditorMode.paint,
                            cropZoom: _cropZoom,
                            cropPan: _cropPan,
                            strokes: _strokes,
                          ),
                        ),
                        if (_mode == _EditorMode.crop)
                          AnimatedBuilder(
                            animation: _gridAnimCtrl,
                            builder: (context, _) {
                              return CustomPaint(
                                painter: _TgCropOverlayPainter(
                                  cropRect: cropPx,
                                  squareCrop: widget.squareCrop,
                                  gridType: _gridType,
                                  gridOpacity: _gridAnimCtrl.value,
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: pad.top + 68,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x66000000), Color(0x00000000)],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: pad.bottom + 190,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xA8000000)],
                    ),
                  ),
                ),
              ),
            ),
            if (isPaint)
              Positioned(
                left: 0,
                top: chooserTop.clamp(pad.top + 64, screenH - pad.bottom - 220),
                width: 52,
                height: chooserHeight,
                child: _TgWeightChooser(
                  weightNorm: _brushWeightNorm,
                  color: _selectedBrush == TgBrushType.eraser
                      ? Colors.white
                      : _selectedColor,
                  onDragStateChanged: (dragging) {
                    setState(() => _showWeightPreview = dragging);
                  },
                  onChanged: (w) {
                    setState(() => _brushWeightNorm = w);
                  },
                ),
              ),
            if (isPaint && _showWeightPreview)
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: _activeStrokePx,
                    height: _activeStrokePx,
                    decoration: BoxDecoration(
                      color: _selectedBrush == TgBrushType.eraser
                          ? Colors.white.withValues(alpha: 0.7)
                          : _selectedColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: pad.top + 8,
              left: 12,
              right: 12,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    if (isPaint) ...[
                      NovaHeaderIconButton(
                        onPressed: _strokes.isEmpty ? null : _undo,
                        child: _TgEditorUndoIcon(
                          size: 22,
                          color: _strokes.isEmpty
                              ? nova.textTertiary
                              : nova.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      NovaHeaderIconButton(
                        onPressed: _redoStack.isEmpty ? null : _redo,
                        child: _TgEditorUndoIcon(
                          size: 22,
                          mirrored: true,
                          color: _redoStack.isEmpty
                              ? nova.textTertiary
                              : nova.textPrimary,
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (isPaint && _strokes.isNotEmpty)
                      NovaHeaderPillButton(
                        onPressed: () => setState(() {
                          _redoStack.clear();
                          _strokes.clear();
                        }),
                        child: Text(
                          'پاک کردن',
                          style: TextStyle(
                            color: nova.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (!isPaint)
                      NovaHeaderPillButton(
                        onPressed: _resetCrop,
                        child: Text(
                          'بازنشانی',
                          style: TextStyle(
                            color: nova.accent,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: pad.bottom + 10,
              child: _buildFloatingBottomControls(nova),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingBottomControls(NovaColors nova) {
    final isPaint = _mode == _EditorMode.paint;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isPaint) ...[
          SizedBox(
            height: 40,
            child: Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => _openTelegramColorPicker(nova),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const SweepGradient(
                            colors: [
                              Color(0xFFFF453A),
                              Color(0xFFFFD60A),
                              Color(0xFF34C759),
                              Color(0xFF0A84FF),
                              Color(0xFFBF5AF2),
                              Color(0xFFFF453A),
                            ],
                          ),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    for (final c in _tgPaletteColors) ...[
                      GestureDetector(
                        onTap: () => setState(() {
                          _selectedColor = c;
                          if (_selectedBrush == TgBrushType.eraser) {
                            _selectedBrush = TgBrushType.pen;
                          }
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          width: _selectedColor.toARGB32() == c.toARGB32()
                              ? 28
                              : 22,
                          height: _selectedColor.toARGB32() == c.toARGB32()
                              ? 28
                              : 22,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _selectedColor.toARGB32() == c.toARGB32()
                                  ? Colors.white
                                  : Colors.white38,
                              width: _selectedColor.toARGB32() == c.toARGB32()
                                  ? 2.5
                                  : 1,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _TgPaintToolsPill(
            selectedBrush: _selectedBrush,
            visualEffects: nova.visualEffects,
            nova: nova,
            onSelect: (b) => setState(() => _selectedBrush = b),
          ),
        ] else if (!widget.squareCrop) ...[
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                for (final item in const [
                  (0, 'آزاد', null),
                  (1, 'اصلی', -1.0),
                  (2, '1:1', 1.0),
                  (3, '3:2', 1.5),
                  (4, '4:3', 4 / 3),
                  (5, '5:4', 1.25),
                  (6, '16:9', 16 / 9),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedAspectIndex = item.$1;
                          if (item.$3 == null) {
                            _lockedAspect = null;
                          } else if (item.$3 == -1.0) {
                            final sz = _effectiveImageSize();
                            _applyAspectLock(sz.width / sz.height);
                          } else {
                            _applyAspectLock(item.$3);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _selectedAspectIndex == item.$1
                              ? nova.accent.withValues(alpha: 0.20)
                              : nova.bgSecondary.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _selectedAspectIndex == item.$1
                                ? nova.accent
                                : nova.borderPrimary,
                            width: 0.65,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          item.$2,
                          style: TextStyle(
                            color: _selectedAspectIndex == item.$1
                                ? nova.accent
                                : nova.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFamily: item.$2.contains(':') ? 'Nunito' : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                NovaHeaderIconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: TgCloseIcon(size: 28, color: nova.textPrimary),
                ),
                const Spacer(),
                _TgModeSwitchPill(
                  mode: _mode,
                  visualEffects: nova.visualEffects,
                  nova: nova,
                  onChanged: (m) => setState(() => _mode = m),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _exporting ? null : _exportAndPop,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          nova.accent,
                          AppPalette.darken(nova.accent, 0.09),
                        ],
                      ),
                    ),
                    alignment: Alignment.center,
                    child: _exporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _EditorDynamicTabItem extends StatefulWidget {
  final bool isActive;
  final bool visualEffects;
  final Color unselectedColor;
  final Color accentColor;
  final Color selectedPillColor;
  final VoidCallback onTap;
  final Widget Function(Color color, double fillProgress) iconBuilder;

  const _EditorDynamicTabItem({
    required this.isActive,
    required this.visualEffects,
    required this.unselectedColor,
    required this.accentColor,
    required this.selectedPillColor,
    required this.onTap,
    required this.iconBuilder,
  });

  @override
  State<_EditorDynamicTabItem> createState() => _EditorDynamicTabItemState();
}

class _EditorDynamicTabItemState extends State<_EditorDynamicTabItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: widget.isActive ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant _EditorDynamicTabItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (!widget.visualEffects) {
        _ctrl.value = widget.isActive ? 1.0 : 0.0;
      } else {
        _ctrl.animateTo(
          widget.isActive ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final progress = _ctrl.value;
          final color = Color.lerp(
            widget.unselectedColor,
            widget.accentColor,
            progress,
          )!;
          final selectorAlpha = Curves.decelerate.transform(progress);
          final selectorScale = ui.lerpDouble(0.6, 1.0, progress)!;

          return Stack(
            alignment: Alignment.center,
            children: [
              if (progress > 0.001)
                Positioned.fill(
                  child: Transform.scale(
                    scale: selectorScale,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.selectedPillColor.withValues(
                          alpha: widget.selectedPillColor.a * selectorAlpha,
                        ),
                        borderRadius: BorderRadius.circular(23),
                      ),
                    ),
                  ),
                ),
              Center(child: widget.iconBuilder(color, progress)),
            ],
          );
        },
      ),
    );
  }
}

class _TgModeSwitchPill extends StatelessWidget {
  final _EditorMode mode;
  final bool visualEffects;
  final NovaColors nova;
  final ValueChanged<_EditorMode> onChanged;

  const _TgModeSwitchPill({
    required this.mode,
    required this.visualEffects,
    required this.nova,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final unselectedColor = nova.textPrimary.withValues(alpha: 0.85);
    final selectedPillColor =
        nova.accent.withValues(alpha: nova.isDark ? 0.18 : 0.12);

    return TelegramHeaderGlassBox(
      height: 46,
      width: 116,
      borderRadius: BorderRadius.circular(23),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              Expanded(
                child: _EditorDynamicTabItem(
                  isActive: mode == _EditorMode.crop,
                  visualEffects: visualEffects,
                  unselectedColor: unselectedColor,
                  accentColor: nova.accent,
                  selectedPillColor: selectedPillColor,
                  onTap: () => onChanged(_EditorMode.crop),
                  iconBuilder: (color, fillProgress) => SizedBox(
                    width: 22,
                    height: 22,
                    child: CustomPaint(
                      painter: _TgCropIconPainter(
                        color: color,
                        fillProgress: fillProgress,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _EditorDynamicTabItem(
                  isActive: mode == _EditorMode.paint,
                  visualEffects: visualEffects,
                  unselectedColor: unselectedColor,
                  accentColor: nova.accent,
                  selectedPillColor: selectedPillColor,
                  onTap: () => onChanged(_EditorMode.paint),
                  iconBuilder: (color, fillProgress) => SizedBox(
                    width: 22,
                    height: 22,
                    child: CustomPaint(
                      painter: _TgBrushIconPainter(
                        type: TgBrushType.pen,
                        color: color,
                        fillProgress: fillProgress,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TgPaintToolsPill extends StatelessWidget {
  final TgBrushType selectedBrush;
  final bool visualEffects;
  final NovaColors nova;
  final ValueChanged<TgBrushType> onSelect;

  const _TgPaintToolsPill({
    required this.selectedBrush,
    required this.visualEffects,
    required this.nova,
    required this.onSelect,
  });

  static const List<TgBrushType> _brushes = [
    TgBrushType.pen,
    TgBrushType.arrow,
    TgBrushType.marker,
    TgBrushType.neon,
    TgBrushType.eraser,
  ];

  void _selectFromDx(double dx, double totalWidth) {
    final idx = ((dx / math.max(1.0, totalWidth)) * _brushes.length)
        .floor()
        .clamp(0, _brushes.length - 1);
    final next = _brushes[idx];
    if (next != selectedBrush) {
      onSelect(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pillWidth =
        math.min(MediaQuery.sizeOf(context).width - 40.0, 276.0);
    final unselectedColor = nova.textPrimary.withValues(alpha: 0.85);
    final selectedPillColor =
        nova.accent.withValues(alpha: nova.isDark ? 0.18 : 0.12);

    return Center(
      child: TelegramHeaderGlassBox(
        height: 50,
        width: pillWidth,
        borderRadius: BorderRadius.circular(25),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (d) =>
                  _selectFromDx(d.localPosition.dx, pillWidth - 8),
              child: Row(
                children: _brushes.map((b) {
                  return Expanded(
                    child: _EditorDynamicTabItem(
                      isActive: b == selectedBrush,
                      visualEffects: visualEffects,
                      unselectedColor: unselectedColor,
                      accentColor: nova.accent,
                      selectedPillColor: selectedPillColor,
                      onTap: () => onSelect(b),
                      iconBuilder: (color, fillProgress) => SizedBox(
                        width: 22,
                        height: 22,
                        child: CustomPaint(
                          painter: _TgBrushIconPainter(
                            type: b,
                            color: color,
                            fillProgress: fillProgress,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TgEditorUndoIcon extends StatelessWidget {
  final double size;
  final Color color;
  final bool mirrored;

  const _TgEditorUndoIcon({
    required this.size,
    required this.color,
    this.mirrored = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget paint = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TgUndoPainter(color)),
    );
    if (mirrored) {
      paint = Transform.scale(scaleX: -1, scaleY: 1, child: paint);
    }
    return paint;
  }
}

class _TgUndoPainter extends CustomPainter {
  final Color color;
  const _TgUndoPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final body = Path()
      ..moveTo(7.16, 18.49)
      ..lineTo(14.0, 18.49)
      ..cubicTo(17.1, 18.49, 19.16, 16.4, 19.16, 13.33)
      ..cubicTo(19.16, 10.26, 17.1, 8.17, 14.0, 8.17)
      ..lineTo(5.4, 8.17);
    canvas.drawPath(body, p);
    final arrow = Path()
      ..moveTo(8.84, 4.17)
      ..lineTo(4.84, 8.17)
      ..lineTo(8.84, 12.17);
    canvas.drawPath(arrow, p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgUndoPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _TgCropIconPainter extends CustomPainter {
  final Color color;
  final double fillProgress;

  const _TgCropIconPainter({required this.color, required this.fillProgress});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    if (fillProgress > 0.02) {
      canvas.drawRRect(
        RRect.fromLTRBR(7.0, 7.0, 17.0, 17.0, const Radius.circular(1.5)),
        Paint()
          ..color = color.withValues(alpha: 0.28 * fillProgress)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
    }
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85 + 0.3 * fillProgress
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final p1 = Path()
      ..moveTo(7.0, 3.5)
      ..lineTo(7.0, 15.5)
      ..quadraticBezierTo(7.0, 17.0, 8.5, 17.0)
      ..lineTo(20.5, 17.0);
    final p2 = Path()
      ..moveTo(3.5, 7.0)
      ..lineTo(15.5, 7.0)
      ..quadraticBezierTo(17.0, 7.0, 17.0, 8.5)
      ..lineTo(17.0, 20.5);
    canvas.drawPath(p1, stroke);
    canvas.drawPath(p2, stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgCropIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fillProgress != fillProgress;
}

class _TgBrushIconPainter extends CustomPainter {
  final TgBrushType type;
  final Color color;
  final double fillProgress;

  const _TgBrushIconPainter({
    required this.type,
    required this.color,
    required this.fillProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = color.withValues(alpha: fillProgress)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final solidFill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    switch (type) {
      case TgBrushType.pen:
        final body = Path()
          ..moveTo(15.6, 4.4)
          ..lineTo(19.6, 8.4)
          ..lineTo(9.0, 19.0)
          ..lineTo(4.2, 19.8)
          ..lineTo(5.0, 15.0)
          ..close();
        if (fillProgress > 0.02) {
          canvas.drawPath(body, fill);
        }
        canvas.drawPath(body, stroke);
        canvas.drawLine(
          const Offset(13.2, 6.8),
          const Offset(17.2, 10.8),
          Paint()
            ..color = fillProgress > 0.5
                ? Colors.black.withValues(alpha: 0.55)
                : color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round,
        );
        break;

      case TgBrushType.arrow:
        final head = Path()
          ..moveTo(13.471, 5.471)
          ..cubicTo(13.277, 5.277, 13.388, 4.945, 13.66, 4.906)
          ..lineTo(19.56, 4.063)
          ..cubicTo(19.78, 4.031, 19.969, 4.22, 19.937, 4.44)
          ..lineTo(19.094, 10.34)
          ..cubicTo(19.055, 10.612, 18.723, 10.723, 18.529, 10.529)
          ..close();
        canvas.drawPath(head, solidFill);
        canvas.drawLine(
          const Offset(5.667, 18.333),
          const Offset(17.5, 6.5),
          stroke..strokeWidth = 1.9 + 0.6 * fillProgress,
        );
        break;

      case TgBrushType.marker:
        final body = Path()
          ..moveTo(14.8, 3.8)
          ..lineTo(20.2, 9.2)
          ..lineTo(10.6, 18.8)
          ..lineTo(5.2, 13.4)
          ..close();
        final tip = Path()
          ..moveTo(5.2, 13.4)
          ..lineTo(3.6, 18.8)
          ..lineTo(6.8, 19.8)
          ..lineTo(10.6, 18.8)
          ..close();
        if (fillProgress > 0.02) {
          canvas.drawPath(body, fill);
          canvas.drawPath(tip, fill);
        }
        canvas.drawPath(body, stroke);
        canvas.drawPath(tip, stroke);
        break;

      case TgBrushType.neon:
        final p = Path()
          ..moveTo(15.2, 4.6)
          ..lineTo(19.4, 8.8)
          ..lineTo(9.2, 19.0)
          ..lineTo(5.0, 14.8)
          ..close();
        if (fillProgress > 0.02) {
          canvas.drawPath(p, fill);
        }
        canvas.drawPath(p, stroke);
        canvas.drawCircle(const Offset(5.2, 18.8), 1.6, solidFill);
        final starPaint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.45
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true;
        canvas.drawLine(
            const Offset(7.0, 3.8), const Offset(7.0, 7.2), starPaint);
        canvas.drawLine(
            const Offset(5.3, 5.5), const Offset(8.7, 5.5), starPaint);
        canvas.drawLine(
            const Offset(18.5, 14.8), const Offset(18.5, 17.6), starPaint);
        canvas.drawLine(
            const Offset(17.1, 16.2), const Offset(19.9, 16.2), starPaint);
        break;

      case TgBrushType.eraser:
        final body = Path()
          ..moveTo(14.5, 4.5)
          ..lineTo(20.0, 10.0)
          ..lineTo(11.0, 19.0)
          ..lineTo(6.5, 19.0)
          ..lineTo(4.0, 16.5)
          ..lineTo(4.0, 15.0)
          ..close();
        if (fillProgress > 0.02) {
          canvas.drawPath(body, fill);
        }
        canvas.drawPath(body, stroke);
        canvas.drawLine(
          const Offset(9.5, 9.5),
          const Offset(15.0, 15.0),
          Paint()
            ..color = fillProgress > 0.5
                ? Colors.black.withValues(alpha: 0.55)
                : color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.65
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
            const Offset(11.0, 19.0), const Offset(19.5, 19.0), stroke);
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgBrushIconPainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.color != color ||
      oldDelegate.fillProgress != fillProgress;
}

class _TgWeightChooser extends StatefulWidget {
  final double weightNorm;
  final Color color;
  final ValueChanged<bool> onDragStateChanged;
  final ValueChanged<double> onChanged;

  const _TgWeightChooser({
    required this.weightNorm,
    required this.color,
    required this.onDragStateChanged,
    required this.onChanged,
  });

  @override
  State<_TgWeightChooser> createState() => _TgWeightChooserState();
}

class _TgWeightChooserState extends State<_TgWeightChooser>
    with SingleTickerProviderStateMixin {
  late final AnimationController _showCtrl;
  bool _dragging = false;
  double _startWeight = 0.28;
  double _startY = 0.0;

  @override
  void initState() {
    super.initState();
    _showCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void dispose() {
    _showCtrl.dispose();
    super.dispose();
  }

  void _updateFromLocalY(double localY, double totalH) {
    const vPad = 16.0;
    final usable = math.max(1.0, totalH - vPad * 2);
    final norm = (1.0 - ((localY - vPad) / usable)).clamp(0.05, 1.0);
    widget.onChanged(norm);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final usable = math.max(1.0, h - 32.0);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            _updateFromLocalY(d.localPosition.dy, h);
          },
          onVerticalDragStart: (d) {
            _dragging = true;
            _startWeight = widget.weightNorm;
            _startY = d.localPosition.dy;
            _showCtrl.forward();
            widget.onDragStateChanged(true);
          },
          onVerticalDragUpdate: (d) {
            if (!_dragging) return;
            final delta = (_startY - d.localPosition.dy) / usable;
            final next = (_startWeight + delta).clamp(0.05, 1.0);
            widget.onChanged(next);
          },
          onVerticalDragEnd: (_) {
            if (!_dragging) return;
            _dragging = false;
            _showCtrl.reverse();
            widget.onDragStateChanged(false);
          },
          onVerticalDragCancel: () {
            if (!_dragging) return;
            _dragging = false;
            _showCtrl.reverse();
            widget.onDragStateChanged(false);
          },
          child: AnimatedBuilder(
            animation: _showCtrl,
            builder: (context, _) {
              return CustomPaint(
                painter: _TgWeightChooserPainter(
                  weightNorm: widget.weightNorm,
                  showProgress: _showCtrl.value,
                  color: widget.color,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _TgWeightChooserPainter extends CustomPainter {
  final double weightNorm;
  final double showProgress;
  final Color color;

  const _TgWeightChooserPainter({
    required this.weightNorm,
    required this.showProgress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const vPad = 16.0;
    final trackH = math.max(40.0, size.height - vPad * 2);
    const bigRadius = 15.0;
    const smallRadius = 3.0;
    const smallLine = 3.0;

    final tx =
        ui.lerpDouble(16.0, 30.0, Curves.easeOut.transform(showProgress))!;
    final topR = ui.lerpDouble(smallLine, bigRadius, showProgress)!;
    final botR = ui.lerpDouble(smallLine, smallRadius, showProgress)!;

    final path = Path()
      ..moveTo(0, 0)
      ..arcTo(
        Rect.fromLTRB(-topR, 0, topR, topR * 2),
        -math.pi / 2,
        math.pi / 2,
        false,
      )
      ..lineTo(botR, trackH - botR)
      ..arcTo(
        Rect.fromLTRB(-botR, trackH - botR * 2, botR, trackH),
        0,
        math.pi,
        false,
      )
      ..lineTo(-topR, topR)
      ..arcTo(
        Rect.fromLTRB(-topR, 0, topR, topR * 2),
        math.pi,
        math.pi / 2,
        false,
      )
      ..close();

    canvas.save();
    canvas.translate(tx, vPad);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x4DFFFFFF)
        ..isAntiAlias = true,
    );
    canvas.restore();

    final cy = (vPad + trackH * (1.0 - weightNorm)).clamp(
      vPad + bigRadius * showProgress + smallRadius,
      vPad + trackH - smallRadius * 1.5,
    );
    final thumbR = ui.lerpDouble(
      7.5,
      ui.lerpDouble(5.0, bigRadius, weightNorm)!,
      showProgress,
    )!;
    canvas.drawCircle(
      Offset(tx, cy),
      thumbR,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _TgWeightChooserPainter oldDelegate) {
    return oldDelegate.weightNorm != weightNorm ||
        oldDelegate.showProgress != showProgress ||
        oldDelegate.color != color;
  }
}

class _TgEditorCanvasPainter extends CustomPainter {
  final ui.Image? image;
  final Rect baseRect;
  final Rect cropRect;
  final bool isPaintMode;
  final double cropZoom;
  final Offset cropPan;
  final List<_TgPaintStroke> strokes;

  const _TgEditorCanvasPainter({
    required this.image,
    required this.baseRect,
    required this.cropRect,
    required this.isPaintMode,
    required this.cropZoom,
    required this.cropPan,
    required this.strokes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (isPaintMode) {
      canvas.save();
      canvas.clipRect(cropRect);
    }

    canvas.save();
    canvas.translate(
      baseRect.center.dx + cropPan.dx,
      baseRect.center.dy + cropPan.dy,
    );
    canvas.scale(cropZoom, cropZoom);

    if (image == null) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: baseRect.width,
          height: baseRect.height,
        ),
        Paint()..color = Colors.white,
      );
    } else {
      final imgW = image!.width.toDouble();
      final imgH = image!.height.toDouble();
      final s = math.min(baseRect.width / imgW, baseRect.height / imgH);
      canvas.save();
      canvas.scale(s, s);
      canvas.drawImage(
        image!,
        Offset(-imgW / 2.0, -imgH / 2.0),
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
    }

    if (strokes.isNotEmpty) {
      canvas.save();
      canvas.translate(-baseRect.width / 2.0, -baseRect.height / 2.0);
      _drawStrokes(canvas, baseRect.size, strokes);
      canvas.restore();
    }
    canvas.restore();

    if (isPaintMode) {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _TgEditorCanvasPainter oldDelegate) => true;
}

class _TgCropOverlayPainter extends CustomPainter {
  final Rect cropRect;
  final bool squareCrop;
  final _CropGridType gridType;
  final double gridOpacity;

  const _TgCropOverlayPainter({
    required this.cropRect,
    required this.squareCrop,
    required this.gridType,
    required this.gridOpacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final dimPaint = Paint()..color = const Color(0x7F000000);

    if (squareCrop) {
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(cropRect);
      canvas.drawPath(path, dimPaint);
      canvas.drawOval(
        cropRect,
        Paint()
          ..color = const Color(0xB2FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      return;
    }

    final dimPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(cropRect);
    canvas.drawPath(dimPath, dimPaint);

    canvas.drawRect(
      cropRect,
      Paint()
        ..color = const Color(0xB2FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    if (gridOpacity > 0.01) {
      final linePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.7 * gridOpacity)
        ..strokeWidth = 1.0;
      final shadowPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.12 * gridOpacity)
        ..strokeWidth = 2.0;

      for (var i = 1; i < 3; i++) {
        final x = cropRect.left + cropRect.width * (i / 3.0);
        canvas.drawLine(
            Offset(x, cropRect.top), Offset(x, cropRect.bottom), shadowPaint);
        canvas.drawLine(
            Offset(x, cropRect.top), Offset(x, cropRect.bottom), linePaint);
        final y = cropRect.top + cropRect.height * (i / 3.0);
        canvas.drawLine(
            Offset(cropRect.left, y), Offset(cropRect.right, y), shadowPaint);
        canvas.drawLine(
            Offset(cropRect.left, y), Offset(cropRect.right, y), linePaint);
      }
    }

    const hs = 20.0;
    const ht = 3.0;
    final hp = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(cropRect.left, cropRect.top, hs, ht), hp);
    canvas.drawRect(Rect.fromLTWH(cropRect.left, cropRect.top, ht, hs), hp);

    canvas.drawRect(
        Rect.fromLTWH(cropRect.right - hs, cropRect.top, hs, ht), hp);
    canvas.drawRect(
        Rect.fromLTWH(cropRect.right - ht, cropRect.top, ht, hs), hp);

    canvas.drawRect(
        Rect.fromLTWH(cropRect.left, cropRect.bottom - ht, hs, ht), hp);
    canvas.drawRect(
        Rect.fromLTWH(cropRect.left, cropRect.bottom - hs, ht, hs), hp);

    canvas.drawRect(
        Rect.fromLTWH(cropRect.right - hs, cropRect.bottom - ht, hs, ht), hp);
    canvas.drawRect(
        Rect.fromLTWH(cropRect.right - ht, cropRect.bottom - hs, ht, hs), hp);
  }

  @override
  bool shouldRepaint(covariant _TgCropOverlayPainter oldDelegate) =>
      oldDelegate.cropRect != cropRect ||
      oldDelegate.squareCrop != squareCrop ||
      oldDelegate.gridType != gridType ||
      oldDelegate.gridOpacity != gridOpacity;
}

class _TelegramColorPickerSheet extends StatefulWidget {
  final Color initialColor;
  final NovaColors nova;

  const _TelegramColorPickerSheet({
    required this.initialColor,
    required this.nova,
  });

  @override
  State<_TelegramColorPickerSheet> createState() =>
      _TelegramColorPickerSheetState();
}

class _TelegramColorPickerSheetState extends State<_TelegramColorPickerSheet> {
  int _tabIndex = 0;
  late HSVColor _hsv;
  late double _alpha;
  late TextEditingController _hexCtrl;

  static const int _gridCols = 12;
  static const int _gridRows = 10;

  @override
  void initState() {
    super.initState();
    _alpha = widget.initialColor.a;
    _hsv = HSVColor.fromColor(widget.initialColor.withValues(alpha: 1.0));
    _hexCtrl = TextEditingController(text: _formatHex(_currentColor));
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  Color get _currentColor => _hsv.toColor().withValues(alpha: _alpha);

  String _formatHex(Color c) {
    final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
    return (r + g + b).toUpperCase();
  }

  void _syncHex() {
    _hexCtrl.text = _formatHex(_currentColor);
  }

  Color _gridColorAt(int row, int col) {
    if (row == 0) {
      final v = 1.0 - (col / (_gridCols - 1));
      return HSVColor.fromAHSV(1.0, 0.0, 0.0, v).toColor();
    }
    final hue = (col / _gridCols) * 360.0;
    final t = (row - 1) / (_gridRows - 2);
    final sat = (0.25 + t * 0.75).clamp(0.0, 1.0);
    final val = (1.0 - math.max(0.0, t - 0.35) * 1.15).clamp(0.18, 1.0);
    return HSVColor.fromAHSV(1.0, hue, sat, val).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final nova = widget.nova;
    final padBottom = MediaQuery.paddingOf(context).bottom;
    final sheetBg =
        nova.isDark ? const Color(0xFF222226) : const Color(0xFFFFFFFF);
    final borderCol = nova.borderPrimary;
    final current = _currentColor;

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: EdgeInsets.fromLTRB(16, 10, 16, padBottom + 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: nova.textTertiary.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: current,
                    shape: BoxShape.circle,
                    border: Border.all(color: borderCol, width: 1.5),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'انتخاب رنگ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: nova.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(current),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: nova.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 36,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: nova.bgTertiary,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment(
                      _tabIndex == 0
                          ? -1.0
                          : _tabIndex == 1
                              ? 0.0
                              : 1.0,
                      0,
                    ),
                    child: FractionallySizedBox(
                      widthFactor: 1 / 3,
                      heightFactor: 1.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: nova.accent.withValues(
                            alpha: nova.isDark ? 0.24 : 0.14,
                          ),
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final tab in const [
                        (0, 'شبکه'),
                        (1, 'طیف'),
                        (2, 'اسلایدر'),
                      ])
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _tabIndex = tab.$1),
                            child: Center(
                              child: Text(
                                tab.$2,
                                style: TextStyle(
                                  color: _tabIndex == tab.$1
                                      ? nova.accent
                                      : nova.textSecondary,
                                  fontSize: 13,
                                  fontWeight: _tabIndex == tab.$1
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 232,
            child: _tabIndex == 0
                ? _buildGridTab()
                : (_tabIndex == 1
                    ? _buildSpectrumTab()
                    : _buildSlidersTab(nova)),
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                Text(
                  '${(_alpha * 100).round()}%',
                  style: TextStyle(
                    color: nova.textSecondary,
                    fontSize: 12.5,
                    fontFamily: 'Nunito',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 8,
                      activeTrackColor: _hsv.toColor(),
                      inactiveTrackColor: nova.bgTertiary,
                      thumbColor: Colors.white,
                    ),
                    child: Slider(
                      value: _alpha,
                      min: 0.05,
                      max: 1.0,
                      onChanged: (v) => setState(() => _alpha = v),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'شفافیت',
                  style: TextStyle(
                    color: nova.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridTab() {
    final pure = _hsv.toColor().toARGB32();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: [
          for (var r = 0; r < _gridRows; r++)
            Expanded(
              child: Row(
                children: [
                  for (var c = 0; c < _gridCols; c++)
                    Expanded(
                      child: Builder(
                        builder: (ctx) {
                          final cellColor = _gridColorAt(r, c);
                          final isSelected = cellColor.toARGB32() == pure;
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _hsv = HSVColor.fromColor(cellColor);
                                _syncHex();
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: cellColor,
                                border: isSelected
                                    ? Border.all(color: Colors.white, width: 2.2)
                                    : null,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSpectrumTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final x = (_hsv.hue / 360.0) * w;
        final double y;
        if (_hsv.value >= 0.99) {
          y = (_hsv.saturation / 2.0) * h;
        } else {
          y = (0.5 + (1.0 - _hsv.value) / 2.0) * h;
        }

        void pickAt(Offset local) {
          final nx = (local.dx / math.max(1.0, w)).clamp(0.0, 1.0);
          final ny = (local.dy / math.max(1.0, h)).clamp(0.0, 1.0);
          final hue = nx * 360.0;
          final double sat;
          final double val;
          if (ny < 0.5) {
            sat = (ny * 2.0).clamp(0.0, 1.0);
            val = 1.0;
          } else {
            sat = 1.0;
            val = (1.0 - (ny - 0.5) * 2.0).clamp(0.05, 1.0);
          }
          setState(() {
            _hsv = HSVColor.fromAHSV(1.0, hue, sat, val);
            _syncHex();
          });
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: GestureDetector(
            onPanDown: (d) => pickAt(d.localPosition),
            onPanUpdate: (d) => pickAt(d.localPosition),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _SpectrumPainter()),
                Positioned(
                  left: (x - 13).clamp(0.0, math.max(0.0, w - 26)),
                  top: (y - 13).clamp(0.0, math.max(0.0, h - 26)),
                  child: IgnorePointer(
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: _hsv.toColor(),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSlidersTab(NovaColors nova) {
    final c = _hsv.toColor();
    final r = (c.r * 255).round();
    final g = (c.g * 255).round();
    final b = (c.b * 255).round();

    void updateRgb(int nr, int ng, int nb) {
      setState(() {
        _hsv = HSVColor.fromColor(Color.fromARGB(255, nr, ng, nb));
        _syncHex();
      });
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _RgbRow(
            label: 'R',
            value: r,
            activeColor: const Color(0xFFFF453A),
            nova: nova,
            onChanged: (v) => updateRgb(v, g, b),
          ),
          _RgbRow(
            label: 'G',
            value: g,
            activeColor: const Color(0xFF34C759),
            nova: nova,
            onChanged: (v) => updateRgb(r, v, b),
          ),
          _RgbRow(
            label: 'B',
            value: b,
            activeColor: const Color(0xFF0A84FF),
            nova: nova,
            onChanged: (v) => updateRgb(r, g, v),
          ),
          Row(
            children: [
              Text(
                'HEX',
                style: TextStyle(
                  color: nova.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Nunito',
                ),
              ),
              const Spacer(),
              SizedBox(
                width: 112,
                height: 36,
                child: TextField(
                  controller: _hexCtrl,
                  maxLength: 6,
                  style: TextStyle(
                    color: nova.textPrimary,
                    fontSize: 14,
                    fontFamily: 'Nunito',
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    prefixText: '#',
                    prefixStyle: TextStyle(
                      color: nova.textSecondary,
                      fontSize: 14,
                      fontFamily: 'Nunito',
                    ),
                    counterText: '',
                    isDense: true,
                    filled: true,
                    fillColor: nova.bgTertiary,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (txt) {
                    final clean = txt.trim();
                    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(clean)) {
                      final parsed = Color(int.parse('FF$clean', radix: 16));
                      setState(() => _hsv = HSVColor.fromColor(parsed));
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RgbRow extends StatelessWidget {
  final String label;
  final int value;
  final Color activeColor;
  final NovaColors nova;
  final ValueChanged<int> onChanged;

  const _RgbRow({
    required this.label,
    required this.value,
    required this.activeColor,
    required this.nova,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 20,
          child: Text(
            label,
            style: TextStyle(
              color: nova.textSecondary,
              fontSize: 13,
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              activeTrackColor: activeColor,
              inactiveTrackColor: nova.bgTertiary,
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: value.toDouble(),
              min: 0,
              max: 255,
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(
            '$value',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: nova.textPrimary,
              fontSize: 13,
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SpectrumPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final hueShader = const LinearGradient(
      colors: [
        Color(0xFFFF0000),
        Color(0xFFFFFF00),
        Color(0xFF00FF00),
        Color(0xFF00FFFF),
        Color(0xFF0000FF),
        Color(0xFFFF00FF),
        Color(0xFFFF0000),
      ],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = hueShader);

    final verticalShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0.0, 0.5, 1.0],
      colors: [
        Color(0xFFFFFFFF),
        Color(0x00FFFFFF),
        Color(0xFF000000),
      ],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = verticalShader);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Path _buildSmoothStrokePath(List<Offset> pts, Size size) {
  final path = Path();
  if (pts.isEmpty) return path;
  Offset toPx(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
  final first = toPx(pts.first);
  path.moveTo(first.dx, first.dy);
  for (var i = 1; i < pts.length - 1; i++) {
    final p0 = toPx(pts[i]);
    final p1 = toPx(pts[i + 1]);
    final mid = Offset((p0.dx + p1.dx) / 2.0, (p0.dy + p1.dy) / 2.0);
    path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
  }
  final last = toPx(pts.last);
  path.lineTo(last.dx, last.dy);
  return path;
}

void _drawStrokes(
  Canvas canvas,
  Size size,
  List<_TgPaintStroke> strokes,
) {
  canvas.saveLayer(Offset.zero & size, Paint());
  for (final s in strokes) {
    if (s.points.isEmpty) continue;
    final w = math.max(2.0, s.width * size.width);

    if (s.points.length == 1) {
      final c = Offset(
          s.points.first.dx * size.width, s.points.first.dy * size.height);
      final p = Paint()
        ..color = s.type == TgBrushType.eraser
            ? Colors.transparent
            : (s.type == TgBrushType.marker
                ? s.color.withValues(alpha: 0.45)
                : s.color)
        ..blendMode =
            s.type == TgBrushType.eraser ? BlendMode.clear : BlendMode.srcOver;
      canvas.drawCircle(c, w / 2.0, p);
      continue;
    }

    final path = _buildSmoothStrokePath(s.points, size);

    switch (s.type) {
      case TgBrushType.pen:
        canvas.drawPath(
          path,
          Paint()
            ..color = s.color
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );
        break;

      case TgBrushType.arrow:
        final paint = Paint()
          ..color = s.color
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;
        canvas.drawPath(path, paint);
        final n = s.points.length;
        final prev = Offset(
          s.points[math.max(0, n - 4)].dx * size.width,
          s.points[math.max(0, n - 4)].dy * size.height,
        );
        final tip = Offset(
          s.points.last.dx * size.width,
          s.points.last.dy * size.height,
        );
        final angle = math.atan2(tip.dy - prev.dy, tip.dx - prev.dx);
        final headLen = math.max(14.0, w * 2.8);
        const wingAngle = 0.52;
        final arrowPath = Path()
          ..moveTo(
            tip.dx - headLen * math.cos(angle - wingAngle),
            tip.dy - headLen * math.sin(angle - wingAngle),
          )
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(
            tip.dx - headLen * math.cos(angle + wingAngle),
            tip.dy - headLen * math.sin(angle + wingAngle),
          );
        canvas.drawPath(arrowPath, paint);
        break;

      case TgBrushType.marker:
        canvas.drawPath(
          path,
          Paint()
            ..color = s.color.withValues(alpha: 0.45)
            ..strokeWidth = w * 1.5
            ..strokeCap = StrokeCap.butt
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );
        break;

      case TgBrushType.neon:
        canvas.drawPath(
          path,
          Paint()
            ..color = s.color
            ..strokeWidth = w * 1.6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.65),
        );
        canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white
            ..strokeWidth = w * 0.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );
        break;

      case TgBrushType.eraser:
        canvas.drawPath(
          path,
          Paint()
            ..color = Colors.transparent
            ..blendMode = BlendMode.clear
            ..strokeWidth = w * 1.4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );
        break;
    }
  }
  canvas.restore();
}
