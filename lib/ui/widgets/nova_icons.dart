import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'telegram_icons.dart';

class NovaLogoIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const NovaLogoIcon({
    super.key,
    this.size = 32,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size * (316.177 / 412.223),
      child: CustomPaint(
        painter: _NovaLogoPainter(c),
      ),
    );
  }
}

class _NovaLogoPainter extends CustomPainter {
  final Color color;

  const _NovaLogoPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 412.223;
    final sy = size.height / 316.177;
    canvas.save();
    canvas.scale(sx, sy);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final p1 = Path()
      ..moveTo(156.889, 57.157)
      ..lineTo(284.322, 58.094)
      ..lineTo(290.881, 59.031)
      ..lineTo(299.314, 61.842)
      ..lineTo(309.621, 67.464)
      ..lineTo(318.522, 76.366)
      ..lineTo(323.207, 82.925)
      ..lineTo(326.018, 89.484)
      ..lineTo(328.829, 99.791)
      ..lineTo(328.829, 114.783)
      ..lineTo(327.892, 120.405)
      ..lineTo(326.018, 126.964)
      ..lineTo(321.333, 136.334)
      ..lineTo(316.648, 142.893)
      ..lineTo(312.432, 147.109)
      ..lineTo(304.936, 152.731)
      ..lineTo(299.314, 155.542)
      ..lineTo(284.322, 159.29)
      ..lineTo(249.653, 160.227)
      ..lineTo(242.157, 163.038)
      ..lineTo(233.255, 171.003)
      ..lineTo(231.381, 174.751)
      ..cubicTo(229, 181.895, 229.507, 182.751, 229.507, 190.68)
      ..lineTo(230.444, 193.491)
      ..lineTo(257.617, 235.656)
      ..lineTo(274.483, 259.081)
      ..lineTo(292.755, 279.227)
      ..lineTo(294.629, 280.164)
      ..lineTo(302.125, 287.66)
      ..lineTo(315.243, 297.03)
      ..lineTo(334.92, 307.337)
      ..lineTo(346.164, 311.085)
      ..lineTo(359.282, 313.896)
      ..lineTo(383.644, 313.896)
      ..lineTo(389.266, 312.959)
      ..lineTo(402.384, 309.211)
      ..lineTo(411.286, 304.994)
      ..lineTo(412.223, 303.12)
      ..lineTo(412.223, 300.309)
      ..lineTo(409.88, 297.03)
      ..lineTo(391.14, 289.534)
      ..lineTo(372.4, 279.227)
      ..lineTo(359.282, 269.857)
      ..lineTo(345.227, 257.676)
      ..lineTo(324.144, 233.782)
      ..lineTo(308.215, 210.357)
      ..lineTo(308.684, 208.952)
      ..lineTo(324.613, 203.33)
      ..lineTo(335.857, 197.708)
      ..lineTo(348.038, 189.275)
      ..lineTo(357.876, 180.373)
      ..lineTo(368.183, 168.192)
      ..lineTo(376.617, 154.137)
      ..lineTo(380.365, 145.704)
      ..lineTo(385.987, 126.964)
      ..lineTo(387.861, 111.972)
      ..lineTo(387.861, 99.791)
      ..lineTo(385.05, 81.051)
      ..lineTo(381.302, 67.933)
      ..lineTo(375.679, 55.752)
      ..lineTo(366.309, 40.76)
      ..lineTo(351.786, 25.299)
      ..lineTo(340.542, 16.866)
      ..lineTo(324.613, 8.433)
      ..lineTo(303.999, 1.874)
      ..lineTo(289.944, 0)
      ..lineTo(143.771, 0)
      ..lineTo(136.275, 2.811)
      ..lineTo(130.185, 7.965)
      ..lineTo(127.374, 14.524)
      ..cubicTo(127.374, 32.854, 140.795, 50.004, 156.889, 57.157)
      ..close();

