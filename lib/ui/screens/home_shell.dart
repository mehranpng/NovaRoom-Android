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
  final ValueNotifier<int> _pageDragStartSeq = ValueNotifier<int>(0);
  final List<ValueNotifier<int>> _scrollToTopTriggers =
      List.generate(4, (_) => ValueNotifier<int>(0));
  bool _inProfileEdit = false;
  bool _inChessMatch = false;
  bool _navDragging = false;
  bool _isPageDragging = false;
  bool _fingerDraggingPage = false;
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
      _KeepAlivePage(
        key: const ValueKey('tab-chats'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ChatListScreen(
            scrollToTopListenable: _scrollToTopTriggers[0],
          ),
        ),
      ),
      _KeepAlivePage(
        key: const ValueKey('tab-chess'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ChessScreen(
            scrollToTopListenable: _scrollToTopTriggers[1],
            onActiveMatchChanged: (active) {
              if (mounted && _inChessMatch != active) {
                setState(() => _inChessMatch = active);
              }
            },
          ),
        ),
      ),
      _KeepAlivePage(
        key: const ValueKey('tab-settings'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SettingsScreen(
            scrollToTopListenable: _scrollToTopTriggers[2],
          ),
        ),
      ),
      _KeepAlivePage(
        key: const ValueKey('tab-profile'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ProfileScreen(
            scrollToTopListenable: _scrollToTopTriggers[3],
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
    _pageDragStartSeq.dispose();
    for (final t in _scrollToTopTriggers) {
      t.dispose();
    }
    _pageController.dispose();
    super.dispose();
  }

  void _scrollActiveTabToTop(int idx) {
    if (idx < 0 || idx >= _scrollToTopTriggers.length) return;
    _scrollToTopTriggers[idx].value++;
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

  void _setPageDragging(bool value) {
    if (_isPageDragging != value) {
      setState(() => _isPageDragging = value);
    }
  }

  int _currentPageRound() {
    return (_pageController.hasClients
            ? (_pageController.page ?? _lastObservedTab.toDouble())
            : _lastObservedTab.toDouble())
        .round()
        .clamp(0, 3);
  }

  bool _handlePageScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null && !_navDragging) {
        _fingerDraggingPage = true;
        _setPageDragging(true);
        _animatingToTab = null;
        _pageDragAnchor = _currentPageRound();
        _pageDragStartSeq.value++;
      } else if (!_navDragging) {
        _fingerDraggingPage = false;
        _pageDragAnchor = null;
      }
    } else if (notification is ScrollUpdateNotification) {
      if (!_navDragging) {
        if (notification.dragDetails != null) {
          if (!_fingerDraggingPage) {
            _fingerDraggingPage = true;
            _pageDragAnchor = _currentPageRound();
            _pageDragStartSeq.value++;
          }
          _setPageDragging(true);
          _animatingToTab = null;
        } else {
          _fingerDraggingPage = false;
        }
      }
    } else if (notification is ScrollEndNotification) {
      _fingerDraggingPage = false;
      _pageDragAnchor = null;
      if (_pageController.hasClients && _pageController.position.haveDimensions) {
        final settled = (_pageController.page ?? _lastObservedTab.toDouble()).round().clamp(0, 3);
        if (_animatingToTab == null || settled == _animatingToTab) {
          _commitTab(AppScope.read(context), settled);
        }
      }
      _setPageDragging(false);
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
        unawaited(state.openChat(pendingChatId));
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
                      if (_isPageDragging || _navDragging) return;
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
                        pageDragStartSeq: _pageDragStartSeq,
                        activeIndex: idx,
                        isPageDragging: _isPageDragging,
                        hasUnseenSettings: state.hasUnseenLoginLogs,
                        deletionBadge: state.currentUser?.deletionScheduledFor != null
                            ? _formatDeletionCountdown(state.currentUser!.deletionScheduledFor!)
                            : null,
                        userAvatar: state.currentUser?.avatar,
                        userName: state.currentUser?.name ?? '',
                        hasUser: state.currentUser != null,
                        visualEffects: state.visualEffects,
                        onSelect: (t) => _selectTab(state, t),
                        onReselect: _scrollActiveTabToTop,
                        onCommitTab: (t) => _commitTab(state, t),
                        onDragActiveChanged: (active) {
                          _navDragging = active;
                          if (active) {
                            _pageDragAnchor = null;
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
  final ValueNotifier<int> pageDragStartSeq;
  final int activeIndex;
  final bool isPageDragging;
  final bool hasUnseenSettings;
  final String? deletionBadge;
  final String? userAvatar;
  final String userName;
  final bool hasUser;
  final bool visualEffects;
  final ValueChanged<int> onSelect;
  final ValueChanged<int>? onReselect;
  final ValueChanged<int> onCommitTab;
  final ValueChanged<bool> onDragActiveChanged;

  const _TelegramGlassNavBar({
    required this.pageController,
    required this.pageDragStartSeq,
    required this.activeIndex,
    required this.isPageDragging,
    required this.hasUnseenSettings,
    required this.deletionBadge,
    required this.userAvatar,
    required this.userName,
    required this.hasUser,
    required this.visualEffects,
    required this.onSelect,
    this.onReselect,
    required this.onCommitTab,
    required this.onDragActiveChanged,
  });

  @override
  State<_TelegramGlassNavBar> createState() => _TelegramGlassNavBarState();
}

class _TelegramGlassNavBarState extends State<_TelegramGlassNavBar>
    with SingleTickerProviderStateMixin {
  static const _labels = ['گفتگوها', 'شطرنج', 'تنظیمات', 'پروفایل'];
  final ValueNotifier<double?> _navDragPos = ValueNotifier<double?>(null);
  late final AnimationController _dragSettleCtrl;
  double _dragSettleStart = 0.0;
  double _dragSettleEnd = 0.0;
  bool _longPressActive = false;
  int _lastNavTarget = -1;
  int? _pendingNavTarget;
  double? _lastPagePos;

  bool get _isNavDragging => _longPressActive;

  void _handlePageControllerTick() {
    if (!_longPressActive &&
        _pendingNavTarget != null &&
        !_dragSettleCtrl.isAnimating &&
        widget.pageController.hasClients &&
        widget.pageController.position.haveDimensions) {
      final p = widget.pageController.page ?? widget.activeIndex.toDouble();
      if ((p - _pendingNavTarget!).abs() < 0.01) {
        _pendingNavTarget = null;
        _navDragPos.value = null;
      }
    }
  }

  void _handleExternalPageDragStart() {
    if (!_longPressActive && (_pendingNavTarget != null || _navDragPos.value != null)) {
      _dragSettleCtrl.stop();
      _pendingNavTarget = null;
      _navDragPos.value = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _dragSettleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )
      ..addListener(() {
        if (_longPressActive) return;
        final t = Curves.easeOutCubic.transform(_dragSettleCtrl.value);
        _navDragPos.value = lerpDouble(_dragSettleStart, _dragSettleEnd, t);
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_longPressActive) {
          _navDragPos.value = _dragSettleEnd;
          _handlePageControllerTick();
          if (mounted) setState(() {});
        }
      });
    widget.pageController.addListener(_handlePageControllerTick);
    widget.pageDragStartSeq.addListener(_handleExternalPageDragStart);
  }

  @override
  void dispose() {
    widget.pageController.removeListener(_handlePageControllerTick);
    widget.pageDragStartSeq.removeListener(_handleExternalPageDragStart);
    _dragSettleCtrl.dispose();
    _navDragPos.dispose();
    super.dispose();
  }

  double _pageForLocalDx(double localDx, double tabWidth) {
    if (tabWidth <= 0) return widget.activeIndex.toDouble();
    return ((localDx - 4.0) / tabWidth - 0.5).clamp(0.0, 3.0);
  }

  void _beginDrag(double initialPos) {
    _dragSettleCtrl.stop();
    _pendingNavTarget = null;
    _longPressActive = true;
    final clamped = initialPos.clamp(0.0, 3.0);
    _lastNavTarget = clamped.round().clamp(0, 3);
    _navDragPos.value = clamped;
    widget.onDragActiveChanged(true);
    setState(() {});
  }

  void _updateDragToPage(double nextPage) {
    final clamped = nextPage.clamp(0.0, 3.0);
    _navDragPos.value = clamped;
    final hovered = clamped.round().clamp(0, 3);
    if (hovered != _lastNavTarget) {
      _lastNavTarget = hovered;
      HapticFeedback.selectionClick();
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
    final releasePos = (_navDragPos.value ?? widget.activeIndex.toDouble()).clamp(0.0, 3.0);
    final target = releasePos.round().clamp(0, 3);
    _longPressActive = false;
    _pendingNavTarget = target;
    widget.onDragActiveChanged(false);
    setState(() {});
    widget.onSelect(target);
    if (!widget.visualEffects || (releasePos - target).abs() < 0.001) {
      _navDragPos.value = target.toDouble();
      _handlePageControllerTick();
    } else {
      _dragSettleStart = releasePos;
      _dragSettleEnd = target.toDouble();
      _dragSettleCtrl.forward(from: 0.0);
    }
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
            _navDragPos,
          ]),
          builder: (context, _) {
            final hasDimensions = widget.pageController.hasClients &&
                widget.pageController.position.haveDimensions;
            final rawPage = hasDimensions ? widget.pageController.page : null;
            if (rawPage != null) {
              _lastPagePos = rawPage.clamp(0.0, 3.0);
            } else if (!widget.isPageDragging) {
              _lastPagePos = null;
            }
            final pagePos = (rawPage ??
                    (widget.isPageDragging ? _lastPagePos : null) ??
                    widget.activeIndex.toDouble())
                .clamp(0.0, 3.0);
            final pillPos = (_navDragPos.value ?? pagePos).clamp(0.0, 3.0);
            final showSlidingPill =
                _isNavDragging || _dragSettleCtrl.isAnimating;
            final isPageGesture = !showSlidingPill && widget.isPageDragging;
            final activeTab = showSlidingPill
                ? pillPos.round().clamp(0, 3)
                : (isPageGesture
                    ? pagePos.round().clamp(0, 3)
                    : widget.activeIndex);

            final frac = (pillPos - pillPos.round()).abs();
            final stretch = frac * 8.0;
            final pillLeft = (pillPos * tabWidth - stretch * 0.5).clamp(0.0, innerWidth - tabWidth);
            final pillWidth = (tabWidth + stretch).clamp(tabWidth, innerWidth - pillLeft);

            return Stack(
              children: [
                if (showSlidingPill)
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
                    return Expanded(
                      child: _NavTabItem(
                        tabIndex: i,
                        isActive: activeTab == i,
                        visualEffects: widget.visualEffects,
                        label: _labels[i],
                        unselectedColor: unselectedColor,
                        accentColor: nova.accent,
                        bgPrimary: nova.bgPrimary,
                        selectedPillColor: selectedPillColor,
                        skipDrawSelector: showSlidingPill,
                        gestureSelectedOverride: isPageGesture
                            ? (1.0 - (i - pagePos).abs()).clamp(0.0, 1.0)
                            : null,
                        hasUnseenSettings: widget.hasUnseenSettings,
                        deletionBadge: widget.deletionBadge,
                        hasUser: widget.hasUser,
                        userAvatar: widget.userAvatar,
                        userName: widget.userName,
                        onTap: () {
                          if (i == widget.activeIndex) {
                            widget.onReselect?.call(i);
                          } else {
                            widget.onSelect(i);
                          }
                        },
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
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(31),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: nova.isDark ? 0.22 : 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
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
      ),
    );
  }
}

class _NavTabItem extends StatefulWidget {
  final int tabIndex;
  final bool isActive;
  final bool visualEffects;
  final String label;
  final Color unselectedColor;
  final Color accentColor;
  final Color bgPrimary;
  final Color selectedPillColor;
  final bool skipDrawSelector;
  final double? gestureSelectedOverride;
  final bool hasUnseenSettings;
  final String? deletionBadge;
  final bool hasUser;
  final String? userAvatar;
  final String userName;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.tabIndex,
    required this.isActive,
    required this.visualEffects,
    required this.label,
    required this.unselectedColor,
    required this.accentColor,
    required this.bgPrimary,
    required this.selectedPillColor,
    required this.skipDrawSelector,
    this.gestureSelectedOverride,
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

class _NavTabItemState extends State<_NavTabItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: widget.isActive ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant _NavTabItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gestureSelectedOverride != null &&
        widget.gestureSelectedOverride == null) {
      _ctrl.value = oldWidget.gestureSelectedOverride!.clamp(0.0, 1.0);
    }
    if (widget.isActive != oldWidget.isActive ||
        (oldWidget.gestureSelectedOverride != null &&
            widget.gestureSelectedOverride == null)) {
      if (!widget.visualEffects) {
        _ctrl.value = widget.isActive ? 1.0 : 0.0;
      } else {
        _ctrl.animateTo(
          widget.isActive ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final progress = _ctrl.value;
          final color = Color.lerp(
            widget.unselectedColor,
            widget.accentColor,
            progress,
          )!;

          Widget icon;
          switch (widget.tabIndex) {
            case 0:
              icon = TgMainTabsChatsIcon(
                size: 24,
                color: color,
                fillProgress: progress,
              );
              break;
            case 1:
              icon = TgMainTabsChessIcon(
                size: 24,
                color: color,
                fillProgress: progress,
              );
              break;
            case 2:
              icon = Stack(
                clipBehavior: Clip.none,
                children: [
                  TgMainTabsSettingsIcon(
                    size: 24,
                    color: color,
                    fillProgress: progress,
                  ),
                  if (widget.deletionBadge != null)
                    Positioned(
                      top: -3,
                      right: -7,
                      child: Container(
                        constraints:
                            const BoxConstraints(minWidth: 16, minHeight: 12),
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
                      fillProgress: progress,
                    );
          }

          final pillProgress = widget.gestureSelectedOverride ?? progress;
          final selectorAlpha = Curves.decelerate.transform(pillProgress);
          final selectorScale = lerpDouble(0.6, 1.0, pillProgress)!;

          return Stack(
            alignment: Alignment.center,
            children: [
              if (!widget.skipDrawSelector && pillProgress > 0.001)
                Positioned.fill(
                  child: Transform.scale(
                    scale: selectorScale,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.selectedPillColor.withValues(
                          alpha: widget.selectedPillColor.a * selectorAlpha,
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
                    fontWeight:
                        widget.isActive ? FontWeight.w600 : FontWeight.w500,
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
      final currentPage = position is PageMetrics
          ? (position.page ?? position.pixels / position.viewportDimension)
          : position.pixels / position.viewportDimension;
      final delta = currentPage - anchor;
      var targetPage = anchor;
      if (velocity.abs() >= 220.0) {
        if (velocity > 0 && delta >= -0.05) {
          targetPage = anchor + 1;
        } else if (velocity < 0 && delta <= 0.05) {
          targetPage = anchor - 1;
        }
      } else if (delta >= 0.33) {
        targetPage = anchor + 1;
      } else if (delta <= -0.33) {
        targetPage = anchor - 1;
      }
      targetPage = targetPage.clamp(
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
