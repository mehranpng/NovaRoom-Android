import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

class SwipeToReply extends StatefulWidget {
  final Widget child;
  final VoidCallback? onReply;
  final bool enabled;

  const SwipeToReply({
    super.key,
    required this.child,
    this.onReply,
    this.enabled = true,
  });

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply> with SingleTickerProviderStateMixin {
  static const double _triggerOffset = 58.0;
  static const double _maxOffset = 78.0;

  late final AnimationController _resetController;
  Animation<double>? _resetAnim;
  double _dragOffset = 0.0;
  bool _triggered = false;

  @override
  void initState() {
    super.initState();
    _resetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        if (_resetAnim != null) {
          setState(() => _dragOffset = _resetAnim!.value);
        }
      });
  }

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!widget.enabled || widget.onReply == null) return;
    final next = (_dragOffset + details.delta.dx).clamp(-_maxOffset, 0.0);
    if (!_triggered && next.abs() >= _triggerOffset) {
      _triggered = true;
      HapticFeedback.selectionClick();
    } else if (_triggered && next.abs() < _triggerOffset) {
      _triggered = false;
    }
    setState(() => _dragOffset = next);
  }

  void _onDragEnd([DragEndDetails? _]) {
    if (_triggered) {
      widget.onReply?.call();
    }
    _triggered = false;
    if (_dragOffset == 0) return;
    _resetAnim = Tween<double>(begin: _dragOffset, end: 0.0).animate(
      CurvedAnimation(parent: _resetController, curve: MotionCurves.easeOutBack),
    );
    _resetController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || widget.onReply == null) {
      return widget.child;
    }
    final progress = (_dragOffset.abs() / _triggerOffset).clamp(0.0, 1.0);
    final nova = AppPalette.of(context);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      onHorizontalDragCancel: () => _onDragEnd(),
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          if (_dragOffset.abs() > 2)
            Positioned(
              right: 12,
              child: Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.5 + progress * 0.5,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: nova.accent.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.reply_rounded,
                      size: 18,
                      color: nova.accent,
                    ),
                  ),
                ),
              ),
            ),
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