    final p2 = Path()
      ..moveTo(76.114, 97.855)
      ..lineTo(79.71, 100.005)
      ..lineTo(83.598, 104.527)
      ..lineTo(162.932, 248.644)
      ..lineTo(173.88, 265.444)
      ..lineTo(184.608, 278.939)
      ..lineTo(195.115, 289.128)
      ..cubicTo(203.55, 295.719, 209.132, 299.464, 218.351, 304.977)
      ..lineTo(229.281, 309.56)
      ..lineTo(239.418, 312.204)
      ..cubicTo(259.731, 313.737, 264.304, 314.839, 283.861, 308.51)
      ..cubicTo(285.606, 296.689, 281.404, 299.151, 270.074, 291.965)
      ..lineTo(255.037, 279.554)
      ..lineTo(241.576, 264.914)
      ..lineTo(228.83, 247.038)
      ..lineTo(161.025, 124.464)
      ..lineTo(129.75, 65.724)
      ..lineTo(118.952, 53.164)
      ..lineTo(112.764, 47.999)
      ..lineTo(103.773, 42.622)
      ..lineTo(88.241, 36.752)
      ..lineTo(73.362, 34.69)
      ..lineTo(59.206, 35.501)
      ..lineTo(46.778, 38.322)
      ..lineTo(39.021, 41.495)
      ..lineTo(30.189, 46.467)
      ..lineTo(16.624, 58.129)
      ..lineTo(12.463, 63.453)
      ..lineTo(6.011, 74.242)
      ..lineTo(1.287, 87.041)
      ..lineTo(0, 91.642)
      ..lineTo(0, 283.61)
      ..cubicTo(5.654, 306.087, 40.355, 330.355, 58.492, 306.165)
      ..cubicTo(58.708, 305.878, 57.095, 128.424, 56.943, 109.094)
      ..lineTo(58.229, 104.493)
      ..lineTo(60.38, 100.896)
      ..lineTo(62.892, 98.737)
      ..lineTo(66.771, 97.15)
      ..close();

    canvas.drawPath(p1, paint);
    canvas.drawPath(p2, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NovaLogoPainter oldDelegate) => oldDelegate.color != color;
}

class PlumpyBotIcon extends StatelessWidget {
  final double size;
  final Color color;

  const PlumpyBotIcon({super.key, this.size = 24, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PlumpyBotPainter(color)),
    );
  }
}

class _PlumpyBotPainter extends CustomPainter {
  final Color color;
  const _PlumpyBotPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final soft = Paint()..color = color.withValues(alpha: 0.35);
    final solid = Paint()..color = color;

    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(2, 5, 20, 16), const Radius.circular(3)),
      soft,
    );
    canvas.drawRect(const Rect.fromLTWH(11, 3, 2, 2), solid);
    canvas.drawCircle(const Offset(12, 2), 2, solid);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(22, 10, 2, 6),
        topRight: const Radius.circular(2),
        bottomRight: const Radius.circular(2),
      ),
      solid,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(0, 10, 2, 6),
        topLeft: const Radius.circular(2),
        bottomLeft: const Radius.circular(2),
      ),
      solid,
    );
    canvas.drawCircle(const Offset(16, 12), 2, solid);
    canvas.drawCircle(const Offset(8, 12), 2, solid);
    for (final x in [7.0, 11.0, 15.0]) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, 18, 2, 3),
          topLeft: const Radius.circular(1),
          topRight: const Radius.circular(1),
        ),
        solid,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlumpyBotPainter oldDelegate) => oldDelegate.color != color;
}

class PlumpyChatIcon extends StatelessWidget {
  final double size;
  final Color color;

  const PlumpyChatIcon({super.key, this.size = 24, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PlumpyChatPainter(color)),
    );
  }
}

class _PlumpyChatPainter extends CustomPainter {
  final Color color;
  const _PlumpyChatPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final soft = Paint()..color = color.withValues(alpha: 0.35);
    final solid = Paint()..color = color;

    final bubble = Path()
      ..moveTo(19, 3)
      ..lineTo(5, 3)
      ..cubicTo(3.343, 3, 2, 4.343, 2, 6)
      ..lineTo(2, 19.828)
      ..cubicTo(2, 21.574, 3.974, 22.59, 5.395, 21.575)
      ..lineTo(8.217, 19.559)
      ..cubicTo(8.726, 19.195, 9.336, 19, 9.961, 19)
      ..lineTo(19, 19)
      ..cubicTo(20.657, 19, 22, 17.657, 22, 16)
      ..lineTo(22, 6)
      ..cubicTo(22, 4.343, 20.657, 3, 19, 3)
      ..close();
    canvas.drawPath(bubble, soft);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(8, 8, 8, 2), const Radius.circular(1)),
      solid,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(8, 12, 6, 2), const Radius.circular(1)),
      solid,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlumpyChatPainter oldDelegate) => oldDelegate.color != color;
}

