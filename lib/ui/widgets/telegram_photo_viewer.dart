import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';
import 'telegram_profile_scaffold.dart';

PageRoute<T> telegramPhotoViewerRoute<T>({
  required WidgetBuilder builder,
  bool visualEffects = true,
}) {
  return PageRouteBuilder<T>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration:
        visualEffects ? const Duration(milliseconds: 240) : Duration.zero,
    reverseTransitionDuration:
        visualEffects ? const Duration(milliseconds: 200) : Duration.zero,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (!visualEffects) return child;
      return FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ),
        child: child,
      );
    },
  );
}

class TgPlayPauseIcon extends StatefulWidget {
  final bool isPaused;
  final double size;
  final Color color;
  final Duration duration;

  const TgPlayPauseIcon({
    super.key,
    required this.isPaused,
    this.size = 28,
    this.color = Colors.white,
    this.duration = const Duration(milliseconds: 200),
  });

  @override
  State<TgPlayPauseIcon> createState() => _TgPlayPauseIconState();
}

class _TgPlayPauseIconState extends State<TgPlayPauseIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.isPaused ? 0.0 : 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant TgPlayPauseIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPaused != widget.isPaused) {
      if (widget.isPaused) {
        _ctrl.reverse();
      } else {
        _ctrl.forward();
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
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            painter: _TgPlayPausePainter(
              progress: _ctrl.value,
              sizeDp: widget.size,
              color: widget.color,
            ),
          ),
        );
      },
    );
  }
}

class _TgPlayPausePainter extends CustomPainter {
  final double progress;
  final double sizeDp;
  final Color color;

  const _TgPlayPausePainter({
    required this.progress,
    required this.sizeDp,
    required this.color,
  });

  static const Cubic _easeBoth = Cubic(0.42, 0.0, 0.58, 1.0);

  static const List<double> _times = [166, 200, 217, 234, 267, 300, 383];

  static const List<List<double>> _frames = [
    [
      34.141, 16.042,
      37.384, 17.921, 40.886, 20.001, 44.211, 21.965,
      46.139, 23.104, 49.285, 24.729, 49.586, 25.917,
      50.289, 28.687, 48.484, 30, 46.274, 30,
      6, 30.021,
      3.79, 30.021, 2.075, 30.023, 2, 26.021,
      2.009, 3.417,
      2.009, 0.417, 5.326, -0.58, 7.068, 0.417,
      10.545, 2.406, 25.024, 10.761, 34.141, 16.042,
    ],
    [
      37.843, 17.769,
      41.143, 19.508, 44.131, 21.164, 47.429, 23.117,
      48.542, 23.775, 49.623, 24.561, 49.761, 25.993,
      50.074, 28.708, 48.557, 30, 46.347, 30,
      6, 30.012,
      3.79, 30.012, 2, 28.222, 2, 26.012,
      2.009, 4.609,
      2.009, 1.626, 5.276, 0.664, 7.074, 1.541,
      10.608, 3.309, 28.488, 12.842, 37.843, 17.769,
    ],
    [
      40.644, 18.756,
      43.986, 20.389, 49.867, 23.108, 49.884, 25.534,
      49.897, 27.154, 49.88, 24.441, 49.894, 26.059,
      49.911, 28.733, 48.6, 30, 46.39, 30,
      6, 30.013,
      3.79, 30.013, 2, 28.223, 2, 26.013,
      2.008, 5.52,
      2.008, 2.55, 5.237, 1.614, 7.079, 2.401,
      10.656, 4, 31.106, 14.097, 40.644, 18.756,
    ],
    [
      43.782, 19.218,
      47.117, 20.675, 50.075, 21.538, 50.041, 24.796,
      50.022, 26.606, 50.038, 24.309, 50.039, 26.104,
      50.038, 28.736, 48.663, 30, 46.453, 30,
      6, 29.986,
      3.79, 29.986, 2, 28.196, 2, 25.986,
      2.008, 6.491,
      2.008, 3.535, 5.196, 2.627, 7.085, 3.316,
      10.708, 4.731, 33.992, 14.944, 43.782, 19.218,
    ],
    [
      47.421, 16.941,
      50.544, 18.191, 50.783, 19.91, 50.769, 22.706,
      50.761, 24.484, 50.76, 23.953, 50.79, 26.073,
      50.814, 27.835, 49.334, 30, 47.124, 30,
      5, 30.01,
      2.79, 30.01, 1, 28.22, 1, 26.01,
      1.001, 10.823,
      1.001, 8.218, 3.532, 6.895, 5.572, 7.26,
      7.493, 8.01, 47.421, 16.941, 47.421, 16.941,
    ],
    [
      47.641, 17.125,
      50.641, 18.207, 51.09, 19.935, 51.078, 22.653,
      51.07, 24.191, 51.062, 21.23, 51.088, 23.063,
      51.109, 24.886, 49.587, 27, 47.377, 27,
      5, 27.009,
      2.79, 27.009, 1, 25.219, 1, 23.009,
      0.983, 11.459,
      0.983, 8.908, 3.414, 7.522, 5.476, 7.838,
      7.138, 8.486, 47.641, 17.125, 47.641, 17.125,
    ],
    [
      48, 7,
      50.21, 7, 52, 8.79, 52, 11,
      52, 19, 52, 19, 52, 19,
      52, 21.21, 50.21, 23, 48, 23,
      4, 23,
      1.79, 23, 0, 21.21, 0, 19,
      0, 11,
      0, 8.79, 1.79, 7, 4, 7,
      48, 7, 48, 7, 48, 7,
    ],
  ];

