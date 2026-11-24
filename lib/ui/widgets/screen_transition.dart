import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' hide Image;
import 'dart:ui' as ui show Image;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'edge_blur.dart';
import 'nova_tap_button.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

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
            color: Colors.black.withValues(
              alpha: (0.22 * primary.value).clamp(0.0, 1.0),
            ),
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

  const _TelegramSwipeBackWrapper({required this.route, required this.child});

  @override
  State<_TelegramSwipeBackWrapper> createState() =>
      _TelegramSwipeBackWrapperState();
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
        (status == AnimationStatus.dismissed ||
            status == AnimationStatus.completed)) {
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

    final shouldPop = velocity.abs() >= 360.0 ? velocity > 0 : ctrl.value < 0.6;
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
      onHorizontalDragEnd: (details) =>
          _finishDrag(details.primaryVelocity ?? 0.0),
      onHorizontalDragCancel: () => _finishDrag(0.0),
      child: widget.child,
    );
  }
}

class TelegramHeaderGlassBox extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final Color? color;
  final double? width;
  final double? height;

  const TelegramHeaderGlassBox({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.color,
    this.width,
    this.height,
  });

  static final ImageFilter _glassBlur = ImageFilter.blur(
    sigmaX: 14,
    sigmaY: 14,
    tileMode: TileMode.clamp,
  );

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final backdropKey = BackdropGroup.of(context)?.backdropKey;
    final fillColor =
        color ??
        (nova.blurEffect
            ? Color.alphaBlend(
                nova.bgSecondary.withValues(alpha: nova.isDark ? 0.80 : 0.84),
                nova.bgPrimary.withValues(alpha: 0.55),
              )
            : nova.bgSecondary);
    final isTranslucent = color == null || color!.a < 0.95;
    final borderColor = color == null
        ? (nova.isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.black.withValues(alpha: 0.07))
        : (color!.a < 0.95
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.transparent);

    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 0.65),
      ),
      child: child,
    );

    final content = (nova.blurEffect && isTranslucent)
        ? ClipRRect(
            borderRadius: borderRadius,
            child: BackdropFilter(
              filter: _glassBlur,
              backdropGroupKey: backdropKey,
              child: box,
            ),
          )
        : ClipRRect(borderRadius: borderRadius, child: box);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: nova.isDark ? 0.24 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 2.5),
          ),
        ],
      ),
      child: content,
    );
  }
}

class NovaHeaderIconButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final Color? color;

  const NovaHeaderIconButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return TelegramHeaderGlassBox(
      width: 44,
      height: 44,
      color: color,
      child: NovaTapButton(
        onPressed: onPressed,
        borderRadius: BorderRadius.circular(999),
        minScale: 0.92,
        child: Center(child: child),
      ),
    );
  }
}

class NovaHeaderPillButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;

  const NovaHeaderPillButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    return TelegramHeaderGlassBox(
      height: 44,
      color: color,
      child: NovaTapButton(
        onPressed: onPressed,
        padding: padding,
        borderRadius: BorderRadius.circular(999),
        minScale: 0.94,
        child: Center(child: child),
      ),
    );
  }
}

class TelegramTopScrollFade extends StatelessWidget {
  final double progress;
  final double height;
  final double fadeExtent;

  const TelegramTopScrollFade({
    super.key,
    required this.progress,
    required this.height,
    this.fadeExtent = 48.0,
  });

  @override
  Widget build(BuildContext context) {
    final factor = progress.clamp(0.0, 1.0);
    if (factor <= 0.001) return const SizedBox.shrink();
    final nova = AppPalette.of(context);
    final gradientTop = nova.bgPrimary.withValues(
      alpha: (nova.blurEffect ? 0.62 : 0.92) * factor,
    );
    final gradientOverlay = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.55, 1.0],
          colors: [
            gradientTop,
            gradientTop.withValues(alpha: gradientTop.a * 0.32),
            gradientTop.withValues(alpha: 0),
          ],
        ),
      ),
    );

    return IgnorePointer(
      child: SizedBox(
        height: height + 8.0,
        width: double.infinity,
        child: nova.blurEffect
            ? Stack(
                fit: StackFit.expand,
                children: [
                  EdgeBlur(
                    edge: BlurEdge.top,
                    sigma: 8.5 * factor,
                    fadeExtent: fadeExtent,
                    curve: Curves.easeIn,
                  ),
                  EdgeBlur(
                    edge: BlurEdge.top,
                    sigma: 10.5 * factor,
                    fadeExtent: fadeExtent,
                    curve: Curves.easeIn,
                  ),
                  gradientOverlay,
                ],
              )
            : gradientOverlay,
      ),
    );
  }
}

class NovaSubpageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;
  final double scrollProgress;
  final ValueListenable<double>? scrollProgressListenable;
  final bool showBack;
  final double extraTopOffset;

  const NovaSubpageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
    this.scrollProgress = 0.0,
    this.scrollProgressListenable,
    this.showBack = true,
    this.extraTopOffset = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final topPad = MediaQuery.paddingOf(context).top + extraTopOffset;
    final fadeHeight = topPad + 48;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: scrollProgressListenable != null
              ? ValueListenableBuilder<double>(
                  valueListenable: scrollProgressListenable!,
                  builder: (context, progress, _) => TelegramTopScrollFade(
                    progress: progress,
                    height: fadeHeight,
                  ),
                )
              : TelegramTopScrollFade(
                  progress: scrollProgress,
                  height: fadeHeight,
                ),
        ),
        BackdropGroup(
          child: Padding(
            padding: EdgeInsets.fromLTRB(6, topPad + 5, 6, 5),
            child: SizedBox(
              height: 46,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    trailing ?? const SizedBox(width: 44),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedSwitcher(
                            duration: MotionCurves.fast,
                            child: Text(
                              title,
                              key: ValueKey(title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 1),
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: nova.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (showBack)
                      NovaHeaderIconButton(
                        onPressed: onBack ?? () => Navigator.of(context).pop(),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: nova.textPrimary,
                          size: 22,
                        ),
                      )
                    else
                      const SizedBox(width: 44),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class NovaSimpleHeaderScaffold extends StatefulWidget {
  final String? title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;
  final bool showBack;
  final double? fadeHeight;
  final double extraTopOffset;
  final Widget Function(BuildContext context, double topPadding) bodyBuilder;

  const NovaSimpleHeaderScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
    this.showBack = true,
    this.fadeHeight,
    this.extraTopOffset = 0.0,
    required this.bodyBuilder,
  });

  @override
  State<NovaSimpleHeaderScaffold> createState() =>
      _NovaSimpleHeaderScaffoldState();
}

class _NovaSimpleHeaderScaffoldState extends State<NovaSimpleHeaderScaffold> {
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _scrollProgress.dispose();
    super.dispose();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final next = (notification.metrics.pixels / 28.0).clamp(0.0, 1.0);
    final current = _scrollProgress.value;
    if ((next - current).abs() > 0.005 ||
        (next == 0.0 && current != 0.0) ||
        (next == 1.0 && current != 1.0)) {
      _scrollProgress.value = next;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top + widget.extraTopOffset;
    final topContentPadding = topPad + (widget.title != null ? 62.0 : 16.0);

    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: RepaintBoundary(
              child: widget.bodyBuilder(context, topContentPadding),
            ),
          ),
        ),
        if (widget.title != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: NovaSubpageHeader(
              title: widget.title!,
              subtitle: widget.subtitle,
              onBack: widget.onBack,
              trailing: widget.trailing,
              scrollProgressListenable: _scrollProgress,
              showBack: widget.showBack,
              extraTopOffset: widget.extraTopOffset,
            ),
          )
        else
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _scrollProgress,
              builder: (context, progress, _) => TelegramTopScrollFade(
                progress: progress,
                height: widget.fadeHeight ?? (topPad + 44.0),
              ),
            ),
          ),
      ],
    );
  }
}

class ThemeRevealHost extends StatefulWidget {
  final Widget child;

  const ThemeRevealHost({super.key, required this.child});

  static Future<void> switchThemeWithReveal(
    BuildContext context, {
    required AppThemeMode nextMode,
    Offset? origin,
  }) async {
    final host = context.findAncestorStateOfType<_ThemeRevealHostState>();
    if (host == null) {
      await AppScope.read(context).setThemeMode(nextMode);
      return;
    }
    await host.switchTheme(nextMode: nextMode, origin: origin);
  }

