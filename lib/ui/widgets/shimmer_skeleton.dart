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

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final base = nova.bgTertiary;
    final highlight = nova.isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.72);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = _controller.value * 2.0 - 0.5;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            gradient: LinearGradient(
              begin: Alignment(slide - 0.5, 0),
              end: Alignment(slide + 0.5, 0),
              colors: [base, highlight, base],
            ),
          ),
        );
      },
    );
  }
}

class ChatListSkeleton extends StatelessWidget {
  final int count;
  final double topPadding;

  const ChatListSkeleton({super.key, this.count = 8, this.topPadding = 64});

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ListView.separated(
        padding: EdgeInsets.only(top: topPadding, bottom: 108),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (context, _) => Divider(
          height: 0.6,
          thickness: 0.6,
          indent: 78,
          color: nova.borderPrimary,
        ),
        itemBuilder: (context, index) {
          final titleW = (index % 3 == 0 ? 150.0 : (index % 2 == 0 ? 118.0 : 172.0));
          final subW = (index % 2 == 0 ? 200.0 : 155.0);
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
            child: Row(
              children: [
                const ShimmerBox(
                  width: 54,
                  height: 54,
                  borderRadius: BorderRadius.all(Radius.circular(27)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ShimmerBox(width: titleW, height: 14),
                          const ShimmerBox(width: 36, height: 11),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ShimmerBox(width: subW, height: 12),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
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
