import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

class NovaTapButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final BorderRadius? borderRadius;
  final double minScale;
  final bool haptic;
  final Color? splashColor;

  const NovaTapButton({
    super.key,
    required this.child,
    this.onPressed,
    this.onLongPress,
    this.padding,
    this.color,
    this.borderRadius,
    this.minScale = 0.94,
    this.haptic = false,
    this.splashColor,
  });

  @override
  State<NovaTapButton> createState() => _NovaTapButtonState();
}

class _NovaTapButtonState extends State<NovaTapButton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 300),
    );
    _scale = Tween<double>(begin: 1.0, end: widget.minScale).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInBack,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDown() {
    if (widget.onPressed == null && widget.onLongPress == null) return;
    _controller.forward();
  }

  void _onUp() {
    if (_controller.isAnimating || _controller.value > 0) {
      _controller.reverse();
    }
  }

  (Color, Color) _resolveRippleColors(NovaColors nova) {
    if (widget.splashColor != null) {
      return (
        widget.splashColor!.withValues(alpha: 0.22),
        widget.splashColor!.withValues(alpha: 0.10),
      );
    }
    final bg = widget.color;
    if (bg != null && bg.a > 0.01) {
      if (bg.a >= 0.85) {
        if (ThemeData.estimateBrightnessForColor(bg) == Brightness.dark) {
          return (
            Colors.white.withValues(alpha: 0.24),
            Colors.white.withValues(alpha: 0.12),
          );
        }
        return (
          nova.textPrimary.withValues(alpha: 0.10),
          nova.textPrimary.withValues(alpha: 0.05),
        );
      }
      return (
        bg.withValues(alpha: 0.28),
        bg.withValues(alpha: 0.14),
      );
    }
    return (
      nova.textPrimary.withValues(alpha: nova.isDark ? 0.14 : 0.08),
      nova.textPrimary.withValues(alpha: nova.isDark ? 0.07 : 0.04),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(999);
    final enabled = widget.onPressed != null || widget.onLongPress != null;
    final nova = AppPalette.of(context);
    final (splash, highlight) = _resolveRippleColors(nova);

    Widget content = widget.child;
    if (widget.padding != null) {
      content = Padding(padding: widget.padding!, child: content);
    }

    return AnimatedOpacity(
      duration: MotionCurves.fast,
      opacity: enabled ? 1.0 : 0.45,
      child: ScaleTransition(
        scale: _scale,
        child: Material(
          color: widget.color ?? Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: radius,
            splashColor: splash,
            highlightColor: highlight,
            onHighlightChanged: (pressed) {
              if (pressed) {
                _onDown();
              } else {
                _onUp();
              }
            },
            onTap: widget.onPressed == null
                ? null
                : () {
                    if (widget.haptic) {
                      HapticFeedback.selectionClick();
                    }
                    widget.onPressed?.call();
                  },
            onLongPress: widget.onLongPress == null
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    widget.onLongPress?.call();
                  },
            child: content,
          ),
        ),
      ),
    );
  }
}