  static Future<T?> showPopupMenu<T>(
    BuildContext context, {
    required Widget Function(
      BuildContext context,
      void Function([T? result]) close,
      Animation<double> animation,
    )
    builder,
  }) {
    final host = context.findAncestorStateOfType<_ThemeRevealHostState>();
    if (host == null) {
      return Future.value(null);
    }
    return host.showPopup<T>(builder: builder);
  }

  @override
  State<ThemeRevealHost> createState() => _ThemeRevealHostState();
}

class _ThemeRevealHostState extends State<ThemeRevealHost>
    with TickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _controller;
  AnimationController? _popupController;
  CurvedAnimation? _popupCurved;
  Widget Function(BuildContext, void Function([dynamic]), Animation<double>)?
      _popupBuilder;
  Completer<dynamic>? _popupCompleter;
  ui.Image? _snapshot;
  Offset _origin = Offset.zero;
  bool _hole = true;
  bool _switching = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _popupCurved?.dispose();
    _popupController?.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  Future<T?> showPopup<T>({
    required Widget Function(
      BuildContext context,
      void Function([T? result]) close,
      Animation<double> animation,
    )
    builder,
  }) {
    if (_popupCompleter != null && !_popupCompleter!.isCompleted) {
      _popupCompleter!.complete(null);
    }
    final completer = Completer<T?>();
    _popupCompleter = completer;
    if (_popupController == null) {
      _popupController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 210),
        reverseDuration: const Duration(milliseconds: 140),
      );
      _popupCurved = CurvedAnimation(
        parent: _popupController!,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
    }
    _popupBuilder = (ctx, close, anim) =>
        builder(ctx, ([T? res]) => close(res), anim);
    setState(() {});
    _popupController!.forward(from: 0.0);
    return completer.future;
  }

  void _closePopup([dynamic result]) {
    final completer = _popupCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
    final ctrl = _popupController;
    if (ctrl == null) {
      if (mounted) {
        setState(() {
          _popupBuilder = null;
          _popupCompleter = null;
        });
      }
      return;
    }
    ctrl.reverse().whenComplete(() {
      if (!mounted || _popupCompleter != completer) return;
      setState(() {
        _popupBuilder = null;
        _popupCompleter = null;
      });
    });
  }

  Future<void> switchTheme({
    required AppThemeMode nextMode,
    Offset? origin,
  }) async {
    final state = AppScope.read(context);
    if (state.themeMode == nextMode || _switching) return;

    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    bool isDarkFor(AppThemeMode m) =>
        m == AppThemeMode.dark ||
        (m == AppThemeMode.system && platformBrightness == Brightness.dark);

    final wasDark = isDarkFor(state.themeMode);
    final willBeDark = isDarkFor(nextMode);

    if (!state.visualEffects || wasDark == willBeDark) {
      await state.setThemeMode(nextMode);
      return;
    }

    final boundary =
        _boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      await state.setThemeMode(nextMode);
      return;
    }

    _switching = true;
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.5);
    final size = MediaQuery.sizeOf(context);
    final img = await boundary.toImage(pixelRatio: dpr);
    if (!mounted) {
      img.dispose();
      _switching = false;
      return;
    }

    _snapshot?.dispose();
    _snapshot = img;
    _origin = origin ?? Offset(size.width / 2, 0);
    _hole = willBeDark;
    _controller.value = 0.0;
    setState(() {});

    unawaited(state.setThemeMode(nextMode));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.forward(from: 0.0).whenComplete(() {
        if (!mounted) return;
        setState(() {
          _snapshot?.dispose();
          _snapshot = null;
          _switching = false;
        });
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final popupBuilder = _popupBuilder;

    return PopScope(
      canPop: popupBuilder == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && popupBuilder != null) {
          _closePopup(null);
        }
      },
      child: Stack(
        children: [
          RepaintBoundary(key: _boundaryKey, child: widget.child),
          if (_snapshot != null)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final curved = Curves.easeInOutQuad.transform(
                      _controller.value,
                    );
                    return CustomPaint(
                      painter: _ThemeRevealPainter(
                        snapshot: _snapshot!,
                        origin: _origin,
                        progress: curved,
                        hole: _hole,
                      ),
                    );
                  },
                ),
              ),
            ),
          if (popupBuilder != null && _popupCurved != null)
            Positioned.fill(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerSignal: (_) => _closePopup(null),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _closePopup(null),
                        onPanStart: (_) => _closePopup(null),
                      ),
                    ),
                  ),
                  popupBuilder(context, _closePopup, _popupCurved!),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class BlurredPopupMenuBox extends StatelessWidget {
  final Animation<double> animation;
  final Alignment alignment;
  final BorderRadius borderRadius;
  final double minWidth;
  final Widget child;

  const BlurredPopupMenuBox({
    super.key,
    required this.animation,
    required this.alignment,
    required this.borderRadius,
    required this.minWidth,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final inner = IntrinsicWidth(
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: minWidth),
        child: child,
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      child: inner,
      builder: (context, cachedInner) {
        final t = animation.value.clamp(0.0, 1.0);
        if (t <= 0.001) return const SizedBox.shrink();
        final isClosing = animation.status == AnimationStatus.reverse;
        final baseFillAlpha = nova.blurEffect ? 0.76 : 0.98;
        final shadowAlpha = (nova.isDark ? 0.45 : 0.16) * t;
        final borderAlpha = nova.glassBorder.a * t;
        final blurSigma = 22.0 * t;

        final translatedInner = Transform.translate(
          offset: Offset(0, isClosing ? 0.0 : -6.0 * (1.0 - t)),
          child: Opacity(
            opacity: t,
            child: cachedInner,
          ),
        );

        final menuMaterial = Material(
          color: nova.glassElevated.withValues(alpha: baseFillAlpha * t),
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius,
            side: BorderSide(
              color: nova.glassBorder.withValues(alpha: borderAlpha),
              width: 0.8,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: translatedInner,
        );

        final glassBox = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: shadowAlpha),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: borderRadius,
            child: nova.blurEffect
                ? BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: blurSigma,
                      sigmaY: blurSigma,
                    ),
                    child: menuMaterial,
                  )
                : menuMaterial,
          ),
        );

        if (isClosing) {
          return Transform.translate(
            offset: Offset(0, -6.0 * (1.0 - t)),
            child: glassBox,
          );
        }

        return ClipRRect(
          borderRadius: borderRadius,
          child: Align(
            alignment: alignment,
            widthFactor: lerpDouble(0.84, 1.0, Curves.easeOut.transform(t))!,
            heightFactor: t.clamp(0.18, 1.0),
            child: glassBox,
          ),
        );
      },
    );
  }
}

