import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'encrypted_avatar.dart';
import 'nova_icons.dart';
import 'nova_tap_button.dart';

class ChessChampion3DEmblem extends StatelessWidget {
  final double size;
  final double rotX;
  final double rotY;
  final bool highDetail;

  const ChessChampion3DEmblem({
    super.key,
    required this.size,
    this.rotX = 0.0,
    this.rotY = 0.0,
    this.highDetail = false,
  });

  @override
  Widget build(BuildContext context) {
    final width = size * (170.0 / 196.0);
    return SizedBox(
      width: width,
      height: size,
      child: CustomPaint(
        painter: _ChessChampion3DPainter(
          rotX: rotX,
          rotY: rotY,
          highDetail: highDetail,
        ),
      ),
    );
  }
}

class _ChessChampion3DPainter extends CustomPainter {
  final double rotX;
  final double rotY;
  final bool highDetail;

  const _ChessChampion3DPainter({
    required this.rotX,
    required this.rotY,
    required this.highDetail,
  });

  static Path _shieldPath() {
    return Path()
      ..moveTo(32, 58)
      ..quadraticBezierTo(85, 45, 138, 58)
      ..lineTo(142, 114)
      ..cubicTo(142, 148, 116, 172, 85, 184)
      ..cubicTo(54, 172, 28, 148, 28, 114)
      ..close();
  }

  static Path _obsidianPath() {
    return Path()
      ..moveTo(41, 66)
      ..quadraticBezierTo(85, 55, 129, 66)
      ..lineTo(132, 112)
      ..cubicTo(132, 140, 110, 160, 85, 171)
      ..cubicTo(60, 160, 38, 140, 38, 112)
      ..close();
  }

  static Path _crownPath() {
    return Path()
      ..moveTo(46, 50)
      ..cubicTo(42, 36, 39, 27, 37, 22)
      ..cubicTo(46, 27, 55, 34, 62, 36)
      ..cubicTo(68, 25, 76, 16, 85, 10)
      ..cubicTo(94, 16, 102, 25, 108, 36)
      ..cubicTo(115, 34, 124, 27, 133, 22)
      ..cubicTo(131, 27, 128, 36, 124, 50)
      ..quadraticBezierTo(85, 43, 46, 50)
      ..close();
  }

  static Path _crownBandPath() {
    return Path()
      ..moveTo(46, 50)
      ..quadraticBezierTo(85, 42.5, 124, 50)
      ..lineTo(122, 43.5)
      ..quadraticBezierTo(85, 36.5, 48, 43.5)
      ..close();
  }

