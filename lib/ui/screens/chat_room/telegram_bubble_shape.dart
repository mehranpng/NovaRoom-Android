import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../utils/persian_format.dart';

enum BubbleGroupPosition { single, first, middle, last }

BubbleGroupPosition computeGroupPosition(List<ChatMessage> messages, int index) {
  final msg = messages[index];
  if (msg.systemType != null && msg.systemType!.isNotEmpty) {
    return BubbleGroupPosition.single;
  }

  bool sameGroup(ChatMessage a, ChatMessage b) {
    if (a.systemType != null && a.systemType!.isNotEmpty) return false;
    if (b.systemType != null && b.systemType!.isNotEmpty) return false;
    if (a.senderId != b.senderId) return false;
    if (!isSameJalaliDay(a.timestamp, b.timestamp)) return false;
    return (a.timestamp - b.timestamp).abs() <= 300000;
  }

  final hasPrev = index > 0 && sameGroup(messages[index - 1], msg);
  final hasNext = index + 1 < messages.length && sameGroup(msg, messages[index + 1]);

  if (!hasPrev && !hasNext) return BubbleGroupPosition.single;
  if (!hasPrev && hasNext) return BubbleGroupPosition.first;
  if (hasPrev && hasNext) return BubbleGroupPosition.middle;
  return BubbleGroupPosition.last;
}

BorderRadius buildTelegramMediaBorderRadius({
  required bool isMe,
  required BubbleGroupPosition position,
  required double radius,
}) {
  final rad = radius.clamp(8.0, 20.0);
  final near = math.min(5.0, rad);
  if (isMe) {
    final tr = (position == BubbleGroupPosition.middle || position == BubbleGroupPosition.last) ? near : rad;
    final br = (position == BubbleGroupPosition.first || position == BubbleGroupPosition.middle) ? near : rad;
    return BorderRadius.only(
      topLeft: Radius.circular(rad),
      bottomLeft: Radius.circular(rad),
      topRight: Radius.circular(tr),
      bottomRight: Radius.circular(br),
    );
  }
  final tl = (position == BubbleGroupPosition.middle || position == BubbleGroupPosition.last) ? near : rad;
  final bl = (position == BubbleGroupPosition.first || position == BubbleGroupPosition.middle) ? near : rad;
  return BorderRadius.only(
    topLeft: Radius.circular(tl),
    bottomLeft: Radius.circular(bl),
    topRight: Radius.circular(rad),
    bottomRight: Radius.circular(rad),
  );
}

Path buildTelegramBubblePath({
  required Size size,
  required bool isMe,
  required BubbleGroupPosition position,
  required double radius,
  required bool hasTail,
}) {
  final w = size.width;
  final h = size.height;
  final rad = math.min(radius.clamp(6.0, 22.0), math.max(6.0, (h - 2.0) / 2.0));
  final nearRad = math.min(5.0, rad);
  final drawTail = hasTail && (position == BubbleGroupPosition.single || position == BubbleGroupPosition.last);
  const double tailW = 6.0;

  if (!drawTail) {
    final tl = isMe
        ? rad
        : (position == BubbleGroupPosition.middle || position == BubbleGroupPosition.last ? nearRad : rad);
    final bl = isMe
        ? rad
        : (position == BubbleGroupPosition.first || position == BubbleGroupPosition.middle ? nearRad : rad);
    final tr = isMe
        ? (position == BubbleGroupPosition.middle || position == BubbleGroupPosition.last ? nearRad : rad)
        : rad;
    final br = isMe
        ? (position == BubbleGroupPosition.first || position == BubbleGroupPosition.middle ? nearRad : rad)
        : rad;

    final bodyLeft = isMe ? 0.0 : tailW;
    final bodyRight = isMe ? w - tailW : w;
    final rrect = RRect.fromRectAndCorners(
      Rect.fromLTRB(bodyLeft, 0, bodyRight, h),
      topLeft: Radius.circular(tl),
      topRight: Radius.circular(tr),
      bottomLeft: Radius.circular(bl),
      bottomRight: Radius.circular(br),
    );
    return Path()..addRRect(rrect);
  }

  final path = Path();
  if (isMe) {
    final bodyRight = w - tailW;
    final tr = position == BubbleGroupPosition.last ? nearRad : rad;
    final tl = rad;
    final bl = rad;

    path.moveTo(tl, 0);
    path.lineTo(bodyRight - tr, 0);
    path.arcToPoint(
      Offset(bodyRight, tr),
      radius: Radius.circular(tr),
      clockwise: true,
    );
    path.lineTo(bodyRight, math.max(tr, h - 12.0));
    path.cubicTo(
      bodyRight,
      h - 4.5,
      bodyRight + 2.0,
      h - 1.4,
      w - 0.4,
      h - 0.6,
    );
    path.quadraticBezierTo(w + 0.2, h, w - 1.4, h);
    path.lineTo(bl, h);
    path.arcToPoint(
      Offset(0, h - bl),
      radius: Radius.circular(bl),
      clockwise: true,
    );
    path.lineTo(0, tl);
    path.arcToPoint(
      Offset(tl, 0),
      radius: Radius.circular(tl),
      clockwise: true,
    );
    path.close();
  } else {
    final bodyLeft = tailW;
    final tl = position == BubbleGroupPosition.last ? nearRad : rad;
    final tr = rad;
    final br = rad;

    path.moveTo(bodyLeft + tl, 0);
    path.lineTo(w - tr, 0);
    path.arcToPoint(
      Offset(w, tr),
      radius: Radius.circular(tr),
      clockwise: true,
    );
    path.lineTo(w, h - br);
    path.arcToPoint(
      Offset(w - br, h),
      radius: Radius.circular(br),
      clockwise: true,
    );
    path.lineTo(1.4, h);
    path.quadraticBezierTo(-0.2, h, 0.4, h - 0.6);
    path.cubicTo(
      bodyLeft - 2.0,
      h - 1.4,
      bodyLeft,
      h - 4.5,
      bodyLeft,
      math.max(tl, h - 12.0),
    );
    path.lineTo(bodyLeft, tl);
    path.arcToPoint(
      Offset(bodyLeft + tl, 0),
      radius: Radius.circular(tl),
      clockwise: true,
    );
    path.close();
  }
  return path;
}