class PlumpyChessIcon extends StatelessWidget {
  final double size;
  final Color color;

  const PlumpyChessIcon({super.key, this.size = 24, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PlumpyChessPainter(color)),
    );
  }
}

class _PlumpyChessPainter extends CustomPainter {
  final Color color;
  const _PlumpyChessPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final soft = Paint()..color = color.withValues(alpha: 0.35);
    final solid = Paint()..color = color;

    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(4, 18, 16, 3), const Radius.circular(1.5)),
      solid,
    );
    final body = Path()
      ..moveTo(18, 18)
      ..lineTo(18, 17.975)
      ..cubicTo(18, 16.824, 17.388, 15.776, 16.418, 15.156)
      ..cubicTo(14.953, 14.219, 13, 12.5, 13, 10)
      ..lineTo(16, 10)
      ..cubicTo(17.105, 10, 18, 9.105, 18, 8)
      ..cubicTo(18, 7.37, 17.704, 6.778, 17.2, 6.4)
      ..lineTo(14, 4)
      ..lineTo(14, 3.079)
      ..cubicTo(14, 2.473, 13.463, 1.995, 12.863, 2.08)
      ..cubicTo(8.983, 2.632, 6, 5.968, 6, 10)
      ..lineTo(6, 18)
      ..close();
    canvas.drawPath(body, soft);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlumpyChessPainter oldDelegate) => oldDelegate.color != color;
}

class PlumpySettingsIcon extends StatelessWidget {
  final double size;
  final Color color;

  const PlumpySettingsIcon({super.key, this.size = 24, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PlumpySettingsPainter(color)),
    );
  }
}

class _PlumpySettingsPainter extends CustomPainter {
  final Color color;
  const _PlumpySettingsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final soft = Paint()..color = color.withValues(alpha: 0.35);
    final solid = Paint()..color = color;

    final outer = Path();
    const cx = 12.0;
    const cy = 12.0;
    const teeth = 6;
    for (var i = 0; i < teeth * 2; i++) {
      final angle = (i * math.pi / teeth) - math.pi / 2;
      final r = i.isEven ? 10.0 : 8.0;
      final x = cx + math.cos(angle) * r;
      final y = cy + math.sin(angle) * r;
      if (i == 0) {
        outer.moveTo(x, y);
      } else {
        outer.lineTo(x, y);
      }
    }
    outer.close();
    canvas.drawPath(outer, soft);
    canvas.drawCircle(const Offset(12, 12), 4, solid);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlumpySettingsPainter oldDelegate) => oldDelegate.color != color;
}

class PlumpyUserIcon extends StatelessWidget {
  final double size;
  final Color color;

  const PlumpyUserIcon({super.key, this.size = 24, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PlumpyUserPainter(color)),
    );
  }
}

class _PlumpyUserPainter extends CustomPainter {
  final Color color;
  const _PlumpyUserPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    canvas.drawCircle(const Offset(12, 7), 5, Paint()..color = color.withValues(alpha: 0.35));
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(3, 15, 18, 6), const Radius.circular(3)),
      Paint()..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlumpyUserPainter oldDelegate) => oldDelegate.color != color;
}

class VerifiedBadge extends StatelessWidget {
  final double size;
  final Color? color;

  const VerifiedBadge({super.key, this.size = 16, this.color});

  @override
  Widget build(BuildContext context) {
    final rendered = size * 1.15;
    final fill = color ?? AppPalette.of(context).accent;
    return SizedBox(
      width: rendered,
      height: rendered,
      child: CustomPaint(painter: _VerifiedBadgePainter(fill)),
    );
  }
}

