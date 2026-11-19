import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

class ChatWallpaperLayer extends StatefulWidget {
  final String patternId;
  final double intensity;
  final double scale;
  final Color? baseColor;
  final Color? accentTint;

  const ChatWallpaperLayer({
    super.key,
    required this.patternId,
    this.intensity = 50.0,
    this.scale = 60.0,
    this.baseColor,
    this.accentTint,
  });

  @override
  State<ChatWallpaperLayer> createState() => _ChatWallpaperLayerState();
}

class _ChatWallpaperLayerState extends State<ChatWallpaperLayer> {
  ui.Image? _tileImage;
  String? _cacheKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rebuildTile();
  }

  @override
  void didUpdateWidget(covariant ChatWallpaperLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.patternId != widget.patternId ||
        oldWidget.intensity != widget.intensity ||
        oldWidget.scale != widget.scale ||
        oldWidget.accentTint != widget.accentTint) {
      _rebuildTile();
    }
  }

  @override
  void dispose() {
    _tileImage?.dispose();
    super.dispose();
  }

  Future<void> _rebuildTile() async {
    final nova = AppPalette.of(context);
    final pattern = AppPalette.wallpaperById(widget.patternId).id;
    final clampedIntensity = widget.intensity.clamp(0.0, 100.0);
    if (pattern == 'none' || clampedIntensity <= 0.01) {
      if (_tileImage != null) {
        _tileImage?.dispose();
        setState(() {
          _tileImage = null;
          _cacheKey = null;
        });
      }
      return;
    }

    final tint = widget.accentTint ?? nova.accent;
    final opacity = (0.14 * (clampedIntensity / 50.0)).clamp(0.0, 0.42);
    final scaleFactor = (widget.scale.clamp(50.0, 200.0)) / 100.0;
    final key = '$pattern|${tint.toARGB32()}|${opacity.toStringAsFixed(3)}|${scaleFactor.toStringAsFixed(2)}';
    if (_cacheKey == key && _tileImage != null) return;
    _cacheKey = key;

    final baseTile = _baseTileSize(pattern);
    final w = (baseTile.width * scaleFactor).round().clamp(16, 480);
    final h = (baseTile.height * scaleFactor).round().clamp(16, 480);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.save();
    canvas.scale(w / baseTile.width, h / baseTile.height);
    _drawPatternTile(canvas, baseTile, pattern, tint.withValues(alpha: opacity));
    canvas.restore();

    final picture = recorder.endRecording();
    final image = await picture.toImage(w, h);
    picture.dispose();
    if (!mounted || _cacheKey != key) {
      image.dispose();
      return;
    }
    final old = _tileImage;
    setState(() => _tileImage = image);
    old?.dispose();
  }

  Size _baseTileSize(String pattern) {
    switch (pattern) {
      case 'polka-dots':
        return const Size(24, 24);
      case 'tic-tac-toe':
        return const Size(64, 64);
      case 'jigsaw':
        return const Size(96, 96);
      case 'hideout':
        return const Size(44, 44);
      case 'hexagons':
        return const Size(36, 62);
      case 'aztec':
        return const Size(40, 80);
      case 'circuit-board':
        return const Size(152, 152);
      case 'topography':
        return const Size(260, 260);
      case 'i-like-food':
        return const Size(140, 140);
      case 'cosmos':
      case 'doodles':
      default:
        return const Size(180, 180);
    }
  }

  void _drawPatternTile(Canvas canvas, Size size, String pattern, Color color) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (pattern) {
      case 'polka-dots':
        canvas.drawCircle(const Offset(5, 5), 2.8, fill);
        canvas.drawCircle(const Offset(17, 17), 2.8, fill);
        break;
      case 'tic-tac-toe':
        canvas.drawCircle(const Offset(14, 14), 6.5, stroke);
        canvas.drawLine(const Offset(40, 8), const Offset(52, 20), stroke);
        canvas.drawLine(const Offset(52, 8), const Offset(40, 20), stroke);
        canvas.drawCircle(const Offset(46, 46), 6.5, stroke);
        canvas.drawLine(const Offset(8, 40), const Offset(20, 52), stroke);
        canvas.drawLine(const Offset(20, 40), const Offset(8, 52), stroke);
        break;
      case 'hideout':
        for (final c in [
          Offset.zero,
          Offset(size.width, 0),
          Offset(0, size.height),
          Offset(size.width, size.height),
          Offset(size.width / 2, size.height / 2),
        ]) {
          canvas.drawLine(c + const Offset(-5, -5), c + const Offset(5, 5), stroke);
          canvas.drawLine(c + const Offset(-5, 5), c + const Offset(5, -5), stroke);
        }
        break;
      case 'hexagons':
        final r = size.width / 2;
        final h = size.height / 2;
        void drawHex(Offset c) {
          final path = Path();
          for (var i = 0; i < 6; i++) {
            final a = (math.pi / 3) * i + math.pi / 6;
            final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
            if (i == 0) {
              path.moveTo(pt.dx, pt.dy);
            } else {
              path.lineTo(pt.dx, pt.dy);
            }
          }
          path.close();
          canvas.drawPath(path, stroke);
        }
        drawHex(Offset(r, h * 0.5));
        drawHex(Offset(0, h * 1.5));
        drawHex(Offset(size.width, h * 1.5));
        break;
      case 'aztec':
        final p = Path()
          ..moveTo(0, 28)
          ..lineTo(24, 28)
          ..lineTo(24, 14)
          ..lineTo(18, 14)
          ..lineTo(18, 22)
          ..lineTo(6, 22)
          ..lineTo(6, 6)
          ..lineTo(34, 6)
          ..lineTo(34, 34)
          ..moveTo(14, 42)
          ..lineTo(40, 42)
          ..moveTo(14, 42)
          ..lineTo(14, 72)
          ..lineTo(0, 72)
          ..moveTo(22, 54)
          ..lineTo(34, 54)
          ..lineTo(34, 68)
          ..lineTo(22, 68)
          ..close();
        canvas.drawPath(p, stroke);
        break;
      case 'circuit-board':
        final nodes = [
          const Offset(24, 24),
          const Offset(68, 24),
          const Offset(68, 60),
          const Offset(112, 60),
          const Offset(24, 96),
          const Offset(56, 96),
          const Offset(96, 132),
          const Offset(132, 24),
          const Offset(132, 112),
        ];
        canvas.drawLine(nodes[0], nodes[1], stroke);
        canvas.drawLine(nodes[1], nodes[2], stroke);
        canvas.drawLine(nodes[2], nodes[3], stroke);
        canvas.drawLine(nodes[4], nodes[5], stroke);
        canvas.drawLine(nodes[5], nodes[6], stroke);
        canvas.drawLine(nodes[7], nodes[8], stroke);
        canvas.drawLine(const Offset(0, 60), const Offset(36, 60), stroke);
        canvas.drawLine(const Offset(112, 132), const Offset(152, 132), stroke);
        for (final n in nodes) {
          canvas.drawCircle(n, 3.2, stroke);
        }
        break;
      case 'jigsaw':
        final half = size.width / 2;
        final j = Path()
          ..moveTo(0, half)
          ..lineTo(half - 10, half)
          ..cubicTo(half - 10, half - 14, half + 10, half - 14, half + 10, half)
          ..lineTo(size.width, half)
          ..moveTo(half, 0)
          ..lineTo(half, half - 10)
          ..moveTo(half, half + 10)
          ..lineTo(half, size.height);
        canvas.drawPath(j, stroke);
        canvas.drawCircle(Offset(half + 14, half * 0.45), 6, stroke);
        canvas.drawCircle(Offset(half * 0.45, half + 16), 6, stroke);
        break;
      case 'topography':
        for (var i = 0; i < 6; i++) {
          final inset = 10.0 + i * 21.0;
          final path = Path()
            ..moveTo(inset, size.height * 0.5)
            ..cubicTo(
              inset,
              inset * 0.6,
              size.width * 0.48,
              inset * 1.15,
              size.width * 0.54,
              inset,
            )
            ..cubicTo(
              size.width - inset * 0.7,
              inset * 0.9,
              size.width - inset * 0.8,
              size.height * 0.45,
              size.width - inset,
              size.height * 0.56,
            )
            ..cubicTo(
              size.width - inset * 0.9,
              size.height - inset * 0.7,
              size.width * 0.44,
              size.height - inset * 1.1,
              size.width * 0.42,
              size.height - inset,
            )
            ..cubicTo(
              inset * 0.8,
              size.height - inset * 0.8,
              inset,
              size.height * 0.68,
              inset,
              size.height * 0.5,
            );
          canvas.drawPath(path, stroke..strokeWidth = 1.25);
        }
        break;
      case 'cosmos':
        _drawStar(canvas, const Offset(36, 36), 8, stroke);
        _drawSparkle(canvas, const Offset(114, 34), 9, stroke);
        _drawMoon(canvas, const Offset(150, 108), 10, stroke);
        _drawPlanet(canvas, const Offset(62, 118), 9, stroke);
        _drawSparkle(canvas, const Offset(122, 146), 7, stroke);
        canvas.drawCircle(const Offset(24, 152), 2.5, fill);
        canvas.drawCircle(const Offset(88, 72), 2.2, fill);
        break;
      case 'i-like-food':
        canvas.drawArc(const Rect.fromLTWH(18, 22, 28, 20), math.pi, math.pi, false, stroke);
        canvas.drawLine(const Offset(18, 34), const Offset(46, 34), stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(20, 38, 24, 7), const Radius.circular(3.5)),
          stroke,
        );
        canvas.drawCircle(const Offset(98, 42), 14, stroke);
        canvas.drawCircle(const Offset(98, 42), 5, stroke);
        final cup = Path()
          ..moveTo(32, 92)
          ..lineTo(54, 92)
          ..lineTo(49, 118)
          ..lineTo(37, 118)
          ..close();
        canvas.drawPath(cup, stroke);
        final slice = Path()
          ..moveTo(92, 92)
          ..lineTo(122, 104)
          ..lineTo(98, 124)
          ..close();
        canvas.drawPath(slice, stroke);
        break;
      case 'doodles':
      default:
        _drawHeart(canvas, const Offset(34, 32), 9, stroke);
        _drawSparkle(canvas, const Offset(112, 34), 9, stroke);
        _drawChatMini(canvas, const Offset(146, 112), stroke);
        _drawStar(canvas, const Offset(42, 112), 9, stroke);
        _drawBolt(canvas, const Offset(96, 82), stroke);
        _drawHeart(canvas, const Offset(128, 152), 8, stroke);
        canvas.drawCircle(const Offset(28, 154), 7, stroke);
        break;
    }
  }

  void _drawStar(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? r : r * 0.45;
      final a = (i * math.pi / 5) - math.pi / 2;
      final pt = Offset(c.dx + rad * math.cos(a), c.dy + rad * math.sin(a));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, p);
  }

  void _drawSparkle(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy - r * 0.18, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy + r * 0.18, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy + r * 0.18, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy - r * 0.18, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, p);
  }

  void _drawMoon(Canvas canvas, Offset c, double r, Paint p) {
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -0.8, 4.2, false, p);
  }

  void _drawPlanet(Canvas canvas, Offset c, double r, Paint p) {
    canvas.drawCircle(c, r * 0.65, p);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.4);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 2.5, height: r * 0.8), p);
    canvas.restore();
  }

  void _drawHeart(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path()
      ..moveTo(c.dx, c.dy + r * 0.75)
      ..cubicTo(c.dx - r * 1.2, c.dy - r * 0.1, c.dx - r * 0.55, c.dy - r, c.dx, c.dy - r * 0.3)
      ..cubicTo(c.dx + r * 0.55, c.dy - r, c.dx + r * 1.2, c.dy - r * 0.1, c.dx, c.dy + r * 0.75);
    canvas.drawPath(path, p);
  }

  void _drawChatMini(Canvas canvas, Offset c, Paint p) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: 20, height: 14),
      const Radius.circular(4),
    );
    canvas.drawRRect(rect, p);
  }

  void _drawBolt(Canvas canvas, Offset c, Paint p) {
    final path = Path()
      ..moveTo(c.dx + 2, c.dy - 10)
      ..lineTo(c.dx - 6, c.dy + 1)
      ..lineTo(c.dx + 1, c.dy + 1)
      ..lineTo(c.dx - 2, c.dy + 10)
      ..lineTo(c.dx + 6, c.dy - 1)
      ..lineTo(c.dx - 1, c.dy - 1)
      ..close();
    canvas.drawPath(path, p);
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final base = widget.baseColor ?? nova.bgPrimary;

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: MotionCurves.standardDuration,
          color: base,
        ),
        if (_tileImage != null)
          IgnorePointer(
            child: CustomPaint(
              painter: _TiledImagePainter(_tileImage!),
              size: Size.infinite,
            ),
          ),
      ],
    );
  }
}

class _TiledImagePainter extends CustomPainter {
  final ui.Image tile;

  const _TiledImagePainter(this.tile);

  @override
  void paint(Canvas canvas, Size size) {
    final shader = ImageShader(
      tile,
      TileMode.repeated,
      TileMode.repeated,
      Matrix4.identity().storage,
    );
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _TiledImagePainter oldDelegate) => oldDelegate.tile != tile;
}
