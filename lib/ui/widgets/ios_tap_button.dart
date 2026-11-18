import 'package:cupertino_ui/cupertino_ui.dart';

import '../../theme/app_theme.dart';

class IosTapButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Color? backgroundColor;
  final Color? pressedColor;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final BoxBorder? border;
  final bool disabled;

  const IosTapButton({
    super.key,
    required this.child,
    this.onPressed,
    this.onLongPress,
    this.backgroundColor,
    this.pressedColor,
    this.borderRadius,
    this.padding,
    this.border,
    this.disabled = false,
  });

  @override
  State<IosTapButton> createState() => _IosTapButtonState();
}

class _IosTapButtonState extends State<IosTapButton> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    final isInteractive = !widget.disabled && (widget.onPressed != null || widget.onLongPress != null);
    final baseBg = widget.backgroundColor ?? CupertinoColors.transparent;
    final activeBg = widget.pressedColor ??
        (baseBg == CupertinoColors.transparent
            ? AppPalette.bgTertiary(context).withValues(alpha: 0.45)
            : AppPalette.darken(baseBg, 0.09));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: isInteractive ? (_) => _setPressed(true) : null,
      onTapUp: isInteractive ? (_) => _setPressed(false) : null,
      onTapCancel: isInteractive ? () => _setPressed(false) : null,
      onTap: isInteractive ? widget.onPressed : null,
      onLongPress: isInteractive ? widget.onLongPress : null,
      child: AnimatedScale(
        scale: (_pressed && isInteractive) ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          padding: widget.padding,
          decoration: BoxDecoration(
            color: (_pressed && isInteractive) ? activeBg : baseBg,
            borderRadius: widget.borderRadius ?? BorderRadius.circular(14),
            border: widget.border,
          ),
          child: Opacity(
            opacity: widget.disabled ? 0.55 : 1.0,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