  Path _buildHalfPath(double ms) {
    int i0 = 0;
    int i1 = 0;
    double t = 0.0;
    if (ms <= _times.first) {
      i0 = 0;
      i1 = 0;
      t = 0.0;
    } else if (ms >= _times.last) {
      i0 = _frames.length - 1;
      i1 = _frames.length - 1;
      t = 0.0;
    } else {
      for (var i = 0; i < _times.length - 1; i++) {
        if (ms >= _times[i] && ms <= _times[i + 1]) {
          i0 = i;
          i1 = i + 1;
          t = (ms - _times[i]) / (_times[i + 1] - _times[i]);
          break;
        }
      }
    }
    final a = _frames[i0];
    final b = _frames[i1];
    double v(int idx) => a[idx] + (b[idx] - a[idx]) * t;
    double vx(int idx) => (v(idx) - 26.0) * 0.293;
    double vy(int idx) => (v(idx) - 28.0) * 0.293;

    return Path()
      ..moveTo(vx(0), vy(1))
      ..cubicTo(vx(2), vy(3), vx(4), vy(5), vx(6), vy(7))
      ..cubicTo(vx(8), vy(9), vx(10), vy(11), vx(12), vy(13))
      ..cubicTo(vx(14), vy(15), vx(16), vy(17), vx(18), vy(19))
      ..lineTo(vx(20), vy(21))
      ..cubicTo(vx(22), vy(23), vx(24), vy(25), vx(26), vy(27))
      ..lineTo(vx(28), vy(29))
      ..cubicTo(vx(30), vy(31), vx(32), vy(33), vx(34), vy(35))
      ..cubicTo(vx(36), vy(37), vx(38), vy(39), vx(40), vy(41))
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ms = 500.0 * progress;
    final double rotationDeg;
    if (ms < 100) {
      rotationDeg = -5.0 * _easeBoth.transform(ms / 100.0);
    } else if (ms < 484) {
      rotationDeg = -5.0 + 95.0 * _easeBoth.transform((ms - 100.0) / 384.0);
    } else {
      rotationDeg = 90.0;
    }

    final halfPath = _buildHalfPath(ms);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.save();
    canvas.translate(
      size.width / 2.0 + 1.0 * (1.0 - progress),
      size.height / 2.0,
    );
    canvas.scale(1.45 * sizeDp / 28.0, 1.5 * sizeDp / 28.0);
    canvas.rotate(rotationDeg * math.pi / 180.0);
    canvas.drawPath(halfPath, paint);
    canvas.scale(1.0, -1.0);
    canvas.drawPath(halfPath, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgPlayPausePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.sizeDp != sizeDp;
  }
}

class TgVideoPlayerSeekBar extends StatefulWidget {
  final double progress;
  final double bufferedProgress;
  final double transitionProgress;
  final Duration duration;
  final VoidCallback? onSeekStart;
  final ValueChanged<double>? onSeekUpdate;
  final ValueChanged<double>? onSeekEnd;

  const TgVideoPlayerSeekBar({
    super.key,
    required this.progress,
    this.bufferedProgress = 0.0,
    this.transitionProgress = 0.0,
    required this.duration,
    this.onSeekStart,
    this.onSeekUpdate,
    this.onSeekEnd,
  });

  @override
  State<TgVideoPlayerSeekBar> createState() => _TgVideoPlayerSeekBarState();
}

class _TgVideoPlayerSeekBarState extends State<TgVideoPlayerSeekBar>
    with SingleTickerProviderStateMixin {
  static const double _thumbWidth = 24.0;
  static const double _horizontalPadding = 2.0;

  late final AnimationController _radiusCtrl;
  bool _pressed = false;
  double _dragProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _radiusCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
  }

  @override
  void dispose() {
    _radiusCtrl.dispose();
    super.dispose();
  }

  double _progressForDx(double dx, double totalWidth) {
    final trackWidth = math.max(1.0, totalWidth - _horizontalPadding * 2 - _thumbWidth);
    final local = dx - _horizontalPadding - _thumbWidth / 2.0;
    return (local / trackWidth).clamp(0.0, 1.0);
  }

  void _handleDown(double dx, double totalWidth) {
    if (widget.transitionProgress > 0.05) return;
    final p = _progressForDx(dx, totalWidth);
    setState(() {
      _pressed = true;
      _dragProgress = p;
    });
    _radiusCtrl.forward();
    widget.onSeekStart?.call();
    widget.onSeekUpdate?.call(p);
  }

  void _handleUpdate(double dx, double totalWidth) {
    if (!_pressed) return;
    final p = _progressForDx(dx, totalWidth);
    setState(() => _dragProgress = p);
    widget.onSeekUpdate?.call(p);
  }

  void _handleEnd() {
    if (!_pressed) return;
    final finalP = _dragProgress;
    setState(() => _pressed = false);
    _radiusCtrl.reverse();
    widget.onSeekEnd?.call(finalP);
  }

