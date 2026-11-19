import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

class ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius borderRadius;

  const ShimmerBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.42, end: 0.92).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final fill = nova.isDark
        ? Colors.white.withValues(alpha: 0.075)
        : Colors.black.withValues(alpha: 0.055);

    return FadeTransition(
      opacity: _opacity,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: widget.borderRadius,
        ),
      ),
    );
  }
}

class ChatListSkeleton extends StatefulWidget {
  final int count;
  final double topPadding;

  const ChatListSkeleton({super.key, this.count = 8, this.topPadding = 64});

  @override
  State<ChatListSkeleton> createState() => _ChatListSkeletonState();
}

class _ChatListSkeletonState extends State<ChatListSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  static const _titleWidths = [132.0, 98.0, 154.0, 114.0];
  static const _subWidths = [188.0, 146.0, 212.0, 166.0];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.42, end: 0.92).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final fill = nova.isDark
        ? Colors.white.withValues(alpha: 0.075)
        : Colors.black.withValues(alpha: 0.055);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: FadeTransition(
        opacity: _opacity,
        child: ListView.builder(
          padding: EdgeInsets.only(top: widget.topPadding, bottom: 108),
          physics: const NeverScrollableScrollPhysics(),
          itemExtent: 72.0,
          itemCount: widget.count,
          itemBuilder: (context, index) {
            final titleW = _titleWidths[index % _titleWidths.length];
            final subW = _subWidths[index % _subWidths.length];
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: fill,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: titleW,
                              height: 13,
                              decoration: BoxDecoration(
                                color: fill,
                                borderRadius: BorderRadius.circular(6.5),
                              ),
                            ),
                            Container(
                              width: 34,
                              height: 10,
                              decoration: BoxDecoration(
                                color: fill,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: subW,
                          height: 11,
                          decoration: BoxDecoration(
                            color: fill,
                            borderRadius: BorderRadius.circular(5.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class ChatMessagesSkeleton extends StatelessWidget {
  const ChatMessagesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final widths = [180.0, 230.0, 140.0, 210.0, 165.0, 220.0, 150.0];
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 108, 14, 96),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: widths.length,
      itemBuilder: (context, index) {
        final isMine = index.isEven;
        return Align(
          alignment: isMine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: ShimmerBox(
              width: widths[index],
              height: index % 3 == 0 ? 54 : 38,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
            ),
          ),
        );
      },
    );
  }
}