  static Path _kingPath() {
    return Path()
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(82.5, 72, 5, 14), const Radius.circular(1.5)))
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(77.5, 76, 15, 4.5), const Radius.circular(1.5)))
      ..moveTo(69, 92)
      ..cubicTo(69, 85, 101, 85, 101, 92)
      ..cubicTo(103, 99, 96, 105, 85, 105)
      ..cubicTo(74, 105, 67, 99, 69, 92)
      ..close()
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(72, 103.5, 26, 3.2), const Radius.circular(1.5)))
      ..moveTo(74, 106.5)
      ..lineTo(96, 106.5)
      ..lineTo(92.5, 122)
      ..lineTo(77.5, 122)
      ..close()
      ..moveTo(67, 126)
      ..cubicTo(71, 121, 99, 121, 103, 126)
      ..lineTo(107.5, 138.5)
      ..cubicTo(107.5, 142.5, 62.5, 142.5, 62.5, 138.5)
      ..close()
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(58, 141.5, 54, 6.8), const Radius.circular(3.0)));
  }

  static Color _lerpMetal(double t) {
    const stops = [
      Color(0xFF422405),
      Color(0xFF844D0B),
      Color(0xFFC47A14),
      Color(0xFFF2B93B),
      Color(0xFFFFE485),
    ];
    final clamped = t.clamp(0.0, 1.0);
    final scaled = clamped * (stops.length - 1);
    final idx = scaled.floor().clamp(0, stops.length - 2);
    return Color.lerp(stops[idx], stops[idx + 1], scaled - idx)!;
  }

  Matrix4 _sliceMatrix(double scale, double cx, double cy, double z) {
    return Matrix4.identity()
      ..translateByDouble(cx, cy, 0.0, 1.0)
      ..setEntry(3, 2, 0.00145)
      ..rotateX(rotX)
      ..rotateY(rotY)
      ..translateByDouble(0.0, 0.0, z * scale, 1.0)
      ..scaleByDouble(scale, scale, 1.0, 1.0)
      ..translateByDouble(-85.0, -98.0, 0.0, 1.0);
  }

  void _withSlice(
    Canvas canvas,
    double scale,
    double cx,
    double cy,
    double z,
    VoidCallback draw,
  ) {
    canvas.save();
    canvas.transform(_sliceMatrix(scale, cx, cy, z).storage);
    draw();
    canvas.restore();
  }

  Shader _metallicGoldShader(Rect rect, double shiftX, double shiftY) {
    final s = (0.48 + shiftX * 0.24 - shiftY * 0.12).clamp(0.18, 0.82);
    final sLeft = (s - 0.17).clamp(0.04, s - 0.04);
    final sRight = (s + 0.17).clamp(s + 0.04, 0.96);
    return LinearGradient(
      begin: Alignment(-0.85 + shiftX * 0.35, -1.0 + shiftY * 0.25),
      end: Alignment(0.85 + shiftX * 0.35, 1.0 + shiftY * 0.25),
      stops: [0.0, sLeft, s, sRight, 1.0],
      colors: const [
        Color(0xFF9C5E0B),
        Color(0xFFF3B83A),
        Color(0xFFFFFBE6),
        Color(0xFFE09A1B),
        Color(0xFF7D4707),
      ],
    ).createShader(rect);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 170.0, size.height / 196.0);
    final cx = size.width / 2.0;
    final cy = size.height / 2.0;

    final shield = _shieldPath();
    final obsidian = _obsidianPath();
    final crown = _crownPath();
    final crownBand = _crownBandPath();
    final king = _kingPath();

    final shiftX = (rotY / 1.05).clamp(-1.0, 1.0);
    final shiftY = (rotX / 0.85).clamp(-1.0, 1.0);

    const fullRect = Rect.fromLTWH(0, 0, 170, 196);
    final shieldGoldPaint = Paint()
      ..shader = _metallicGoldShader(fullRect, shiftX, shiftY);

    final obsidianPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-0.64, -1.0),
        end: Alignment(0.64, 1.0),
        stops: [0.0, 0.48, 1.0],
        colors: [
          Color(0xFF28231E),
          Color(0xFF14110E),
          Color(0xFF080705),
        ],
      ).createShader(fullRect);

    final crownFacePaint = Paint()
      ..shader = _metallicGoldShader(
        const Rect.fromLTWH(35, 8, 100, 44),
        shiftX * 0.9,
        shiftY * 0.8,
      );

    final bandPeak = (0.5 + shiftX * 0.28).clamp(0.22, 0.78);
    final crownBandPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        stops: [
          0.0,
          (bandPeak - 0.2).clamp(0.05, bandPeak - 0.05),
          bandPeak,
          (bandPeak + 0.2).clamp(bandPeak + 0.05, 0.95),
          1.0,
        ],
        colors: const [
          Color(0xFF8A4F08),
          Color(0xFFF6C650),
          Color(0xFFFFFDF0),
          Color(0xFFE09A1B),
          Color(0xFF7A4406),
        ],
      ).createShader(const Rect.fromLTWH(46, 36, 78, 16));

    final kingFacePaint = Paint()
      ..shader = _metallicGoldShader(
        const Rect.fromLTWH(58, 72, 54, 78),
        shiftX * 1.05,
        shiftY * 0.9,
      );

    final darkStroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF6B3D06)
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = highDetail ? 1.15 : 2.5;

    if (!highDetail) {
      canvas.save();
      canvas.translate(cx - 85.0 * scale, cy - 98.0 * scale);
      canvas.scale(scale, scale);

      canvas.drawPath(shield, shieldGoldPaint);
      canvas.drawPath(shield, darkStroke);

      canvas.drawPath(obsidian, obsidianPaint);
      canvas.drawPath(
        obsidian,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFFE5A424)
          ..strokeWidth = 1.8,
      );

      canvas.drawPath(crown, crownFacePaint);
      canvas.drawPath(crown, darkStroke..strokeWidth = 2.0);
      canvas.drawCircle(
        const Offset(85, 8.5),
        4.2,
        Paint()..color = const Color(0xFFFFF3B0),
      );
      canvas.drawPath(crownBand, crownBandPaint);

      canvas.drawPath(king, kingFacePaint);
      canvas.restore();
      return;
    }

    _withSlice(canvas, scale, cx, cy, -20.0, () {
      canvas.save();
      canvas.translate(0, 10);
      final shadowPaint = Paint()
        ..color = const Color(0x46000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawPath(shield, shadowPaint);
      canvas.drawPath(crown, shadowPaint);
      canvas.restore();
    });

    final crownBehindShield = rotX > 0.0;

    void drawCrownExtrusionSlice(double z, Paint p) {
      _withSlice(canvas, scale, cx, cy, z, () {
        canvas.drawPath(crown, p);
        canvas.drawCircle(const Offset(85, 8.5), 3.8, p);
        canvas.drawCircle(const Offset(36.5, 20.5), 2.7, p);
        canvas.drawCircle(const Offset(133.5, 20.5), 2.7, p);
      });
    }

    void drawCrownFront() {
      _withSlice(canvas, scale, cx, cy, 3.5, () {
        canvas.drawPath(crown, crownFacePaint);
        canvas.drawPath(
          crown,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xFF6B3D06)
            ..strokeWidth = 1.1
            ..strokeJoin = StrokeJoin.round,
        );
        final leftFacet = Path()
          ..moveTo(85, 10)
          ..lineTo(85, 43)
          ..lineTo(62, 36)
          ..cubicTo(68, 25, 76, 16, 85, 10)
          ..close();
        final rightFacet = Path()
          ..moveTo(85, 10)
          ..lineTo(85, 43)
          ..lineTo(108, 36)
          ..cubicTo(102, 25, 94, 16, 85, 10)
          ..close();
        canvas.drawPath(leftFacet, Paint()..color = const Color(0x7AFFFDF0));
        canvas.drawPath(rightFacet, Paint()..color = const Color(0x4D92400E));

        for (final orb in const [
          (Offset(85, 8.5), 3.9, Offset(83.7, 7.2), 1.25),
          (Offset(36.5, 20.5), 2.8, Offset(35.6, 19.6), 0.95),
          (Offset(133.5, 20.5), 2.8, Offset(132.6, 19.6), 0.95),
        ]) {
          canvas.drawCircle(orb.$1, orb.$2, crownFacePaint);
          canvas.drawCircle(
            orb.$1,
            orb.$2,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = const Color(0xFF6B3D06)
              ..strokeWidth = 0.75,
          );
          canvas.drawCircle(orb.$3, orb.$4, Paint()..color = const Color(0xF0FFFFFF));
        }
      });

      _withSlice(canvas, scale, cx, cy, 4.6, () {
        canvas.drawPath(crownBand, crownBandPaint);
        canvas.drawPath(
          crownBand,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xFF6B3D06)
            ..strokeWidth = 0.95,
        );
        final bandHi = Path()
          ..moveTo(49, 44.5)
          ..quadraticBezierTo(85, 38, 121, 44.5);
        canvas.drawPath(
          bandHi,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xD4FFFFFF)
            ..strokeWidth = 1.05
            ..strokeCap = StrokeCap.round,
        );
        final ruby = Path()
          ..moveTo(85, 37.5)
          ..lineTo(89.2, 42)
          ..lineTo(85, 46.5)
          ..lineTo(80.8, 42)
          ..close();
        canvas.drawPath(
          ruby,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFCA5A5), Color(0xFFDC2626), Color(0xFF7F1D1D)],
            ).createShader(const Rect.fromLTWH(80, 37, 10, 10)),
        );
        canvas.drawPath(
          ruby,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xFFFFF7D6)
            ..strokeWidth = 0.8,
        );
        canvas.drawCircle(
          const Offset(84, 40.8),
          0.9,
          Paint()..color = const Color(0xE0FFFFFF),
        );
      });
    }

    for (var i = 0; i < 12; i++) {
      final z = -10.0 + i * 1.1;
      final c = _lerpMetal(i / 11.0);
      final p = Paint()..color = c;
      if (crownBehindShield) {
        drawCrownExtrusionSlice(z, p);
        _withSlice(canvas, scale, cx, cy, z, () {
          canvas.drawPath(shield, p);
        });
      } else {
        _withSlice(canvas, scale, cx, cy, z, () {
          canvas.drawPath(shield, p);
        });
        drawCrownExtrusionSlice(z, p);
      }
    }

    if (crownBehindShield) {
      drawCrownFront();
    }

    _withSlice(canvas, scale, cx, cy, 3.5, () {
      canvas.drawPath(shield, shieldGoldPaint);
      canvas.drawPath(shield, darkStroke);
      final topBevel = Path()
        ..moveTo(34, 59)
        ..quadraticBezierTo(85, 46.8, 136, 59);
      canvas.drawPath(
        topBevel,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xDCFFFFFF)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    });

    _withSlice(canvas, scale, cx, cy, 4.2, () {
      canvas.drawPath(obsidian, obsidianPaint);
      canvas.drawPath(
        obsidian,
        Paint()
          ..style = PaintingStyle.stroke
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF593306), Color(0xFFB57012), Color(0xFFFFDF7A)],
          ).createShader(fullRect)
          ..strokeWidth = 2.2,
      );
      final facet = Path()
        ..moveTo(41, 66)
        ..quadraticBezierTo(85, 55, 85, 55)
        ..lineTo(85, 171)
        ..cubicTo(60, 160, 38, 140, 38, 112)
        ..close();
      canvas.drawPath(facet, Paint()..color = const Color(0x0AFFFFFF));
    });

    _withSlice(canvas, scale, cx, cy, 5.2, () {
      canvas.drawPath(
        obsidian,
        Paint()
          ..style = PaintingStyle.stroke
          ..shader = shieldGoldPaint.shader
          ..strokeWidth = 2.1,
      );
    });

    _withSlice(canvas, scale, cx, cy, 4.8, () {
      canvas.save();
      canvas.translate(-rotY * 7.0, 3.0 + rotX * 6.0);
      canvas.drawPath(
        king,
        Paint()
          ..color = const Color(0x88000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
      );
      canvas.restore();
    });

    for (var i = 0; i < 7; i++) {
      final z = 5.7 + i * 0.95;
      final c = _lerpMetal(0.18 + (i / 6.0) * 0.72);
      _withSlice(canvas, scale, cx, cy, z, () {
        canvas.drawPath(king, Paint()..color = c);
      });
    }

    _withSlice(canvas, scale, cx, cy, 12.6, () {
      canvas.drawPath(king, kingFacePaint);
      canvas.drawPath(
        king,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF6B3D06)
          ..strokeWidth = 0.85,
      );
      final headHi = Path()
        ..moveTo(73, 91.5)
        ..cubicTo(74, 87.5, 84, 86.8, 88, 88.2);
      canvas.drawPath(
        headHi,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xEBFFFFFF)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        const Offset(63, 143.5),
        const Offset(107, 143.5),
        Paint()
          ..color = const Color(0xD6FFFCEB)
          ..strokeWidth = 1.15
          ..strokeCap = StrokeCap.round,
      );
    });

    if (!crownBehindShield) {
      drawCrownFront();
    }
  }

  @override
  bool shouldRepaint(covariant _ChessChampion3DPainter oldDelegate) =>
      oldDelegate.rotX != rotX ||
      oldDelegate.rotY != rotY ||
      oldDelegate.highDetail != highDetail;
}

