import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/mini_music_player.dart';
import '../widgets/screen_transition.dart';
import '../widgets/telegram_icons.dart';
import 'chat_list_screen.dart';
import 'chat_room_screen.dart';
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
  final ValueNotifier<bool> _pageGestureNotifier = ValueNotifier<bool>(false);
  bool _inProfileEdit = false;
  bool _inChessMatch = false;
  bool _navDragging = false;
  Timer? _deletionTicker;
  String? _lastMatchAlertGameId;
  int _lastObservedTab = 0;
  int? _animatingToTab;
  int? _pageDragAnchor;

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
    _pageGestureNotifier.dispose();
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
    _pageDragAnchor = null;
    _pageGestureNotifier.value = false;
    if (state.selectedTabIndex != idx) {
      if (idx == 3) {
        unawaited(state.loadLoginEvents());
      }
      _lastObservedTab = idx;
      state.setSelectedTab(idx);
    }
    if (_pageController.hasClients) {
      final currentPage = (_pageController.page ?? _pageController.initialPage.toDouble()).round();
      if (currentPage != idx) {
        _animatingToTab = idx;
        _pageController
            .animateToPage(
              idx,
              duration: state.visualEffects ? const Duration(milliseconds: 300) : Duration.zero,
              curve: Curves.easeOutCubic,
            )
            .whenComplete(() {
          if (_animatingToTab == idx) {
            _animatingToTab = null;
          }
        });
      }
    }
  }

  void _commitTab(AppState state, int page) {
    final clamped = page.clamp(0, 3);
    if (_lastObservedTab != clamped) {
      _lastObservedTab = clamped;
      if (clamped == 3) {
        unawaited(state.loadLoginEvents());
      }
      if (state.selectedTabIndex != clamped) {
        state.setSelectedTab(clamped);
      }
    }
  }

  bool _handlePageScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null && !_navDragging) {
        _animatingToTab = null;
        final current = (_pageController.hasClients
                ? (_pageController.page ?? _lastObservedTab.toDouble())
                : _lastObservedTab.toDouble())
            .round()
            .clamp(0, 3);
        _pageDragAnchor = current;
        _pageGestureNotifier.value = true;
      } else if (!_navDragging) {
        _pageDragAnchor = null;
        _pageGestureNotifier.value = false;
      }
    } else if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails != null && !_navDragging) {
        _animatingToTab = null;
        if (_pageDragAnchor == null) {
          final current = (_pageController.hasClients
                  ? (_pageController.page ?? _lastObservedTab.toDouble())
                  : _lastObservedTab.toDouble())
              .round()
              .clamp(0, 3);
          _pageDragAnchor = current;
        }
        if (!_pageGestureNotifier.value) {
          _pageGestureNotifier.value = true;
        }
      }
    } else if (notification is ScrollEndNotification) {
      _pageDragAnchor = null;
      _pageGestureNotifier.value = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final idx = state.selectedTabIndex.clamp(0, 3);
    final showBottomNav = !_inProfileEdit && !(_inChessMatch && idx == 1);
    final hasMusic = state.playingAudioFile != null;

    final pendingChatId = state.consumePendingNotificationChatId();
    if (pendingChatId != null && pendingChatId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final nav = Navigator.of(context, rootNavigator: true);
        _selectTab(state, 0);
        await state.openChat(pendingChatId);
        if (!mounted) return;
        await nav.push(
          novaPageRoute(
            builder: (_) => ChatRoomScreen(chatId: pendingChatId),
            visualEffects: state.visualEffects,
          ),
        );
        if (mounted) {
          state.closeActiveChat();
        }
      });
    }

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
              child: NotificationListener<ScrollNotification>(
                onNotification: _handlePageScrollNotification,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: PageView(
                    controller: _pageController,
                    pageSnapping: false,
                    physics: (_inProfileEdit || (_inChessMatch && idx == 1))
                        ? const NeverScrollableScrollPhysics()
                        : _SinglePageScrollPhysics(
                            lockedAnchorPage: () => _navDragging ? null : _pageDragAnchor,
                            parent: const ClampingScrollPhysics(),
                          ),
                    onPageChanged: (page) {
                      if (_animatingToTab != null && page != _animatingToTab) return;
                      _commitTab(state, page);
                    },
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
                height: 82 + pad.bottom,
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
                        pageGestureNotifier: _pageGestureNotifier,
                        isProgrammaticPageAnim: _animatingToTab != null,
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
                        onDragActiveChanged: (active) {
                          _navDragging = active;
                          if (active) {
                            _pageDragAnchor = null;
                            _pageGestureNotifier.value = false;
                          }
                        },
                      ),
                    ),
                  ),
                ),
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
  final ValueNotifier<bool> pageGestureNotifier;
  final bool isProgrammaticPageAnim;
  final int activeIndex;
  final bool hasUnseenSettings;
  final String? deletionBadge;
  final String? userAvatar;
  final String userName;
  final bool hasUser;
  final bool visualEffects;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onCommitTab;
  final ValueChanged<bool> onDragActiveChanged;

  const _TelegramGlassNavBar({
    required this.pageController,
    required this.pageGestureNotifier,
    required this.isProgrammaticPageAnim,
    required this.activeIndex,
    required this.hasUnseenSettings,
    required this.deletionBadge,
    required this.userAvatar,
    required this.userName,
    required this.hasUser,
    required this.visualEffects,
    required this.onSelect,
    required this.onCommitTab,
    required this.onDragActiveChanged,
  });

  @override
  State<_TelegramGlassNavBar> createState() => _TelegramGlassNavBarState();
}

