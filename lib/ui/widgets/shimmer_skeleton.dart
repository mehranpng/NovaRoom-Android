import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

class _SlidingGradientTransform extends GradientTransform {
  final double slidePercent;

  const _SlidingGradientTransform(this.slidePercent);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * slidePercent, 0.0, 0.0);
  }
}

class _ShimmerWave extends StatefulWidget {
  final Widget child;

  const _ShimmerWave({required this.child});

  @override
  State<_ShimmerWave> createState() => _ShimmerWaveState();
}

class _ShimmerWaveState extends State<_ShimmerWave> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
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
    final base = nova.isDark
        ? Colors.white.withValues(alpha: 0.065)
        : Colors.black.withValues(alpha: 0.055);
    final highlight = nova.isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.115);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final slide = -1.35 + (_controller.value * 2.7);
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: const Alignment(-1.0, -0.2),
              end: const Alignment(1.0, 0.2),
              colors: [base, highlight, base],
              stops: const [0.15, 0.5, 0.85],
              transform: _SlidingGradientTransform(slide),
            ).createShader(bounds),
            child: child,
          );
        },
      ),
    );
  }
}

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
      duration: const Duration(milliseconds: 1450),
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
    final base = nova.isDark
        ? Colors.white.withValues(alpha: 0.065)
        : Colors.black.withValues(alpha: 0.055);
    final highlight = nova.isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.115);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final slide = -1.35 + (_controller.value * 2.7);
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              gradient: LinearGradient(
                begin: const Alignment(-1.0, -0.2),
                end: const Alignment(1.0, 0.2),
                colors: [base, highlight, base],
                stops: const [0.15, 0.5, 0.85],
                transform: _SlidingGradientTransform(slide),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ChatListSkeleton extends StatelessWidget {
  final int count;
  final double topPadding;

  const ChatListSkeleton({super.key, this.count = 8, this.topPadding = 64});

  static const _titleWidths = [128.0, 96.0, 152.0, 112.0, 140.0, 104.0];
  static const _subWidths = [194.0, 148.0, 216.0, 168.0, 182.0, 156.0];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: _ShimmerWave(
        child: ListView.builder(
          padding: EdgeInsets.only(top: topPadding, bottom: 108),
          physics: const NeverScrollableScrollPhysics(),
          itemExtent: 72.0,
          itemCount: count,
          itemBuilder: (context, index) {
            final titleW = _titleWidths[index % _titleWidths.length];
            final subW = _subWidths[index % _subWidths.length];
            final showBadge = index == 0 || index == 3;
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      color: Colors.white,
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
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                            Container(
                              width: 36,
                              height: 11,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(5.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Container(
                                width: subW,
                                height: 11.5,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                            if (showBadge) ...[
                              const SizedBox(width: 10),
                              Container(
                                width: 21,
                                height: 21,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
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

  static const _widths = [184.0, 232.0, 138.0, 212.0, 164.0, 224.0, 152.0, 196.0];
  static const _heights = [52.0, 40.0, 38.0, 58.0, 40.0, 42.0, 38.0, 50.0];

  @override
  Widget build(BuildContext context) {
    return _ShimmerWave(
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 108, 12, 96),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _widths.length,
        itemBuilder: (context, index) {
          final isMine = index.isEven;
          final radius = BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMine ? 18 : 6),
            bottomRight: Radius.circular(isMine ? 6 : 18),
          );
          return Align(
            alignment: isMine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Container(
                width: _widths[index],
                height: _heights[index],
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: radius,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