class _SparkleSpec {
  final double angle;
  final double minRadius;
  final double maxRadius;
  final double phase;
  final double starSize;

  const _SparkleSpec({
    required this.angle,
    required this.minRadius,
    required this.maxRadius,
    required this.phase,
    required this.starSize,
  });
}

class _RadialSparklesPainter extends CustomPainter {
  final double progress;
  final double spreadRadius;
  final Color color;

  const _RadialSparklesPainter({
    required this.progress,
    required this.spreadRadius,
    required this.color,
  });

  static const _specs = <_SparkleSpec>[
    _SparkleSpec(angle: -2.65, minRadius: 0.48, maxRadius: 1.00, phase: 0.00, starSize: 3.3),
    _SparkleSpec(angle: -1.80, minRadius: 0.52, maxRadius: 1.05, phase: 0.31, starSize: 2.8),
    _SparkleSpec(angle: -0.75, minRadius: 0.50, maxRadius: 1.02, phase: 0.62, starSize: 3.4),
    _SparkleSpec(angle: 0.12, minRadius: 0.54, maxRadius: 1.06, phase: 0.18, starSize: 2.7),
    _SparkleSpec(angle: 0.92, minRadius: 0.48, maxRadius: 1.00, phase: 0.47, starSize: 3.2),
    _SparkleSpec(angle: 1.85, minRadius: 0.52, maxRadius: 1.04, phase: 0.78, starSize: 2.9),
    _SparkleSpec(angle: 2.55, minRadius: 0.48, maxRadius: 0.98, phase: 0.91, starSize: 3.0),
    _SparkleSpec(angle: -0.22, minRadius: 0.46, maxRadius: 0.95, phase: 0.54, starSize: 2.5),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2.0;
    final cy = size.height / 2.0;
    for (final s in _specs) {
      final t = (progress + s.phase) % 1.0;
      final alpha = math.sin(t * math.pi).clamp(0.0, 1.0);
      if (alpha <= 0.02) continue;
      final dist = spreadRadius * (s.minRadius + (s.maxRadius - s.minRadius) * t);
      final x = cx + math.cos(s.angle) * dist;
      final y = cy + math.sin(s.angle) * dist;
      final r = s.starSize * (0.45 + 0.55 * alpha);
      final inner = r * 0.28;
      final path = Path()
        ..moveTo(x, y - r)
        ..lineTo(x + inner, y - inner)
        ..lineTo(x + r, y)
        ..lineTo(x + inner, y + inner)
        ..lineTo(x, y + r)
        ..lineTo(x - inner, y + inner)
        ..lineTo(x - r, y)
        ..lineTo(x - inner, y - inner)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = color.withValues(alpha: alpha * 0.88),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadialSparklesPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.spreadRadius != spreadRadius ||
      oldDelegate.color != color;
}

class ChessChampionProfileBadge extends StatefulWidget {
  final double size;
  final VoidCallback? onTap;
  final bool showEntranceHint;

  const ChessChampionProfileBadge({
    super.key,
    this.size = 27,
    this.onTap,
    this.showEntranceHint = true,
  });

  @override
  State<ChessChampionProfileBadge> createState() =>
      _ChessChampionProfileBadgeState();
}

class _ChessChampionProfileBadgeState extends State<ChessChampionProfileBadge>
    with TickerProviderStateMixin {
  late final AnimationController _sparkleCtrl;
  late final AnimationController _hintCtrl;
  Timer? _showTimer;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _sparkleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _hintCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 220),
    );