  @override
  Widget build(BuildContext context) {
    final activeProgress =
        (_pressed ? _dragProgress : widget.progress).clamp(0.0, 1.0);
    final totalSec = widget.duration.inMilliseconds / 1000.0;
    final scrubSec = totalSec * _dragProgress;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight > 0 ? constraints.maxHeight : 48.0;
        final trackLeft = _horizontalPadding +
            ui.lerpDouble(_thumbWidth / 2.0, 0.0, widget.transitionProgress)!;
        final trackRight = w -
            _horizontalPadding -
            ui.lerpDouble(_thumbWidth / 2.0, 0.0, widget.transitionProgress)!;
        final thumbX = ui.lerpDouble(trackLeft, trackRight, activeProgress)!;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragDown: widget.transitionProgress > 0.05
                  ? null
                  : (d) => _handleDown(d.localPosition.dx, w),
              onHorizontalDragUpdate: widget.transitionProgress > 0.05
                  ? null
                  : (d) => _handleUpdate(d.localPosition.dx, w),
              onHorizontalDragEnd:
                  widget.transitionProgress > 0.05 ? null : (_) => _handleEnd(),
              onHorizontalDragCancel:
                  widget.transitionProgress > 0.05 ? null : _handleEnd,
              onTapUp: widget.transitionProgress > 0.05
                  ? null
                  : (d) {
                      final p = _progressForDx(d.localPosition.dx, w);
                      widget.onSeekStart?.call();
                      widget.onSeekEnd?.call(p);
                      setState(() => _pressed = false);
                      _radiusCtrl.reverse();
                    },
              child: AnimatedBuilder(
                animation: _radiusCtrl,
                builder: (context, _) {
                  return SizedBox(
                    width: w,
                    height: h,
                    child: CustomPaint(
                      painter: _TgSeekBarPainter(
                        progress: activeProgress,
                        bufferedProgress: widget.bufferedProgress.clamp(0.0, 1.0),
                        transitionProgress:
                            widget.transitionProgress.clamp(0.0, 1.0),
                        thumbRadius:
                            ui.lerpDouble(6.0, 8.0, _radiusCtrl.value)!,
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_pressed && widget.transitionProgress < 0.1)
              Positioned(
                left: (thumbX - 28.0).clamp(4.0, math.max(4.0, w - 60.0)),
                top: -34.0,
                child: IgnorePointer(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xCC111111),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      formatDurationSec(scrubSec),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Nunito',
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TgSeekBarPainter extends CustomPainter {
  final double progress;
  final double bufferedProgress;
  final double transitionProgress;
  final double thumbRadius;

  const _TgSeekBarPainter({
    required this.progress,
    required this.bufferedProgress,
    required this.transitionProgress,
    required this.thumbRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const horizontalPadding = 2.0;
    const thumbWidth = 24.0;
    const lineHeight = 4.0;
    const smallLineHeight = 2.0;

    final left = horizontalPadding +
        ui.lerpDouble(thumbWidth / 2.0, 0.0, transitionProgress)!;
    final right = size.width -
        horizontalPadding -
        ui.lerpDouble(thumbWidth / 2.0, 0.0, transitionProgress)!;
    final top = ui.lerpDouble(
      (size.height - lineHeight) / 2.0,
      size.height - 3.0 - smallLineHeight,
      transitionProgress,
    )!;
    final bottom = ui.lerpDouble(
      (size.height + lineHeight) / 2.0,
      size.height - 3.0,
      transitionProgress,
    )!;
    final corner = ui.lerpDouble(2.0, 1.0, transitionProgress)!;

    final bgPaint = Paint()
      ..color = Color.fromARGB(
        (0x33 * (1.0 - transitionProgress)).round().clamp(0, 255),
        255,
        255,
        255,
      )
      ..isAntiAlias = true;

    canvas.drawRRect(
      RRect.fromLTRBR(left, top, math.max(left, right), bottom, Radius.circular(corner)),
      bgPaint,
    );

    if (bufferedProgress > 0.0) {
      final bufRight = ui.lerpDouble(left, right, bufferedProgress)!;
      canvas.drawRRect(
        RRect.fromLTRBR(
            left, top, math.max(left, bufRight), bottom, Radius.circular(corner)),
        bgPaint,
      );
    }

    final progRight = ui.lerpDouble(left, right, progress)!;
    final progColor = Color.lerp(
      Colors.white,
      const Color(0x59FFFFFF),
      transitionProgress,
    )!;
    final progPaint = Paint()
      ..color = progColor
      ..isAntiAlias = true;

    if (transitionProgress > 0.0 && progRight > left) {
      final strokePaint = Paint()
        ..color = Color.fromARGB(
          (transitionProgress * 255 * 0.2).round().clamp(0, 255),
          0,
          0,
          0,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = true;
      canvas.drawRRect(
        RRect.fromLTRBR(
            left, top, math.max(left, progRight), bottom, Radius.circular(corner)),
        strokePaint,
      );
    }

    canvas.drawRRect(
      RRect.fromLTRBR(
          left, top, math.max(left, progRight), bottom, Radius.circular(corner)),
      progPaint,
    );

    final circleRadius = ui.lerpDouble(thumbRadius, 0.0, transitionProgress)!;
    if (circleRadius > 0.05) {
      final circlePaint = Paint()
        ..color = Colors.white.withValues(alpha: 1.0 - transitionProgress)
        ..isAntiAlias = true;
      canvas.drawCircle(
        Offset(progRight, (top + bottom) / 2.0),
        circleRadius,
        circlePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TgSeekBarPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.bufferedProgress != bufferedProgress ||
        oldDelegate.transitionProgress != transitionProgress ||
        oldDelegate.thumbRadius != thumbRadius;
  }
}

class _TgVideoForwardPainter extends CustomPainter {
  final double progress;
  final bool leftSide;
  final int seconds;

  const _TgVideoForwardPainter({
    required this.progress,
    required this.leftSide,
    required this.seconds,
  });

  static final Path _arrowPath = Path()
    ..moveTo(10, 7)
    ..lineTo(26, 16)
    ..lineTo(10, 25)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;

    const iconW = 32.0;
    const iconH = 32.0;
    var x = (size.width - iconW) / 2.0;
    final y = (size.height - iconH) / 2.0;
    if (leftSide) {
      x -= size.width / 4.0 - 16.0;
    } else {
      x += size.width / 4.0 + 16.0;
    }

    final fade = progress <= 0.7
        ? math.min(1.0, progress / 0.3)
        : 1.0 - (progress - 0.7) / 0.3;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final circlePaint = Paint()
      ..color = Color.fromARGB((80 * fade).round().clamp(0, 255), 255, 255, 255)
      ..isAntiAlias = true;
    final maxDim = math.max(size.width, size.height);
    canvas.drawCircle(
      Offset(x + maxDim / 4.0 * (leftSide ? -1.0 : 1.0), y + 16.0),
      maxDim / 2.0,
      circlePaint,
    );
    canvas.restore();

    if (seconds > 0) {
      final tp = TextPainter(
        text: TextSpan(
          text: '${toPersianDigits(seconds)} ثانیه',
          style: TextStyle(
            color: Color.fromARGB(
                (255 * fade).round().clamp(0, 255), 255, 255, 255),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      final textCenterX = x + iconW * (leftSide ? -1.0 : 1.0);
      tp.paint(
        canvas,
        Offset(textCenterX - tp.width / 2.0, y + iconH + 15.0 - tp.height),
      );
    }

    canvas.save();
    if (leftSide) {
      canvas.translate(x, y + iconH / 2.0);
      canvas.rotate(math.pi);
      canvas.translate(-x, -(y + iconH / 2.0));
    }
    canvas.translate(x, y);

    final triPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    for (var i = 0; i < 3; i++) {
      final start = i * 0.2;
      final end = start + 0.6;
      if (progress >= start && progress <= end) {
        final local = progress - start;
        final alphaRatio =
            local < 0.4 ? math.min(1.0, local / 0.2) : 1.0 - (local - 0.4) / 0.2;
        triPaint.color = Color.fromARGB(
          (255 * alphaRatio).round().clamp(0, 255),
          255,
          255,
          255,
        );
        canvas.drawPath(_arrowPath, triPaint);
      }
      canvas.translate(18.0, 0.0);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgVideoForwardPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.leftSide != leftSide ||
        oldDelegate.seconds != seconds;
  }
}

class TgSeekSpeedPill extends StatefulWidget {
  final bool shown;
  final double speed;

  const TgSeekSpeedPill({
    super.key,
    required this.shown,
    required this.speed,
  });

  @override
  State<TgSeekSpeedPill> createState() => _TgSeekSpeedPillState();
}

class _TgSeekSpeedPillState extends State<TgSeekSpeedPill>
    with TickerProviderStateMixin {
  late final AnimationController _showCtrl;
  late final AnimationController _waveCtrl;

  @override
  void initState() {
    super.initState();
    _showCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: widget.shown ? 1.0 : 0.0,
    );
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    if (widget.shown) {
      _waveCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant TgSeekSpeedPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shown != widget.shown) {
      if (widget.shown) {
        _showCtrl.forward();
        if (!_waveCtrl.isAnimating) {
          _waveCtrl.repeat();
        }
      } else {
        _showCtrl.reverse().then((_) {
          if (mounted && !widget.shown) {
            _waveCtrl.stop();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _showCtrl.dispose();
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_showCtrl, _waveCtrl]),
      builder: (context, _) {
        final shown = const Cubic(0.22, 1.0, 0.36, 1.0).transform(_showCtrl.value);
        if (shown <= 0.001) return const SizedBox.shrink();
        final scale = 0.6 + 0.4 * shown;
        final ty = -15.0 * (1.0 - shown);
        final isForward = widget.speed >= 0;
        final absSpeed = widget.speed.abs();
        final t = _waveCtrl.value * 2.0 * math.pi;

        return Transform.translate(
          offset: Offset(0, ty),
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.topCenter,
            child: Opacity(
              opacity: shown.clamp(0.0, 1.0),
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: const Color(0x66000000),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isForward) ...[
                        _SpeedChevrons(phase: t, forward: false),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        '${absSpeed.toStringAsFixed(1)}x',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Nunito',
                        ),
                      ),
                      if (isForward) ...[
                        const SizedBox(width: 6),
                        _SpeedChevrons(phase: t, forward: true),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SpeedChevrons extends StatelessWidget {
  final double phase;
  final bool forward;

  const _SpeedChevrons({required this.phase, required this.forward});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 14,
      child: CustomPaint(
        painter: _SpeedChevronsPainter(phase: phase, forward: forward),
      ),
    );
  }
}

class _SpeedChevronsPainter extends CustomPainter {
  final double phase;
  final bool forward;

  const _SpeedChevronsPainter({required this.phase, required this.forward});

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2.0;
    final p1 = (math.sin(phase) / 2.0 + 0.5).clamp(0.0, 1.0);
    final p2 = (math.sin(phase - 0.55) / 2.0 + 0.5).clamp(0.0, 1.0);
    final alphas = forward ? [p1, p2] : [p2, p1];

    for (var i = 0; i < 2; i++) {
      final ox = i * 10.66;
      final path = Path();
      if (forward) {
        path
          ..moveTo(ox, cy - 5.5)
          ..lineTo(ox + 8.0, cy)
          ..lineTo(ox, cy + 5.5)
          ..close();
      } else {
        path
          ..moveTo(ox + 8.0, cy - 5.5)
          ..lineTo(ox, cy)
          ..lineTo(ox + 8.0, cy + 5.5)
          ..close();
      }
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: 0.25 + 0.75 * alphas[i])
        ..style = PaintingStyle.fill
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedChevronsPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.forward != forward;
}

class TelegramPhotoViewerScreen extends StatefulWidget {
  final Uint8List? imageBytes;
  final File? videoFile;
  final String title;
  final String? subtitle;
  final String? caption;
  final String? fileName;
  final String? heroTag;
  final Uint8List? previewBytes;
  final double? aspectRatio;

  const TelegramPhotoViewerScreen({
    super.key,
    this.imageBytes,
    this.videoFile,
    this.title = 'تصویر',
    this.subtitle,
    this.caption,
    this.fileName,
    this.heroTag,
    this.previewBytes,
    this.aspectRatio,
  });

  bool get isVideo => videoFile != null;

  @override
  State<TelegramPhotoViewerScreen> createState() =>
      _TelegramPhotoViewerScreenState();
}

class _TelegramPhotoViewerScreenState extends State<TelegramPhotoViewerScreen>
    with TickerProviderStateMixin {
  VideoPlayerController? _videoCtrl;
  bool _videoReady = false;
  bool _videoFailed = false;
  bool _isPlaying = false;
  bool _isLooping = false;
  bool _showRemainingTime = false;
  bool _isLandscape = false;
  final double _playbackSpeed = 1.0;

  late final AnimationController _actionBarCtrl;
  bool _isActionBarVisible = true;
  Timer? _hideActionBarTimer;

  late final AnimationController _snapCtrl;
  Animation<double>? _snapScaleAnim;
  Animation<Offset>? _snapOffsetAnim;

  late final AnimationController _flingCtrl;
  FrictionSimulation? _flingSimX;
  FrictionSimulation? _flingSimY;

  late final AnimationController _forwardCtrl;
  bool _forwardLeftSide = false;
  int _forwardAccumSec = 0;
  Timer? _forwardResetTimer;

  double _scale = 1.0;
  Offset _translation = Offset.zero;
  double _startScale = 1.0;
  Offset _startTranslation = Offset.zero;
  Offset _startFocal = Offset.zero;
  bool _draggingDown = false;
  bool _panning = false;
  int _pointerCount = 0;
  Size _mediaBaseSize = Size.zero;
  Size _viewportSize = Size.zero;

  bool _longPressSpeedActive = false;
  double _longPressSpeedValue = 2.0;
  double _longPressStartX = 0.0;

  bool _scrubbing = false;
  double _scrubProgress = 0.0;

  bool _saving = false;
  String? _bulletinMessage;
  bool _bulletinIsError = false;
  Timer? _bulletinTimer;

  Offset? _lastTapDownLocal;

  final GlobalKey _moreButtonKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);

    _actionBarCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        if (!mounted) return;
        setState(() {
          if (_snapScaleAnim != null) _scale = _snapScaleAnim!.value;
          if (_snapOffsetAnim != null) _translation = _snapOffsetAnim!.value;
        });
      });
    _flingCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..addListener(_onFlingTick);

    _forwardCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    if (widget.imageBytes != null) {
      ui.decodeImageFromList(widget.imageBytes!, (img) {
        if (mounted && img.width > 0 && img.height > 0) {
          setState(() {
            _mediaBaseSize = Size(img.width.toDouble(), img.height.toDouble());
          });
        }
        img.dispose();
      });
    }

    if (widget.videoFile != null) {
      final ctrl = VideoPlayerController.file(widget.videoFile!);
      _videoCtrl = ctrl;
      ctrl.initialize().then((_) {
        if (!mounted) return;
        final durMs = ctrl.value.duration.inMilliseconds;
        final shouldLoop = durMs > 0 && durMs <= 30000;
        setState(() {
          _videoReady = true;
          _isLooping = shouldLoop;
          final sz = ctrl.value.size;
          if (sz.width > 0 && sz.height > 0) {
            _mediaBaseSize = sz;
          }
        });
        ctrl.setLooping(shouldLoop);
        ctrl.play();
        _isPlaying = true;
        _scheduleActionBarHide(delayMs: 3000);
      }).catchError((_) {
        if (!mounted) return;
        setState(() => _videoFailed = true);
      });
      ctrl.addListener(_onVideoTick);
    }
  }

  @override
  void dispose() {
    _hideActionBarTimer?.cancel();
    _forwardResetTimer?.cancel();
    _bulletinTimer?.cancel();
    _actionBarCtrl.dispose();
    _snapCtrl.dispose();
    _flingCtrl.dispose();
    _forwardCtrl.dispose();
    final ctrl = _videoCtrl;
    _videoCtrl = null;
    if (ctrl != null) {
      ctrl.removeListener(_onVideoTick);
      ctrl.dispose();
    }
    if (_isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    super.dispose();
  }

  void _onVideoTick() {
    if (!mounted || _videoCtrl == null) return;
    final val = _videoCtrl!.value;
    final playingNow = val.isPlaying;
    if (playingNow != _isPlaying) {
      _isPlaying = playingNow;
      if (_isPlaying && _isActionBarVisible && !_scrubbing) {
        _scheduleActionBarHide();
      } else if (!_isPlaying) {
        _hideActionBarTimer?.cancel();
      }
    }
    if (!_isLooping &&
        val.isInitialized &&
        val.duration > Duration.zero &&
        val.position >= val.duration &&
        !val.isPlaying) {
      _hideActionBarTimer?.cancel();
      if (!_isActionBarVisible) {
        _toggleActionBar(true);
      }
    }
    setState(() {});
  }

  void _onFlingTick() {
    if (!mounted || _flingSimX == null || _flingSimY == null) return;
    final t = _flingCtrl.lastElapsedDuration?.inMicroseconds != null
        ? _flingCtrl.lastElapsedDuration!.inMicroseconds / 1000000.0
        : 0.0;
    final bounds = _computeMinMax(_scale);
    final nx = _flingSimX!.x(t).clamp(bounds.minX, bounds.maxX);
    final ny = _flingSimY!.x(t).clamp(bounds.minY, bounds.maxY);
    setState(() => _translation = Offset(nx, ny));
    if (_flingSimX!.isDone(t) && _flingSimY!.isDone(t)) {
      _flingCtrl.stop();
    }
  }

  ({double minX, double maxX, double minY, double maxY}) _computeMinMax(
      double scale) {
    if (_viewportSize.isEmpty) {
      return (minX: 0, maxX: 0, minY: 0, maxY: 0);
    }
    final fitted = _fittedMediaSize(_viewportSize);
    final scaledW = fitted.width * scale;
    final scaledH = fitted.height * scale;
    final maxX = math.max(0.0, (scaledW - _viewportSize.width) / 2.0);
    final maxY = math.max(0.0, (scaledH - _viewportSize.height) / 2.0);
    return (minX: -maxX, maxX: maxX, minY: -maxY, maxY: maxY);
  }

  Size _fittedMediaSize(Size viewport) {
    if (_mediaBaseSize.width <= 0 || _mediaBaseSize.height <= 0) {
      return viewport;
    }
    final s = math.min(
      viewport.width / _mediaBaseSize.width,
      viewport.height / _mediaBaseSize.height,
    );
    return Size(_mediaBaseSize.width * s, _mediaBaseSize.height * s);
  }

  void _animateTo(double targetScale, Offset targetOffset, {int ms = 240}) {
    _flingCtrl.stop();
    _snapCtrl.duration = Duration(milliseconds: ms);
    _snapScaleAnim = Tween<double>(begin: _scale, end: targetScale).animate(
      CurvedAnimation(parent: _snapCtrl, curve: const Cubic(0.22, 1.0, 0.36, 1.0)),
    );
    _snapOffsetAnim = Tween<Offset>(begin: _translation, end: targetOffset)
        .animate(
      CurvedAnimation(parent: _snapCtrl, curve: const Cubic(0.22, 1.0, 0.36, 1.0)),
    );
    _snapCtrl.forward(from: 0);
  }

  void _toggleActionBar(bool show, {bool animated = true}) {
    _isActionBarVisible = show;
    if (show && widget.isVideo && _isPlaying && !_scrubbing) {
      _scheduleActionBarHide();
    } else {
      _hideActionBarTimer?.cancel();
    }
    if (animated) {
      if (show) {
        _actionBarCtrl.forward();
      } else {
        _actionBarCtrl.reverse();
      }
    } else {
      _actionBarCtrl.value = show ? 1.0 : 0.0;
    }
    if (mounted) setState(() {});
  }

  void _scheduleActionBarHide({int delayMs = 3000}) {
    _hideActionBarTimer?.cancel();
    if (!widget.isVideo || !_isPlaying || _scrubbing) return;
    _hideActionBarTimer = Timer(Duration(milliseconds: delayMs), () {
      if (mounted && _isPlaying && !_scrubbing && !_longPressSpeedActive) {
        _toggleActionBar(false);
      }
    });
  }

  void _handleSingleTap() {
    if (_draggingDown || _longPressSpeedActive) return;
    _toggleActionBar(!_isActionBarVisible);
  }

  void _handleDoubleTap() {
    if (_draggingDown || _longPressSpeedActive) return;
    final tapPos = _lastTapDownLocal ??
        Offset(_viewportSize.width / 2.0, _viewportSize.height / 2.0);
    final w = _viewportSize.width;

    if (widget.isVideo && _videoCtrl != null && _videoReady && w > 0) {
      final inLeftThird = tapPos.dx < w / 3.0;
      final inRightThird = tapPos.dx >= (w * 2.0 / 3.0);
      if (inLeftThird || inRightThird) {
        final deltaMs = inLeftThird ? -10000 : 10000;
        final currentMs = _videoCtrl!.value.position.inMilliseconds;
        final totalMs = _videoCtrl!.value.duration.inMilliseconds;
        if (totalMs > 0) {
          var targetMs = currentMs + deltaMs;
          var apply = true;
          if (targetMs > totalMs) {
            targetMs = totalMs;
          } else if (targetMs < 0) {
            if (targetMs < -9000) apply = false;
            targetMs = 0;
          }
          if (apply) {
            _videoCtrl!.seekTo(Duration(milliseconds: targetMs));
            setState(() {
              if (_forwardLeftSide != inLeftThird || !_forwardCtrl.isAnimating) {
                _forwardAccumSec = 10;
              } else {
                _forwardAccumSec += 10;
              }
              _forwardLeftSide = inLeftThird;
            });
            _forwardCtrl.forward(from: 0);
            _forwardResetTimer?.cancel();
            _forwardResetTimer = Timer(const Duration(milliseconds: 900), () {
              if (mounted) _forwardAccumSec = 0;
            });
          }
          return;
        }
      }
    }

    if ((_scale - 1.0).abs() < 0.05) {
      const targetScale = 3.0;
      final center = Offset(_viewportSize.width / 2.0, _viewportSize.height / 2.0);
      final rawX =
          (tapPos.dx - center.dx) - ((tapPos.dx - center.dx) - _translation.dx) * targetScale;
      final rawY =
          (tapPos.dy - center.dy) - ((tapPos.dy - center.dy) - _translation.dy) * targetScale;
      final bounds = _computeMinMax(targetScale);
      _animateTo(
        targetScale,
        Offset(rawX.clamp(bounds.minX, bounds.maxX),
            rawY.clamp(bounds.minY, bounds.maxY)),
        ms: 250,
      );
    } else {
      _animateTo(1.0, Offset.zero, ms: 240);
    }
  }

  void _onScaleStart(ScaleStartDetails details) {
    _snapCtrl.stop();
    _flingCtrl.stop();
    _pointerCount = details.pointerCount;
    _startScale = _scale;
    _startTranslation = _translation;
    _startFocal = details.focalPoint;
    _panning = false;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_longPressSpeedActive) {
      final dx = details.focalPoint.dx - _longPressStartX;
      final nextSpeed = dx < -40
          ? 1.5
          : (dx > 80 ? 3.0 : (dx > 160 ? 4.0 : 2.0));
      if ((nextSpeed - _longPressSpeedValue).abs() > 0.05) {
        _longPressSpeedValue = nextSpeed;
        _videoCtrl?.setPlaybackSpeed(nextSpeed);
        setState(() {});
      }
      return;
    }

    if (details.pointerCount >= 2 || (_pointerCount >= 2 && details.scale != 1.0)) {
      _draggingDown = false;
      final nextScale = (_startScale * details.scale).clamp(0.7, 4.0);
      final center = Offset(_viewportSize.width / 2.0, _viewportSize.height / 2.0);
      final focalDelta = details.focalPoint - _startFocal;
      final ratio = nextScale / _startScale;
      final nx = (details.focalPoint.dx - center.dx) -
          ((details.focalPoint.dx - center.dx) - _startTranslation.dx) * ratio +
          focalDelta.dx;
      final ny = (details.focalPoint.dy - center.dy) -
          ((details.focalPoint.dy - center.dy) - _startTranslation.dy) * ratio +
          focalDelta.dy;
      setState(() {
        _scale = nextScale;
        _translation = Offset(nx, ny);
      });
      return;
    }

    final delta = details.focalPoint - _startFocal;
    if (!_draggingDown && !_panning && _scale <= 1.001) {
      if (delta.dy.abs() >= 30.0 && delta.dy.abs() / 2.0 > delta.dx.abs()) {
        _draggingDown = true;
        if (_isActionBarVisible) {
          _toggleActionBar(false);
        }
      } else if (delta.dx.abs() > 10.0) {
        _panning = true;
      }
    }

    if (_draggingDown) {
      setState(() {
        _translation = Offset(0, delta.dy);
      });
      return;
    }

    if (_scale > 1.001) {
      final bounds = _computeMinMax(_scale);
      var nx = _startTranslation.dx + delta.dx;
      var ny = _startTranslation.dy + delta.dy;
      if (nx < bounds.minX) {
        nx = bounds.minX + (nx - bounds.minX) / 3.0;
      } else if (nx > bounds.maxX) {
        nx = bounds.maxX + (nx - bounds.maxX) / 3.0;
      }
      if (ny < bounds.minY) {
        ny = bounds.minY + (ny - bounds.minY) / 3.0;
      } else if (ny > bounds.maxY) {
        ny = bounds.maxY + (ny - bounds.maxY) / 3.0;
      }
      setState(() => _translation = Offset(nx, ny));
    }
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (_longPressSpeedActive) return;

    if (_draggingDown) {
      final vy = details.velocity.pixelsPerSecond.dy;
      final threshold = _viewportSize.height / 6.0;
      _draggingDown = false;
      if (_translation.dy.abs() > threshold || vy.abs() > 1000) {
        _videoCtrl?.pause();
        Navigator.of(context).pop();
      } else {
        _animateTo(1.0, Offset.zero, ms: 200);
      }
      return;
    }

    final clampedScale = _scale.clamp(1.0, 3.0);
    if ((clampedScale - 1.0).abs() < 0.01) {
      _animateTo(1.0, Offset.zero, ms: 220);
      return;
    }

    final bounds = _computeMinMax(clampedScale);
    final clampedOffset = Offset(
      _translation.dx.clamp(bounds.minX, bounds.maxX),
      _translation.dy.clamp(bounds.minY, bounds.maxY),
    );
    if (clampedScale != _scale || clampedOffset != _translation) {
      _animateTo(clampedScale, clampedOffset, ms: 220);
      return;
    }

    final v = details.velocity.pixelsPerSecond;
    if (v.distance > 150) {
      _flingSimX = FrictionSimulation(0.08, _translation.dx, v.dx);
      _flingSimY = FrictionSimulation(0.08, _translation.dy, v.dy);
      _flingCtrl.forward(from: 0);
    }
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (!widget.isVideo || !_videoReady || _videoCtrl == null || _scale > 1.35) {
      return;
    }
    final dur = _videoCtrl!.value.duration.inSeconds;
    if (dur < 8) return;
    HapticFeedback.mediumImpact();
    _longPressStartX = details.globalPosition.dx;
    _longPressSpeedValue = 2.0;
    _longPressSpeedActive = true;
    _hideActionBarTimer?.cancel();
    if (!_videoCtrl!.value.isPlaying) {
      _videoCtrl!.play();
    }
    _videoCtrl!.setPlaybackSpeed(_longPressSpeedValue);
    setState(() {});
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (!_longPressSpeedActive) return;
    final dx = details.globalPosition.dx - _longPressStartX;
    final double speed;
    if (dx < -60) {
      speed = 1.5;
    } else if (dx > 140) {
      speed = 4.0;
    } else if (dx > 75) {
      speed = 3.0;
    } else if (dx > 35) {
      speed = 2.5;
    } else {
      speed = 2.0;
    }
    if ((speed - _longPressSpeedValue).abs() > 0.05) {
      _longPressSpeedValue = speed;
      _videoCtrl?.setPlaybackSpeed(speed);
      setState(() {});
    }
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (!_longPressSpeedActive) return;
    _longPressSpeedActive = false;
    _videoCtrl?.setPlaybackSpeed(_playbackSpeed);
    if (_isActionBarVisible) {
      _scheduleActionBarHide();
    }
    setState(() {});
  }

  void _togglePlayPause() {
    final ctrl = _videoCtrl;
    if (ctrl == null || !_videoReady) return;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
      _hideActionBarTimer?.cancel();
      if (!_isActionBarVisible) _toggleActionBar(true);
    } else {
      if (ctrl.value.duration > Duration.zero &&
          ctrl.value.position >= ctrl.value.duration) {
        ctrl.seekTo(Duration.zero);
      }
      ctrl.play();
      _scheduleActionBarHide();
    }
    setState(() {});
  }

  void _toggleOrientation() {
    _isLandscape = !_isLandscape;
    if (_isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      _toggleActionBar(false);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
    setState(() {});
  }

  Future<void> _saveToGallery() async {
    if (_saving) return;
    setState(() => _saving = true);
    bool ok = false;
    try {
      final files = AppScope.read(context).files;
      if (widget.imageBytes != null) {
        ok = await files.saveImageToGallery(
          widget.imageBytes!,
          fileName: widget.fileName ?? widget.title,
        );
      } else if (widget.videoFile != null) {
        final bytes = await widget.videoFile!.readAsBytes();
        final path = await files.saveFileToDevice(
          bytes,
          fileName: widget.fileName ?? widget.title,
          mimeType: 'video/mp4',
        );
        ok = path != null;
      }
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _showBulletin(
      ok
          ? (widget.isVideo ? 'ویدیو در گالری ذخیره شد' : 'تصویر در گالری ذخیره شد')
          : 'ذخیره فایل با خطا مواجه شد',
      isError: !ok,
    );
  }

  void _showBulletin(String msg, {bool isError = false}) {
    _bulletinTimer?.cancel();
    setState(() {
      _bulletinMessage = msg;
      _bulletinIsError = isError;
    });
    _bulletinTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _bulletinMessage = null);
      }
    });
  }

  Future<void> _openMoreMenu() async {
    _hideActionBarTimer?.cancel();
    final nova = AppPalette.of(context);
    final selected = await showTelegramBlurredMenu<String>(
      context,
      anchorKey: _moreButtonKey,
      items: [
        TelegramBlurredMenuItem<String>(
          value: 'save',
          icon: TgAssetIcon(
            TgAssets.msgGallery,
            size: 20,
            color: nova.textPrimary,
          ),
          label: 'ذخیره در گالری',
        ),
      ],
    );
    if (mounted) {
      if (selected == 'save') {
        unawaited(_saveToGallery());
      }
      if (_isActionBarVisible) {
        _scheduleActionBarHide();
      }
    }
  }

  double _backgroundAlpha() {
    if (!_draggingDown && (_translation.dy == 0 || _scale > 1.001)) {
      return 1.0;
    }
    final maxVal = math.max(1.0, _viewportSize.width / 4.0);
    final ratio = 1.0 - (math.min(_translation.dy.abs(), maxVal) / maxVal);
    return math.max(127.0 / 255.0, ratio);
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    _viewportSize = size;

    final Duration vidDuration =
        _videoCtrl?.value.duration ?? Duration.zero;
    final Duration vidPos = _videoCtrl?.value.position ?? Duration.zero;
    final double totalSec = vidDuration.inMilliseconds / 1000.0;
    final double posSec = _scrubbing
        ? (_scrubProgress * totalSec)
        : (vidPos.inMilliseconds / 1000.0);
    final double videoProgress = totalSec > 0
        ? (posSec / totalSec).clamp(0.0, 1.0)
        : 0.0;

    double bufferedProgress = 0.0;
    if (_videoCtrl != null &&
        _videoCtrl!.value.buffered.isNotEmpty &&
        vidDuration.inMilliseconds > 0) {
      bufferedProgress = (_videoCtrl!.value.buffered.last.end.inMilliseconds /
              vidDuration.inMilliseconds)
          .clamp(0.0, 1.0);
    }

    final bottomBarHeight = widget.isVideo ? (48.0 + pad.bottom) : 0.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: _backgroundAlpha()),
              ),
            ),
            Positioned.fill(
              child: Listener(
                onPointerDown: (e) => _lastTapDownLocal = e.localPosition,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _handleSingleTap,
                  onDoubleTapDown: (d) => _lastTapDownLocal = d.localPosition,
                  onDoubleTap: _handleDoubleTap,
                  onLongPressStart: _onLongPressStart,
                  onLongPressMoveUpdate: _onLongPressMoveUpdate,
                  onLongPressEnd: _onLongPressEnd,
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onScaleEnd: _onScaleEnd,
                  child: ClipRect(
                    child: Center(
                      child: Transform.translate(
                        offset: _translation,
                        child: Transform.scale(
                          scale: _scale,
                          child: _buildMediaContent(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.isVideo)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _forwardCtrl,
                    builder: (context, _) {
                      if (!_forwardCtrl.isAnimating) {
                        return const SizedBox.shrink();
                      }
                      return CustomPaint(
                        painter: _TgVideoForwardPainter(
                          progress: _forwardCtrl.value,
                          leftSide: _forwardLeftSide,
                          seconds: _forwardAccumSec,
                        ),
                      );
                    },
                  ),
                ),
              ),
            if (widget.isVideo)
              Positioned(
                top: pad.top + 64.0 * _actionBarCtrl.value + 12.0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: TgSeekSpeedPill(
                      shown: _longPressSpeedActive,
                      speed: _longPressSpeedValue,
                    ),
                  ),
                ),
              ),
            if (widget.isVideo && _videoReady && !_videoFailed)
              Center(
                child: AnimatedBuilder(
                  animation: _actionBarCtrl,
                  builder: (context, child) {
                    final showCenter = !_isPlaying || _actionBarCtrl.value > 0.01;
                    final alpha = !_isPlaying ? 1.0 : _actionBarCtrl.value;
                    if (!showCenter) return const SizedBox.shrink();
                    return IgnorePointer(
                      ignoring: alpha < 0.1,
                      child: Opacity(opacity: alpha, child: child),
                    );
                  },
                  child: GestureDetector(
                    onTap: _togglePlayPause,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: Color(0x66000000),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: TgPlayPauseIcon(
                        isPaused: !_isPlaying,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AnimatedBuilder(
                animation: _actionBarCtrl,
                builder: (context, child) {
                  final p = _actionBarCtrl.value;
                  return IgnorePointer(
                    ignoring: p < 0.05,
                    child: Opacity(
                      opacity: p,
                      child: Transform.translate(
                        offset: Offset(0, -24.0 * (1.0 - p)),
                        child: child,
                      ),
                    ),
                  );
                },
                child: BackdropGroup(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(8, pad.top + 5, 8, 5),
                    child: SizedBox(
                      height: 46,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          children: [
                            const NovaHeaderBackButton(
                              color: Color(0x88141417),
                              iconColor: Colors.white,
                            ),
                            const Spacer(),
                            NovaHeaderIconButton(
                              key: _moreButtonKey,
                              color: const Color(0x88141417),
                              onPressed: _openMoreMenu,
                              child: _saving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const TgMoreVertIcon(
                                      size: 22,
                                      color: Colors.white,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.isVideo && _videoReady && !_videoFailed)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedBuilder(
                  animation: _actionBarCtrl,
                  builder: (context, _) {
                    final p = _actionBarCtrl.value;
                    final transitionProgress = _isLooping ? (1.0 - p) : 0.0;
                    final barOpacity = _isLooping ? 1.0 : p;
                    final barOffsetY =
                        _isLooping ? 0.0 : (24.0 * (1.0 - p));

                    final timeStr = _showRemainingTime
                        ? '-${formatDurationSec((totalSec - posSec).clamp(0.0, totalSec))} / ${formatDurationSec(totalSec)}'
                        : '${formatDurationSec(posSec)} / ${formatDurationSec(totalSec)}';

                    return IgnorePointer(
                      ignoring: !_isLooping && p < 0.05,
                      child: Transform.translate(
                        offset: Offset(0, barOffsetY),
                        child: Opacity(
                          opacity: barOpacity,
                          child: Container(
                            padding: EdgeInsets.only(bottom: pad.bottom),
                            height: 48.0 + pad.bottom,
                            color: _isLooping
                                ? Color.fromARGB(
                                    (0x7F * p).round().clamp(0, 255),
                                    0,
                                    0,
                                    0,
                                  )
                                : const Color(0x7F000000),
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TgVideoPlayerSeekBar(
                                      progress: videoProgress,
                                      bufferedProgress: bufferedProgress,
                                      transitionProgress: transitionProgress,
                                      duration: vidDuration,
                                      onSeekStart: () {
                                        _hideActionBarTimer?.cancel();
                                        setState(() {
                                          _scrubbing = true;
                                          _scrubProgress = videoProgress;
                                        });
                                      },
                                      onSeekUpdate: (val) {
                                        setState(() => _scrubProgress = val);
                                      },
                                      onSeekEnd: (val) {
                                        final targetMs =
                                            (val * vidDuration.inMilliseconds)
                                                .round();
                                        _videoCtrl?.seekTo(
                                          Duration(milliseconds: targetMs),
                                        );
                                        setState(() => _scrubbing = false);
                                        _scheduleActionBarHide();
                                      },
                                    ),
                                  ),
                                  if (p > 0.05)
                                    Opacity(
                                      opacity: p,
                                      child: GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _showRemainingTime =
                                                !_showRemainingTime;
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                              left: 6, right: 6),
                                          child: Text(
                                            timeStr,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontFamily: 'Nunito',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (p > 0.05)
                                    Opacity(
                                      opacity: p,
                                      child: _TgBarIconButton(
                                        onPressed: _toggleOrientation,
                                        child: _TgFullscreenIcon(
                                          isFullscreen: _isLandscape,
                                          size: 22,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (_bulletinMessage != null)
              Positioned(
                left: 24,
                right: 24,
                bottom: bottomBarHeight + 24,
                child: IgnorePointer(
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        key: ValueKey(_bulletinMessage),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xF9222222),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _bulletinIsError
                                  ? const Icon(
                                      Icons.error_outline_rounded,
                                      color: Color(0xFFF87171),
                                      size: 20,
                                    )
                                  : const TgCheckIcon(
                                      size: 18,
                                      color: Color(0xFF4ADE80),
                                    ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  _bulletinMessage!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaContent() {
    if (widget.imageBytes != null) {
      Widget img = Image.memory(
        widget.imageBytes!,
        fit: BoxFit.contain,
        gaplessPlayback: true,
      );
      if (widget.heroTag != null && widget.heroTag!.isNotEmpty) {
        img = Hero(tag: widget.heroTag!, child: img);
      }
      return img;
    }

    if (_videoFailed) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'پخش این ویدیو در دستگاه پشتیبانی نمی‌شود',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 15),
          ),
        ),
      );
    }

    final ratio = (_videoReady &&
            _videoCtrl != null &&
            _videoCtrl!.value.aspectRatio > 0)
        ? _videoCtrl!.value.aspectRatio
        : (widget.aspectRatio != null && widget.aspectRatio! > 0
            ? widget.aspectRatio!
            : (16.0 / 9.0));

    final Widget videoWidget = (_videoReady && _videoCtrl != null)
        ? AspectRatio(
            aspectRatio: ratio,
            child: VideoPlayer(_videoCtrl!),
          )
        : AspectRatio(
            aspectRatio: ratio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.previewBytes != null)
                  Image.memory(
                    widget.previewBytes!,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  )
                else
                  const ColoredBox(color: Colors.black),
                const Center(
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                ),
              ],
            ),
          );

    if (widget.heroTag != null && widget.heroTag!.isNotEmpty) {
      return Hero(
        tag: widget.heroTag!,
        flightShuttleBuilder: (
          flightContext,
          animation,
          flightDirection,
          fromHeroContext,
          toHeroContext,
        ) {
          if (flightDirection == HeroFlightDirection.pop &&
              _videoReady &&
              _videoCtrl != null) {
            final vidW = _videoCtrl!.value.size.width > 0
                ? _videoCtrl!.value.size.width
                : ratio * 100.0;
            final vidH = _videoCtrl!.value.size.height > 0
                ? _videoCtrl!.value.size.height
                : 100.0;
            return AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                return ClipRRect(
                  borderRadius:
                      BorderRadius.circular(14.0 * (1.0 - animation.value)),
                  child: child,
                );
              },
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: vidW,
                  height: vidH,
                  child: VideoPlayer(_videoCtrl!),
                ),
              ),
            );
          }
          if (flightDirection == HeroFlightDirection.push) {
            return AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                return ClipRRect(
                  borderRadius:
                      BorderRadius.circular(14.0 * (1.0 - animation.value)),
                  child: child,
                );
              },
              child: fromHeroContext.widget,
            );
          }
          return toHeroContext.widget;
        },
        child: videoWidget,
      );
    }

    return videoWidget;
  }
}

class _TgFullscreenIcon extends StatelessWidget {
  final bool isFullscreen;
  final double size;
  final Color color;

  const _TgFullscreenIcon({
    required this.isFullscreen,
    this.size = 22,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgFullscreenIconPainter(
          isFullscreen: isFullscreen,
          color: color,
        ),
      ),
    );
  }
}

class _TgFullscreenIconPainter extends CustomPainter {
  final bool isFullscreen;
  final Color color;

  const _TgFullscreenIconPainter({
    required this.isFullscreen,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final path = Path();
    if (!isFullscreen) {
      path
        ..moveTo(4.0, 9.0)
        ..lineTo(4.0, 6.2)
        ..quadraticBezierTo(4.0, 4.0, 6.2, 4.0)
        ..lineTo(9.0, 4.0)
        ..moveTo(15.0, 4.0)
        ..lineTo(17.8, 4.0)
        ..quadraticBezierTo(20.0, 4.0, 20.0, 6.2)
        ..lineTo(20.0, 9.0)
        ..moveTo(20.0, 15.0)
        ..lineTo(20.0, 17.8)
        ..quadraticBezierTo(20.0, 20.0, 17.8, 20.0)
        ..lineTo(15.0, 20.0)
        ..moveTo(9.0, 20.0)
        ..lineTo(6.2, 20.0)
        ..quadraticBezierTo(4.0, 20.0, 4.0, 17.8)
        ..lineTo(4.0, 15.0);
    } else {
      path
        ..moveTo(9.0, 4.0)
        ..lineTo(9.0, 6.8)
        ..quadraticBezierTo(9.0, 9.0, 6.8, 9.0)
        ..lineTo(4.0, 9.0)
        ..moveTo(20.0, 9.0)
        ..lineTo(17.2, 9.0)
        ..quadraticBezierTo(15.0, 9.0, 15.0, 6.8)
        ..lineTo(15.0, 4.0)
        ..moveTo(15.0, 20.0)
        ..lineTo(15.0, 17.2)
        ..quadraticBezierTo(15.0, 15.0, 17.2, 15.0)
        ..lineTo(20.0, 15.0)
        ..moveTo(4.0, 15.0)
        ..lineTo(6.8, 15.0)
        ..quadraticBezierTo(9.0, 15.0, 9.0, 17.2)
        ..lineTo(9.0, 20.0);
    }
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgFullscreenIconPainter oldDelegate) =>
      oldDelegate.isFullscreen != isFullscreen || oldDelegate.color != color;
}

class _TgBarIconButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget child;

  const _TgBarIconButton({
    required this.onPressed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 48,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          splashColor: const Color(0x40FFFFFF),
          highlightColor: const Color(0x20FFFFFF),
          child: Center(child: child),
        ),
      ),
    );
  }
}
