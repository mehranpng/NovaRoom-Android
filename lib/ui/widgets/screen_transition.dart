import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' hide Image;
import 'dart:ui' as ui show Image;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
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

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final fillColor = color ??
        (nova.blurEffect
            ? Color.alphaBlend(
                nova.bgSecondary.withValues(alpha: nova.isDark ? 0.80 : 0.84),
                nova.bgPrimary.withValues(alpha: 0.55),
              )
            : nova.bgSecondary);
    final borderColor = color != null
        ? Colors.transparent
        : (nova.isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.black.withValues(alpha: 0.07));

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

    final content = (nova.blurEffect && color == null)
        ? ClipRRect(
            borderRadius: borderRadius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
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
        haptic: true,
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
        haptic: true,
        child: Center(child: child),
      ),
    );
  }
}

class TelegramTopScrollFade extends StatelessWidget {
  final double progress;
  final double height;

  const TelegramTopScrollFade({
    super.key,
    required this.progress,
    required this.height,
  });

  static const _stops = [0.0, 0.14, 0.28, 0.42, 0.57, 0.71, 0.85, 1.0];
  static const _blurStepCount = 12;

  @override
  Widget build(BuildContext context) {
    final factor = progress.clamp(0.0, 1.0);
    if (factor <= 0.001) return const SizedBox.shrink();
    final nova = AppPalette.of(context);
    final maxOverlayAlpha = nova.blurEffect ? 0.78 : 0.92;

    final gradientOverlay = Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: _stops,
            colors: [
              for (final s in _stops)
                nova.bgPrimary.withValues(
                  alpha: (1.0 - Curves.easeInOut.transform(s)) * maxOverlayAlpha * factor,
                ),
            ],
          ),
        ),
      ),
    );

    if (!nova.blurEffect) {
      return IgnorePointer(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(children: [gradientOverlay]),
        ),
      );
    }

    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: Column(
                children: List.generate(_blurStepCount, (i) {
                  final t = (i + 0.5) / _blurStepCount;
                  final strength = 1.0 - Curves.easeInOut.transform(t);
                  final alpha = (strength * factor).clamp(0.0, 1.0);
                  if (alpha < 0.01) {
                    return const Expanded(child: SizedBox.shrink());
                  }
                  final sigma = (11.0 * (0.25 + 0.75 * strength) * factor).clamp(0.5, 12.0);
                  return Expanded(
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.compose(
                          outer: ColorFilter.matrix(<double>[
                            1, 0, 0, 0, 0,
                            0, 1, 0, 0, 0,
                            0, 0, 1, 0, 0,
                            0, 0, 0, alpha, 0,
                          ]),
                          inner: ImageFilter.blur(
                            sigmaX: sigma,
                            sigmaY: sigma,
                            tileMode: TileMode.mirror,
                          ),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  );
                }),
              ),
            ),
            gradientOverlay,
          ],
        ),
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
  final bool showBack;
  final double extraTopOffset;

  const NovaSubpageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
    this.scrollProgress = 0.0,
    this.showBack = true,
    this.extraTopOffset = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final topPad = MediaQuery.paddingOf(context).top + extraTopOffset;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: TelegramTopScrollFade(
            progress: scrollProgress,
            height: topPad + 94,
          ),
        ),
        Padding(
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
  State<NovaSimpleHeaderScaffold> createState() => _NovaSimpleHeaderScaffoldState();
}

class _NovaSimpleHeaderScaffoldState extends State<NovaSimpleHeaderScaffold> {
  double _scrollProgress = 0.0;

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final next = (notification.metrics.pixels / 28.0).clamp(0.0, 1.0);
    if ((next - _scrollProgress).abs() > 0.01 ||
        (next == 0.0 && _scrollProgress != 0.0) ||
        (next == 1.0 && _scrollProgress != 1.0)) {
      setState(() => _scrollProgress = next);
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
            child: widget.bodyBuilder(context, topContentPadding),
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
              scrollProgress: _scrollProgress,
              showBack: widget.showBack,
              extraTopOffset: widget.extraTopOffset,
            ),
          )
        else
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: TelegramTopScrollFade(
              progress: _scrollProgress,
              height: widget.fadeHeight ?? (topPad + 36.0),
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
    ) builder,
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
  Widget Function(BuildContext, void Function([dynamic]))? _popupBuilder;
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
    ) builder,
  }) {
    if (_popupCompleter != null && !_popupCompleter!.isCompleted) {
      _popupCompleter!.complete(null);
    }
    final completer = Completer<T?>();
    _popupCompleter = completer;
    if (_popupController == null) {
      _popupController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 180),
      );
      _popupCurved = CurvedAnimation(
        parent: _popupController!,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
    }
    _popupBuilder = (ctx, close) => builder(ctx, ([T? res]) => close(res));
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
        _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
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
          RepaintBoundary(
            key: _boundaryKey,
            child: widget.child,
          ),
          if (_snapshot != null)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final curved = Curves.easeInOutQuad.transform(_controller.value);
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
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () => _closePopup(null),
                    ),
                  ),
                  FadeTransition(
                    opacity: _popupCurved!,
                    child: ScaleTransition(
                      alignment: Alignment.topRight,
                      scale: Tween<double>(begin: 0.86, end: 1.0).animate(_popupCurved!),
                      child: popupBuilder(context, _closePopup),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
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
    final radius = hole ? (maxRadius * progress) : (maxRadius * (1.0 - progress));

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
      Rect.fromLTWH(0, 0, snapshot.width.toDouble(), snapshot.height.toDouble()),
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