    if (widget.showEntranceHint) {
      _showTimer = Timer(const Duration(milliseconds: 380), () {
        if (!mounted) return;
        _hintCtrl.forward();
        _hideTimer = Timer(const Duration(milliseconds: 3400), () {
          if (!mounted) return;
          _hintCtrl.reverse();
        });
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = AppPalette.of(context).visualEffects;
    if (animate && !_sparkleCtrl.isAnimating) {
      _sparkleCtrl.repeat();
    } else if (!animate && _sparkleCtrl.isAnimating) {
      _sparkleCtrl.stop();
    }
  }

  @override
  void dispose() {
    _showTimer?.cancel();
    _hideTimer?.cancel();
    _sparkleCtrl.dispose();
    _hintCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final badgeW = widget.size * (170.0 / 196.0);
    final badgeH = widget.size;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (nova.visualEffects)
          Positioned(
            left: -widget.size * 0.55,
            right: -widget.size * 0.55,
            top: -widget.size * 0.55,
            bottom: -widget.size * 0.55,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _sparkleCtrl,
                builder: (context, _) => CustomPaint(
                  painter: _RadialSparklesPainter(
                    progress: _sparkleCtrl.value,
                    spreadRadius: widget.size * 0.88,
                    color: const Color(0xFFFFE58F),
                  ),
                ),
              ),
            ),
          ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            child: SizedBox(
              width: badgeW,
              height: badgeH,
              child: ChessChampion3DEmblem(size: widget.size),
            ),
          ),
        ),
        Positioned(
          bottom: badgeH + 6,
          child: AnimatedBuilder(
            animation: _hintCtrl,
            builder: (context, child) {
              if (_hintCtrl.value <= 0.001) return const SizedBox.shrink();
              final curved = CurvedAnimation(
                parent: _hintCtrl,
                curve: Curves.easeOutBack,
                reverseCurve: Curves.easeInCubic,
              ).value;
              return Opacity(
                opacity: _hintCtrl.value.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, (1.0 - curved) * 6.0),
                  child: Transform.scale(
                    scale: 0.82 + 0.18 * curved,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  ),
                ),
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              child: _TelegramTooltipBubble(
                blurEffect: nova.blurEffect,
                child: const Text(
                  'Chess #1',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Nunito',
                    letterSpacing: 0.2,
                    height: 1.15,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Path _buildTooltipBubblePath(
  Size size, {
  required double arrowWidth,
  required double arrowHeight,
  required double radius,
}) {
  final w = size.width;
  final h = size.height;
  final bodyH = (h - arrowHeight).clamp(0.0, h);
  final r = math.min(radius, bodyH / 2.0);
  final cx = w / 2.0;
  final halfArrow = arrowWidth / 2.0;
  final shoulderSpread = 2.4;
  final tipR = 1.5;

  return Path()
    ..moveTo(r, 0)
    ..lineTo(w - r, 0)
    ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
    ..lineTo(w, bodyH - r)
    ..arcToPoint(Offset(w - r, bodyH), radius: Radius.circular(r))
    ..lineTo(cx + halfArrow + shoulderSpread, bodyH)
    ..quadraticBezierTo(
      cx + halfArrow - 0.4,
      bodyH,
      cx + halfArrow - 2.0,
      bodyH + 1.8,
    )
    ..lineTo(cx + tipR, h - tipR * 0.65)
    ..quadraticBezierTo(cx, h + 0.5, cx - tipR, h - tipR * 0.65)
    ..lineTo(cx - halfArrow + 2.0, bodyH + 1.8)
    ..quadraticBezierTo(
      cx - halfArrow + 0.4,
      bodyH,
      cx - halfArrow - shoulderSpread,
      bodyH,
    )
    ..lineTo(r, bodyH)
    ..arcToPoint(Offset(0, bodyH - r), radius: Radius.circular(r))
    ..lineTo(0, r)
    ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
    ..close();
}

class _TelegramTooltipBubble extends StatelessWidget {
  final bool blurEffect;
  final Widget child;

  const _TelegramTooltipBubble({
    required this.blurEffect,
    required this.child,
  });

  static const double _arrowWidth = 11.0;
  static const double _arrowHeight = 5.5;
  static const double _radius = 14.0;

  @override
  Widget build(BuildContext context) {
    final content = CustomPaint(
      foregroundPainter: const _TooltipBubbleBorderPainter(
        arrowWidth: _arrowWidth,
        arrowHeight: _arrowHeight,
        radius: _radius,
        color: Color(0x33FFFFFF),
        strokeWidth: 0.9,
      ),
      child: ColoredBox(
        color: blurEffect ? const Color(0x9C1E2025) : const Color(0xDE222428),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 5, 11, 5 + _arrowHeight),
          child: child,
        ),
      ),
    );

    return ClipPath(
      clipper: const _TooltipBubbleClipper(
        arrowWidth: _arrowWidth,
        arrowHeight: _arrowHeight,
        radius: _radius,
      ),
      child: blurEffect
          ? BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: content,
            )
          : content,
    );
  }
}

class _TooltipBubbleClipper extends CustomClipper<Path> {
  final double arrowWidth;
  final double arrowHeight;
  final double radius;

  const _TooltipBubbleClipper({
    required this.arrowWidth,
    required this.arrowHeight,
    required this.radius,
  });

  @override
  Path getClip(Size size) => _buildTooltipBubblePath(
        size,
        arrowWidth: arrowWidth,
        arrowHeight: arrowHeight,
        radius: radius,
      );

  @override
  bool shouldReclip(covariant _TooltipBubbleClipper oldClipper) =>
      oldClipper.arrowWidth != arrowWidth ||
      oldClipper.arrowHeight != arrowHeight ||
      oldClipper.radius != radius;
}

class _TooltipBubbleBorderPainter extends CustomPainter {
  final double arrowWidth;
  final double arrowHeight;
  final double radius;
  final Color color;
  final double strokeWidth;

  const _TooltipBubbleBorderPainter({
    required this.arrowWidth,
    required this.arrowHeight,
    required this.radius,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildTooltipBubblePath(
      size,
      arrowWidth: arrowWidth,
      arrowHeight: arrowHeight,
      radius: radius,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color
        ..strokeWidth = strokeWidth
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _TooltipBubbleBorderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.arrowWidth != arrowWidth ||
      oldDelegate.arrowHeight != arrowHeight ||
      oldDelegate.radius != radius;
}

class _KnightBackdropPatternPainter extends CustomPainter {
  final Color color;

  const _KnightBackdropPatternPainter(this.color);

  static Path _knightPath() {
    return Path()
      ..moveTo(-4.2, 5.2)
      ..lineTo(4.6, 5.2)
      ..lineTo(4.0, 3.6)
      ..cubicTo(3.4, 1.4, 3.8, -1.2, 2.2, -3.4)
      ..cubicTo(1.2, -4.7, -0.3, -5.2, -1.4, -5.4)
      ..lineTo(-2.2, -6.5)
      ..lineTo(-2.8, -4.7)
      ..cubicTo(-3.9, -3.7, -4.8, -2.0, -5.1, -0.7)
      ..cubicTo(-5.2, -0.1, -4.5, 0.5, -3.7, 0.3)
      ..lineTo(-1.3, -0.5)
      ..cubicTo(-1.8, 1.0, -3.2, 2.4, -3.8, 3.6)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2.0;
    final cy = size.height * 0.45;
    final radii = [size.width * 0.25, size.width * 0.40];
    final counts = [8, 12];
    final knight = _knightPath();

    for (var ring = 0; ring < radii.length; ring++) {
      final r = radii[ring];
      final count = counts[ring];
      final alpha = ring == 0 ? 0.115 : 0.065;
      final paint = Paint()..color = color.withValues(alpha: alpha);
      final s = ring == 0 ? 1.15 : 0.88;
      for (var i = 0; i < count; i++) {
        final angle = (i / count) * math.pi * 2.0 + (ring * 0.26);
        final x = cx + math.cos(angle) * r;
        final y = cy + math.sin(angle) * r * 0.84;
        canvas.save();
        canvas.translate(x, y);
        canvas.scale(s, s);
        canvas.drawPath(knight, paint);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KnightBackdropPatternPainter oldDelegate) =>
      oldDelegate.color != color;
}

Future<void> showChessChampionSheet(
  BuildContext context, {
  required String ownerName,
  required String ownerAvatar,
  required bool ownerVerified,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x88000000),
    builder: (ctx) => _ChessChampionBottomSheet(
      ownerName: ownerName,
      ownerAvatar: ownerAvatar,
      ownerVerified: ownerVerified,
    ),
  );
}

class _ChessChampionBottomSheet extends StatefulWidget {
  final String ownerName;
  final String ownerAvatar;
  final bool ownerVerified;

  const _ChessChampionBottomSheet({
    required this.ownerName,
    required this.ownerAvatar,
    required this.ownerVerified,
  });

  @override
  State<_ChessChampionBottomSheet> createState() =>
      _ChessChampionBottomSheetState();
}

class _ChessChampionBottomSheetState extends State<_ChessChampionBottomSheet>
    with TickerProviderStateMixin {
  static const SpringDescription _returnSpring = SpringDescription(
    mass: 1.0,
    stiffness: 170.0,
    damping: 13.5,
  );
  static const SpringDescription _pressSpring = SpringDescription(
    mass: 1.0,
    stiffness: 240.0,
    damping: 18.0,
  );

  final GlobalKey _emblemKey = GlobalKey();
  late final AnimationController _rotXCtrl;
  late final AnimationController _rotYCtrl;
  late final AnimationController _pressCtrl;
  late final AnimationController _nudgeCtrl;
  late final AnimationController _sparkleCtrl;
  Timer? _nudgeTimer;
  bool _isDragging = false;
  double _nudgeDir = 1.0;

  @override
  void initState() {
    super.initState();
    _rotXCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
    _rotYCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
    _pressCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
    _nudgeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    _sparkleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _scheduleNextNudge(const Duration(milliseconds: 1400));
  }

  void _scheduleNextNudge(Duration delay) {
    _nudgeTimer?.cancel();
    _nudgeTimer = Timer(delay, () {
      if (!mounted) return;
      final animate = AppPalette.of(context).visualEffects;
      if (animate && !_isDragging) {
        _nudgeDir = -_nudgeDir;
        _nudgeCtrl.forward(from: 0.0);
      }
      _scheduleNextNudge(const Duration(milliseconds: 4200));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = AppPalette.of(context).visualEffects;
    if (animate) {
      if (!_sparkleCtrl.isAnimating) _sparkleCtrl.repeat();
    } else {
      if (_sparkleCtrl.isAnimating) _sparkleCtrl.stop();
    }
  }

  @override
  void dispose() {
    _nudgeTimer?.cancel();
    _rotXCtrl.dispose();
    _rotYCtrl.dispose();
    _pressCtrl.dispose();
    _nudgeCtrl.dispose();
    _sparkleCtrl.dispose();
    super.dispose();
  }

  void _onTapUp(TapUpDetails details) {
    final box = _emblemKey.currentContext?.findRenderObject() as RenderBox?;
    double nx = 0.0;
    double ny = 0.0;
    if (box != null && box.hasSize) {
      final local = box.globalToLocal(details.globalPosition);
      final halfW = box.size.width / 2.0;
      final halfH = box.size.height / 2.0;
      if (halfW > 0 && halfH > 0) {
        nx = ((local.dx - halfW) / halfW).clamp(-1.0, 1.0);
        ny = ((local.dy - halfH) / halfH).clamp(-1.0, 1.0);
      }
    }

    _nudgeCtrl.stop();
    _nudgeCtrl.value = 0.0;

    final radial = math.min(1.0, math.sqrt(nx * nx + ny * ny));
    final vY = nx * 8.5;
    final vX = -ny * 7.8;
    final vPress = -(1.0 + (1.0 - radial) * 0.9);

    _rotYCtrl.animateWith(
      SpringSimulation(_returnSpring, _rotYCtrl.value, 0.0, vY),
    );
    _rotXCtrl.animateWith(
      SpringSimulation(_returnSpring, _rotXCtrl.value, 0.0, vX),
    );
    _pressCtrl.animateWith(
      SpringSimulation(_pressSpring, _pressCtrl.value, 0.0, vPress),
    );
    _scheduleNextNudge(const Duration(milliseconds: 4200));
  }

  void _onPanStart(DragStartDetails details) {
    _isDragging = true;
    _rotXCtrl.stop();
    _rotYCtrl.stop();
    _nudgeCtrl.stop();
    _nudgeCtrl.value = 0.0;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    _rotYCtrl.value =
        (_rotYCtrl.value + details.delta.dx * 0.0115).clamp(-1.05, 1.05);
    _rotXCtrl.value =
        (_rotXCtrl.value - details.delta.dy * 0.0115).clamp(-0.78, 0.78);
  }

  void _onPanEnd(DragEndDetails details) {
    _isDragging = false;
    final vx = (details.velocity.pixelsPerSecond.dx * 0.0022).clamp(-5.0, 5.0);
    final vy = (-details.velocity.pixelsPerSecond.dy * 0.0022).clamp(-4.0, 4.0);
    _rotYCtrl.animateWith(SpringSimulation(_returnSpring, _rotYCtrl.value, 0.0, vx));
    _rotXCtrl.animateWith(SpringSimulation(_returnSpring, _rotXCtrl.value, 0.0, vy));
    _scheduleNextNudge(const Duration(milliseconds: 4200));
  }

  void _onPanCancel() {
    _isDragging = false;
    _rotYCtrl.animateWith(SpringSimulation(_returnSpring, _rotYCtrl.value, 0.0, 0.0));
    _rotXCtrl.animateWith(SpringSimulation(_returnSpring, _rotXCtrl.value, 0.0, 0.0));
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final ownerIsRtl = RegExp(r'[\u0590-\u08FF\uFB50-\uFEFF]')
        .hasMatch(widget.ownerName);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(
          color: nova.bgPrimary,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 268,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(0.0, -0.10),
                            radius: 0.96,
                            colors: [
                              Color(0xFF4A3516),
                              Color(0xFF231A0E),
                              Color(0xFF14110D),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _KnightBackdropPatternPainter(
                            Color(0xFFF6C958),
                          ),
                        ),
                      ),
                    ),
                    if (nova.visualEffects)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _sparkleCtrl,
                            builder: (context, _) => CustomPaint(
                              painter: _RadialSparklesPainter(
                                progress: _sparkleCtrl.value,
                                spreadRadius: 102,
                                color: const Color(0xFFFFE58F),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 6),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: _onTapUp,
                          onPanStart: _onPanStart,
                          onPanUpdate: _onPanUpdate,
                          onPanEnd: _onPanEnd,
                          onPanCancel: _onPanCancel,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 38,
                              vertical: 6,
                            ),
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                _rotXCtrl,
                                _rotYCtrl,
                                _pressCtrl,
                                _nudgeCtrl,
                              ]),
                              builder: (context, _) {
                                final nt = _nudgeCtrl.value;
                                final env = math.sin(nt * math.pi);
                                final nudgeY =
                                    math.sin(nt * math.pi * 2.0) * env * 0.24 * _nudgeDir;
                                final nudgeX =
                                    math.sin(nt * math.pi) * 0.08;
                                final tapScale = (1.0 + _pressCtrl.value).clamp(0.88, 1.06);
                                return Transform.scale(
                                  scale: tapScale,
                                  child: ChessChampion3DEmblem(
                                    key: _emblemKey,
                                    size: 152,
                                    rotX: (_rotXCtrl.value + nudgeX).clamp(-0.85, 0.85),
                                    rotY: (_rotYCtrl.value + nudgeY).clamp(-1.12, 1.12),
                                    highDetail: true,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Chess #1',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'Nunito',
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'قهرمان شطرنج نواروم',
                          style: TextStyle(
                            color: Color(0xB8FFFFFF),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, bottomInset + 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
                        decoration: BoxDecoration(
                          color: nova.bgSecondary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: nova.borderPrimary,
                            width: 0.7,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            EncryptedAvatar(
                              avatar: widget.ownerAvatar,
                              name: widget.ownerName,
                              size: 26,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                widget.ownerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textDirection: ownerIsRtl
                                    ? TextDirection.rtl
                                    : TextDirection.ltr,
                                style: TextStyle(
                                  color: nova.textPrimary,
                                  fontSize: 13.8,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: ownerIsRtl ? 'Vazir' : 'Nunito',
                                  fontFamilyFallback: const [
                                    'Vazir',
                                    'Nunito',
                                    'sans-serif',
                                  ],
                                ),
                              ),
                            ),
                            if (widget.ownerVerified) ...[
                              const SizedBox(width: 5),
                              const VerifiedBadge(size: 15),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'این نشان انحصاری فقط به نفر اول لیدربرد شطرنج نواروم تعلق می‌گیرد. با رقابت در شطرنج آنلاین و کسب بالاترین امتیاز، می‌توانید جایگاه اول و این نشان سه‌بعدی را کنار نام خود داشته باشید.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: nova.textSecondary,
                        fontSize: 13.5,
                        height: 1.65,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: NovaTapButton(
                        onPressed: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          decoration: BoxDecoration(
                            color: nova.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Center(
                            child: Text(
                              'بستن',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
