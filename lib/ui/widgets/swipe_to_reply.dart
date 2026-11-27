import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'telegram_icons.dart';

class _LeftOnlyHorizontalDragRecognizer extends HorizontalDragGestureRecognizer {
  Offset? _startPos;

  _LeftOnlyHorizontalDragRecognizer({super.debugOwner});

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _startPos = event.position;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && _startPos != null) {
      final dx = event.position.dx - _startPos!.dx;
      final dy = event.position.dy - _startPos!.dy;
      if (dx > 6 && dx.abs() > dy.abs()) {
        resolve(GestureDisposition.rejected);
        return;
      }
    }
    super.handleEvent(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _startPos = null;
    super.didStopTrackingLastPointer(pointer);
  }
}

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
  static const double _maxOffset = 76.0;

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

    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: <Type, GestureRecognizerFactory>{
        _LeftOnlyHorizontalDragRecognizer:
            GestureRecognizerFactoryWithHandlers<_LeftOnlyHorizontalDragRecognizer>(
          () => _LeftOnlyHorizontalDragRecognizer(debugOwner: this),
          (_LeftOnlyHorizontalDragRecognizer instance) {
            instance
              ..onUpdate = _onDragUpdate
              ..onEnd = _onDragEnd
              ..onCancel = _onDragEnd;
          },
        ),
      },
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          if (_dragOffset.abs() > 2)
            Positioned(
              right: 12,
              child: Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.45 + progress * 0.55,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Color(0x55000000),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: TgReplyIcon(
                        size: 18,
                        color: Colors.white,
                      ),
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
