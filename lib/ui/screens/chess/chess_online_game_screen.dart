import 'dart:async';

import 'package:chessground/chessground.dart' show PlayerSide;
import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../services/chess_cache.dart';
import '../../../services/chess_sound_service.dart';
import '../../../services/chess_ws_service.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/chess_helpers.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/chess_board_widget.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/screen_transition.dart';
import 'chess_shared_widgets.dart';

class ChessOnlineGameScreen extends StatefulWidget {
  final String gameId;
  final ChessGameView? initialGame;
  final VoidCallback? onExited;

  const ChessOnlineGameScreen({
    super.key,
    required this.gameId,
    this.initialGame,
    this.onExited,
  });

  @override
  State<ChessOnlineGameScreen> createState() => _ChessOnlineGameScreenState();
}

class _ChessOnlineGameScreenState extends State<ChessOnlineGameScreen>
    with SingleTickerProviderStateMixin {
  ChessGameView? _game;
  bool _loading = true;
  bool _notFound = false;
  String? _pendingFen;
  int? _viewPly;
  bool _linkCopied = false;
  bool _boardPointerActive = false;
  bool _emotePickerOpen = false;

  ChessWsService? _ws;
  bool _wsInitialized = false;
  bool _wsConnected = false;
  Map<String, int> _latencies = {};
  String? _socketGameId;

  int _nowMs = DateTime.now().millisecondsSinceEpoch;
  int _skewMs = 0;
  Timer? _clockTimer;

  int _soundPly = -1;
  bool _startSoundPlayed = false;
  bool _expireCheckSent = false;

  final LayerLink _emoteButtonLink = LayerLink();
  late final AnimationController _emotePopupCtrl;
  late final Animation<double> _emotePopupScale;
  late final Animation<double> _emotePopupFade;
  late final Animation<Offset> _emotePopupSlide;

  final Map<String, String?> _activeEmotes = {'white': null, 'black': null};
  final Map<String, Timer?> _emoteTimers = {'white': null, 'black': null};

  @override
  void initState() {
    super.initState();
    _emotePopupCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 150),
    );
    _emotePopupScale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _emotePopupCtrl,
        curve: MotionCurves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _emotePopupFade = CurvedAnimation(
      parent: _emotePopupCtrl,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    _emotePopupSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _emotePopupCtrl,
        curve: MotionCurves.standard,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _game = widget.initialGame ?? ChessCache.instance.getGame(widget.gameId);
    if (_game != null) {
      _loading = false;
      _soundPly = _game!.ply;
      _startSoundPlayed = _game!.status != 'waiting';
      if (_game!.serverNow > 0) {
        _skewMs = _game!.serverNow - _nowMs;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      state.activeChessGameId = widget.gameId;
      unawaited(state.notifications.cancelChessNotification(widget.gameId));
      if (_game?.status == 'finished') {
        _syncSocket(state, _game!);
      } else {
        unawaited(_fetchGame(force: true));
      }
    });
    _startClockTicker();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_wsInitialized) {
      _wsInitialized = true;
      final state = AppScope.read(context);
      _initWs(state);
      if (_game != null) {
        _syncSocket(state, _game!);
      }
    }
  }

  void _initWs(AppState state) {
    final ws = ChessWsService(api: state.api);
    ws.onConnectionChange = (connected) {
      if (mounted) setState(() => _wsConnected = connected);
    };
    ws.onLatency = (map) {
      if (mounted) setState(() => _latencies = map);
    };
    ws.onEmote = (by, emote) {
      if (!mounted || !ChessSoundService.validEmotes.contains(emote)) return;
      unawaited(ChessSoundService.instance.playEmoteSound(emote));
      _emoteTimers[by]?.cancel();
      setState(() => _activeEmotes[by] = emote);
      _emoteTimers[by] = Timer(const Duration(milliseconds: 3200), () {
        if (mounted) setState(() => _activeEmotes[by] = null);
      });
    };
    ws.onError = _handleWsError;
    ws.onState = _handleWsState;
    _ws = ws;
  }

  void _startClockTicker() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      if (!mounted) return;
      final g = _game;
      if (g == null) return;
      if (g.status == 'active' || (g.status == 'waiting' && g.matchmaking)) {
        final now = DateTime.now().millisecondsSinceEpoch;
        setState(() => _nowMs = now);
        _checkWaitingExpiry(g, now);
      }
    });
  }

  void _checkWaitingExpiry(ChessGameView g, int now) {
    if (g.status != 'waiting' || !g.matchmaking || g.waitingDeadline == null) {
      _expireCheckSent = false;
      return;
    }
    final left = g.waitingDeadline! - (now + _skewMs);
    if (left <= 0 && !_expireCheckSent) {
      _expireCheckSent = true;
      Timer(const Duration(milliseconds: 350), () {
        if (mounted) unawaited(_fetchGame(force: true));
      });
    }
  }

  Future<void> _fetchGame({bool force = false}) async {
    final state = AppScope.read(context);
    try {
      final res = await state.api.get('/chess/games/${Uri.encodeComponent(widget.gameId)}');
      if (!mounted) return;
      Map<String, dynamic>? raw;
      if (res is Map && res['game'] is Map) {
        raw = Map<String, dynamic>.from(res['game']);
      } else if (res is Map) {
        raw = Map<String, dynamic>.from(res);
      }
      if (raw == null || (raw['id'] == null && raw['_id'] == null)) {
        setState(() {
          _loading = false;
          _notFound = true;
        });
        return;
      }
      final parsed = ChessGameView.fromJson(raw);
      ChessCache.instance.setGame(parsed);
      final clientNow = DateTime.now().millisecondsSinceEpoch;
      setState(() {
        _game = parsed;
        _loading = false;
        _notFound = false;
        _nowMs = clientNow;
        if (parsed.serverNow > 0) _skewMs = parsed.serverNow - clientNow;
      });
      if (parsed.status == 'active' && parsed.ply == 0 && !_startSoundPlayed) {
        _startSoundPlayed = true;
        unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.gameStart));
      }
      if (_soundPly < 0) _soundPly = parsed.ply;
      _syncSocket(state, parsed);
    } catch (_) {
      if (!mounted) return;
      if (_game == null) {
        setState(() {
          _loading = false;
          _notFound = true;
        });
      }
    }
  }

  void _syncSocket(AppState state, ChessGameView game) {
    final ws = _ws;
    if (ws == null) return;
    final myId = state.currentUser?.chatId ?? '';
    final isParticipant =
        myId.isNotEmpty && (game.whitePlayerId == myId || game.blackPlayerId == myId);
    final shouldConnect = game.status != 'finished' && isParticipant;
    if (shouldConnect) {
      if (_socketGameId != game.id) {
        _socketGameId = game.id;
        ws.connect(game.id);
      }
    } else if (_socketGameId != null) {
      _socketGameId = null;
      ws.disconnect();
    }
  }

  void _handleWsState(ChessGameView nextGame, Map<String, dynamic>? ev) {
    if (!mounted) return;
    final state = AppScope.read(context);
    final myId = state.currentUser?.chatId ?? '';
    final myColorStr = nextGame.blackPlayerId == myId ? 'black' : 'white';
    final mergedInfo = nextGame.playerInfo.isNotEmpty
        ? nextGame.playerInfo
        : (_game?.playerInfo ?? const {});
    final merged = ChessGameView(
      id: nextGame.id,
      status: nextGame.status,
      creatorId: nextGame.creatorId,
      invitedChatId: nextGame.invitedChatId,
      invitedGroupId: nextGame.invitedGroupId,
      inviteToken: nextGame.inviteToken,
      matchmaking: nextGame.matchmaking,
      rated: nextGame.rated,
      ratingChanges: nextGame.ratingChanges ?? _game?.ratingChanges,
      whitePlayerId: nextGame.whitePlayerId,
      blackPlayerId: nextGame.blackPlayerId,
      playerInfo: mergedInfo,
      timeControl: nextGame.timeControl,
      baseMs: nextGame.baseMs,
      incMs: nextGame.incMs,
      moves: nextGame.moves,
      fen: nextGame.fen,
      turn: nextGame.turn,
      whiteClockMs: nextGame.whiteClockMs,
      blackClockMs: nextGame.blackClockMs,
      lastMoveAt: nextGame.lastMoveAt,
      waitingDeadline: nextGame.waitingDeadline,
      firstMoveDeadline: nextGame.firstMoveDeadline,
      disconnectDeadline: nextGame.disconnectDeadline,
      disconnectTarget: nextGame.disconnectTarget,
      serverNow: nextGame.serverNow,
      ply: nextGame.ply,
      lastMove: nextGame.lastMove,
      result: nextGame.result,
      reason: nextGame.reason,
      drawOfferedBy: nextGame.drawOfferedBy,
      drawOfferExpiresAt: nextGame.drawOfferExpiresAt,
      drawCooldownUntil: nextGame.drawCooldownUntil,
      inCheck: nextGame.inCheck,
      whiteOnline: nextGame.whiteOnline,
      blackOnline: nextGame.blackOnline,
      createdAt: nextGame.createdAt,
      finishedAt: nextGame.finishedAt,
    );
    ChessCache.instance.setGame(merged);

    final kind = ev?['kind']?.toString();
    final clientNow = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      _game = merged;
      _pendingFen = null;
      if (kind == null || kind == 'move' || kind == 'game_over' || kind == 'opponent_joined') {
        _viewPly = null;
      }
      _nowMs = clientNow;
      if (merged.serverNow > 0) _skewMs = merged.serverNow - clientNow;
    });
    _syncSocket(state, merged);

    if (kind == 'opponent_joined') {
      if (!_startSoundPlayed) {
        _startSoundPlayed = true;
        unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.gameStart));
      }
      unawaited(_fetchGame(force: true));
    } else if (kind == 'move') {
      if (merged.ply > _soundPly) {
        _soundPly = merged.ply;
        final isMine = ev?['by']?.toString() == myColorStr;
        final snd = ChessSoundService.soundForMove(
          capture: ev?['capture'] == true,
          castle: ev?['castle'] == true,
          promotion: ev?['promotion'] == true,
          check: ev?['check'] == true,
          mine: isMine,
        );
        unawaited(ChessSoundService.instance.playMoveSound(snd));
      }
      if (merged.status == 'finished') {
        Timer(const Duration(milliseconds: 200), () {
          if (mounted) {
            unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.gameEnd));
          }
        });
      }
    } else if (kind == 'game_over') {
      unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.gameEnd));
    }
  }

  void _handleWsError(String code) {
    if (!mounted) return;
    setState(() => _pendingFen = null);
    if (code == 'illegal_move' || code == 'not_your_turn') {
      unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.illegal));
      return;
    }
    if (code == 'search_expired' || code == 'waiting_expired' || code == 'forbidden') {
      _exitScreen();
      return;
    }
    final msg = describeChessError(code);
    if (msg.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  void _onBoardMove(NormalMove move) {
    final game = _game;
    if (game == null) return;
    final pos = parseChessFen(game.fen);
    if (pos == null || !pos.isLegal(move)) {
      unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.illegal));
      return;
    }
    final nextPos = pos.play(move);
    final snd = soundForChessMove(game.fen, move.uci, mine: true);
    unawaited(ChessSoundService.instance.playMoveSound(snd));

    setState(() {
      _pendingFen = nextPos.fen;
      _soundPly = game.ply + 1;
      _viewPly = null;
    });

    final sent = _ws?.send({'type': 'move', 'uci': move.uci}) ?? false;
    if (!sent) {
      setState(() => _pendingFen = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اتصال برقرار نیست')),
      );
    }
  }

  Future<void> _cancelWaiting() async {
    final state = AppScope.read(context);
    final game = _game;
    if (game != null) {
      ChessCache.instance.markCancelled(game.id);
      try {
        await state.api.delete('/chess/games/${Uri.encodeComponent(game.id)}');
      } catch (_) {
        _ws?.abort();
      }
    }
    if (mounted) _exitScreen();
  }

  Future<void> _copyInviteLink(AppState state, ChessGameView game) async {
    final token = game.inviteToken;
    if (token == null || token.isEmpty) return;
    var origin = state.api.baseUrl;
    if (origin.endsWith('/api')) {
      origin = origin.substring(0, origin.length - 4);
    }
    final url = '$origin/chess/join/${Uri.encodeComponent(token)}';
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    setState(() => _linkCopied = true);
    Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _linkCopied = false);
    });
  }

  void _confirmResignDialog() {
    final nova = AppPalette.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: nova.bgSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text('تسلیم در بازی؟', style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w800)),
        content: Text('آیا مطمئن هستید که می‌خواهید تسلیم شوید؟', style: TextStyle(color: nova.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('لغو', style: TextStyle(color: nova.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.danger(context),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              _ws?.resign();
            },
            child: const Text('تسلیم', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _exitScreen() {
    final state = AppScope.read(context);
    if (state.activeChessGameId == widget.gameId) {
      state.activeChessGameId = null;
    }
    _ws?.disconnect();
    widget.onExited?.call();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _toggleEmotePicker() {
    if (_emotePickerOpen) {
      _closeEmotePicker();
    } else {
      setState(() => _emotePickerOpen = true);
      _emotePopupCtrl.forward(from: 0);
    }
  }

  void _closeEmotePicker() {
    if (!_emotePickerOpen) return;
    _emotePopupCtrl.reverse().then((_) {
      if (mounted) setState(() => _emotePickerOpen = false);
    });
  }

  @override
  void dispose() {
    _emotePopupCtrl.dispose();
    _clockTimer?.cancel();
    for (final t in _emoteTimers.values) {
      t?.cancel();
    }
    _ws?.disconnect();
    super.dispose();
  }

  int? _computeClockMs(ChessGameView game, String color, int serverEstimate) {
    final base = color == 'white' ? game.whiteClockMs : game.blackClockMs;
    if (base == null) return null;
    if (game.status != 'active' || game.ply < 2 || game.turn != color) return base;
    final elapsed = (serverEstimate - game.lastMoveAt).clamp(0, 86400000);
    return (base - elapsed).clamp(0, 86400000);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);

    if (_notFound) {
      return Scaffold(
        backgroundColor: nova.bgPrimary,
        body: NovaSimpleHeaderScaffold(
          title: 'شطرنج',
          onBack: _exitScreen,
          bodyBuilder: (context, topPadding) => Center(
            child: Padding(
              padding: EdgeInsets.only(top: topPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('بازی یافت نشد', style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 14),
                  NovaTapButton(
                    onPressed: _exitScreen,
                    color: nova.accent,
                    borderRadius: BorderRadius.circular(999),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
                    child: const Text('بازگشت', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_loading || _game == null) {
      return Scaffold(
        backgroundColor: nova.bgPrimary,
        body: NovaSimpleHeaderScaffold(
          title: 'شطرنج',
          onBack: _exitScreen,
          bodyBuilder: (context, topPadding) => Center(
            child: Padding(
              padding: EdgeInsets.only(top: topPadding),
              child: CircularProgressIndicator(color: nova.accent),
            ),
          ),
        ),
      );
    }

    final game = _game!;
    final myId = state.currentUser?.chatId ?? '';
    final isParticipant =
        myId.isNotEmpty && (game.whitePlayerId == myId || game.blackPlayerId == myId);
    final myColorStr = game.blackPlayerId == myId ? 'black' : 'white';
    final oppColorStr = myColorStr == 'white' ? 'black' : 'white';
    final mySide = myColorStr == 'white' ? Side.white : Side.black;
    final oppSide = oppColorStr == 'white' ? Side.white : Side.black;

    final myPlayerId = myColorStr == 'white' ? game.whitePlayerId : game.blackPlayerId;
    final oppPlayerId = oppColorStr == 'white' ? game.whitePlayerId : game.blackPlayerId;
    final myInfo = myPlayerId != null ? game.playerInfo[myPlayerId] : null;
    final oppInfo = oppPlayerId != null ? game.playerInfo[oppPlayerId] : null;

    final snapshots = buildSnapshots(game.moves);
    final canReview = game.status == 'active' || game.status == 'finished';
    final maxPly = snapshots.length - 1;
    final effectivePly = canReview && _viewPly != null ? _viewPly!.clamp(0, maxPly) : maxPly;
    final isReviewing = canReview && _viewPly != null && effectivePly < maxPly;

    final displayedFen = _pendingFen ?? (canReview && _viewPly != null ? snapshots[effectivePly].fen : game.fen);
    final displayedLastMove = canReview && _viewPly != null
        ? snapshots[effectivePly].lastMove
        : (game.lastMove != null ? parseUciMove('${game.lastMove!.from}${game.lastMove!.to}') : null);

    final captured = computeCapturedPieces(game.moves, upToPly: effectivePly);

    final serverEstimate = _nowMs + _skewMs;
    final myClock = _computeClockMs(game, myColorStr, serverEstimate);
    final oppClock = _computeClockMs(game, oppColorStr, serverEstimate);

    final firstMoveLeftMs = (game.status == 'active' && game.ply < 2 && game.firstMoveDeadline != null)
        ? (game.firstMoveDeadline! - serverEstimate).clamp(0, 86400000)
        : null;

    final waitingLeftMs = (game.status == 'waiting' && game.matchmaking && game.waitingDeadline != null)
        ? (game.waitingDeadline! - serverEstimate).clamp(0, 86400000)
        : null;

    final disconnectLeftMs = (game.status == 'active' &&
            game.disconnectTarget != null &&
            game.disconnectDeadline != null)
        ? (game.disconnectDeadline! - serverEstimate).clamp(0, 86400000)
        : null;

    final showDrawOfferPopup =
        game.status == 'active' && isParticipant && game.drawOfferedBy == oppColorStr;

    final drawOfferLeftSec = (showDrawOfferPopup && game.drawOfferExpiresAt != null)
        ? ((game.drawOfferExpiresAt! - serverEstimate) / 1000).ceil().clamp(0, 600)
        : null;

    final myCooldownUntil = game.drawCooldownUntil[myColorStr];
    final myDrawCooldownLeftMs = (game.status == 'active' && myCooldownUntil != null)
        ? (myCooldownUntil - serverEstimate).clamp(0, 86400000)
        : 0;

    final canInteractBoard = isParticipant && game.status == 'active' && !isReviewing;
    final boardPlayerSide = canInteractBoard
        ? (mySide == Side.white ? PlayerSide.white : PlayerSide.black)
        : PlayerSide.none;

    final winnerColor = game.status == 'finished'
        ? (game.result == '1-0' ? 'white' : (game.result == '0-1' ? 'black' : null))
        : null;
    final isAborted = game.reason == 'aborted' || game.reason == 'first_move_timeout' || game.result == '*';
    final resultTitle = game.status != 'finished'
        ? ''
        : (isAborted
            ? 'بازی لغو شد'
            : (game.result == '1-0'
                ? 'سفید برنده شد'
                : (game.result == '0-1' ? 'سیاه برنده شد' : 'مساوی')));
    final resultReason = describeChessReason(game.reason);

    final myRatingDelta = game.ratingChanges?[myColorStr]?.delta;
    final oppRatingDelta = game.ratingChanges?[oppColorStr]?.delta;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitScreen();
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        body: Stack(
          children: [
            NovaSimpleHeaderScaffold(
              title: '${game.matchmaking ? 'شطرنج آنلاین' : 'شطرنج'} • ${formatChessTimeControl(game.timeControl)}',
              onBack: _exitScreen,
              bodyBuilder: (context, topPadding) => ListView(
                physics: _boardPointerActive
                    ? const NeverScrollableScrollPhysics()
                    : const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(12, topPadding + 4, 12, 24 + pad.bottom),
                children: [
                  ChessPlayerBar(
                    name: oppInfo?.name ?? (game.status == 'waiting' ? 'منتظر حریف...' : 'حریف'),
                    avatar: oppInfo?.avatar,
                    elo: oppInfo?.elo,
                    color: oppSide,
                    clockText: formatChessClock(oppClock),
                    active: game.status == 'active' && game.turn == oppColorStr,
                    lowTime: oppClock != null && oppClock > 0 && oppClock < 30000,
                    isWinner: winnerColor == oppColorStr,
                    ratingDelta: oppRatingDelta,
                    online: oppColorStr == 'white' ? game.whiteOnline : game.blackOnline,
                    latency: oppPlayerId != null ? _latencies[oppPlayerId] : null,
                    isGuest: oppInfo?.isGuest == true,
                    isWaiting: game.status == 'waiting' && oppInfo == null,
                    showPing: game.status != 'finished',
                    captured: mySide == Side.white ? captured.whiteLost : captured.blackLost,
                  ),
                  const SizedBox(height: 8),
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      NovaChessBoard(
                        fen: displayedFen,
                        orientation: mySide,
                        playerSide: boardPlayerSide,
                        lastMove: displayedLastMove,
                        enablePremoves: false,
                        animate: !isReviewing,
                        onMove: _onBoardMove,
                        onBoardPointerActive: (active) {
                          if (_boardPointerActive != active) {
                            setState(() => _boardPointerActive = active);
                          }
                        },
                        onBoardTouched: () {
                          if (_viewPly != null) {
                            setState(() => _viewPly = null);
                          }
                        },
                      ),
                      PositionedDirectional(
                        top: -18,
                        start: 8,
                        child: ChessEmoteOverlay(
                          emoteKey: _activeEmotes[oppColorStr],
                          fromTop: true,
                        ),
                      ),
                      PositionedDirectional(
                        bottom: -18,
                        start: 8,
                        child: ChessEmoteOverlay(
                          emoteKey: _activeEmotes[myColorStr],
                          fromTop: false,
                        ),
                      ),
                      if (_socketGameId != null && !_wsConnected)
                        Positioned(
                          top: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                ),
                                SizedBox(width: 7),
                                Text(
                                  'در حال اتصال...',
                                  style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ChessPlayerBar(
                    name: myInfo?.name ?? state.currentUser?.name ?? 'شما',
                    avatar: myInfo?.avatar ?? state.currentUser?.avatar,
                    elo: myInfo?.elo,
                    color: mySide,
                    clockText: formatChessClock(myClock),
                    active: game.status == 'active' && game.turn == myColorStr,
                    lowTime: myClock != null && myClock > 0 && myClock < 30000,
                    isWinner: winnerColor == myColorStr,
                    ratingDelta: myRatingDelta,
                    online: myColorStr == 'white' ? game.whiteOnline : game.blackOnline,
                    latency: myPlayerId != null ? _latencies[myPlayerId] : null,
                    isGuest: myInfo?.isGuest == true,
                    showPing: game.status != 'finished',
                    captured: oppSide == Side.white ? captured.whiteLost : captured.blackLost,
                    onEmoteTap: (isParticipant && game.status == 'active')
                        ? _toggleEmotePicker
                        : null,
                    emoteDisabled: _activeEmotes[myColorStr] != null,
                    emoteButtonLink: _emoteButtonLink,
                  ),
                  if (game.moves.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ChessMoveHistoryBar(
                      moves: game.moves,
                      effectivePly: effectivePly,
                      interactive: canReview,
                      onSelectPly: (targetPly) {
                        final clamped = targetPly.clamp(0, maxPly);
                        setState(() => _viewPly = clamped == maxPly ? null : clamped);
                        if (clamped > 0) {
                          final prevFen = snapshots[clamped - 1].fen;
                          final uci = game.moves[clamped - 1].uci;
                          final moverMine = (clamped % 2 == 1 ? 'white' : 'black') == myColorStr;
                          unawaited(
                            ChessSoundService.instance.playMoveSound(
                              soundForChessMove(prevFen, uci, mine: moverMine),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                  if (firstMoveLeftMs != null) ...[
                    const SizedBox(height: 8),
                    buildChessInfoBanner(
                      context,
                      text: game.turn == myColorStr ? 'مهلت حرکت اول شما' : 'مهلت حرکت اول حریف',
                      icon: Icons.timer_outlined,
                      trailing: Text(
                        formatChessClock(firstMoveLeftMs),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(color: nova.accent, fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                    ),
                  ],
                  if (disconnectLeftMs != null) ...[
                    const SizedBox(height: 8),
                    buildChessInfoBanner(
                      context,
                      text: game.disconnectTarget == myColorStr
                          ? 'اتصال شما قطع شده است'
                          : 'اتصال حریف قطع شده است',
                      icon: Icons.wifi_off_rounded,
                      color: AppPalette.danger(context),
                      trailing: Text(
                        formatChessClock(disconnectLeftMs),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: MotionCurves.standardDuration,
                    switchInCurve: MotionCurves.standard,
                    child: _buildStatusActionsPanel(
                      context,
                      state,
                      nova,
                      game,
                      isParticipant: isParticipant,
                      myColorStr: myColorStr,
                      waitingLeftMs: waitingLeftMs,
                      myDrawCooldownLeftMs: myDrawCooldownLeftMs,
                      isAborted: isAborted,
                      resultTitle: resultTitle,
                      resultReason: resultReason,
                    ),
                  ),
                ],
              ),
            ),
            if (_emotePickerOpen)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _closeEmotePicker,
                  child: const SizedBox.expand(),
                ),
              ),
            if (_emotePickerOpen)
              CompositedTransformFollower(
                link: _emoteButtonLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topLeft,
                followerAnchor: Alignment.bottomLeft,
                offset: const Offset(-4, -10),
                child: FadeTransition(
                  opacity: _emotePopupFade,
                  child: SlideTransition(
                    position: _emotePopupSlide,
                    child: ScaleTransition(
                      scale: _emotePopupScale,
                      alignment: Alignment.bottomLeft,
                      child: ChessEmotePopup(
                        onClose: _closeEmotePicker,
                        onSelectEmote: (emote) => _ws?.sendEmote(emote),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: pad.top + 54,
              left: 14,
              right: 14,
              child: AnimatedSwitcher(
                duration: MotionCurves.standardDuration,
                switchInCurve: MotionCurves.easeOutBack,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, -0.25),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: showDrawOfferPopup
                    ? Material(
                        key: const ValueKey('draw_offer_popup'),
                        color: nova.bgSecondary,
                        elevation: 8,
                        borderRadius: BorderRadius.circular(28),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(color: nova.borderPrimary, width: 0.8),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.handshake_rounded, color: nova.accent, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'پیشنهاد مساوی از طرف حریف',
                                  style: TextStyle(color: nova.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
                                ),
                              ),
                              NovaTapButton(
                                onPressed: () => _ws?.acceptDraw(),
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                                color: nova.accent,
                                borderRadius: BorderRadius.circular(999),
                                child: const Text('قبول', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 6),
                              NovaTapButton(
                                onPressed: () => _ws?.declineDraw(),
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                                color: AppPalette.danger(context),
                                borderRadius: BorderRadius.circular(999),
                                child: Text(
                                  drawOfferLeftSec != null ? 'رد (${toPersianDigits(drawOfferLeftSec)})' : 'رد',
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : const SizedBox.shrink(key: ValueKey('draw_offer_hidden')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusActionsPanel(
    BuildContext context,
    AppState state,
    NovaColors nova,
    ChessGameView game, {
    required bool isParticipant,
    required String myColorStr,
    required int? waitingLeftMs,
    required int myDrawCooldownLeftMs,
    required bool isAborted,
    required String resultTitle,
    required String resultReason,
  }) {
    if (game.status == 'waiting' && isParticipant) {
      return Container(
        key: const ValueKey('panel_waiting'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: nova.bgSecondary,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: nova.borderPrimary, width: 0.7),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (game.matchmaking)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'در جستجوی حریف آنلاین',
                    style: TextStyle(color: nova.textPrimary, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  ChessAnimatedEllipsis(
                    color: nova.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ],
              )
            else
              Text(
                'منتظر پیوستن حریف...',
                textAlign: TextAlign.center,
                style: TextStyle(color: nova.textPrimary, fontSize: 15, fontWeight: FontWeight.w800),
              ),
            const SizedBox(height: 4),
            Text(
              game.matchmaking
                  ? 'به‌محض یافتن حریف، بازی خودکار شروع می‌شود'
                  : 'دعوت‌نامه یا لینک بازی را برای دوست خود بفرستید',
              textAlign: TextAlign.center,
              style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
            ),
            if (waitingLeftMs != null) ...[
              const SizedBox(height: 10),
              buildChessInfoBanner(
                context,
                text: 'زمان باقی‌مانده جستجو',
                icon: Icons.hourglass_bottom_rounded,
                trailing: Text(
                  formatChessClock(waitingLeftMs),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: nova.accent, fontWeight: FontWeight.w800),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (!game.matchmaking) ...[
              Row(
                children: [
                  Expanded(
                    child: NovaTapButton(
                      onPressed: () => showChessShareChatSheet(
                        context,
                        state: state,
                        gameId: game.id,
                        isShareFinished: false,
                      ),
                      color: nova.accent,
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: const Center(
                        child: Text('ارسال به چت', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                  if (game.inviteToken != null && game.inviteToken!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: NovaTapButton(
                        onPressed: () => _copyInviteLink(state, game),
                        color: nova.bgTertiary,
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _linkCopied ? Icons.check_rounded : Icons.link_rounded,
                              size: 17,
                              color: nova.textPrimary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _linkCopied ? 'کپی شد' : 'کپی لینک',
                              style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
            ],
            NovaTapButton(
              onPressed: _cancelWaiting,
              color: AppPalette.danger(context).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Center(
                child: Text(
                  game.matchmaking ? 'لغو جستجو' : 'لغو بازی',
                  style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (game.status == 'active' && isParticipant) {
      return Row(
        key: const ValueKey('panel_active'),
        children: [
          Expanded(
            child: game.ply < 2
                ? NovaTapButton(
                    onPressed: () => _ws?.abort(),
                    color: nova.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Text('لغو بازی', style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700)),
                    ),
                  )
                : NovaTapButton(
                    onPressed: (game.drawOfferedBy == myColorStr || myDrawCooldownLeftMs > 0)
                        ? null
                        : () => _ws?.offerDraw(),
                    color: nova.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Text(
                        myDrawCooldownLeftMs > 0
                            ? 'پیشنهاد مساوی (${formatChessClock(myDrawCooldownLeftMs)})'
                            : (game.drawOfferedBy == myColorStr ? 'پیشنهاد ارسال شد' : 'پیشنهاد مساوی'),
                        style: TextStyle(
                          color: (game.drawOfferedBy == myColorStr || myDrawCooldownLeftMs > 0)
                              ? nova.textTertiary
                              : nova.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: NovaTapButton(
              onPressed: _confirmResignDialog,
              color: AppPalette.danger(context).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'تسلیم',
                  style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (game.status == 'finished') {
      return Container(
        key: const ValueKey('panel_finished'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: nova.bgSecondary,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: nova.borderPrimary, width: 0.7),
        ),
        child: Column(
          children: [
            Text(
              resultTitle,
              style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
            ),
            if (resultReason.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(resultReason, style: TextStyle(color: nova.textSecondary, fontSize: 12.5)),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                if (isParticipant && !isAborted) ...[
                  Expanded(
                    child: NovaTapButton(
                      onPressed: () => showChessShareChatSheet(
                        context,
                        state: state,
                        gameId: game.id,
                        isShareFinished: true,
                      ),
                      color: nova.bgTertiary,
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Center(
                        child: Text('اشتراک‌گذاری', style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: NovaTapButton(
                    onPressed: _exitScreen,
                    color: nova.accent,
                    borderRadius: BorderRadius.circular(999),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: const Center(
                      child: Text('بازگشت به لابی', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink(key: ValueKey('panel_empty'));
  }
}