class _ThemeRevealPainter extends CustomPainter {
  final ui.Image snapshot;
  final Offset origin;
  final double progress;
  final bool hole;

  const _ThemeRevealPainter({
    required this.snapshot,
    required this.origin,
    required this.progress,
    required this.hole,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final dx = math.max(origin.dx, size.width - origin.dx);
    final dy = math.max(origin.dy, size.height - origin.dy);
    final maxRadius = math.sqrt(dx * dx + dy * dy);
    final radius = hole
        ? (maxRadius * progress)
        : (maxRadius * (1.0 - progress));

    if (radius < 1.0 && !hole) return;

    final rect = Offset.zero & size;
    canvas.save();
    if (radius >= 1.0) {
      final circlePath = Path()
        ..addOval(Rect.fromCircle(center: origin, radius: radius));
      if (hole) {
        final outerPath = Path()..addRect(rect);
        canvas.clipPath(
          Path.combine(PathOperation.difference, outerPath, circlePath),
          doAntiAlias: true,
        );
      } else {
        canvas.clipPath(circlePath, doAntiAlias: true);
      }
    }
    canvas.drawImageRect(
      snapshot,
      Rect.fromLTWH(
        0,
        0,
        snapshot.width.toDouble(),
        snapshot.height.toDouble(),
      ),
      rect,
      Paint()..filterQuality = FilterQuality.low,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ThemeRevealPainter oldDelegate) =>
      oldDelegate.snapshot != snapshot ||
      oldDelegate.progress != progress ||
      oldDelegate.origin != origin ||
      oldDelegate.hole != hole;
}
