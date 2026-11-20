import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'nova_icons.dart';
import 'nova_tap_button.dart';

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

class ScreenTransitionWrapper extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const ScreenTransitionWrapper({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
  });

  @override
  Widget build(BuildContext context) => child;
}

PageRoute<T> novaPageRoute<T>({
  required WidgetBuilder builder,
  bool fromBottom = false,
  bool visualEffects = true,
}) {
  return _NovaTelegramPageRoute<T>(
    builder: builder,
    fromBottom: fromBottom,
    visualEffects: visualEffects,
  );
}

class _NovaTelegramPageRoute<T> extends PageRoute<T> {
  final WidgetBuilder builder;
  final bool fromBottom;
  final bool visualEffects;
  CurvedAnimation? _primaryAnim;
  CurvedAnimation? _secondaryAnim;

  _NovaTelegramPageRoute({
    required this.builder,
    required this.fromBottom,
    required this.visualEffects,
  });

  @override
  void dispose() {
    _primaryAnim?.dispose();
    _primaryAnim = null;
    _secondaryAnim?.dispose();
    _secondaryAnim = null;
    super.dispose();
  }

  @override
  bool get opaque => true;

  @override
  bool get barrierDismissible => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  AnimationController? get routeController => controller;

  @override
  Duration get transitionDuration =>
      visualEffects ? const Duration(milliseconds: 280) : Duration.zero;

  @override
  Duration get reverseTransitionDuration =>
      visualEffects ? const Duration(milliseconds: 250) : Duration.zero;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return builder(context);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!visualEffects) {
      return child;
    }

    final linear = navigator?.userGestureInProgress ?? false;
    final primaryCurve = linear ? Curves.linear : MotionCurves.easeOutQuint;
    final reversePrimaryCurve = linear ? Curves.linear : Curves.easeOutCubic;
    final primary = _primaryAnim ??= CurvedAnimation(
      parent: animation,
      curve: primaryCurve,
      reverseCurve: reversePrimaryCurve,
    );
    primary.curve = primaryCurve;
    primary.reverseCurve = reversePrimaryCurve;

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

    final secondary = _secondaryAnim ??= CurvedAnimation(
      parent: secondaryAnimation,
      curve: primaryCurve,
      reverseCurve: reversePrimaryCurve,
    );
    secondary.curve = primaryCurve;
    secondary.reverseCurve = reversePrimaryCurve;

    final shadowedChild = DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: (0.22 * primary.value).clamp(0.0, 1.0)),
            blurRadius: 24,
            offset: const Offset(-6, 0),
          ),
        ],
      ),
      child: child,
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-0.25, 0),
      ).animate(secondary),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          _TelegramSwipeBackWrapper(
            route: this,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1.0, 0),
                end: Offset.zero,
              ).animate(primary),
              child: shadowedChild,
            ),
          ),
          if (secondaryAnimation.value > 0)
            IgnorePointer(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.18 * secondary.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _TelegramSwipeBackWrapper extends StatefulWidget {
  final _NovaTelegramPageRoute<dynamic> route;
  final Widget child;

  const _TelegramSwipeBackWrapper({
    required this.route,
    required this.child,
  });

  @override
  State<_TelegramSwipeBackWrapper> createState() => _TelegramSwipeBackWrapperState();
}

class _TelegramSwipeBackWrapperState extends State<_TelegramSwipeBackWrapper> {
  bool _dragging = false;
  bool _gestureStarted = false;
  AnimationController? _watchedCtrl;
  NavigatorState? _activeNavigator;

  @override
  void dispose() {
    _detachStatusListener();
    _stopUserGesture();
    super.dispose();
  }

  void _attachStatusListener(AnimationController ctrl) {
    if (_watchedCtrl == ctrl) return;
    _detachStatusListener();
    _watchedCtrl = ctrl;
    ctrl.addStatusListener(_onRouteAnimationStatus);
  }

  void _detachStatusListener() {
    _watchedCtrl?.removeStatusListener(_onRouteAnimationStatus);
    _watchedCtrl = null;
  }

  void _onRouteAnimationStatus(AnimationStatus status) {
    if (!_dragging &&
        (status == AnimationStatus.dismissed || status == AnimationStatus.completed)) {
      _detachStatusListener();
      _stopUserGesture();
    }
  }

  void _stopUserGesture() {
    if (!_gestureStarted) return;
    _gestureStarted = false;
    _activeNavigator?.didStopUserGesture();
    _activeNavigator = null;
  }

  void _startIfNeeded() {
    final nav = widget.route.navigator;
    if (nav == null || !widget.route.isCurrent || !nav.canPop()) return;
    if (_gestureStarted) {
      widget.route.routeController?.stop();
      _dragging = true;
      return;
    }
    _gestureStarted = true;
    _dragging = true;
    _activeNavigator = nav;
    nav.didStartUserGesture();
  }

  void _onDragStart(DragStartDetails details) {
    _dragging = false;
    if (_gestureStarted && widget.route.isCurrent) {
      widget.route.routeController?.stop();
      _dragging = true;
    }
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0.0;
    if (!_dragging) {
      if (delta <= 0.5) return;
      _startIfNeeded();
    }
    if (!_dragging) return;
    final ctrl = widget.route.routeController;
    if (ctrl == null) return;
    final width = math.max(1.0, MediaQuery.sizeOf(context).width);
    ctrl.value = (ctrl.value - delta / width).clamp(0.0, 1.0);
  }

  void _finishDrag(double velocity) {
    if (!_dragging) return;
    final nav = widget.route.navigator;
    final ctrl = widget.route.routeController;
    _dragging = false;
    if (nav == null || ctrl == null) {
      _detachStatusListener();
      _stopUserGesture();
      return;
    }

    final shouldPop = velocity.abs() >= 360.0
        ? velocity > 0
        : ctrl.value < 0.6;
    _attachStatusListener(ctrl);
    if (shouldPop) {
      nav.pop();
      if (ctrl.isAnimating) {
        final remainingMs = (ctrl.value * 240).round().clamp(80, 240);
        ctrl.animateBack(
          0.0,
          duration: Duration(milliseconds: remainingMs),
          curve: Curves.easeOutCubic,
        );
      }
      if (ctrl.status == AnimationStatus.dismissed) {
        _detachStatusListener();
        _stopUserGesture();
      }
    } else {
      ctrl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
      if (ctrl.status == AnimationStatus.completed) {
        _detachStatusListener();
        _stopUserGesture();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: _onDragStart,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: (details) => _finishDrag(details.primaryVelocity ?? 0.0),
      onHorizontalDragCancel: () => _finishDrag(0.0),
      child: widget.child,
    );
  }
}

class NovaTitlePill extends StatelessWidget {
  final String title;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const NovaTitlePill({
    super.key,
    required this.title,
    this.fontSize = 15.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    return GlassSurface(
      borderRadius: BorderRadius.circular(999),
      padding: padding,
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: nova.textPrimary,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class NovaSubpageHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  const NovaSubpageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    return Row(
      children: [
        trailing ?? const SizedBox(width: 44),
        const SizedBox(width: 10),
        Expanded(
          child: Center(
            child: NovaTitlePill(title: title),
          ),
        ),
        const SizedBox(width: 10),
        GlassSurface(
          borderRadius: BorderRadius.circular(999),
          child: NovaTapButton(
            onPressed: onBack ?? () => Navigator.of(context).pop(),
            padding: const EdgeInsets.all(10),
            borderRadius: BorderRadius.circular(999),
            child: Icon(Icons.chevron_right_rounded, color: nova.textPrimary, size: 22),
          ),
        ),
      ],
    );
  }
}
