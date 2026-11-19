import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../services/chess_ws_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/chess_engine.dart';
import '../../utils/persian_format.dart';
import '../widgets/chess_board_widget.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import 'contact_group_info_screen.dart';

class ChessScreen extends StatefulWidget {
  final ValueChanged<bool>? onActiveMatchChanged;

  const ChessScreen({super.key, this.onActiveMatchChanged});

  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen> {
  String _listTab = 'history';
  String _selectedTimeControl = '10+0';
  String _selectedColor = 'random';

  ChessGameView? _currentGame;
  List<ChessGameView> _history = [];
  List<ChessLeaderboardEntry> _leaderboard = [];
  bool _loadingLobby = true;
  bool _searchingMatch = false;

  late ChessWsService _chessWs;
  String? _connectedGameId;
  String? _activeEmoteKey;
  String? _activeEmoteBy;
  Timer? _emoteTimer;
  Timer? _clockTimer;
  int _nowMs = DateTime.now().millisecondsSinceEpoch;

  ChessBoardState? _aiBoard;
  String _aiPlayerColor = 'white';
  int _aiDepth = 2;
  bool _aiThinking = false;
  String? _aiResultText;

  static const _tcGroups = [
    ('بولت', ['1+0']),
    ('بلیتز', ['3+0', '3+2', '5+0']),
    ('رپید', ['10+0', '15+10']),
    ('کلاسیک', ['30+0']),
  ];

  static const _aiDifficulties = [
    (1, 'مبتدی'),
    (2, 'آسان'),
    (2, 'متوسط'),
    (3, 'سخت'),
    (3, 'حرفه‌ای'),
  ];

  static const _emotes = [
    ('nice', '👏'),
    ('laugh', '😂'),
    ('cunning', '😏'),
    ('trol', '🤡'),
    ('mad', '😡'),
    ('cry', '😭'),
  ];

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
        _notifyMatchVisibility();
      };
      _chessWs.onEmote = (by, emote) {
        if (!mounted) return;
        setState(() {
          _activeEmoteBy = by;
          _activeEmoteKey = emote;
        });
        _emoteTimer?.cancel();
        _emoteTimer = Timer(const Duration(milliseconds: 3200), () {
          if (mounted) {
            setState(() {
              _activeEmoteKey = null;
              _activeEmoteBy = null;
            });
          }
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

  void _notifyMatchVisibility() {
    final state = AppScope.read(context);
    final inOnline = state.activeChessGameId != null &&
        _currentGame != null &&
        _currentGame!.id == state.activeChessGameId;
    final inAi = _aiBoard != null;
    widget.onActiveMatchChanged?.call(inOnline || inAi);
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
      } else {
        _currentGame = null;
        _searchingMatch = false;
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
      if (mounted) {
        setState(() => _loadingLobby = false);
        _notifyMatchVisibility();
      }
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
        _notifyMatchVisibility();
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
        _notifyMatchVisibility();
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
        _notifyMatchVisibility();
        _showInviteTargetSheet(game.id);
      }
    } on ApiException catch (e) {
      state.showToast(e.message, type: 'error');
    }
  }

  void _showInviteTargetSheet(String gameId) {
    final state = AppScope.read(context);
    final nova = AppPalette.of(context);
    final candidates = state.chats
        .where((c) => !c.isSavedMessages && !c.isOfficialChannel)
        .toList();

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: 390,
          child: Column(
            children: [
              Text(
                'ارسال دعوت به گفتگو',
                style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: candidates.length,
                  itemBuilder: (cCtx, i) {
                    final chat = candidates[i];
                    return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      leading: EncryptedAvatar(
                        avatar: chat.otherUser.avatar,
                        name: chat.otherUser.name,
                        size: 40,
                        isGroup: chat.isGroup,
                      ),
                      title: Text(chat.otherUser.name, style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600)),
                      trailing: Icon(Icons.send_rounded, color: nova.accent, size: 19),
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        try {
                          if (chat.isGroup) {
                            await state.api.post(
                              '/chess/games/${Uri.encodeComponent(gameId)}/invite-group',
                              body: {'targetChatId': chat.id},
                            );
                          } else {
                            await state.api.post(
                              '/chess/games/${Uri.encodeComponent(gameId)}/invite',
                              body: {'targetChatId': chat.otherUser.chatId},
                            );
                          }
                          state.showToast('دعوت‌نامه ارسال شد', type: 'success');
                        } catch (_) {
                          state.showToast('ارسال دعوت ناموفق بود', type: 'error');
                        }
                      },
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

  void _showAiSetupSheet() {
    final nova = AppPalette.of(context);
    var chosenDepthIdx = 1;
    var chosenColor = 'white';

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset('assets/images/stockfish.webp', width: 44, height: 44, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('استاک‌فیش', style: TextStyle(color: nova.textPrimary, fontSize: 16.5, fontWeight: FontWeight.w800)),
                          Text('تنظیمات بازی با ربات', style: TextStyle(color: nova.textSecondary, fontSize: 12.5)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('سطح دشواری', style: TextStyle(color: nova.textSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(_aiDifficulties.length, (i) {
                      final active = chosenDepthIdx == i;
                      return NovaTapButton(
                        onPressed: () => setSheetState(() => chosenDepthIdx = i),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        borderRadius: BorderRadius.circular(999),
                        color: active ? nova.accent : nova.bgTertiary,
                        child: Text(
                          _aiDifficulties[i].$2,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : nova.textPrimary,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  Text('مهره شما', style: TextStyle(color: nova.textSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final c in [('white', 'سفید'), ('black', 'سیاه')])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: NovaTapButton(
                              onPressed: () => setSheetState(() => chosenColor = c.$1),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              borderRadius: BorderRadius.circular(999),
                              color: chosenColor == c.$1 ? nova.accent : nova.bgTertiary,
                              child: Center(
                                child: Text(
                                  c.$2,
                                  style: TextStyle(
                                    color: chosenColor == c.$1 ? Colors.white : nova.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  NovaTapButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _startAiGame(depth: _aiDifficulties[chosenDepthIdx].$1, color: chosenColor);
                    },
                    color: nova.accent,
                    borderRadius: BorderRadius.circular(9999),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: const Center(
                      child: Text('شروع بازی', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _startAiGame({int depth = 2, String color = 'white'}) {
    final board = ChessBoardState.fromFen(ChessBoardState.initialFen);
    setState(() {
      _aiBoard = board;
      _aiPlayerColor = color;
      _aiDepth = depth;
      _aiResultText = null;
      _aiThinking = false;
    });
    _notifyMatchVisibility();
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
    setState(() => _aiBoard = next);
    if (_checkAiGameOver(next)) return;
    await _triggerAiMove();
  }

  Future<void> _triggerAiMove() async {
    final board = _aiBoard;
    if (board == null) return;
    setState(() => _aiThinking = true);
    await Future.delayed(const Duration(milliseconds: 140));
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
    final nova = AppPalette.of(context);

    if (state.activeChessGameId != null &&
        _currentGame != null &&
        _currentGame!.id == state.activeChessGameId) {
      return _buildOnlineGameScreen(context, state, _currentGame!, nova);
    }

    if (_aiBoard != null) {
      return _buildAiGameScreen(context, nova);
    }

    return _buildLobbyScreen(context, state, nova);
  }

  Widget _buildLobbyScreen(BuildContext context, AppState state, NovaColors nova) {
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;
    final headerTop = pad.top + (hasMusic ? 60.0 : 8.0);
    final hasWaitingOnline = _currentGame != null &&
        (_currentGame!.status == 'waiting' || _currentGame!.status == 'active');

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: Stack(
        children: [
          RefreshIndicator(
            color: nova.accent,
            edgeOffset: headerTop + 56,
            onRefresh: _loadLobby,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, headerTop + 66, 16, 108 + pad.bottom),
              children: [
                _card(
                  nova,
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
                            child: Icon(Icons.public_rounded, color: nova.accent, size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('بازی آنلاین', style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w800)),
                                Text('رپید • ۱۰ دقیقه • مهره تصادفی', style: TextStyle(color: nova.textSecondary, fontSize: 12.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (hasWaitingOnline)
                        Row(
                          children: [
                            Expanded(
                              child: NovaTapButton(
                                onPressed: () => _openOnlineGame(_currentGame!.id),
                                color: nova.accent,
                                borderRadius: BorderRadius.circular(9999),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Center(
                                  child: Text(
                                    _currentGame!.status == 'waiting' ? 'ادامه جستجو' : 'ادامه بازی فعال',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                            if (_currentGame!.status == 'waiting') ...[
                              const SizedBox(width: 8),
                              NovaTapButton(
                                onPressed: () {
                                  _connectGame(_currentGame!.id);
                                  _chessWs.abort();
                                  setState(() {
                                    _searchingMatch = false;
                                    _currentGame = null;
                                  });
                                },
                                color: AppPalette.danger(context).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(9999),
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
                          onPressed: _searchingMatch ? null : _startMatchmaking,
                          haptic: true,
                          color: nova.accent,
                          borderRadius: BorderRadius.circular(9999),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          child: Center(
                            child: _searchingMatch
                                ? const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                                      SizedBox(width: 8),
                                      Text('در حال یافتن حریف...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                                    ],
                                  )
                                : const Text('شروع جستجوی حریف', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _card(
                  nova,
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
                            child: const Icon(Icons.group_add_rounded, color: Color(0xFF22C55E), size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('بازی دوستانه', style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w800)),
                                Text('ساخت میز اختصاصی و ارسال دعوت', style: TextStyle(color: nova.textSecondary, fontSize: 12.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (final g in _tcGroups) ...[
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
                      ],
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
                        onPressed: _createFriendGame,
                        haptic: true,
                        color: nova.accentSoft,
                        borderRadius: BorderRadius.circular(9999),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: Text(
                            'ساخت بازی',
                            style: TextStyle(color: nova.accent, fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _card(
                  nova,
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
                        onPressed: _showAiSetupSheet,
                        color: nova.accent,
                        borderRadius: BorderRadius.circular(9999),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        child: const Text('بازی با ربات', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: nova.bgTertiary,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Row(
                    children: [
                      _lobbyTabBtn(nova, 'history', 'سابقه'),
                      _lobbyTabBtn(nova, 'leaderboard', 'لیدربرد'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_loadingLobby)
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Center(child: CircularProgressIndicator(color: nova.accent)),
                  )
                else if (_listTab == 'history')
                  _buildHistoryList(state, nova)
                else
                  _buildLeaderboardList(state, nova),
              ],
            ),
          ),
          Positioned(
            top: headerTop,
            left: 12,
            right: 12,
            child: GlassSurface(
              borderRadius: BorderRadius.circular(999),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Center(
                child: Text(
                  'شطرنج',
                  style: TextStyle(
                    color: nova.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lobbyTabBtn(NovaColors nova, String id, String label) {
    final active = _listTab == id;
    return Expanded(
      child: NovaTapButton(
        onPressed: () => setState(() => _listTab = id),
        borderRadius: BorderRadius.circular(9999),
        child: AnimatedContainer(
          duration: MotionCurves.fast,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? nova.bgSecondary : Colors.transparent,
            borderRadius: BorderRadius.circular(9999),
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
        padding: const EdgeInsets.all(28),
        child: Center(
          child: Text('هنوز مسابقه‌ای ثبت نشده است', style: TextStyle(color: nova.textSecondary)),
        ),
      );
    }
    final myId = state.currentUser?.chatId;
    return Column(
      children: _history.map((g) {
        final isWhite = g.whitePlayerId == myId;
        final oppId = isWhite ? g.blackPlayerId : g.whitePlayerId;
        final opp = oppId != null ? g.playerInfo[oppId] : null;
        final won = (g.result == '1-0' && isWhite) || (g.result == '0-1' && !isWhite);
        final draw = g.result == '1/2-1/2';
        final label = g.result == '*' ? 'لغو شده' : (draw ? 'مساوی' : (won ? 'برد' : 'باخت'));
        final badgeColor = g.result == '*'
            ? nova.textTertiary
            : (draw ? const Color(0xFFF59E0B) : (won ? AppPalette.success(context) : AppPalette.danger(context)));

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: NovaTapButton(
            onPressed: () => _openOnlineGame(g.id),
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(18),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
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
                        style: TextStyle(color: nova.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${toPersianDigits(g.timeControl)} • ${toPersianDigits(g.ply)} حرکت',
                        style: TextStyle(color: nova.textSecondary, fontSize: 12),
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
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLeaderboardList(AppState state, NovaColors nova) {
    if (_leaderboard.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Center(child: Text('لیدربرد خالی است', style: TextStyle(color: nova.textSecondary))),
      );
    }
    return _tgCardList(
      nova,
      children: _leaderboard.map((item) {
        final isChamp = item.rank == 1;
        return NovaTapButton(
          onPressed: () {
            Navigator.of(context, rootNavigator: true).push(
              novaPageRoute(
                visualEffects: state.visualEffects,
                builder: (_) => ContactGroupInfoScreen(
                  user: AppUser(
                    chatId: item.user.chatId,
                    username: item.user.username,
                    name: item.user.name,
                    avatar: item.user.avatar,
                    verified: item.user.verified,
                    isChessChampion: isChamp,
                  ),
                ),
              ),
            );
          },
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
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
          ),
        );
      }).toList(),
    );
  }

  Widget _buildOnlineGameScreen(BuildContext context, AppState state, ChessGameView game, NovaColors nova) {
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitOnlineGame(state);
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    GlassSurface(
                      borderRadius: BorderRadius.circular(999),
                      child: NovaTapButton(
                        onPressed: () => _exitOnlineGame(state),
                        padding: const EdgeInsets.all(10),
                        borderRadius: BorderRadius.circular(999),
                        child: Icon(Icons.chevron_right_rounded, color: nova.textPrimary, size: 22),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassSurface(
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Center(
                          child: Text(
                            game.matchmaking
                                ? 'شطرنج آنلاین • ${toPersianDigits(game.timeControl)}'
                                : 'شطرنج • ${toPersianDigits(game.timeControl)}',
                            style: TextStyle(color: nova.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (game.status == 'waiting' && !game.matchmaking)
                      GlassSurface(
                        borderRadius: BorderRadius.circular(999),
                        child: NovaTapButton(
                          onPressed: () => _showInviteTargetSheet(game.id),
                          padding: const EdgeInsets.all(10),
                          borderRadius: BorderRadius.circular(999),
                          child: Icon(Icons.person_add_outlined, color: nova.accent, size: 20),
                        ),
                      )
                    else
                      const SizedBox(width: 44),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                  children: [
                    if (game.drawOfferedBy != null && game.drawOfferedBy != myColor && game.status == 'active')
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: nova.accentSoft,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: nova.accentBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('پیشنهاد مساوی از طرف حریف', style: TextStyle(color: nova.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600)),
                            ),
                            NovaTapButton(
                              onPressed: _chessWs.acceptDraw,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              color: AppPalette.success(context),
                              borderRadius: BorderRadius.circular(999),
                              child: const Text('قبول', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 6),
                            NovaTapButton(
                              onPressed: _chessWs.declineDraw,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              color: AppPalette.danger(context),
                              borderRadius: BorderRadius.circular(999),
                              child: const Text('رد', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                    _playerBanner(
                      nova,
                      name: oppInfo?.name ?? (game.status == 'waiting' ? 'منتظر حریف...' : 'حریف'),
                      avatar: oppInfo?.avatar,
                      elo: oppInfo?.elo,
                      clock: oppClock != null ? _formatClockMs(oppClock) : '--:--',
                      active: game.status == 'active' && game.turn == oppColor,
                      emoteKey: _activeEmoteBy == oppColor ? _activeEmoteKey : null,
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
                      nova,
                      name: myInfo?.name ?? state.currentUser?.name ?? 'شما',
                      avatar: myInfo?.avatar ?? state.currentUser?.avatar,
                      elo: myInfo?.elo,
                      clock: myClock != null ? _formatClockMs(myClock) : '--:--',
                      active: isMyTurn,
                      emoteKey: _activeEmoteBy == myColor ? _activeEmoteKey : null,
                    ),
                    const SizedBox(height: 12),
                    if (game.status == 'waiting')
                      Row(
                        children: [
                          if (!game.matchmaking) ...[
                            Expanded(
                              child: NovaTapButton(
                                onPressed: () => _showInviteTargetSheet(game.id),
                                color: nova.accent,
                                borderRadius: BorderRadius.circular(9999),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: const Center(
                                  child: Text('ارسال دعوت به چت', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: NovaTapButton(
                              onPressed: () {
                                _chessWs.abort();
                                _exitOnlineGame(state);
                              },
                              color: AppPalette.danger(context).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9999),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(
                                  game.matchmaking ? 'لغو جستجو' : 'لغو بازی',
                                  style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else if (game.status == 'active') ...[
                      Row(
                        children: [
                          Expanded(
                            child: NovaTapButton(
                              onPressed: _chessWs.offerDraw,
                              color: nova.bgSecondary,
                              borderRadius: BorderRadius.circular(9999),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text('پیشنهاد مساوی', style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: NovaTapButton(
                              onPressed: game.ply < 2 ? _chessWs.abort : _chessWs.resign,
                              color: AppPalette.danger(context).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9999),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(
                                  game.ply < 2 ? 'لغو بازی' : 'تسلیم',
                                  style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: _emotes.map((e) {
                          return NovaTapButton(
                            onPressed: () => _chessWs.sendEmote(e.$1),
                            padding: const EdgeInsets.all(9),
                            color: nova.bgSecondary,
                            borderRadius: BorderRadius.circular(14),
                            child: Text(e.$2, style: const TextStyle(fontSize: 20)),
                          );
                        }).toList(),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: nova.bgSecondary,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: nova.borderPrimary, width: 0.7),
                        ),
                        child: Column(
                          children: [
                            Text(
                              game.result == '1-0'
                                  ? 'سفید برنده شد'
                                  : (game.result == '0-1'
                                      ? 'سیاه برنده شد'
                                      : (game.result == '1/2-1/2' ? 'بازی مساوی شد' : 'بازی لغو شد')),
                              style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 10),
                            NovaTapButton(
                              onPressed: () => _exitOnlineGame(state),
                              color: nova.accent,
                              borderRadius: BorderRadius.circular(9999),
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                              child: const Text('بازگشت به لابی', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (game.moves.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: nova.bgSecondary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            textDirection: TextDirection.ltr,
                            children: List.generate(game.moves.length, (i) {
                              final prefix = i.isEven ? '${(i ~/ 2) + 1}. ' : '';
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  '$prefix${game.moves[i].san}',
                                  style: TextStyle(fontSize: 13, color: nova.textSecondary, fontFamily: 'Nunito'),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _exitOnlineGame(AppState state) {
    state.activeChessGameId = null;
    _chessWs.disconnect();
    _connectedGameId = null;
    setState(() => _currentGame = null);
    _notifyMatchVisibility();
    _loadLobby();
  }

  Widget _buildAiGameScreen(BuildContext context, NovaColors nova) {
    final board = _aiBoard!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          setState(() => _aiBoard = null);
          _notifyMatchVisibility();
        }
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    GlassSurface(
                      borderRadius: BorderRadius.circular(999),
                      child: NovaTapButton(
                        onPressed: () {
                          setState(() => _aiBoard = null);
                          _notifyMatchVisibility();
                        },
                        padding: const EdgeInsets.all(10),
                        borderRadius: BorderRadius.circular(999),
                        child: Icon(Icons.chevron_right_rounded, color: nova.textPrimary, size: 22),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassSurface(
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Center(
                          child: Text(
                            _aiThinking ? 'استاک‌فیش در حال فکر...' : 'بازی با استاک‌فیش',
                            style: TextStyle(color: nova.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 54),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                  children: [
                    ChessBoardWidget(
                      fen: board.toFen(),
                      perspective: _aiPlayerColor,
                      interactive: !_aiThinking && _aiResultText == null && board.turn == _aiPlayerColor,
                      inCheck: board.isInCheck(board.turn),
                      onMove: _onAiHumanMove,
                    ),
                    const SizedBox(height: 14),
                    if (_aiResultText != null)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: nova.accentSoft,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          _aiResultText!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: nova.accent, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                    const SizedBox(height: 12),
                    NovaTapButton(
                      onPressed: () => _startAiGame(depth: _aiDepth, color: _aiPlayerColor),
                      color: nova.accent,
                      borderRadius: BorderRadius.circular(9999),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: const Center(
                        child: Text('بازی جدید', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _playerBanner(
    NovaColors nova, {
    required String name,
    String? avatar,
    int? elo,
    required String clock,
    required bool active,
    String? emoteKey,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active ? nova.accent : nova.borderPrimary,
          width: active ? 1.4 : 0.7,
        ),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              EncryptedAvatar(avatar: avatar, name: name, size: 38),
              if (emoteKey != null)
                Positioned(
                  right: -6,
                  top: -16,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: nova.bgSecondary,
                      shape: BoxShape.circle,
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset('assets/gifs/chess/$emoteKey.webp', fit: BoxFit.cover),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: nova.textPrimary, fontSize: 14, fontWeight: FontWeight.w700),
                ),
                if (elo != null)
                  Text(
                    'ریتینگ ${toPersianDigits(elo)}',
                    style: TextStyle(color: nova.textSecondary, fontSize: 11.5),
                  ),
              ],
            ),
          ),
          AnimatedContainer(
            duration: MotionCurves.fast,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: active ? nova.accent : nova.bgTertiary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              clock,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : nova.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(NovaColors nova, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: nova.borderPrimary, width: 0.7),
      ),
      child: child,
    );
  }

  Widget _tgCardList(NovaColors nova, {required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(22),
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
