import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../services/chess_cache.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/chess_helpers.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import '../widgets/shimmer_skeleton.dart';
import 'chess/chess_ai_game_screen.dart';
import 'chess/chess_online_game_screen.dart';
import 'chess/chess_shared_widgets.dart';
import 'chess/chess_user_profile_screen.dart';

class _DampedPullPhysics extends BouncingScrollPhysics {
  const _DampedPullPhysics({super.parent});

  @override
  _DampedPullPhysics applyTo(ScrollPhysics? ancestor) {
    return _DampedPullPhysics(parent: buildParent(ancestor));
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (position.pixels < 0 && offset > 0) {
      final over = -position.pixels;
      if (over >= 64) return 0.0;
      return offset * 0.35;
    }
    if (position.pixels <= 0 && offset > 0) {
      return offset * 0.45;
    }
    return super.applyPhysicsToUserOffset(position, offset);
  }
}

class ChessScreen extends StatefulWidget {
  final ValueChanged<bool>? onActiveMatchChanged;
  final Listenable? scrollToTopListenable;

  const ChessScreen({
    super.key,
    this.onActiveMatchChanged,
    this.scrollToTopListenable,
  });

  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen>
    with TickerProviderStateMixin {
  static const int _historyPageSize = 30;

  static const List<(String, List<String>)> _tcGroups = [
    ('بولت', ['1+0']),
    ('بلیتز', ['3+0', '3+2', '5+0']),
    ('رپید', ['10+0', '15+10']),
    ('کلاسیک', ['30+0']),
  ];

  final ScrollController _scrollController = ScrollController();

  String _listTab = 'history';
  String _selectedTimeControl = '10+0';
  String _selectedColor = 'random';

  ChessGameView? _currentGame;
  final List<ChessGameView> _history = [];
  bool _historyHasMore = false;
  bool _loadingMoreHistory = false;

  List<ChessLeaderboardEntry> _leaderboard = [];
  ChessLeaderboardStats _myStats = const ChessLeaderboardStats();
  bool _loadingLeaderboard = false;
  bool _leaderboardLoadedOnce = false;

  bool _loadingLobby = true;
  bool _refreshing = false;
  bool _pullArmed = false;
  double _pullExtent = 0.0;
  bool _startingOnline = false;
  bool _creatingFriendly = false;
  bool _hasSavedAiGame = false;

  int _nowMs = DateTime.now().millisecondsSinceEpoch;
  int _skewMs = 0;
  Timer? _waitingTicker;
  late final AnimationController _tabSlideCtrl;
  late final AnimationController _refreshSpacerCtrl;

  String? _pushedGameId;
  int _lastHandledEventVersion = -1;

  @override
  void initState() {
    super.initState();
    _tabSlideCtrl = AnimationController(
      vsync: this,
      duration: MotionCurves.standardDuration,
      value: 0.0,
    );
    _refreshSpacerCtrl = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
    final cache = ChessCache.instance;
    final lobbySnap = cache.getLobbySnapshot();
    if (lobbySnap != null) {
      _currentGame = lobbySnap.currentGame;
      _history.addAll(lobbySnap.history);
      _historyHasMore = lobbySnap.hasMore;
      _loadingLobby = false;
      if (_currentGame != null && _currentGame!.serverNow > 0) {
        _skewMs = _currentGame!.serverNow - _nowMs;
      }
    }
    final lbSnap = cache.getLeaderboardSnapshot();
    if (lbSnap != null) {
      _leaderboard = lbSnap.entries;
      _myStats = lbSnap.myStats;
      _leaderboardLoadedOnce = true;
    }

    _scrollController.addListener(_onScroll);
    widget.scrollToTopListenable?.addListener(_scrollToTop);
    _waitingTicker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      if (_currentGame?.status == 'waiting' && _currentGame?.matchmaking == true) {
        setState(() => _nowMs = DateTime.now().millisecondsSinceEpoch);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadLobby(force: false));
      unawaited(_checkSavedAiGame());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (_lastHandledEventVersion != state.chessEventVersion) {
      _lastHandledEventVersion = state.chessEventVersion;
      if (state.lastExpiredChessSearchId != null &&
          _currentGame?.id == state.lastExpiredChessSearchId) {
        _currentGame = null;
        unawaited(_loadLobby(force: true));
      }
    }
    final pendingId = state.activeChessGameId;
    if (pendingId != null && pendingId.isNotEmpty && _pushedGameId != pendingId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && state.activeChessGameId == pendingId && _pushedGameId != pendingId) {
          _openOnlineGame(pendingId);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant ChessScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToTopListenable != widget.scrollToTopListenable) {
      oldWidget.scrollToTopListenable?.removeListener(_scrollToTop);
      widget.scrollToTopListenable?.addListener(_scrollToTop);
    }
  }

  void _scrollToTop() {
    if (!mounted || !_scrollController.hasClients || _scrollController.offset <= 0) return;
    final visualEffects = AppScope.read(context).visualEffects;
    if (visualEffects) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(0.0);
    }
  }

