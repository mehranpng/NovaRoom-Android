import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../services/chess_ws_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/chess_engine.dart';
import '../../utils/persian_format.dart';
import '../widgets/chess_board_widget.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/screen_transition.dart';

class ChessScreen extends StatefulWidget {
  const ChessScreen({super.key});

  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen> {
  String _tab = 'play';
  String _selectedTimeControl = '10+0';
  String _selectedColor = 'random';

  ChessGameView? _currentGame;
  List<ChessGameView> _history = [];
  List<ChessLeaderboardEntry> _leaderboard = [];
  bool _loadingLobby = true;
  bool _searchingMatch = false;

  late ChessWsService _chessWs;
  String? _connectedGameId;
  String? _latestEmoteText;
  Timer? _emoteTimer;
  Timer? _clockTimer;
  int _nowMs = DateTime.now().millisecondsSinceEpoch;

  ChessBoardState? _aiBoard;
  String _aiPlayerColor = 'white';
  int _aiDepth = 2;
  bool _aiThinking = false;
  List<String> _aiMoves = [];
  String? _aiResultText;

  static const List<String> _timeControls = ['1+0', '3+0', '3+2', '5+0', '10+0', '15+10', '30+0'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = AppScope.read(context);
      _chessWs = ChessWsService(api: state.api);
      _chessWs.onState = (game, _) {
        if (!mounted) return;
        setState(() {
          _currentGame = game;
          if (game.status != 'waiting') _searchingMatch = false;
        });
      };
      _chessWs.onEmote = (by, emote) {
        if (!mounted) return;
        const map = {
          'cry': '😭',
          'laugh': '😂',
          'mad': '😡',
          'nice': '👏',
          'cunning': '😏',
          'trol': '🤡',
        };
        setState(() => _latestEmoteText = '${by == 'white' ? 'سفید' : 'سیاه'}: ${map[emote] ?? emote}');
        _emoteTimer?.cancel();
        _emoteTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => _latestEmoteText = null);
        });
      };
      _chessWs.onError = (code) {
        state.showToast('خطای بازی: $code', type: 'error');
      };
      _loadLobby();
      if (state.activeChessGameId != null) {
        _openOnlineGame(state.activeChessGameId!);
      }
    });
    _clockTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted && (_currentGame?.status == 'active' || _currentGame?.status == 'waiting')) {
        setState(() => _nowMs = DateTime.now().millisecondsSinceEpoch);
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _emoteTimer?.cancel();
    _chessWs.disconnect();
    super.dispose();
  }

  Future<void> _loadLobby() async {
    final state = AppScope.read(context);
    setState(() => _loadingLobby = true);
    try {
      final res = await Future.wait([
        state.api.get('/chess/games/current'),
        state.api.get('/chess/games/history?limit=20'),
        state.api.get('/chess/leaderboard'),
      ]);
      if (!mounted) return;
      if (res[0] is Map && res[0]['game'] is Map) {
        _currentGame = ChessGameView.fromJson(Map<String, dynamic>.from(res[0]['game']));
        if (_currentGame!.status == 'waiting' && _currentGame!.matchmaking) {
          _searchingMatch = true;
        }
        if (state.activeChessGameId == null && (_currentGame!.status == 'active' || _currentGame!.status == 'waiting')) {
          _connectGame(_currentGame!.id);
        }
      }
      if (res[1] is Map && res[1]['games'] is List) {
        _history = (res[1]['games'] as List)
            .whereType<Map>()
            .map((e) => ChessGameView.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (res[2] is Map && res[2]['entries'] is List) {
        _leaderboard = (res[2]['entries'] as List)
            .whereType<Map>()
            .map((e) => ChessLeaderboardEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingLobby = false);
    }
  }

  void _connectGame(String gameId) {
    if (_connectedGameId == gameId) return;
    _connectedGameId = gameId;
    _chessWs.connect(gameId);
  }

  Future<void> _openOnlineGame(String gameId) async {
    final state = AppScope.read(context);
    state.activeChessGameId = gameId;
    try {
      final res = await state.api.get('/chess/games/${Uri.encodeComponent(gameId)}');
      if (!mounted) return;
      if (res is Map && res['game'] is Map) {
        setState(() => _currentGame = ChessGameView.fromJson(Map<String, dynamic>.from(res['game'])));
        _connectGame(gameId);
      }
    } catch (_) {}
  }

  Future<void> _startMatchmaking() async {
    final state = AppScope.read(context);
    setState(() => _searchingMatch = true);
    try {
      final res = await state.api.post('/chess/matchmaking');
      if (!mounted) return;
      if (res is Map && res['game'] is Map) {
        final game = ChessGameView.fromJson(Map<String, dynamic>.from(res['game']));
        setState(() {
          _currentGame = game;
          _searchingMatch = res['matched'] != true;
        });
        state.activeChessGameId = game.id;
        _connectGame(game.id);
      }
    } on ApiException catch (e) {
      setState(() => _searchingMatch = false);
      state.showToast(e.message, type: 'error');
    } catch (_) {
      setState(() => _searchingMatch = false);
    }
  }

  Future<void> _createFriendGame() async {
    final state = AppScope.read(context);
    try {
      final res = await state.api.post('/chess/games', body: {
        'color': _selectedColor,
        'timeControl': _selectedTimeControl,
      });
      if (!mounted) return;
      if (res is Map && res['game'] is Map) {
        final game = ChessGameView.fromJson(Map<String, dynamic>.from(res['game']));
        setState(() => _currentGame = game);
        state.activeChessGameId = game.id;
        _connectGame(game.id);
        _showInviteTargetSheet(game.id);
      }
    } on ApiException catch (e) {
      state.showToast(e.message, type: 'error');
    } catch (_) {}
  }

  void _showInviteTargetSheet(String gameId) {
    final state = AppScope.read(context);
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        height: 400,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        decoration: BoxDecoration(
          color: AppPalette.bgSecondary(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Text('ارسال دعوت به گفتگو یا گروه', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(ctx))),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: state.chats.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final chat = state.chats[i];
                    if (chat.isSavedMessages || chat.isOfficialChannel) return const SizedBox.shrink();
                    return IosTapButton(
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        try {
                          if (chat.isGroup) {
                            await state.api.post('/chess/games/${Uri.encodeComponent(gameId)}/invite-group',
                                body: {'targetChatId': chat.id});
                          } else {
                            await state.api.post('/chess/games/${Uri.encodeComponent(gameId)}/invite',
                                body: {'targetChatId': chat.otherUser.chatId});
                          }
                          state.showToast('دعوت‌نامه ارسال شد', type: 'success');
                        } catch (_) {
                          state.showToast('ارسال دعوت ناموفق بود', type: 'error');
                        }
                      },
                      padding: const EdgeInsets.all(10),
                      backgroundColor: AppPalette.bgPrimary(ctx),
                      borderRadius: BorderRadius.circular(14),
                      child: Row(
                        children: [
                          EncryptedAvatar(avatar: chat.otherUser.avatar, name: chat.otherUser.name, size: 36, isGroup: chat.isGroup),
                          const SizedBox(width: 10),
                          Expanded(child: Text(chat.otherUser.name, style: TextStyle(color: AppPalette.textPrimary(ctx), fontWeight: FontWeight.w600))),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _startAiGame({int depth = 2, String color = 'white'}) {
    final board = ChessBoardState.fromFen(ChessBoardState.initialFen);
    setState(() {
      _aiBoard = board;
      _aiPlayerColor = color;
      _aiDepth = depth;
      _aiMoves = [];
      _aiResultText = null;
      _aiThinking = false;
    });
    if (color == 'black') {
      _triggerAiMove();
    }
  }

  Future<void> _onAiHumanMove(String uci) async {
    final board = _aiBoard;
    if (board == null || _aiThinking || _aiResultText != null) return;
    final legal = board.generateLegalMoves();
    final matched = legal.where((m) => m.uci == uci).toList();
    if (matched.isEmpty) return;

    final next = board.applyMove(matched.first);
    setState(() {
      _aiBoard = next;
      _aiMoves.add(uci);
    });
    if (_checkAiGameOver(next)) return;
    await _triggerAiMove();
  }

  Future<void> _triggerAiMove() async {
    final board = _aiBoard;
    if (board == null) return;
    setState(() => _aiThinking = true);
    await Future.delayed(const Duration(milliseconds: 120));
    final best = board.pickBestMove(depth: _aiDepth);
    if (!mounted) return;
    if (best == null) {
      _checkAiGameOver(board);
      setState(() => _aiThinking = false);
      return;
    }
    final next = board.applyMove(best);
    setState(() {
      _aiBoard = next;
      _aiMoves.add(best.uci);
      _aiThinking = false;
    });
    _checkAiGameOver(next);
  }

  bool _checkAiGameOver(ChessBoardState state) {
    final legal = state.generateLegalMoves();
    if (legal.isEmpty) {
      if (state.isInCheck(state.turn)) {
        final winner = state.turn == 'white' ? 'سیاه' : 'سفید';
        setState(() => _aiResultText = 'کیش و مات! برنده: $winner');
      } else {
        setState(() => _aiResultText = 'پات (مساوی)');
      }
      return true;
    }
    return false;
  }

  String _formatClockMs(int? ms) {
    final clamped = ((ms ?? 0) / 1000).ceil().clamp(0, 86400);
    final m = (clamped ~/ 60).toString().padLeft(2, '0');
    final s = (clamped % 60).toString().padLeft(2, '0');
    return toPersianDigits('$m:$s');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    if (state.activeChessGameId != null && _currentGame != null && _currentGame!.id == state.activeChessGameId) {
      return _buildOnlineGameScreen(context, state, _currentGame!, accent);
    }

    if (_aiBoard != null) {
      return _buildAiGameScreen(context, accent);
    }

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        middle: const Text('شطرنج', style: TextStyle(fontWeight: FontWeight.w700)),
        trailing: IosTapButton(
          onPressed: _loadLobby,
          padding: const EdgeInsets.all(6),
          child: Icon(CupertinoIcons.refresh, size: 20, color: accent),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<String>(
                    groupValue: _tab,
                    children: const {
                      'play': Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Text('بازی', style: TextStyle(fontSize: 13))),
                      'leaderboard': Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Text('جدول رده‌بندی', style: TextStyle(fontSize: 13))),
                    },
                    onValueChanged: (v) {
                      if (v != null) setState(() => _tab = v);
                    },
                  ),
                ),
              ),
              Expanded(
                child: _loadingLobby
                    ? const Center(child: CupertinoActivityIndicator())
                    : _tab == 'play'
                        ? _buildLobbyTab(context, state, accent)
                        : _buildLeaderboardTab(context, accent),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLobbyTab(BuildContext context, dynamic state, Color accent) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        if (_currentGame != null && (_currentGame!.status == 'active' || _currentGame!.status == 'waiting')) ...[
          IosTapButton(
            onPressed: () {
              state.activeChessGameId = _currentGame!.id;
              _connectGame(_currentGame!.id);
              setState(() {});
            },
            padding: const EdgeInsets.all(14),
            backgroundColor: accent,
            borderRadius: BorderRadius.circular(18),
            child: Row(
              children: [
                const Text('♟', style: TextStyle(fontSize: 24, color: CupertinoColors.white)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _currentGame!.status == 'waiting' ? 'در انتظار حریف...' : 'بازی فعال دارید',
                        style: const TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      Text(
                        'زمان: ${toPersianDigits(_currentGame!.timeControl)}',
                        style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const Icon(CupertinoIcons.chevron_back, color: CupertinoColors.white, size: 18),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppPalette.bgSecondary(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppPalette.border(context), width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('بازی آنلاین با حریف تصادفی', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(context))),
              const SizedBox(height: 4),
              Text('رقابت سریع ۱۰+۰ ریتد', style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary(context))),
              const SizedBox(height: 12),
              IosTapButton(
                onPressed: _searchingMatch ? null : _startMatchmaking,
                disabled: _searchingMatch,
                backgroundColor: accent,
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Center(
                  child: _searchingMatch
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CupertinoActivityIndicator(color: CupertinoColors.white),
                            SizedBox(width: 8),
                            Text('در حال جستجوی حریف...', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                          ],
                        )
                      : const Text('جستجوی حریف آنلاین', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppPalette.bgSecondary(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppPalette.border(context), width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('دعوت از دوستان', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(context))),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _timeControls.map((tc) {
                  final active = _selectedTimeControl == tc;
                  return IosTapButton(
                    onPressed: () => setState(() => _selectedTimeControl = tc),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    backgroundColor: active ? accent : AppPalette.bgPrimary(context),
                    borderRadius: BorderRadius.circular(10),
                    child: Text(
                      toPersianDigits(tc),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: active ? CupertinoColors.white : AppPalette.textPrimary(context),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              CupertinoSlidingSegmentedControl<String>(
                groupValue: _selectedColor,
                children: const {
                  'white': Text('سفید', style: TextStyle(fontSize: 12.5)),
                  'random': Text('تصادفی', style: TextStyle(fontSize: 12.5)),
                  'black': Text('سیاه', style: TextStyle(fontSize: 12.5)),
                },
                onValueChanged: (v) {
                  if (v != null) setState(() => _selectedColor = v);
                },
              ),
              const SizedBox(height: 12),
              IosTapButton(
                onPressed: _createFriendGame,
                backgroundColor: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text('ساخت میز بازی و دعوت', style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppPalette.bgSecondary(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppPalette.border(context), width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('تمرین با هوش مصنوعی (آفلاین)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(context))),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: IosTapButton(
                      onPressed: () => _startAiGame(depth: 1),
                      backgroundColor: AppPalette.bgPrimary(context),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(child: Text('آسان', style: TextStyle(color: AppPalette.textPrimary(context)))),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: IosTapButton(
                      onPressed: () => _startAiGame(depth: 2),
                      backgroundColor: AppPalette.bgPrimary(context),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(child: Text('متوسط', style: TextStyle(color: AppPalette.textPrimary(context)))),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: IosTapButton(
                      onPressed: () => _startAiGame(depth: 3),
                      backgroundColor: AppPalette.bgPrimary(context),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(child: Text('سخت', style: TextStyle(color: AppPalette.textPrimary(context)))),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_history.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('تاریخچه بازی‌های اخیر', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppPalette.textSecondary(context))),
          const SizedBox(height: 8),
          ..._history.map((g) {
            final whiteName = g.playerInfo[g.whitePlayerId]?.name ?? 'سفید';
            final blackName = g.playerInfo[g.blackPlayerId]?.name ?? 'سیاه';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: IosTapButton(
                onPressed: () => _openOnlineGame(g.id),
                padding: const EdgeInsets.all(12),
                backgroundColor: AppPalette.bgSecondary(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppPalette.border(context), width: 0.5),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$whiteName مقابل $blackName', style: TextStyle(fontWeight: FontWeight.w600, color: AppPalette.textPrimary(context))),
                          Text('نتیجه: ${g.result ?? '-'} • زمان: ${toPersianDigits(g.timeControl)}',
                              style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(context))),
                        ],
                      ),
                    ),
                    Icon(CupertinoIcons.chevron_back, size: 16, color: AppPalette.textTertiary(context)),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildLeaderboardTab(BuildContext context, Color accent) {
    if (_leaderboard.isEmpty) {
      return Center(child: Text('اطلاعاتی ثبت نشده است', style: TextStyle(color: AppPalette.textSecondary(context))));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      itemCount: _leaderboard.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final item = _leaderboard[i];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppPalette.bgSecondary(ctx),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppPalette.border(ctx), width: 0.5),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: i == 0 ? const Color(0xFFFFD60A).withValues(alpha: 0.25) : AppPalette.bgPrimary(ctx),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  toPersianDigits(item.rank),
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppPalette.textPrimary(ctx)),
                ),
              ),
              const SizedBox(width: 10),
              EncryptedAvatar(
                avatar: item.user.avatar,
                name: item.user.name,
                size: 40,
                isChessChampion: i == 0,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(item.user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w600, color: AppPalette.textPrimary(ctx))),
                        ),
                        if (item.user.verified) ...[
                          const SizedBox(width: 4),
                          const VerifiedBadgeIcon(size: 14),
                        ],
                      ],
                    ),
                    Text(
                      '${toPersianDigits(item.wins)} برد • ${toPersianDigits(item.losses)} باخت • ${toPersianDigits(item.draws)} مساوی',
                      style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary(ctx)),
                    ),
                  ],
                ),
              ),
              Text(
                toPersianDigits(item.elo),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: accent),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOnlineGameScreen(BuildContext context, dynamic state, ChessGameView game, Color accent) {
    final myId = state.currentUser?.chatId ?? '';
    final myColor = game.whitePlayerId == myId ? 'white' : (game.blackPlayerId == myId ? 'black' : 'white');
    final oppColor = myColor == 'white' ? 'black' : 'white';
    final myPlayerId = myColor == 'white' ? game.whitePlayerId : game.blackPlayerId;
    final oppPlayerId = oppColor == 'white' ? game.whitePlayerId : game.blackPlayerId;
    final myInfo = myPlayerId != null ? game.playerInfo[myPlayerId] : null;
    final oppInfo = oppPlayerId != null ? game.playerInfo[oppPlayerId] : null;

    var myClock = myColor == 'white' ? game.whiteClockMs : game.blackClockMs;
    var oppClock = oppColor == 'white' ? game.whiteClockMs : game.blackClockMs;
    if (game.status == 'active' && game.lastMoveAt > 0) {
      final elapsed = (_nowMs - game.lastMoveAt).clamp(0, 86400000);
      if (game.turn == myColor && myClock != null) myClock = (myClock - elapsed).clamp(0, 86400000);
      if (game.turn == oppColor && oppClock != null) oppClock = (oppClock - elapsed).clamp(0, 86400000);
    }

    final isMyTurn = game.status == 'active' && game.turn == myColor;

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        middle: Text(
          game.status == 'finished'
              ? 'پایان بازی (${game.result ?? ''})'
              : (isMyTurn ? 'نوبت شما' : 'نوبت حریف'),
        ),
        leading: IosTapButton(
          onPressed: () {
            state.activeChessGameId = null;
            _chessWs.disconnect();
            _connectedGameId = null;
            setState(() {});
            _loadLobby();
          },
          padding: const EdgeInsets.all(6),
          child: Icon(CupertinoIcons.chevron_right, color: accent, size: 22),
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 90),
          children: [
            _playerBanner(
              context,
              name: oppInfo?.name ?? 'در انتظار حریف...',
              elo: oppInfo?.elo,
              clock: oppClock != null ? _formatClockMs(oppClock) : '--:--',
              active: game.status == 'active' && game.turn == oppColor,
              accent: accent,
            ),
            const SizedBox(height: 10),
            ChessBoardWidget(
              fen: game.fen,
              perspective: myColor,
              interactive: isMyTurn,
              lastMove: game.lastMove,
              inCheck: game.inCheck,
              onMove: (uci) => _chessWs.sendMove(uci),
            ),
            const SizedBox(height: 10),
            _playerBanner(
              context,
              name: myInfo?.name ?? state.currentUser?.name ?? 'شما',
              elo: myInfo?.elo,
              clock: myClock != null ? _formatClockMs(myClock) : '--:--',
              active: isMyTurn,
              accent: accent,
            ),
            if (_latestEmoteText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_latestEmoteText!, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: accent)),
              ),
            const SizedBox(height: 10),
            if (game.drawOfferedBy != null && game.drawOfferedBy != myColor && game.status == 'active')
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Expanded(child: Text('حریف پیشنهاد مساوی داده است', style: TextStyle(fontSize: 13))),
                    IosTapButton(
                      onPressed: _chessWs.acceptDraw,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      backgroundColor: AppPalette.success(context),
                      borderRadius: BorderRadius.circular(10),
                      child: const Text('قبول', style: TextStyle(color: CupertinoColors.white, fontSize: 12)),
                    ),
                    const SizedBox(width: 6),
                    IosTapButton(
                      onPressed: _chessWs.declineDraw,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      backgroundColor: AppPalette.danger(context),
                      borderRadius: BorderRadius.circular(10),
                      child: const Text('رد', style: TextStyle(color: CupertinoColors.white, fontSize: 12)),
                    ),
                  ],
                ),
              ),
            if (game.status == 'active')
              Row(
                children: [
                  Expanded(
                    child: IosTapButton(
                      onPressed: _chessWs.offerDraw,
                      backgroundColor: AppPalette.bgSecondary(context),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(child: Text('پیشنهاد مساوی', style: TextStyle(color: AppPalette.textPrimary(context), fontSize: 13))),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: IosTapButton(
                      onPressed: game.ply < 2 ? _chessWs.abort : _chessWs.resign,
                      backgroundColor: AppPalette.danger(context).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(
                        child: Text(
                          game.ply < 2 ? 'لغو بازی' : 'تسلیم',
                          style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            if (game.status == 'active') ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: const [
                  ('cry', '😭'),
                  ('laugh', '😂'),
                  ('mad', '😡'),
                  ('nice', '👏'),
                  ('cunning', '😏'),
                  ('trol', '🤡'),
                ].map((e) {
                  return IosTapButton(
                    onPressed: () => _chessWs.sendEmote(e.$1),
                    padding: const EdgeInsets.all(8),
                    backgroundColor: AppPalette.bgSecondary(context),
                    borderRadius: BorderRadius.circular(12),
                    child: Text(e.$2, style: const TextStyle(fontSize: 20)),
                  );
                }).toList(),
              ),
            ],
            if (game.moves.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppPalette.bgSecondary(context),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  textDirection: TextDirection.ltr,
                  children: List.generate(game.moves.length, (i) {
                    final prefix = i.isEven ? '${(i ~/ 2) + 1}. ' : '';
                    return Text(
                      '$prefix${game.moves[i].san}',
                      style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary(context)),
                    );
                  }),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAiGameScreen(BuildContext context, Color accent) {
    final board = _aiBoard!;
    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        middle: Text(_aiResultText ?? (_aiThinking ? 'هوش مصنوعی در حال فکر کردن...' : 'تمرین با هوش مصنوعی')),
        leading: IosTapButton(
          onPressed: () => setState(() => _aiBoard = null),
          padding: const EdgeInsets.all(6),
          child: Icon(CupertinoIcons.chevron_right, color: accent, size: 22),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              ChessBoardWidget(
                fen: board.toFen(),
                perspective: _aiPlayerColor,
                interactive: !_aiThinking && _aiResultText == null && board.turn == _aiPlayerColor,
                inCheck: board.isInCheck(board.turn),
                onMove: _onAiHumanMove,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: IosTapButton(
                      onPressed: () => _startAiGame(depth: _aiDepth, color: _aiPlayerColor),
                      backgroundColor: accent,
                      borderRadius: BorderRadius.circular(14),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: const Center(
                        child: Text('بازی جدید', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ],
              ),
              if (_aiMoves.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  _aiMoves.join('  '),
                  textDirection: TextDirection.ltr,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(context)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _playerBanner(
    BuildContext context, {
    required String name,
    int? elo,
    required String clock,
    required bool active,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppPalette.bgSecondary(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: active ? accent : AppPalette.border(context), width: active ? 1.5 : 0.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppPalette.textPrimary(context))),
                if (elo != null)
                  Text('امتیاز: ${toPersianDigits(elo)}', style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary(context))),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: active ? accent : AppPalette.bgPrimary(context),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              clock,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: active ? CupertinoColors.white : AppPalette.textPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
