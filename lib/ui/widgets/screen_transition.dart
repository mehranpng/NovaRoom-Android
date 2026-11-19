import 'package:material_ui/material_ui.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.notifier!;
  }

  static AppState read(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<AppScope>();
    final scope = element?.widget as AppScope?;
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.notifier!;
  }
}

class ScreenTransitionWrapper extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const ScreenTransitionWrapper({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
  });

  @override
  State<ScreenTransitionWrapper> createState() => _ScreenTransitionWrapperState();
}

class _ScreenTransitionWrapperState extends State<ScreenTransitionWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(parent: _controller, curve: MotionCurves.easeOutQuint);
    _opacity = curved;
    _offset = Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero).animate(curved);
    _scale = Tween<double>(begin: 0.985, end: 1.0).animate(curved);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visualEffects = AppPalette.of(context).visualEffects;
    if (!visualEffects) return widget.child;

    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: ScaleTransition(
          scale: _scale,
          child: widget.child,
        ),
      ),
    );
  }
}

PageRoute<T> novaPageRoute<T>({
  required WidgetBuilder builder,
  bool fromBottom = false,
  bool visualEffects = true,
}) {
  if (!visualEffects) {
    return MaterialPageRoute<T>(builder: builder);
  }
  return PageRouteBuilder<T>(
    transitionDuration: MotionCurves.screenDuration,
    reverseTransitionDuration: const Duration(milliseconds: 230),
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final primary = CurvedAnimation(
        parent: animation,
        curve: MotionCurves.easeOutQuint,
        reverseCurve: Curves.easeInCubic,
      );
      if (fromBottom) {
        return FadeTransition(
          opacity: primary,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(primary),
            child: child,
          ),
        );
      }
      final isRtl = Directionality.of(context) == TextDirection.rtl;
      final beginDx = isRtl ? -0.14 : 0.14;
      final exitDx = isRtl ? 0.05 : -0.05;
      final secondary = CurvedAnimation(
        parent: secondaryAnimation,
        curve: MotionCurves.easeOutQuint,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: Offset(exitDx, 0),
        ).animate(secondary),
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(
              parent: animation,
              curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
            ),
          ),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(beginDx, 0),
              end: Offset.zero,
            ).animate(primary),
            child: child,
          ),
        ),
      );
    },
  );
}