class _VerifiedBadgePainter extends CustomPainter {
  final Color fill;
  const _VerifiedBadgePainter(this.fill);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final badge = Path()
      ..moveTo(22.25, 12)
      ..cubicTo(22.25, 10.57, 21.37, 9.33, 20.06, 8.66)
      ..cubicTo(20.52, 7.27, 20.26, 5.76, 19.25, 4.75)
      ..cubicTo(18.24, 3.74, 16.73, 3.48, 15.34, 3.94)
      ..cubicTo(14.68, 2.63, 13.43, 1.75, 12, 1.75)
      ..cubicTo(10.57, 1.75, 9.33, 2.63, 8.67, 3.94)
      ..cubicTo(7.27, 3.48, 5.76, 3.74, 4.75, 4.75)
      ..cubicTo(3.74, 5.76, 3.49, 7.27, 3.95, 8.66)
      ..cubicTo(2.64, 9.33, 1.75, 10.57, 1.75, 12)
      ..cubicTo(1.75, 13.43, 2.64, 14.67, 3.95, 15.34)
      ..cubicTo(3.49, 16.73, 3.74, 18.24, 4.75, 19.25)
      ..cubicTo(5.76, 20.26, 7.27, 20.51, 8.66, 20.06)
      ..cubicTo(9.33, 21.37, 10.57, 22.25, 12, 22.25)
      ..cubicTo(13.43, 22.25, 14.68, 21.37, 15.34, 20.06)
      ..cubicTo(16.73, 20.51, 18.24, 20.26, 19.25, 19.25)
      ..cubicTo(20.26, 18.24, 20.52, 16.73, 20.06, 15.34)
      ..cubicTo(21.37, 14.67, 22.25, 13.43, 22.25, 12)
      ..close();

    canvas.drawPath(badge, Paint()..color = fill);

    final check = Path()
      ..moveTo(7.68, 12.45)
      ..lineTo(10.29, 15.06)
      ..lineTo(16.14, 9.03);
    canvas.drawPath(
      check,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VerifiedBadgePainter oldDelegate) => oldDelegate.fill != fill;
}

class ChessChampionBadge extends StatelessWidget {
  final double size;

  const ChessChampionBadge({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFD86F),
            Color(0xFFF59E0B),
            Color(0xFFD97706),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x40F59E0B),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      padding: EdgeInsets.all(size * 0.2),
      child: CustomPaint(painter: _CrownPainter()),
    );
  }
}

class ChessChampionDecoration extends StatefulWidget {
  final double size;
  final Widget child;
  final bool animate;

  const ChessChampionDecoration({
    super.key,
    required this.size,
    required this.child,
    this.animate = true,
  });

  @override
  State<ChessChampionDecoration> createState() => _ChessChampionDecorationState();
}

class _ChessChampionDecorationState extends State<ChessChampionDecoration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    if (widget.animate) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant ChessChampionDecoration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate) {
      if (widget.animate) {
        _controller.repeat(reverse: true);
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalW = widget.size * 1.48;
    final totalH = widget.size * 1.36;
    return SizedBox(
      width: totalW,
      height: totalH,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(
                painter: _ChampionAuraPainter(
                  avatarSize: widget.size,
                  pulse: widget.animate ? _controller.value : 0.5,
                ),
              ),
            ),
          ),
          Container(
            width: widget.size + 4,
            height: widget.size + 4,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFF3B0),
                  Color(0xFFF5B727),
                  Color(0xFFD97706),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x55F59E0B),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
            padding: const EdgeInsets.all(2.2),
            child: widget.child,
          ),
          Positioned(
            top: 0,
            child: SizedBox(
              width: widget.size * 0.56,
              height: widget.size * 0.34,
              child: CustomPaint(painter: _CrownPainter()),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChampionAuraPainter extends CustomPainter {
  final double avatarSize;
  final double pulse;

  const _ChampionAuraPainter({required this.avatarSize, required this.pulse});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 + avatarSize * 0.04;
    final wingPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFE58F),
          Color(0xFFF59E0B),
          Color(0xFFB45309),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    for (final dir in [-1.0, 1.0]) {
      final path = Path();
      final spread = 1.0 + pulse * 0.04;
      final baseX = cx + dir * (avatarSize * 0.34);
      path.moveTo(baseX, cy + avatarSize * 0.16);
      path.quadraticBezierTo(
        cx + dir * (avatarSize * 0.72 * spread),
        cy + avatarSize * 0.04,
        cx + dir * (avatarSize * 0.70 * spread),
        cy - avatarSize * 0.28,
      );
      path.quadraticBezierTo(
        cx + dir * (avatarSize * 0.54),
        cy - avatarSize * 0.16,
        cx + dir * (avatarSize * 0.44),
        cy + avatarSize * 0.02,
      );
      path.close();
      canvas.drawPath(path, wingPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChampionAuraPainter oldDelegate) =>
      oldDelegate.pulse != pulse || oldDelegate.avatarSize != avatarSize;
}

class _CrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final crown = Path()
      ..moveTo(w * 0.14, h * 0.88)
      ..lineTo(w * 0.06, h * 0.32)
      ..lineTo(w * 0.32, h * 0.58)
      ..lineTo(w * 0.50, h * 0.12)
      ..lineTo(w * 0.68, h * 0.58)
      ..lineTo(w * 0.94, h * 0.32)
      ..lineTo(w * 0.86, h * 0.88)
      ..close();

    canvas.drawPath(
      crown,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF5B8), Color(0xFFF59E0B), Color(0xFFB45309)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawCircle(Offset(w * 0.5, h * 0.58), w * 0.07, Paint()..color = const Color(0xFFEF4444));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class GlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final double blurSigma;
  final List<BoxShadow>? boxShadow;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.padding,
    this.color,
    this.borderColor,
    this.blurSigma = 18,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final bg = color ?? nova.glassElevated;
    final bColor = borderColor ?? nova.glassBorder;

    final decorated = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius,
        border: Border.all(color: bColor, width: 0.7),
        boxShadow: boxShadow,
      ),
      child: child,
    );

    if (!nova.blurEffect || blurSigma <= 0) {
      return ClipRRect(borderRadius: borderRadius, child: decorated);
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: decorated,
      ),
    );
  }
}