class TelegramBubble extends StatelessWidget {
  final bool isMe;
  final BubbleGroupPosition position;
  final double radius;
  final bool hasTail;
  final Color color;
  final Gradient? gradient;
  final Color shadowColor;
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const TelegramBubble({
    super.key,
    required this.isMe,
    required this.position,
    required this.radius,
    required this.hasTail,
    required this.color,
    this.gradient,
    required this.shadowColor,
    required this.child,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final clipper = _TelegramBubbleClipper(
      isMe: isMe,
      position: position,
      radius: radius,
      hasTail: hasTail,
    );

    return CustomPaint(
      painter: _TelegramBubblePainter(
        isMe: isMe,
        position: position,
        radius: radius,
        hasTail: hasTail,
        color: color,
        gradient: gradient,
        shadowColor: shadowColor,
      ),
      child: ClipPath(
        clipper: clipper,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(
              padding: EdgeInsets.only(
                left: isMe ? 0.0 : 6.0,
                right: isMe ? 6.0 : 0.0,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _TelegramBubbleClipper extends CustomClipper<Path> {
  final bool isMe;
  final BubbleGroupPosition position;
  final double radius;
  final bool hasTail;

  const _TelegramBubbleClipper({
    required this.isMe,
    required this.position,
    required this.radius,
    required this.hasTail,
  });

  @override
  Path getClip(Size size) {
    return buildTelegramBubblePath(
      size: size,
      isMe: isMe,
      position: position,
      radius: radius,
      hasTail: hasTail,
    );
  }

  @override
  bool shouldReclip(covariant _TelegramBubbleClipper old) =>
      old.isMe != isMe ||
      old.position != position ||
      old.radius != radius ||
      old.hasTail != hasTail;
}

class _TelegramBubblePainter extends CustomPainter {
  final bool isMe;
  final BubbleGroupPosition position;
  final double radius;
  final bool hasTail;
  final Color color;
  final Gradient? gradient;
  final Color shadowColor;

  const _TelegramBubblePainter({
    required this.isMe,
    required this.position,
    required this.radius,
    required this.hasTail,
    required this.color,
    this.gradient,
    required this.shadowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildTelegramBubblePath(
      size: size,
      isMe: isMe,
      position: position,
      radius: radius,
      hasTail: hasTail,
    );
    canvas.drawPath(
      path.shift(const Offset(0, 1.0)),
      Paint()
        ..color = shadowColor
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    if (gradient != null) {
      fillPaint.shader = gradient!.createShader(Offset.zero & size);
    } else {
      fillPaint.color = color;
    }
    canvas.drawPath(path, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _TelegramBubblePainter old) =>
      old.isMe != isMe ||
      old.position != position ||
      old.radius != radius ||
      old.hasTail != hasTail ||
      old.color != color ||
      old.gradient != gradient ||
      old.shadowColor != shadowColor;
}
