import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:chessground/chessground.dart' show PlayerSide;
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../services/chess_sound_service.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/chess_engine.dart';
import '../../../utils/chess_helpers.dart';
import '../../widgets/chess_board_widget.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/screen_transition.dart';
import 'chess_shared_widgets.dart';

const String kSavedAiGameKey = 'chess_saved_ai_game_v1';

Future<String?> pickBestAiMoveInIsolate(
  String fen,
  int depth, {
  int multiPv = 1,
  double minRankRatio = 0.0,
}) {
  return Isolate.run(() {
    final board = ChessBoardState.fromFen(fen);
    return board
        .pickBestMove(depth: depth, multiPv: multiPv, minRankRatio: minRankRatio)
        ?.uci;
  });
}

class _AiDifficultyOption {
  final String label;
  final int depth;
  final int multiPv;
  final double minRankRatio;

  const _AiDifficultyOption(
    this.label,
    this.depth,
    this.multiPv,
    this.minRankRatio,
  );
}

class _AiTimeOption {
  final String id;
  final String label;
  final int baseMs;

  const _AiTimeOption(this.id, this.label, this.baseMs);
}

class _AiLineEntry {
  final String fen;
  final String? uci;
  final String? san;
  final int playerMs;

  const _AiLineEntry({
    required this.fen,
    this.uci,
    this.san,
    required this.playerMs,
  });

  Map<String, dynamic> toJson() => {
        'fen': fen,
        'uci': uci,
        'san': san,
        'playerMs': playerMs,
      };

  factory _AiLineEntry.fromJson(Map<String, dynamic> json) {
    return _AiLineEntry(
      fen: (json['fen'] ?? kChessInitialFen).toString(),
      uci: json['uci']?.toString(),
      san: json['san']?.toString(),
      playerMs: (json['playerMs'] is num) ? (json['playerMs'] as num).toInt() : 0,
    );
  }
}

class ChessAiGameScreen extends StatefulWidget {
  const ChessAiGameScreen({super.key});

  @override
  State<ChessAiGameScreen> createState() => _ChessAiGameScreenState();
}

class _ChessAiGameScreenState extends State<ChessAiGameScreen> {
  static const List<_AiDifficultyOption> _difficulties = [
    _AiDifficultyOption('مبتدی', 1, 20, 0.5),
    _AiDifficultyOption('آسان', 1, 10, 0.3),
    _AiDifficultyOption('متوسط', 2, 4, 0.0),
    _AiDifficultyOption('سخت', 3, 1, 0.0),
    _AiDifficultyOption('حرفه‌ای', 3, 1, 0.0),
  ];

  static const List<_AiTimeOption> _timeOptions = [
    _AiTimeOption('unlimited', 'بدون زمان', 0),
    _AiTimeOption('1', '۱ دقیقه', 60000),
    _AiTimeOption('3', '۳ دقیقه', 180000),
    _AiTimeOption('5', '۵ دقیقه', 300000),
    _AiTimeOption('10', '۱۰ دقیقه', 600000),
    _AiTimeOption('15', '۱۵ دقیقه', 900000),
    _AiTimeOption('30', '۳۰ دقیقه', 1800000),
  ];

  bool _inSetup = true;
  int _selectedDiffIndex = 2;
  String _selectedColorChoice = 'white';
  String _selectedTimeId = 'unlimited';

  Side _playerSide = Side.white;
  int _aiDepth = 2;
  int _baseMs = 0;
  List<_AiLineEntry> _line = [];
  int? _viewPly;
  bool _thinking = false;
  bool _boardPointerActive = false;
  String? _resultTitle;
  String? _resultReason;

  int _playerMs = 0;
  int _lastTickAt = 0;
  Timer? _clockTimer;
  int _gameSessionId = 0;