  @override
  void dispose() {
    widget.scrollToTopListenable?.removeListener(_scrollToTop);
    _tabSlideCtrl.dispose();
    _refreshSpacerCtrl.dispose();
    _waitingTicker?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _listTab != 'history' || _loadingMoreHistory || !_historyHasMore) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 220) {
      unawaited(_loadMoreHistory());
    }
  }

  Future<void> _checkSavedAiGame() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final has = (prefs.getString(kSavedAiGameKey) ?? '').isNotEmpty;
      if (mounted && has != _hasSavedAiGame) {
        setState(() => _hasSavedAiGame = has);
      }
    } catch (_) {}
  }

  Future<void> _loadLobby({bool force = false}) async {
    final state = AppScope.read(context);
    final cache = ChessCache.instance;

    if (!force && cache.isLobbyFresh() && cache.getLobbySnapshot() != null) {
      await _fetchCurrentGame(state);
      if (_listTab == 'leaderboard' && !cache.isLeaderboardFresh()) {
        await _fetchLeaderboard(state);
      }
      if (mounted) unawaited(_checkSavedAiGame());
      return;
    }

    if (mounted && _history.isEmpty && _currentGame == null) {
      setState(() => _loadingLobby = true);
    }

    await Future.wait([
      _fetchCurrentGame(state),
      _fetchHistoryFirstPage(state),
      if (_listTab == 'leaderboard') _fetchLeaderboard(state),
    ]);

    if (mounted) {
      setState(() => _loadingLobby = false);
      unawaited(_checkSavedAiGame());
    }
  }

  Future<void> _fetchCurrentGame(AppState state) async {
    try {
      final res = await state.api.get('/chess/games/current');
      if (!mounted) return;
      ChessGameView? nextCurrent;
      if (res is Map && res['game'] is Map) {
        final parsed = ChessGameView.fromJson(Map<String, dynamic>.from(res['game']));
        if (!(ChessCache.instance.isCancelled(parsed.id) && parsed.status == 'waiting')) {
          nextCurrent = parsed;
        }
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      setState(() {
        _currentGame = nextCurrent;
        _nowMs = now;
        if (nextCurrent != null && nextCurrent.serverNow > 0) {
          _skewMs = nextCurrent.serverNow - now;
        }
      });
      ChessCache.instance.setLobbySnapshot(
        currentGame: nextCurrent,
        history: _history,
        hasMore: _historyHasMore,
      );
    } catch (_) {}
  }

  Future<void> _fetchHistoryFirstPage(AppState state) async {
    try {
      final res = await state.api.get('/chess/games/history?skip=0&limit=$_historyPageSize');
      if (!mounted) return;
      if (res is Map && res['games'] is List) {
        final games = (res['games'] as List)
            .whereType<Map>()
            .map((e) => ChessGameView.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        final hasMore = res['hasMore'] == true;
        setState(() {
          _history
            ..clear()
            ..addAll(games);
          _historyHasMore = hasMore;
        });
        ChessCache.instance.setLobbySnapshot(
          currentGame: _currentGame,
          history: games,
          hasMore: hasMore,
        );
      }
    } catch (_) {}
  }

  Future<void> _loadMoreHistory() async {
    if (_loadingMoreHistory || !_historyHasMore) return;
    final state = AppScope.read(context);
    setState(() => _loadingMoreHistory = true);
    try {
      final res = await state.api.get(
        '/chess/games/history?skip=${_history.length}&limit=$_historyPageSize',
      );
      if (!mounted) return;
      if (res is Map && res['games'] is List) {
        final next = (res['games'] as List)
            .whereType<Map>()
            .map((e) => ChessGameView.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        final seen = _history.map((g) => g.id).toSet();
        final hasMore = res['hasMore'] == true;
        setState(() {
          _history.addAll(next.where((g) => !seen.contains(g.id)));
          _historyHasMore = hasMore;
        });
        ChessCache.instance.setLobbySnapshot(
          currentGame: _currentGame,
          history: _history,
          hasMore: hasMore,
        );
      } else {
        setState(() => _historyHasMore = false);
      }
    } catch (_) {
      if (mounted) setState(() => _historyHasMore = false);
    } finally {
      if (mounted) setState(() => _loadingMoreHistory = false);
    }
  }

  Future<void> _fetchLeaderboard(AppState state) async {
    if (mounted && !_leaderboardLoadedOnce) {
      setState(() => _loadingLeaderboard = true);
    }
    try {
      final res = await state.api.get('/chess/leaderboard');
      if (!mounted) return;
      if (res is Map) {
        final entries = res['entries'] is List
            ? (res['entries'] as List)
                .whereType<Map>()
                .map((e) => ChessLeaderboardEntry.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : <ChessLeaderboardEntry>[];
        final stats = res['myStats'] is Map
            ? ChessLeaderboardStats.fromJson(Map<String, dynamic>.from(res['myStats']))
            : const ChessLeaderboardStats();
        ChessCache.instance.setLeaderboardSnapshot(entries: entries, myStats: stats);
        setState(() {
          _leaderboard = entries;
          _myStats = stats;
          _leaderboardLoadedOnce = true;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingLeaderboard = false);
    }
  }

  void _selectListTab(String id) {
    if (_listTab == id) return;
    setState(() => _listTab = id);
    _tabSlideCtrl.animateTo(
      id == 'leaderboard' ? 1.0 : 0.0,
      duration: MotionCurves.standardDuration,
      curve: MotionCurves.standard,
    );
    if (id == 'leaderboard' && !ChessCache.instance.isLeaderboardFresh()) {
      final state = AppScope.read(context);
      unawaited(_fetchLeaderboard(state));
    }
  }

  void _openOnlineGame(String gameId, {ChessGameView? initialGame}) {
    if (_pushedGameId == gameId) return;
    final state = AppScope.read(context);
    _pushedGameId = gameId;
    state.activeChessGameId = gameId;
    widget.onActiveMatchChanged?.call(true);

    pushChessSubpage(
      context,
      state,
      ChessOnlineGameScreen(
        gameId: gameId,
        initialGame: initialGame ?? ChessCache.instance.getGame(gameId),
        onExited: () {
          _pushedGameId = null;
          state.activeChessGameId = null;
          widget.onActiveMatchChanged?.call(false);
          if (mounted) unawaited(_loadLobby(force: false));
        },
      ),
    );
  }

  Future<void> _openAiGame() async {
    final state = AppScope.read(context);
    widget.onActiveMatchChanged?.call(true);
    await pushChessSubpage(
      context,
      state,
      const ChessAiGameScreen(),
    );
    if (mounted) {
      widget.onActiveMatchChanged?.call(false);
      await _checkSavedAiGame();
    }
  }

  Future<void> _startMatchmaking() async {
    if (_startingOnline) return;
    final state = AppScope.read(context);
    setState(() => _startingOnline = true);
    unawaited(state.notifications.cancelChessOnlineNotification());
    try {
      final res = await state.api.post('/chess/matchmaking');
      if (!mounted) return;
      if (res is Map && res['game'] is Map) {
        final game = ChessGameView.fromJson(Map<String, dynamic>.from(res['game']));
        ChessCache.instance.setGame(game);
        setState(() => _currentGame = game);
        _openOnlineGame(game.id, initialGame: game);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.message == 'already_in_game') {
        unawaited(_loadLobby(force: true));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('شروع بازی آنلاین انجام نشد')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('شروع بازی آنلاین انجام نشد')),
        );
      }
    } finally {
      if (mounted) setState(() => _startingOnline = false);
    }
  }

  Future<void> _createFriendlyGame() async {
    if (_creatingFriendly) return;
    final state = AppScope.read(context);
    setState(() => _creatingFriendly = true);
    try {
      final res = await state.api.post('/chess/games', body: {
        'color': _selectedColor,
        'timeControl': _selectedTimeControl,
      });
      if (!mounted) return;
      if (res is Map && res['game'] is Map) {
        final game = ChessGameView.fromJson(Map<String, dynamic>.from(res['game']));
        ChessCache.instance.setGame(game);
        setState(() => _currentGame = game);
        _openOnlineGame(game.id, initialGame: game);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.message == 'already_in_game') {
        unawaited(_loadLobby(force: true));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ساخت بازی انجام نشد')),
        );
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _creatingFriendly = false);
    }
  }

  Future<void> _cancelCurrentWaiting() async {
    final g = _currentGame;
    if (g == null) return;
    final state = AppScope.read(context);
    ChessCache.instance.markCancelled(g.id);
    setState(() => _currentGame = null);
    try {
      await state.api.delete('/chess/games/${Uri.encodeComponent(g.id)}');
    } catch (_) {}
    if (mounted) unawaited(_loadLobby(force: true));
  }

  void _triggerPullRefresh() {
    if (_refreshing) return;
    _pullArmed = false;
    scheduleMicrotask(() {
      if (!mounted || _refreshing) return;
      final currentPull = _scrollController.hasClients
          ? (-_scrollController.position.pixels).clamp(0.0, 68.0)
          : _pullExtent;
      _refreshSpacerCtrl.value = currentPull;
      if (_scrollController.hasClients && _scrollController.position.pixels < 0) {
        _scrollController.jumpTo(0.0);
      }
      unawaited(_onPullRefresh());
    });
  }

  Future<void> _onPullRefresh() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _pullArmed = false;
      _pullExtent = 0.0;
    });
    unawaited(
      _refreshSpacerCtrl.animateTo(
        46.0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      ),
    );
    await Future.wait([
      _loadLobby(force: true),
      Future<void>.delayed(const Duration(milliseconds: 450)),
    ]);
    if (!mounted) return;
    await _refreshSpacerCtrl.animateTo(
      0.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
    if (mounted) {
      setState(() => _refreshing = false);
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_refreshing) return false;
    if (notification is ScrollUpdateNotification) {
      final px = notification.metrics.pixels;
      if (notification.dragDetails != null) {
        if (px < 0) {
          final next = (-px).clamp(0.0, 68.0);
          final armed = next >= 40.0;
          if ((next - _pullExtent).abs() > 1.0 || armed != _pullArmed) {
            setState(() {
              _pullExtent = next;
              _pullArmed = armed;
            });
          }
        } else if (_pullExtent > 0 || _pullArmed) {
          setState(() {
            _pullExtent = 0.0;
            _pullArmed = false;
          });
        }
      } else {
        if (_pullArmed) {
          _triggerPullRefresh();
        } else {
          final next = px < 0 ? (-px).clamp(0.0, 68.0) : 0.0;
          if ((next - _pullExtent).abs() > 1.0) {
            setState(() => _pullExtent = next);
          }
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (_pullArmed) {
        _triggerPullRefresh();
      } else if (_pullExtent > 0) {
        setState(() => _pullExtent = 0.0);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;

    final onlineActive = _currentGame?.matchmaking == true;
    final friendlyActive = _currentGame != null && !onlineActive;
    final waitingLeftMs = (_currentGame?.status == 'waiting' &&
            _currentGame?.matchmaking == true &&
            _currentGame?.waitingDeadline != null)
        ? (_currentGame!.waitingDeadline! - (_nowMs + _skewMs)).clamp(0, 86400000)
        : null;

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: NovaSimpleHeaderScaffold(
        title: 'شطرنج',
        showBack: false,
        extraTopOffset: hasMusic ? 56.0 : 0.0,
        bodyBuilder: (context, topPadding) {
          return Stack(
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: _handleScrollNotification,
                child: ListView(
                  controller: _scrollController,
                  physics: const _DampedPullPhysics(parent: AlwaysScrollableScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(16, topPadding + 4, 16, 108 + pad.bottom),
                  children: [
                    AnimatedBuilder(
                      animation: _refreshSpacerCtrl,
                      builder: (context, _) => SizedBox(
                        height: _refreshSpacerCtrl.value.clamp(0.0, 68.0),
                      ),
                    ),
              _card(
                nova,
                highlighted: onlineActive,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: nova.accentSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: PlumpyChessIcon(color: nova.accent, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('بازی آنلاین', style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w800)),
                              if (onlineActive && _currentGame != null && _currentGame!.status == 'waiting')
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'رپید • ${formatChessTimeControl(_currentGame!.timeControl)} • در جستجوی حریف',
                                      style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
                                    ),
                                    ChessAnimatedEllipsis(
                                      color: nova.textSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  onlineActive && _currentGame != null
                                      ? 'رپید • ${formatChessTimeControl(_currentGame!.timeControl)} • در حال بازی'
                                      : 'رپید • ۱۰ دقیقه • مهره تصادفی',
                                  style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
                                ),
                            ],
                          ),
                        ),
                        if (onlineActive && waitingLeftMs != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: nova.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              formatChessClock(waitingLeftMs),
                              textDirection: TextDirection.ltr,
                              style: TextStyle(color: nova.accent, fontWeight: FontWeight.w800, fontSize: 12.5),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (onlineActive && _currentGame != null)
                      Row(
                        children: [
                          Expanded(
                            child: NovaTapButton(
                              onPressed: () => _openOnlineGame(_currentGame!.id, initialGame: _currentGame),
                              color: nova.accent,
                              borderRadius: BorderRadius.circular(999),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(
                                  _currentGame!.status == 'waiting' ? 'ادامه جستجو' : 'ادامه بازی',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                          if (_currentGame!.status == 'waiting') ...[
                            const SizedBox(width: 8),
                            NovaTapButton(
                              onPressed: _cancelCurrentWaiting,
                              color: AppPalette.danger(context).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              child: Text(
                                'لغو جستجو',
                                style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ],
                      )
                    else
                      NovaTapButton(
                        onPressed: (_startingOnline || _creatingFriendly || _currentGame != null)
                            ? null
                            : _startMatchmaking,
                        color: (_currentGame != null) ? nova.bgTertiary : nova.accent,
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Center(
                          child: _startingOnline
                              ? const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                                    SizedBox(width: 8),
                                    Text('در حال یافتن حریف', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                                    ChessAnimatedEllipsis(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                                  ],
                                )
                              : Text(
                                  'شروع بازی آنلاین',
                                  style: TextStyle(
                                    color: _currentGame != null ? nova.textTertiary : Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _card(
                nova,
                highlighted: friendlyActive,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: const PlumpyFriendlyChessIcon(color: Color(0xFF22C55E), size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('بازی دوستانه', style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w800)),
                              if (friendlyActive && _currentGame != null && _currentGame!.status == 'waiting')
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${formatChessTimeControl(_currentGame!.timeControl)} • منتظر حریف',
                                      style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
                                    ),
                                    ChessAnimatedEllipsis(
                                      color: nova.textSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  friendlyActive && _currentGame != null
                                      ? '${formatChessTimeControl(_currentGame!.timeControl)} • در حال بازی'
                                      : 'ساخت میز اختصاصی و ارسال دعوت',
                                  style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (friendlyActive && _currentGame != null)
                      Row(
                        children: [
                          Expanded(
                            child: NovaTapButton(
                              onPressed: () => _openOnlineGame(_currentGame!.id, initialGame: _currentGame),
                              color: nova.accent,
                              borderRadius: BorderRadius.circular(999),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: const Center(
                                child: Text('ادامه بازی', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ),
                          if (_currentGame!.status == 'waiting') ...[
                            const SizedBox(width: 8),
                            NovaTapButton(
                              onPressed: _cancelCurrentWaiting,
                              color: AppPalette.danger(context).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              child: Text(
                                'لغو',
                                style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ],
                      )
                    else ...[
                      for (final g in _tcGroups)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 52,
                                child: Text(g.$1, style: TextStyle(color: nova.textTertiary, fontSize: 11.5, fontWeight: FontWeight.w600)),
                              ),
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: g.$2.map((tc) {
                                    final active = _selectedTimeControl == tc;
                                    return NovaTapButton(
                                      onPressed: () => setState(() => _selectedTimeControl = tc),
                                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                      borderRadius: BorderRadius.circular(999),
                                      color: active ? nova.accent : nova.bgTertiary,
                                      child: Text(
                                        toPersianDigits(tc),
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: active ? Colors.white : nova.textPrimary,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (final c in [('white', 'سفید'), ('random', 'تصادفی'), ('black', 'سیاه')])
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: NovaTapButton(
                                  onPressed: () => setState(() => _selectedColor = c.$1),
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  borderRadius: BorderRadius.circular(999),
                                  color: _selectedColor == c.$1 ? nova.accentSoft : nova.bgTertiary,
                                  child: Center(
                                    child: Text(
                                      c.$2,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: _selectedColor == c.$1 ? nova.accent : nova.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      NovaTapButton(
                        onPressed: (_creatingFriendly || _startingOnline || _currentGame != null)
                            ? null
                            : _createFriendlyGame,
                        color: _currentGame != null ? nova.bgTertiary : nova.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: _creatingFriendly
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: nova.accent),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'در حال ساخت بازی',
                                      style: TextStyle(
                                        color: nova.accent,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    ChessAnimatedEllipsis(
                                      color: nova.accent,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ],
                                )
                              : Text(
                                  'ساخت بازی',
                                  style: TextStyle(
                                    color: _currentGame != null ? nova.textTertiary : nova.accent,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _card(
                nova,
                highlighted: _hasSavedAiGame,
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset('assets/images/stockfish.webp', width: 48, height: 48, fit: BoxFit.cover),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('استاک‌فیش', style: TextStyle(color: nova.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w800)),
                          Text('موتور هوشمند تمرین آفلاین', style: TextStyle(color: nova.textSecondary, fontSize: 12)),
                        ],
                      ),
                    ),
                    NovaTapButton(
                      onPressed: _openAiGame,
                      color: nova.accent,
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      child: Text(
                        _hasSavedAiGame ? 'ادامه بازی' : 'بازی با ربات',
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: nova.bgTertiary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    _lobbyTabBtn(nova, 'history', 'سابقه'),
                    _lobbyTabBtn(nova, 'leaderboard', 'لیدربرد'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ClipRect(
                child: AnimatedSize(
                  duration: MotionCurves.standardDuration,
                  curve: MotionCurves.standard,
                  alignment: Alignment.topCenter,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      return AnimatedBuilder(
                        animation: _tabSlideCtrl,
                        builder: (context, _) {
                          final t = _tabSlideCtrl.value;
                          final histWidget = _loadingLobby
                              ? _buildHistorySkeleton(nova)
                              : _buildHistoryList(state, nova);
                          final lbWidget = _loadingLobby
                              ? _buildLeaderboardSkeleton(nova)
                              : _buildLeaderboardList(state, nova);

                          if (t <= 0.0) return histWidget;
                          if (t >= 1.0) return lbWidget;

                          return Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              Transform.translate(
                                offset: Offset(t * w, 0),
                                child: histWidget,
                              ),
                              Transform.translate(
                                offset: Offset((t - 1.0) * w, 0),
                                child: lbWidget,
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: topPadding,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _refreshSpacerCtrl,
              builder: (context, _) {
                final spacer = _refreshSpacerCtrl.value.clamp(0.0, 68.0);
                final effectiveHeight =
                    (_refreshing || spacer > 0.5) ? spacer : _pullExtent.clamp(0.0, 68.0);
                if (effectiveHeight <= 8.0) return const SizedBox.shrink();
                final progress = _refreshing
                    ? (spacer / 46.0).clamp(0.0, 1.0)
                    : ((_pullExtent - 8.0) / 36.0).clamp(0.0, 1.0);
                return SizedBox(
                  height: effectiveHeight,
                  child: Center(
                    child: Opacity(
                      opacity: progress,
                      child: Transform.scale(
                        scale: 0.72 + 0.28 * progress,
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: nova.accent,
                            value: _refreshing ? null : (_pullExtent / 44.0).clamp(0.0, 1.0),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  },
      ),
    );
  }

  Widget _buildHistorySkeleton(NovaColors nova, {Key? key}) {
    return Column(
      key: key,
      children: List.generate(
        5,
        (_) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: nova.borderPrimary, width: 0.7),
          ),
          child: const Row(
            children: [
              ShimmerBox(width: 42, height: 42, borderRadius: BorderRadius.all(Radius.circular(999))),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 120, height: 13, borderRadius: BorderRadius.all(Radius.circular(6))),
                    SizedBox(height: 6),
                    ShimmerBox(width: 170, height: 11, borderRadius: BorderRadius.all(Radius.circular(6))),
                  ],
                ),
              ),
              ShimmerBox(width: 48, height: 24, borderRadius: BorderRadius.all(Radius.circular(999))),
              SizedBox(width: 6),
              ShimmerBox(width: 32, height: 32, borderRadius: BorderRadius.all(Radius.circular(999))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeaderboardSkeleton(NovaColors nova, {Key? key}) {
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          nova,
          child: const Row(
            children: [
              ShimmerBox(width: 42, height: 42, borderRadius: BorderRadius.all(Radius.circular(999))),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 110, height: 13, borderRadius: BorderRadius.all(Radius.circular(6))),
                    SizedBox(height: 6),
                    ShimmerBox(width: 165, height: 11, borderRadius: BorderRadius.all(Radius.circular(6))),
                  ],
                ),
              ),
              ShimmerBox(width: 72, height: 26, borderRadius: BorderRadius.all(Radius.circular(999))),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _tgCardList(
          nova,
          children: List.generate(
            6,
            (_) => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  ShimmerBox(width: 24, height: 14, borderRadius: BorderRadius.all(Radius.circular(6))),
                  SizedBox(width: 10),
                  ShimmerBox(width: 40, height: 40, borderRadius: BorderRadius.all(Radius.circular(999))),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(width: 115, height: 13, borderRadius: BorderRadius.all(Radius.circular(6))),
                        SizedBox(height: 6),
                        ShimmerBox(width: 155, height: 11, borderRadius: BorderRadius.all(Radius.circular(6))),
                      ],
                    ),
                  ),
                  ShimmerBox(width: 50, height: 24, borderRadius: BorderRadius.all(Radius.circular(999))),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _lobbyTabBtn(NovaColors nova, String id, String label) {
    final active = _listTab == id;
    return Expanded(
      child: NovaTapButton(
        onPressed: () => _selectListTab(id),
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: MotionCurves.fast,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? nova.bgSecondary : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? nova.accent : nova.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryList(AppState state, NovaColors nova) {
    if (_history.isEmpty) {
      return Padding(
        key: const ValueKey('history_empty'),
        padding: const EdgeInsets.all(28),
        child: Center(
          child: Text('هنوز مسابقه‌ای ثبت نشده است', style: TextStyle(color: nova.textSecondary)),
        ),
      );
    }

    final myId = state.currentUser?.chatId;
    return Column(
      key: const ValueKey('history_list'),
      children: [
        for (final g in _history) _historyRow(state, nova, g, myId),
        if (_loadingMoreHistory)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Center(child: CircularProgressIndicator(color: nova.accent)),
          ),
      ],
    );
  }

  Widget _historyRow(AppState state, NovaColors nova, ChessGameView g, String? myId) {
    final isWhite = g.whitePlayerId == myId;
    final myColor = isWhite ? 'white' : 'black';
    final oppId = isWhite ? g.blackPlayerId : g.whitePlayerId;
    final opp = oppId != null ? g.playerInfo[oppId] : null;
    final won = (g.result == '1-0' && isWhite) || (g.result == '0-1' && !isWhite);
    final draw = g.result == '1/2-1/2';
    final label = g.result == '*' ? 'لغو شده' : (draw ? 'مساوی' : (won ? 'برد' : 'باخت'));
    final badgeColor = g.result == '*'
        ? nova.textTertiary
        : (draw ? const Color(0xFFF59E0B) : (won ? AppPalette.success(context) : AppPalette.danger(context)));

    final reason = describeChessReason(g.reason);
    final moveCount = (g.ply / 2).ceil();
    final ratingChange = g.ratingChanges?[myColor];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NovaTapButton(
        onPressed: () => _openOnlineGame(g.id, initialGame: g),
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(999),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            if (opp?.isGuest == true)
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: nova.bgTertiary, shape: BoxShape.circle),
                child: Icon(Icons.person_outline_rounded, color: nova.textSecondary, size: 20),
              )
            else
              EncryptedAvatar(
                avatar: opp?.avatar,
                name: opp?.name ?? 'مهمان',
                size: 42,
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    opp?.name ?? 'حریف مهمان',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: nova.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${formatChessTimeControl(g.timeControl)}${reason.isNotEmpty ? ' • $reason' : ''} • ${toPersianDigits(moveCount)} حرکت',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: nova.textSecondary, fontSize: 12),
                        ),
                      ),
                      if (ratingChange != null && ratingChange.delta != 0) ...[
                        Text(
                          ' • ${ratingChange.delta > 0 ? '+' : '−'}${toPersianDigits(ratingChange.delta.abs())}',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: ratingChange.delta > 0
                                ? AppPalette.success(context)
                                : AppPalette.danger(context),
                          ),
                        ),
                      ] else if (!g.rated && g.result != '*') ...[
                        Text(
                          ' • بدون امتیاز',
                          style: TextStyle(color: nova.textTertiary, fontSize: 11.5),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                label,
                style: TextStyle(color: badgeColor, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 6),
            NovaTapButton(
              onPressed: () => showChessShareChatSheet(
                context,
                state: state,
                gameId: g.id,
                isShareFinished: true,
              ),
              padding: const EdgeInsets.all(8),
              color: nova.bgTertiary,
              borderRadius: BorderRadius.circular(999),
              child: Icon(Icons.share_rounded, size: 17, color: nova.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeaderboardList(AppState state, NovaColors nova) {
    final user = state.currentUser;
    if (_loadingLeaderboard && !_leaderboardLoadedOnce) {
      return _buildLeaderboardSkeleton(nova, key: const ValueKey('leaderboard_loading'));
    }

    return Column(
      key: const ValueKey('leaderboard_list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (user != null) ...[
          _card(
            nova,
            child: Row(
              children: [
                EncryptedAvatar(
                  avatar: user.avatar,
                  name: user.name,
                  size: 42,
                  isChessChampion: _myStats.rank == 1,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700, fontSize: 14.5),
                            ),
                          ),
                          if (_myStats.rank != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: nova.bgTertiary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '#${toPersianDigits(_myStats.rank!)}',
                                style: TextStyle(color: nova.textSecondary, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'برد: ${toPersianDigits(_myStats.wins)} · مساوی: ${toPersianDigits(_myStats.draws)} · باخت: ${toPersianDigits(_myStats.losses)}',
                        style: TextStyle(color: nova.textSecondary, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: nova.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'امتیاز ${toPersianDigits(_myStats.elo)}',
                    style: TextStyle(color: nova.accent, fontWeight: FontWeight.w800, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_leaderboard.isEmpty)
          Padding(
            padding: const EdgeInsets.all(28),
            child: Center(child: Text('لیدربرد خالی است', style: TextStyle(color: nova.textSecondary))),
          )
        else
          _tgCardList(
            nova,
            children: _leaderboard.map((item) {
              final isChamp = item.rank == 1;
              final isMe = item.user.chatId == user?.chatId;
              final rowContent = Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      toPersianDigits(item.rank),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: isChamp ? const Color(0xFFF59E0B) : nova.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  EncryptedAvatar(
                    avatar: item.user.avatar,
                    name: item.user.name,
                    size: 40,
                    isChessChampion: isChamp,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                item.user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                            ),
                            if (item.user.verified) ...[
                              const SizedBox(width: 4),
                              const VerifiedBadge(size: 13),
                            ],
                            if (isChamp) ...[
                              const SizedBox(width: 4),
                              const ChessChampionBadge(size: 17.5),
                            ],
                          ],
                        ),
                        Text(
                          '${toPersianDigits(item.wins)} برد · ${toPersianDigits(item.draws)} مساوی · ${toPersianDigits(item.losses)} باخت',
                          style: TextStyle(color: nova.textSecondary, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: nova.accentSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      toPersianDigits(item.elo),
                      style: TextStyle(color: nova.accent, fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
                ],
              );

              if (isMe) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: rowContent,
                );
              }
              return NovaTapButton(
                onPressed: () => pushChessSubpage(context, state, ChessUserProfileScreen(entry: item)),
                minScale: 1.0,
                borderRadius: BorderRadius.zero,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: rowContent,
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _card(NovaColors nova, {required Widget child, bool highlighted = false}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: highlighted ? nova.accent : nova.borderPrimary,
          width: highlighted ? 1.2 : 0.7,
        ),
      ),
      child: child,
    );
  }

  Widget _tgCardList(NovaColors nova, {required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: nova.borderPrimary, width: 0.7),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 0.7, thickness: 0.7, indent: 64, color: nova.borderPrimary),
            children[i],
          ],
        ],
      ),
    );
  }
}