class _TelegramGlassNavBarState extends State<_TelegramGlassNavBar> {
  static const _labels = ['گفتگوها', 'شطرنج', 'تنظیمات', 'پروفایل'];
  final ValueNotifier<double?> _navDragPos = ValueNotifier<double?>(null);
  bool _longPressActive = false;
  int _lastNavTarget = -1;

  bool get _isNavDragging => _longPressActive;

  @override
  void dispose() {
    _navDragPos.dispose();
    super.dispose();
  }

  double _pageForLocalDx(double localDx, double tabWidth) {
    if (tabWidth <= 0) return widget.activeIndex.toDouble();
    return ((localDx - 4.0) / tabWidth - 0.5).clamp(0.0, 3.0);
  }

  void _beginDrag(double initialPos) {
    _longPressActive = true;
    _lastNavTarget = widget.activeIndex;
    _navDragPos.value = initialPos.clamp(0.0, 3.0);
    widget.onDragActiveChanged(true);
    setState(() {});
    final target = _navDragPos.value!.round().clamp(0, 3);
    if (target != _lastNavTarget) {
      _lastNavTarget = target;
      widget.onSelect(target);
    }
  }

  void _updateDragToPage(double nextPage) {
    final clamped = nextPage.clamp(0.0, 3.0);
    _navDragPos.value = clamped;
    final target = clamped.round().clamp(0, 3);
    if (target != _lastNavTarget) {
      _lastNavTarget = target;
      HapticFeedback.selectionClick();
      widget.onSelect(target);
    }
  }

  void _handleLongPressStart(LongPressStartDetails details, double tabWidth) {
    final touchedTab = ((details.localPosition.dx - 4.0) / tabWidth).floor().clamp(0, 3);
    if (touchedTab != widget.activeIndex) return;
    HapticFeedback.mediumImpact();
    _beginDrag(_pageForLocalDx(details.localPosition.dx, tabWidth));
  }

  void _handleLongPressMoveUpdate(LongPressMoveUpdateDetails details, double tabWidth) {
    if (!_longPressActive || tabWidth <= 0) return;
    _updateDragToPage(_pageForLocalDx(details.localPosition.dx, tabWidth));
  }