  @override
  void initState() {
    super.initState();
    _tryRestoreSavedGame();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 200), (_) => _tickClock());
    unawaited(ChessSoundService.instance.preload());
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _tryRestoreSavedGame() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kSavedAiGameKey);
      if (raw == null || raw.isEmpty || !mounted) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      final rawLine = map['line'];
      if (rawLine is! List || rawLine.isEmpty) return;
      final restored = rawLine
          .whereType<Map>()
          .map((e) => _AiLineEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (restored.isEmpty) return;
      final lastPos = parseChessFen(restored.last.fen);
      if (lastPos == null || lastPos.isGameOver) {
        await prefs.remove(kSavedAiGameKey);
        return;
      }
      setState(() {
        _inSetup = false;
        _playerSide = map['playerColor'] == 'black' ? Side.black : Side.white;
        if (map['diffIndex'] is num) {
          _selectedDiffIndex = (map['diffIndex'] as num).toInt().clamp(0, _difficulties.length - 1);
        }
        _aiDepth = (map['depth'] is num) ? (map['depth'] as num).toInt() : 2;
        _baseMs = (map['baseMs'] is num) ? (map['baseMs'] as num).toInt() : 0;
        _line = restored;
        _playerMs = restored.last.playerMs;
        _lastTickAt = DateTime.now().millisecondsSinceEpoch;
        _resultTitle = null;
        _resultReason = null;
      });
      if (lastPos.turn != _playerSide) {
        unawaited(_triggerAiMove());
      }
    } catch (_) {}
  }

  Future<void> _saveGame() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_line.isEmpty || _resultTitle != null) {
        await prefs.remove(kSavedAiGameKey);
        return;
      }
      await prefs.setString(
        kSavedAiGameKey,
        jsonEncode({
          'playerColor': _playerSide == Side.black ? 'black' : 'white',
          'diffIndex': _selectedDiffIndex,
          'depth': _aiDepth,
          'baseMs': _baseMs,
          'line': _line.map((e) => e.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  Future<void> _clearSavedGame() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(kSavedAiGameKey);
    } catch (_) {}
  }

  void _tickClock() {
    if (!mounted || _inSetup || _baseMs <= 0 || _resultTitle != null || _line.isEmpty) return;
    final pos = parseChessFen(_line.last.fen);
    if (pos == null || pos.isGameOver) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final delta = (now - _lastTickAt).clamp(0, 5000);
    _lastTickAt = now;
    if (pos.turn != _playerSide) return;
    setState(() {
      _playerMs = math.max(0, _playerMs - delta);
      if (_playerMs == 0) {
        _resultTitle = 'استاک‌فیش برنده شد';
        _resultReason = 'اتمام زمان';
        unawaited(_clearSavedGame());
        unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.gameEnd));
      }
    });
  }

  void _startNewGame() {
    final chosenSide = _selectedColorChoice == 'random'
        ? (math.Random().nextBool() ? Side.white : Side.black)
        : (_selectedColorChoice == 'black' ? Side.black : Side.white);
    final timeOpt = _timeOptions.firstWhere(
      (t) => t.id == _selectedTimeId,
      orElse: () => _timeOptions[4],
    );

    _gameSessionId += 1;
    setState(() {
      _inSetup = false;
      _playerSide = chosenSide;
      _aiDepth = _difficulties[_selectedDiffIndex].depth;
      _baseMs = timeOpt.baseMs;
      _playerMs = timeOpt.baseMs;
      _lastTickAt = DateTime.now().millisecondsSinceEpoch;
      _line = [
        _AiLineEntry(
          fen: kChessInitialFen,
          playerMs: timeOpt.baseMs,
        ),
      ];
      _viewPly = null;
      _thinking = false;
      _resultTitle = null;
      _resultReason = null;
    });
    unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.gameStart));
    unawaited(_saveGame());
    if (chosenSide == Side.black) {
      unawaited(_triggerAiMove());
    }
  }

  void _cancelToSetup() {
    _gameSessionId += 1;
    unawaited(_clearSavedGame());
    setState(() {
      _inSetup = true;
      _line = [];
      _thinking = false;
      _resultTitle = null;
      _resultReason = null;
      _viewPly = null;
      _boardPointerActive = false;
    });
  }

  void _onHumanMove(NormalMove move) {
    if (_thinking || _resultTitle != null || _line.isEmpty) return;
    final curFen = _line.last.fen;
    final pos = parseChessFen(curFen);
    if (pos == null || pos.turn != _playerSide || !pos.isLegal(move)) {
      unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.illegal));
      return;
    }

    final (nextPos, san) = pos.makeSan(move);
    final snd = soundForChessMove(curFen, move.uci, mine: true);
    unawaited(ChessSoundService.instance.playMoveSound(snd));

    setState(() {
      _lastTickAt = DateTime.now().millisecondsSinceEpoch;
      _line = [
        ..._line,
        _AiLineEntry(
          fen: nextPos.fen,
          uci: move.uci,
          san: san,
          playerMs: _playerMs,
        ),
      ];
      _viewPly = null;
    });

    if (_checkGameOver(nextPos)) {
      unawaited(_clearSavedGame());
      return;
    }
    unawaited(_saveGame());
    unawaited(_triggerAiMove());
  }

  static const List<int> _difficultyDelayMs = [450, 600, 750, 950, 1100];

  Future<void> _triggerAiMove() async {
    if (_line.isEmpty || _resultTitle != null) return;
    final sessionId = _gameSessionId;
    final fen = _line.last.fen;
    final diff = _difficulties[_selectedDiffIndex.clamp(0, _difficulties.length - 1)];
    setState(() => _thinking = true);

    final sw = Stopwatch()..start();
    final bestUci = await pickBestAiMoveInIsolate(
      fen,
      diff.depth,
      multiPv: diff.multiPv,
      minRankRatio: diff.minRankRatio,
    );
    final baseDelay = _difficultyDelayMs[_selectedDiffIndex.clamp(0, _difficultyDelayMs.length - 1)];
    final jitter = math.Random().nextInt(140);
    final targetMs = math.min(1250, baseDelay + jitter);
    final remaining = targetMs - sw.elapsedMilliseconds;
    if (remaining > 0) {
      await Future<void>.delayed(Duration(milliseconds: remaining));
    }

    if (!mounted || sessionId != _gameSessionId) return;
    if (bestUci == null) {
      final pos = parseChessFen(fen);
      if (pos != null) _checkGameOver(pos);
      setState(() => _thinking = false);
      return;
    }

    final pos = parseChessFen(fen);
    final mv = parseUciMove(bestUci);
    if (pos == null || mv == null || !pos.isLegal(mv)) {
      setState(() => _thinking = false);
      return;
    }

    final (nextPos, san) = pos.makeSan(mv);
    final snd = soundForChessMove(fen, mv.uci, mine: false);
    unawaited(ChessSoundService.instance.playMoveSound(snd));

    setState(() {
      _lastTickAt = DateTime.now().millisecondsSinceEpoch;
      _line = [
        ..._line,
        _AiLineEntry(
          fen: nextPos.fen,
          uci: mv.uci,
          san: san,
          playerMs: _playerMs,
        ),
      ];
      _viewPly = null;
      _thinking = false;
    });

    if (_checkGameOver(nextPos)) {
      unawaited(_clearSavedGame());
    } else {
      unawaited(_saveGame());
    }
  }

  bool _checkGameOver(Position pos) {
    if (!pos.isGameOver) return false;
    final String title;
    final String reason;
    if (pos.isCheckmate) {
      title = pos.turn == Side.white ? 'سیاه برنده شد' : 'سفید برنده شد';
      reason = 'کیش و مات';
    } else if (pos.isStalemate) {
      title = 'مساوی';
      reason = 'پات';
    } else {
      title = 'مساوی';
      reason = 'مساوی';
    }
    setState(() {
      _resultTitle = title;
      _resultReason = reason;
    });
    unawaited(ChessSoundService.instance.playMoveSound(ChessSoundType.gameEnd));
    return true;
  }

  void _undoMove() {
    if (_thinking || _line.length < 3) return;
    setState(() {
      _line = _line.sublist(0, _line.length - 2);
      _playerMs = _line.last.playerMs;
      _lastTickAt = DateTime.now().millisecondsSinceEpoch;
      _resultTitle = null;
      _resultReason = null;
      _viewPly = null;
    });
    unawaited(_saveGame());
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: NovaSimpleHeaderScaffold(
        title: _inSetup
            ? 'بازی با استاک‌فیش'
            : (_thinking ? 'استاک‌فیش در حال فکر...' : 'بازی با استاک‌فیش'),
        onBack: () => Navigator.of(context).pop(),
        bodyBuilder: (context, topPadding) => AnimatedSwitcher(
          duration: MotionCurves.standardDuration,
          switchInCurve: MotionCurves.standard,
          switchOutCurve: Curves.easeInCubic,
          child: _inSetup
              ? _buildSetupBody(nova, pad, topPadding)
              : _buildGameBody(state, nova, pad, topPadding),
        ),
      ),
    );
  }

  Widget _buildSetupBody(NovaColors nova, EdgeInsets pad, double topPadding) {
    return ListView(
      key: const ValueKey('ai_setup'),
      padding: EdgeInsets.fromLTRB(16, topPadding + 6, 16, 28 + pad.bottom),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: nova.borderPrimary, width: 0.7),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Image.asset('assets/images/stockfish.webp', width: 48, height: 48, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('استاک‌فیش', style: TextStyle(color: nova.textPrimary, fontSize: 16.5, fontWeight: FontWeight.w800)),
                      Text('موتور هوشمند تمرین آفلاین', style: TextStyle(color: nova.textSecondary, fontSize: 12.5)),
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
                children: List.generate(_difficulties.length, (i) {
                  final active = _selectedDiffIndex == i;
                  return NovaTapButton(
                    onPressed: () => setState(() => _selectedDiffIndex = i),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                    borderRadius: BorderRadius.circular(999),
                    color: active ? nova.accent : nova.bgTertiary,
                    child: Text(
                      _difficulties[i].label,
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
              Text('زمان بازی', style: TextStyle(color: nova.textSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _timeOptions.map((opt) {
                  final active = _selectedTimeId == opt.id;
                  return NovaTapButton(
                    onPressed: () => setState(() => _selectedTimeId = opt.id),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    borderRadius: BorderRadius.circular(999),
                    color: active ? nova.accent : nova.bgTertiary,
                    child: Text(
                      opt.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : nova.textPrimary,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text('رنگ مهره شما', style: TextStyle(color: nova.textSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final c in [('white', 'سفید'), ('random', 'تصادفی'), ('black', 'سیاه')])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: NovaTapButton(
                          onPressed: () => setState(() => _selectedColorChoice = c.$1),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          borderRadius: BorderRadius.circular(999),
                          color: _selectedColorChoice == c.$1 ? nova.accent : nova.bgTertiary,
                          child: Center(
                            child: Text(
                              c.$2,
                              style: TextStyle(
                                color: _selectedColorChoice == c.$1 ? Colors.white : nova.textPrimary,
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
                onPressed: _startNewGame,
                color: nova.accent,
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: const Center(
                  child: Text('شروع بازی', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGameBody(AppState state, NovaColors nova, EdgeInsets pad, double topPadding) {
    final maxPly = _line.length - 1;
    final effectivePly = _viewPly != null ? _viewPly!.clamp(0, maxPly) : maxPly;
    final isReviewing = _viewPly != null && effectivePly < maxPly;
    final entry = _line[effectivePly];
    final livePos = parseChessFen(_line.last.fen) ?? Chess.initial;
    final oppSide = _playerSide == Side.white ? Side.black : Side.white;
    final movesList = <({String uci, String san})>[
      for (var i = 1; i < _line.length; i++)
        if (_line[i].uci != null && _line[i].san != null)
          (uci: _line[i].uci!, san: _line[i].san!),
    ];
    final captured = computeCapturedPieces(movesList, upToPly: effectivePly);
    final canPlay = !_thinking && _resultTitle == null && !isReviewing && livePos.turn == _playerSide;

    return ListView(
      key: const ValueKey('ai_playing'),
      physics: _boardPointerActive
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(12, topPadding + 4, 12, 24 + pad.bottom),
      children: [
        ChessPlayerBar(
          name: 'استاک‌فیش (${_difficulties[_selectedDiffIndex].label})',
          color: oppSide,
          clockText: null,
          active: _resultTitle == null && livePos.turn == oppSide,
          isBot: true,
          isThinking: _thinking,
          showPing: false,
          captured: _playerSide == Side.white ? captured.whiteLost : captured.blackLost,
        ),
        const SizedBox(height: 8),
        NovaChessBoard(
          fen: entry.fen,
          orientation: _playerSide,
          playerSide: canPlay
              ? (_playerSide == Side.white ? PlayerSide.white : PlayerSide.black)
              : PlayerSide.none,
          lastMove: parseUciMove(entry.uci),
          enablePremoves: false,
          animate: !isReviewing,
          onMove: _onHumanMove,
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
        const SizedBox(height: 8),
        ChessPlayerBar(
          name: state.currentUser?.name ?? 'شما',
          avatar: state.currentUser?.avatar,
          color: _playerSide,
          clockText: _baseMs > 0 ? formatChessClock(_playerMs) : null,
          active: _resultTitle == null && livePos.turn == _playerSide,
          lowTime: _baseMs > 0 && _playerMs > 0 && _playerMs < 30000,
          showPing: false,
          captured: oppSide == Side.white ? captured.whiteLost : captured.blackLost,
        ),
        if (movesList.isNotEmpty) ...[
          const SizedBox(height: 10),
          ChessMoveHistoryBar(
            moves: movesList,
            effectivePly: effectivePly,
            interactive: true,
            onSelectPly: (target) {
              final clamped = target.clamp(0, maxPly);
              setState(() => _viewPly = clamped == maxPly ? null : clamped);
              if (clamped > 0 && clamped < _line.length) {
                final prevFen = _line[clamped - 1].fen;
                final uci = _line[clamped].uci;
                if (uci != null) {
                  final moverMine = (clamped % 2 == 1 ? Side.white : Side.black) == _playerSide;
                  unawaited(
                    ChessSoundService.instance.playMoveSound(
                      soundForChessMove(prevFen, uci, mine: moverMine),
                    ),
                  );
                }
              }
            },
          ),
        ],
        if (_resultTitle != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: nova.bgSecondary,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: nova.borderPrimary, width: 0.7),
            ),
            child: Column(
              children: [
                Text(
                  _resultTitle!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: nova.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w800),
                ),
                if (_resultReason != null && _resultReason!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    _resultReason!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: nova.textSecondary, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: NovaTapButton(
                onPressed: (_thinking || _line.length < 3) ? null : _undoMove,
                color: nova.bgSecondary,
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.undo_rounded,
                      size: 18,
                      color: (_thinking || _line.length < 3) ? nova.textTertiary : nova.textPrimary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'بازگشت حرکت',
                      style: TextStyle(
                        color: (_thinking || _line.length < 3) ? nova.textTertiary : nova.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: NovaTapButton(
                onPressed: _cancelToSetup,
                color: nova.accent,
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.refresh_rounded, size: 18, color: Colors.white),
                    SizedBox(width: 6),
                    Text('بازی جدید', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