class SettingsIconBadge extends StatelessWidget {
  final IconData? icon;
  final Widget? child;
  final Color backgroundColor;
  final Color? gradientBottomColor;
  final double size;
  final double borderRadius;

  const SettingsIconBadge({
    super.key,
    this.icon,
    this.child,
    required this.backgroundColor,
    this.gradientBottomColor,
    this.size = 28,
    this.borderRadius = 10,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottom = gradientBottomColor ?? backgroundColor;

    return CustomPaint(
      foregroundPainter: isDark ? _TgBadgeBorderPainter(borderRadius) : null,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [backgroundColor, bottom],
          ),
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        alignment: Alignment.center,
        child: child ?? Icon(icon, color: Colors.white, size: size * 0.62),
      ),
    );
  }
}

class _TgBadgeBorderPainter extends CustomPainter {
  final double radius;

  const _TgBadgeBorderPainter(this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x4DFFFFFF), Color(0x00FFFFFF), Color(0x1AFFFFFF)],
        stops: [0.0, 0.5, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _TgBadgeBorderPainter oldDelegate) => oldDelegate.radius != radius;
}

class PulseTypingDots extends StatefulWidget {
  final Color color;
  final double dotSize;

  const PulseTypingDots({
    super.key,
    required this.color,
    this.dotSize = 4.5,
  });

  @override
  State<PulseTypingDots> createState() => _PulseTypingDotsState();
}

class _PulseTypingDotsState extends State<PulseTypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final t = ((_controller.value - i * 0.16) % 1.0 + 1.0) % 1.0;
            final wave = math.sin(t * math.pi);
            final scale = 0.68 + wave * 0.44;
            final alpha = 0.4 + wave * 0.6;
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.dotSize * 0.25),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: widget.dotSize,
                  height: widget.dotSize,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: alpha.clamp(0.0, 1.0)),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class TelegramCheckmark extends StatelessWidget {
  final String status;
  final Color color;
  final double size;

  const TelegramCheckmark({
    super.key,
    required this.status,
    required this.color,
    this.size = 15,
  });

  @override
  Widget build(BuildContext context) {
    if (status == 'sending') {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: TgSendingClockIcon(size: size - 2.5, color: color),
      );
    }
    if (status == 'seen') {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: size * 1.32,
          height: size * 0.82,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: TgAssetIcon(
                  TgAssets.listCheck,
                  width: size * 0.94,
                  height: size * 0.80,
                  color: color,
                ),
              ),
              Positioned(
                left: size * 0.37,
                top: 0,
                child: TgAssetIcon(
                  TgAssets.listHalfCheck,
                  width: size * 0.94,
                  height: size * 0.80,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: TgAssetIcon(
        TgAssets.listCheck,
        width: size * 0.94,
        height: size * 0.80,
        color: color,
      ),
    );
  }
}
