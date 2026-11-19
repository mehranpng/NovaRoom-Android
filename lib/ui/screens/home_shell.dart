import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/mini_music_player.dart';
import '../widgets/notification_toast.dart';
import '../widgets/screen_transition.dart';
import '../widgets/telegram_icons.dart';
import 'chat_list_screen.dart';
import 'chess_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final PageController _pageController;
  late final List<Widget> _pages;
  final ValueNotifier<bool> _interactiveDragNotifier = ValueNotifier<bool>(false);
  bool _inProfileEdit = false;
  bool _inChessMatch = false;
  bool _draggingPage = false;
  int _pageDragSession = 0;
  Timer? _deletionTicker;
  String? _lastMatchAlertGameId;
  int _lastObservedTab = 0;

  @override
  void initState() {
    super.initState();
    final initialTab = AppScope.read(context).selectedTabIndex.clamp(0, 3);
    _lastObservedTab = initialTab;
    _pageController = PageController(initialPage: initialTab);
    _pages = [
      const _KeepAlivePage(
        key: ValueKey('tab-chats'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ChatListScreen(),
        ),
      ),
      _KeepAlivePage(
        key: const ValueKey('tab-chess'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ChessScreen(
            onActiveMatchChanged: (active) {
              if (mounted && _inChessMatch != active) {
                setState(() => _inChessMatch = active);
              }
            },
          ),
        ),
      ),
      const _KeepAlivePage(
        key: ValueKey('tab-settings'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SettingsScreen(),
        ),
      ),
      _KeepAlivePage(
        key: const ValueKey('tab-profile'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ProfileScreen(
            onEditingChanged: (editing) {
              if (mounted && _inProfileEdit != editing) {
                setState(() => _inProfileEdit = editing);
              }
            },
          ),
        ),
      ),
    ];
    _deletionTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      if (state.currentUser?.deletionScheduledFor != null) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      state.onChessMatchFoundAlert = _handleMatchFound;
    });
  }

  @override
  void dispose() {
    _deletionTicker?.cancel();
    _interactiveDragNotifier.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _handleMatchFound(String gameId, String opponentName) {
    if (!mounted || _lastMatchAlertGameId == gameId) return;
    _lastMatchAlertGameId = gameId;
    final state = AppScope.read(context);
    state.setSelectedTab(1);
    if (mounted) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('حریف پیدا شد!'),
          content: Text('بازی آنلاین شطرنج با $opponentName آماده است.'),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                state.setSelectedTab(1);
              },
              child: const Text('ورود به بازی'),
            ),
          ],
        ),
      );
    }
  }

  String _formatDeletionCountdown(int targetMs) {
    final diffSec = ((targetMs - DateTime.now().millisecondsSinceEpoch) / 1000).floor();
    if (diffSec <= 0) return '0m';
    final hours = diffSec ~/ 3600;
    final mins = (diffSec % 3600) ~/ 60;
    if (hours > 0) return '${toPersianDigits(hours)}س';
    return '${toPersianDigits(math.max(1, mins))}د';
  }

  void _selectTab(AppState state, int idx) {
    _interactiveDragNotifier.value = false;
    if (state.selectedTabIndex != idx) {
      HapticFeedback.selectionClick();
      if (idx == 3) {
        unawaited(state.loadLoginEvents());
      }
      _lastObservedTab = idx;
      state.setSelectedTab(idx);
    }
    if (_pageController.hasClients) {
      final currentPage = (_pageController.page ?? _pageController.initialPage.toDouble()).round();
      if (currentPage != idx) {
        _pageController.animateToPage(
          idx,
          duration: state.visualEffects ? const Duration(milliseconds: 320) : Duration.zero,
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  void _commitTab(AppState state, int page) {
    final clamped = page.clamp(0, 3);
    if (_lastObservedTab != clamped) {
      _lastObservedTab = clamped;
      HapticFeedback.selectionClick();
      if (clamped == 3) {
        unawaited(state.loadLoginEvents());
      }
      if (state.selectedTabIndex != clamped) {
        state.setSelectedTab(clamped);
      }
    }
  }

  void _onPageDragStart(DragStartDetails details) {
    if (_inProfileEdit || _inChessMatch) return;
    if (!_pageController.hasClients || !_pageController.position.haveDimensions) return;
    _draggingPage = true;
    _pageDragSession++;
    _interactiveDragNotifier.value = true;
  }

  void _onPageDragUpdate(DragUpdateDetails details) {
    if (!_draggingPage || !_pageController.hasClients) return;
    final pos = _pageController.position;
    if (!pos.haveDimensions) return;
    final delta = details.primaryDelta ?? 0.0;
    final nextPixels = (pos.pixels - delta).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    pos.jumpTo(nextPixels);
  }

  void _onPageDragEnd(AppState state, double velocityX) {
    if (!_draggingPage) return;
    _draggingPage = false;
    if (!_pageController.hasClients || !_pageController.position.haveDimensions) {
      _interactiveDragNotifier.value = false;
      return;
    }
    final currentPage = _pageController.page ?? _lastObservedTab.toDouble();
    int target;
    if (velocityX < -240) {
      target = currentPage.ceil().clamp(0, 3);
    } else if (velocityX > 240) {
      target = currentPage.floor().clamp(0, 3);
    } else {
      target = currentPage.round().clamp(0, 3);
    }
    final session = ++_pageDragSession;
    _commitTab(state, target);
    _pageController
        .animateToPage(
          target,
          duration: state.visualEffects ? const Duration(milliseconds: 280) : Duration.zero,
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
      if (mounted && _pageDragSession == session && !_draggingPage) {
        _interactiveDragNotifier.value = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final idx = state.selectedTabIndex.clamp(0, 3);
    final showBottomNav = !_inProfileEdit && !(_inChessMatch && idx == 1);
    final hasMusic = state.playingAudioFile != null;

    if (idx != _lastObservedTab) {
      _lastObservedTab = idx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pageController.hasClients) return;
        final current = (_pageController.page ?? idx.toDouble()).round();
        if (current != idx) {
          _pageController.animateToPage(
            idx,
            duration: state.visualEffects ? const Duration(milliseconds: 320) : Duration.zero,
            curve: Curves.easeOutCubic,
          );
        }
      });
    }

    return PopScope(
      canPop: idx == 0 && !_inProfileEdit && !_inChessMatch,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (idx != 0) {
          _selectTab(state, 0);
        }
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: _onPageDragStart,
                onHorizontalDragUpdate: _onPageDragUpdate,
                onHorizontalDragEnd: (d) => _onPageDragEnd(state, d.velocity.pixelsPerSecond.dx),
                onHorizontalDragCancel: () => _onPageDragEnd(state, 0.0),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: _pages,
                  ),
                ),
              ),
            ),
            if (hasMusic)
              Positioned(
                top: pad.top + 4,
                left: 0,
                right: 0,
                child: const MiniMusicPlayer(),
              ),
            if (showBottomNav)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 76 + pad.bottom,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        stops: const [0.0, 0.45, 1.0],
                        colors: [
                          nova.bgPrimary.withValues(alpha: 0.72),
                          nova.bgPrimary.withValues(alpha: 0.28),
                          nova.bgPrimary.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 8 + pad.bottom,
              child: IgnorePointer(
                ignoring: !showBottomNav,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 280),
                  curve: MotionCurves.standard,
                  offset: showBottomNav ? Offset.zero : const Offset(0, 1.4),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: showBottomNav ? 1.0 : 0.0,
                    child: Center(
                      child: _TelegramGlassNavBar(
                        pageController: _pageController,
                        interactiveDragNotifier: _interactiveDragNotifier,
                        activeIndex: idx,
                        hasUnseenSettings: state.hasUnseenLoginLogs,
                        deletionBadge: state.currentUser?.deletionScheduledFor != null
                            ? _formatDeletionCountdown(state.currentUser!.deletionScheduledFor!)
                            : null,
                        userAvatar: state.currentUser?.avatar,
                        userName: state.currentUser?.name ?? '',
                        hasUser: state.currentUser != null,
                        visualEffects: state.visualEffects,
                        onSelect: (t) => _selectTab(state, t),
                        onCommitTab: (t) => _commitTab(state, t),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: NotificationToastBanner(
                toast: state.currentToast,
                onDismiss: () => state.dismissToast(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  final Widget child;

  const _KeepAlivePage({super.key, required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _TelegramGlassNavBar extends StatefulWidget {
  final PageController pageController;
  final ValueNotifier<bool> interactiveDragNotifier;
  final int activeIndex;
  final bool hasUnseenSettings;
  final String? deletionBadge;
  final String? userAvatar;
  final String userName;
  final bool hasUser;
  final bool visualEffects;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onCommitTab;

  const _TelegramGlassNavBar({
    required this.pageController,
    required this.interactiveDragNotifier,
    required this.activeIndex,
    required this.hasUnseenSettings,
    required this.deletionBadge,
    required this.userAvatar,
    required this.userName,
    required this.hasUser,
    required this.visualEffects,
    required this.onSelect,
    required this.onCommitTab,
  });

  @override
  State<_TelegramGlassNavBar> createState() => _TelegramGlassNavBarState();
}

class _TelegramGlassNavBarState extends State<_TelegramGlassNavBar>
    with SingleTickerProviderStateMixin {
  static const _labels = ['گفتگوها', 'شطرنج', 'تنظیمات', 'پروفایل'];
  late final AnimationController _pillCtrl;
  double _pillFrom = 0.0;
  double _pillTo = 0.0;
  bool _longPressActive = false;
  double _dragStartPage = 0.0;
  int _dragSession = 0;

  @override
  void initState() {
    super.initState();
    _pillFrom = widget.activeIndex.toDouble();
    _pillTo = widget.activeIndex.toDouble();
    _pillCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant _TelegramGlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeIndex != widget.activeIndex) {
      if (widget.interactiveDragNotifier.value) {
        _pillFrom = widget.activeIndex.toDouble();
        _pillTo = widget.activeIndex.toDouble();
        _pillCtrl.value = 1.0;
      } else {
        final currentPos = _currentAnimatedPillPos();
        _pillFrom = currentPos;
        _pillTo = widget.activeIndex.toDouble();
        if (widget.visualEffects) {
          _pillCtrl.forward(from: 0.0);
        } else {
          _pillCtrl.value = 1.0;
        }
      }
    }
  }

  @override
  void dispose() {
    _pillCtrl.dispose();
    super.dispose();
  }

  double _currentAnimatedPillPos() {
    final t = Curves.easeOutCubic.transform(_pillCtrl.value);
    return lerpDouble(_pillFrom, _pillTo, t) ?? _pillTo;
  }

  void _handleLongPressStart(LongPressStartDetails details, double tabWidth) {
    if (!widget.pageController.hasClients || !widget.pageController.position.haveDimensions) return;
    final touchedTab = ((details.localPosition.dx - 4.0) / tabWidth).floor().clamp(0, 3);
    if (touchedTab != widget.activeIndex) return;
    HapticFeedback.selectionClick();
    _dragSession++;
    _longPressActive = true;
    widget.interactiveDragNotifier.value = true;
    _dragStartPage = widget.activeIndex.toDouble();
    setState(() {});
  }

  void _handleLongPressMoveUpdate(LongPressMoveUpdateDetails details, double tabWidth) {
    if (!_longPressActive || !widget.pageController.hasClients) return;
    final pos = widget.pageController.position;
    if (!pos.haveDimensions || tabWidth <= 0) return;
    final nextPage = (_dragStartPage + details.offsetFromOrigin.dx / tabWidth).clamp(0.0, 3.0);
    final viewport = pos.viewportDimension;
    pos.jumpTo((nextPage * viewport).clamp(pos.minScrollExtent, pos.maxScrollExtent));
  }

  void _finishLongPress(double velocityX) {
    if (!_longPressActive) return;
    _longPressActive = false;
    setState(() {});
    if (!widget.pageController.hasClients || !widget.pageController.position.haveDimensions) {
      widget.interactiveDragNotifier.value = false;
      return;
    }
    final currentPage = (widget.pageController.page ?? widget.activeIndex.toDouble()).clamp(0.0, 3.0);
    int target;
    if (velocityX > 240) {
      target = currentPage.ceil().clamp(0, 3);
    } else if (velocityX < -240) {
      target = currentPage.floor().clamp(0, 3);
    } else {
      target = currentPage.round().clamp(0, 3);
    }
    final session = ++_dragSession;
    _pillFrom = target.toDouble();
    _pillTo = target.toDouble();
    _pillCtrl.value = 1.0;
    widget.onCommitTab(target);
    widget.pageController
        .animateToPage(
          target,
          duration: widget.visualEffects ? const Duration(milliseconds: 280) : Duration.zero,
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
      if (mounted && _dragSession == session && !_longPressActive) {
        widget.interactiveDragNotifier.value = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final totalWidth = math.min(MediaQuery.sizeOf(context).width - 24, 344.0);
    const innerPadding = 4.0;
    final innerWidth = totalWidth - innerPadding * 2;
    const innerHeight = 48.0;
    final tabWidth = innerWidth / 4;

    final glassBg = nova.blurEffect
        ? (nova.ultraDark
            ? const Color(0xCC141417)
            : (nova.isDark ? const Color(0xCC1E2026) : const Color(0xD9FFFFFF)))
        : (nova.ultraDark
            ? const Color(0xFF141417)
            : (nova.isDark ? const Color(0xFF1F2229) : const Color(0xFFFFFFFF)));
    final glassBorder = nova.isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.08);
    final unselectedColor = nova.textPrimary.withValues(alpha: 0.88);
    final selectedPillColor = nova.accent.withValues(alpha: nova.isDark ? 0.16 : 0.10);

    final barContent = Container(
      width: totalWidth,
      height: 56,
      padding: const EdgeInsets.all(innerPadding),
      decoration: BoxDecoration(
        color: glassBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: glassBorder, width: 0.5),
      ),
      child: SizedBox(
        width: innerWidth,
        height: innerHeight,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            widget.pageController,
            widget.interactiveDragNotifier,
            _pillCtrl,
          ]),
          builder: (context, _) {
            final isInteractive = widget.interactiveDragNotifier.value &&
                widget.pageController.hasClients &&
                widget.pageController.position.haveDimensions;
            final double pillPos;
            if (isInteractive) {
              pillPos = (widget.pageController.page ?? widget.activeIndex.toDouble()).clamp(0.0, 3.0);
            } else {
              pillPos = _currentAnimatedPillPos();
            }

            final frac = (pillPos - pillPos.round()).abs();
            final stretch = frac * 10.0;
            final pillLeft = (pillPos * tabWidth - stretch * 0.5).clamp(0.0, innerWidth - tabWidth);
            final pillWidth = (tabWidth + stretch).clamp(tabWidth, innerWidth - pillLeft);

            return Stack(
              children: [
                Positioned(
                  left: pillLeft,
                  top: 0,
                  bottom: 0,
                  width: pillWidth,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: selectedPillColor,
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(4, (i) {
                    final targetWeight = isInteractive
                        ? (1.0 - (pillPos - i).abs()).clamp(0.0, 1.0)
                        : (widget.activeIndex == i ? 1.0 : 0.0);

                    return Expanded(
                      child: _NavTabItem(
                        tabIndex: i,
                        targetWeight: targetWeight,
                        immediate: isInteractive || !widget.visualEffects,
                        label: _labels[i],
                        unselectedColor: unselectedColor,
                        accentColor: nova.accent,
                        bgPrimary: nova.bgPrimary,
                        hasUnseenSettings: widget.hasUnseenSettings,
                        deletionBadge: widget.deletionBadge,
                        hasUser: widget.hasUser,
                        userAvatar: widget.userAvatar,
                        userName: widget.userName,
                        onTap: () => widget.onSelect(i),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPressStart: (d) => _handleLongPressStart(d, tabWidth),
        onLongPressMoveUpdate: (d) => _handleLongPressMoveUpdate(d, tabWidth),
        onLongPressEnd: (d) => _finishLongPress(d.velocity.pixelsPerSecond.dx),
        onLongPressCancel: () => _finishLongPress(0.0),
        child: AnimatedScale(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          scale: _longPressActive ? 1.035 : 1.0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: nova.isDark ? 0.48 : 0.13),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: nova.blurEffect
                  ? BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: barContent,
                    )
                  : barContent,
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  final int tabIndex;
  final double targetWeight;
  final bool immediate;
  final String label;
  final Color unselectedColor;
  final Color accentColor;
  final Color bgPrimary;
  final bool hasUnseenSettings;
  final String? deletionBadge;
  final bool hasUser;
  final String? userAvatar;
  final String userName;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.tabIndex,
    required this.targetWeight,
    required this.immediate,
    required this.label,
    required this.unselectedColor,
    required this.accentColor,
    required this.bgPrimary,
    required this.hasUnseenSettings,
    required this.deletionBadge,
    required this.hasUser,
    required this.userAvatar,
    required this.userName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: targetWeight),
        duration: immediate ? Duration.zero : const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        builder: (context, weight, _) {
          final color = Color.lerp(unselectedColor, accentColor, weight)!;

          Widget icon;
          switch (tabIndex) {
            case 0:
              icon = TgMainTabsChatsIcon(
                size: 23,
                color: color,
                fillProgress: weight,
              );
              break;
            case 1:
              icon = TgMainTabsChessIcon(
                size: 23,
                color: color,
                fillProgress: weight,
              );
              break;
            case 2:
              icon = Stack(
                clipBehavior: Clip.none,
                children: [
                  TgMainTabsSettingsIcon(
                    size: 23,
                    color: color,
                    fillProgress: weight,
                  ),
                  if (deletionBadge != null)
                    Positioned(
                      top: -3,
                      right: -7,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11919),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: bgPrimary, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          deletionBadge!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                    )
                  else if (hasUnseenSettings)
                    Positioned(
                      top: -1,
                      right: -2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: accentColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              );
              break;
            default:
              icon = hasUser
                  ? EncryptedAvatar(
                      avatar: userAvatar,
                      name: userName,
                      size: 23,
                      isChessChampion: false,
                    )
                  : TgMainTabsUserIcon(
                      size: 23,
                      color: color,
                      fillProgress: weight,
                    );
          }

          return Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 3.5,
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: Center(child: icon),
                ),
              ),
              Positioned(
                bottom: 3,
                left: 2,
                right: 2,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 10.5,
                    fontWeight: weight > 0.5 ? FontWeight.w600 : FontWeight.w500,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