  void _finishDrag() {
    if (!_longPressActive) return;
    final target = (_navDragPos.value ?? widget.activeIndex.toDouble()).round().clamp(0, 3);
    _longPressActive = false;
    _navDragPos.value = null;
    widget.onDragActiveChanged(false);
    setState(() {});
    widget.onSelect(target);
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final totalWidth = math.min(MediaQuery.sizeOf(context).width - 40, 316.0);
    const innerPadding = 4.0;
    final innerWidth = totalWidth - innerPadding * 2;
    const innerHeight = 54.0;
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
      height: 62,
      padding: const EdgeInsets.all(innerPadding),
      decoration: BoxDecoration(
        color: glassBg,
        borderRadius: BorderRadius.circular(31),
        border: Border.all(color: glassBorder, width: 0.5),
      ),
      child: SizedBox(
        width: innerWidth,
        height: innerHeight,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            widget.pageController,
            widget.pageGestureNotifier,
            _navDragPos,
          ]),
          builder: (context, _) {
            final hasDimensions = widget.pageController.hasClients &&
                widget.pageController.position.haveDimensions;
            final pagePos = (hasDimensions
                    ? (widget.pageController.page ?? widget.activeIndex.toDouble())
                    : widget.activeIndex.toDouble())
                .clamp(0.0, 3.0);
            final isNavDrag = _isNavDragging;
            final isFractionalPage =
                hasDimensions && (pagePos - pagePos.round()).abs() > 0.001;
            final isPageGesture = !isNavDrag &&
                hasDimensions &&
                !widget.isProgrammaticPageAnim &&
                (widget.pageGestureNotifier.value || isFractionalPage);
            final pillPos =
                isNavDrag ? (_navDragPos.value ?? widget.activeIndex.toDouble()).clamp(0.0, 3.0) : pagePos;
            final effectiveActiveIndex = isNavDrag
                ? pillPos.round().clamp(0, 3)
                : (isPageGesture ? pagePos.round().clamp(0, 3) : widget.activeIndex);

            final frac = (pillPos - pillPos.round()).abs();
            final stretch = frac * 8.0;
            final pillLeft = (pillPos * tabWidth - stretch * 0.5).clamp(0.0, innerWidth - tabWidth);
            final pillWidth = (tabWidth + stretch).clamp(tabWidth, innerWidth - pillLeft);

            return Stack(
              children: [
                if (isNavDrag)
                  Positioned(
                    left: pillLeft,
                    top: 0,
                    bottom: 0,
                    width: pillWidth,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: selectedPillColor,
                        borderRadius: BorderRadius.circular(27),
                      ),
                    ),
                  ),
                Row(
                  children: List.generate(4, (i) {
                    final gestureFactor =
                        isPageGesture ? (1.0 - (pagePos - i).abs()).clamp(0.0, 1.0) : null;

                    return Expanded(
                      child: _NavTabItem(
                        tabIndex: i,
                        isSelected: effectiveActiveIndex == i,
                        gestureFactor: gestureFactor,
                        skipPill: isNavDrag,
                        visualEffects: widget.visualEffects,
                        label: _labels[i],
                        unselectedColor: unselectedColor,
                        accentColor: nova.accent,
                        pillColor: selectedPillColor,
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
        onLongPressEnd: (_) => _finishDrag(),
        onLongPressCancel: () => _finishDrag(),
        child: AnimatedScale(
          duration: widget.visualEffects ? const Duration(milliseconds: 220) : Duration.zero,
          curve: Curves.easeOutCubic,
          scale: _isNavDragging ? 1.035 : 1.0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(31),
            child: nova.blurEffect
                ? BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: barContent,
                  )
                : barContent,
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatefulWidget {
  final int tabIndex;
  final bool isSelected;
  final double? gestureFactor;
  final bool skipPill;
  final bool visualEffects;
  final String label;
  final Color unselectedColor;
  final Color accentColor;
  final Color pillColor;
  final Color bgPrimary;
  final bool hasUnseenSettings;
  final String? deletionBadge;
  final bool hasUser;
  final String? userAvatar;
  final String userName;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.tabIndex,
    required this.isSelected,
    required this.gestureFactor,
    required this.skipPill,
    required this.visualEffects,
    required this.label,
    required this.unselectedColor,
    required this.accentColor,
    required this.pillColor,
    required this.bgPrimary,
    required this.hasUnseenSettings,
    required this.deletionBadge,
    required this.hasUser,
    required this.userAvatar,
    required this.userName,
    required this.onTap,
  });

  @override
  State<_NavTabItem> createState() => _NavTabItemState();
}

class _NavTabItemState extends State<_NavTabItem> with TickerProviderStateMixin {
  late final AnimationController _pillCtrl;
  late final AnimationController _iconCtrl;

  @override
  void initState() {
    super.initState();
    final initial = widget.isSelected ? 1.0 : 0.0;
    _pillCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: initial,
    );
    _iconCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: initial,
    );
  }

  @override
  void didUpdateWidget(covariant _NavTabItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gestureFactor != null && widget.gestureFactor == null) {
      final target = widget.isSelected ? 1.0 : 0.0;
      if (!widget.visualEffects || (oldWidget.gestureFactor! - target).abs() < 0.001) {
        _pillCtrl.value = target;
      } else {
        _pillCtrl.value = oldWidget.gestureFactor!.clamp(0.0, 1.0);
        if (widget.isSelected) {
          _pillCtrl.forward();
        } else {
          _pillCtrl.reverse();
        }
      }
    } else if (widget.gestureFactor == null && oldWidget.isSelected != widget.isSelected) {
      if (widget.visualEffects) {
        if (widget.isSelected) {
          _pillCtrl.forward();
        } else {
          _pillCtrl.reverse();
        }
      } else {
        _pillCtrl.value = widget.isSelected ? 1.0 : 0.0;
      }
    }

    if (oldWidget.isSelected != widget.isSelected) {
      if (widget.visualEffects) {
        if (widget.isSelected) {
          _iconCtrl.forward();
        } else {
          _iconCtrl.reverse();
        }
      } else {
        _iconCtrl.value = widget.isSelected ? 1.0 : 0.0;
      }
    }
  }

  @override
  void dispose() {
    _pillCtrl.dispose();
    _iconCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([_pillCtrl, _iconCtrl]),
        builder: (context, _) {
          final pillFactor =
              (widget.gestureFactor ?? Curves.easeOutCubic.transform(_pillCtrl.value))
                  .clamp(0.0, 1.0);
          final iconFactor = Curves.easeOutCubic.transform(_iconCtrl.value).clamp(0.0, 1.0);
          final colorFactor = widget.gestureFactor ?? iconFactor;
          final color = Color.lerp(widget.unselectedColor, widget.accentColor, colorFactor)!;

          Widget icon;
          switch (widget.tabIndex) {
            case 0:
              icon = TgMainTabsChatsIcon(
                size: 24,
                color: color,
                fillProgress: iconFactor,
              );
              break;
            case 1:
              icon = TgMainTabsChessIcon(
                size: 24,
                color: color,
                fillProgress: iconFactor,
              );
              break;
            case 2:
              icon = Stack(
                clipBehavior: Clip.none,
                children: [
                  TgMainTabsSettingsIcon(
                    size: 24,
                    color: color,
                    fillProgress: iconFactor,
                  ),
                  if (widget.deletionBadge != null)
                    Positioned(
                      top: -3,
                      right: -7,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11919),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: widget.bgPrimary, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          widget.deletionBadge!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                    )
                  else if (widget.hasUnseenSettings)
                    Positioned(
                      top: -1,
                      right: -2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: widget.accentColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              );
              break;
            default:
              icon = widget.hasUser
                  ? EncryptedAvatar(
                      avatar: widget.userAvatar,
                      name: widget.userName,
                      size: 23,
                      isChessChampion: false,
                    )
                  : TgMainTabsUserIcon(
                      size: 24,
                      color: color,
                      fillProgress: iconFactor,
                    );
          }

          final pillAlpha = Curves.easeOut.transform(pillFactor);
          final pillScale = lerpDouble(0.6, 1.0, pillFactor)!;

          return Stack(
            alignment: Alignment.center,
            children: [
              if (!widget.skipPill && pillFactor > 0.001)
                Positioned.fill(
                  child: Transform.scale(
                    scale: pillScale,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.pillColor.withValues(
                          alpha: widget.pillColor.a * pillAlpha,
                        ),
                        borderRadius: BorderRadius.circular(27),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 6,
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: Center(child: icon),
                ),
              ),
              Positioned(
                bottom: 5,
                left: 2,
                right: 2,
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 10.5,
                    fontWeight: colorFactor > 0.5 ? FontWeight.w600 : FontWeight.w500,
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

class _SinglePageScrollPhysics extends PageScrollPhysics {
  final int? Function() lockedAnchorPage;

  static final SpringDescription _pageSpring =
      SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 320.0,
    ratio: 1.0,
  );

  const _SinglePageScrollPhysics({
    required this.lockedAnchorPage,
    super.parent,
  });

  static ScrollPhysics? _stripBouncing(ScrollPhysics? ancestor) {
    if (ancestor == null) return null;
    if (ancestor is BouncingScrollPhysics) {
      return _stripBouncing(ancestor.parent);
    }
    return ancestor;
  }

  @override
  _SinglePageScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _SinglePageScrollPhysics(
      lockedAnchorPage: lockedAnchorPage,
      parent: buildParent(_stripBouncing(ancestor)),
    );
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final anchor = lockedAnchorPage();
    if (anchor != null && position.viewportDimension > 0) {
      final minAllowed = math.max(
        position.minScrollExtent,
        (anchor - 1) * position.viewportDimension,
      );
      final maxAllowed = math.min(
        position.maxScrollExtent,
        (anchor + 1) * position.viewportDimension,
      );
      if (value < minAllowed) {
        return value - minAllowed;
      }
      if (value > maxAllowed) {
        return value - maxAllowed;
      }
    }
    return super.applyBoundaryConditions(position, value);
  }

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final anchor = lockedAnchorPage();
    if (anchor != null && position.viewportDimension > 0) {
      final minAllowed = math.max(
        position.minScrollExtent,
        (anchor - 1) * position.viewportDimension,
      );
      final maxAllowed = math.min(
        position.maxScrollExtent,
        (anchor + 1) * position.viewportDimension,
      );
      if ((velocity <= 0.0 && position.pixels <= minAllowed) ||
          (velocity >= 0.0 && position.pixels >= maxAllowed)) {
        return null;
      }
      final tolerance = toleranceFor(position);
      var page = position is PageMetrics
          ? (position.page ?? position.pixels / position.viewportDimension)
          : position.pixels / position.viewportDimension;
      if (velocity < -tolerance.velocity) {
        page -= 0.5;
      } else if (velocity > tolerance.velocity) {
        page += 0.5;
      }
      final targetPage = page.round().clamp(
            math.max(0, anchor - 1),
            math.min(3, anchor + 1),
          );
      final target = targetPage * position.viewportDimension;
      if ((target - position.pixels).abs() > 0.001) {
        return ScrollSpringSimulation(
          _pageSpring,
          position.pixels,
          target,
          velocity.clamp(-2400.0, 2400.0),
          tolerance: tolerance,
        );
      }
      return null;
    }
    return super.createBallisticSimulation(position, velocity);
  }
}
