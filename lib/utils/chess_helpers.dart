import 'package:chessground/chessground.dart' show ValidMoves;
import 'package:dartchess/dartchess.dart';

import '../services/chess_sound_service.dart';
import 'persian_format.dart';

const String kChessInitialFen = kInitialFEN;

class ChessMoveSnapshot {
  final String fen;
  final NormalMove? lastMove;
  final String? san;
  final String? uci;

  const ChessMoveSnapshot({
    required this.fen,
    this.lastMove,
    this.san,
    this.uci,
  });
}

class CapturedPieceCount {
  final Role role;
  final int count;

  const CapturedPieceCount({required this.role, required this.count});
}

class CapturedPiecesResult {
  final List<CapturedPieceCount> whiteLost;
  final List<CapturedPieceCount> blackLost;

  const CapturedPiecesResult({
    this.whiteLost = const [],
    this.blackLost = const [],
  });
}

const Map<String, String> kChessReasonLabels = {
  'checkmate': 'کیش و مات',
  'resign': 'تسلیم',
  'timeout': 'اتمام زمان',
  'first_move_timeout': 'عدم انجام حرکت اول',
  'long_move_abandonment': 'عدم فعالیت در حرکت',
  'disconnect_abandonment': 'قطع اتصال بازیکن',
  'double_disconnect_draw': 'قطع اتصال هر دو بازیکن',
  'stalemate': 'پات',
  'insufficient': 'مهره ناکافی',
  'repetition': 'تکرار حرکت',
  'fifty': 'قانون ۵۰ حرکت',
  'agreement': 'توافق',
  'abandoned': 'ترک بازی',
};

const Map<String, String> kChessErrorMessages = {
  'too_early': 'هنوز برای پیشنهاد مساوی زود است',
  'already_offered': 'پیشنهاد مساوی قبلاً ارسال شده است',
  'draw_cooldown': 'لطفاً تا پایان زمان انتظار برای پیشنهاد مساوی صبر کنید',
  'cannot_abort': 'امکان لغو بازی وجود ندارد',
};

String describeChessReason(String? reason) {
  if (reason == null || reason.isEmpty || reason == 'aborted') return '';
  return kChessReasonLabels[reason] ?? '';
}

String describeChessError(String code) {
  return kChessErrorMessages[code] ?? '';
}

String formatChessTimeControl(String tc) {
  if (tc == 'unlimited' || tc == '0+0') return 'بدون زمان';
  return toPersianDigits(tc);
}

String formatChessClock(int? ms) {
  if (ms == null) return '--:--';
  final clamped = (ms / 1000).ceil().clamp(0, 86400);
  final m = (clamped ~/ 60).toString().padLeft(2, '0');
  final s = (clamped % 60).toString().padLeft(2, '0');
  return toPersianDigits('$m:$s');
}

Chess? parseChessFen(String fen) {
  try {
    return Chess.fromSetup(Setup.parseFen(fen));
  } catch (_) {
    return null;
  }
}

ValidMoves buildValidMoves(Position pos) {
  final legal = makeLegalMoves(pos);
  return <Square, Set<Square>>{
    for (final entry in legal.entries) entry.key: entry.value.toSet(),
  };
}

NormalMove? parseUciMove(String? uci) {
  if (uci == null || uci.length < 4) return null;
  final move = Move.parse(uci);
  return move is NormalMove ? move : null;
}

List<ChessMoveSnapshot> buildSnapshots(List<({String uci, String san})> moves) {
  final list = <ChessMoveSnapshot>[
    const ChessMoveSnapshot(fen: kChessInitialFen),
  ];
  Position pos = Chess.initial;
  for (final mv in moves) {
    final parsed = parseUciMove(mv.uci);
    if (parsed == null || !pos.isLegal(parsed)) break;
    pos = pos.play(parsed);
    list.add(
      ChessMoveSnapshot(
        fen: pos.fen,
        lastMove: parsed,
        san: mv.san,
        uci: mv.uci,
      ),
    );
  }
  return list;
}

CapturedPiecesResult computeCapturedPieces(
  List<({String uci, String san})> moves, {
  int? upToPly,
}) {
  final limit = upToPly == null ? moves.length : upToPly.clamp(0, moves.length);
  final lostWhite = <Role, int>{};
  final lostBlack = <Role, int>{};
  Position pos = Chess.initial;

  for (var i = 0; i < limit; i++) {
    final mv = parseUciMove(moves[i].uci);
    if (mv == null || !pos.isLegal(mv)) break;
    final norm = pos.normalizeMove(mv) as NormalMove;
    final capturedPiece = pos.board.pieceAt(norm.to);
    final isEnPassant =
        pos.board.roleAt(norm.from) == Role.pawn &&
        norm.from.file != norm.to.file &&
        capturedPiece == null;

    if (capturedPiece != null) {
      final bucket = capturedPiece.color == Side.white ? lostWhite : lostBlack;
      bucket[capturedPiece.role] = (bucket[capturedPiece.role] ?? 0) + 1;
    } else if (isEnPassant) {
      final lostSide = pos.turn == Side.white ? lostBlack : lostWhite;
      lostSide[Role.pawn] = (lostSide[Role.pawn] ?? 0) + 1;
    }

    pos = pos.play(mv);
  }

  const order = [Role.queen, Role.rook, Role.bishop, Role.knight, Role.pawn];
  List<CapturedPieceCount> toList(Map<Role, int> map) => [
        for (final r in order)
          if ((map[r] ?? 0) > 0) CapturedPieceCount(role: r, count: map[r]!),
      ];

  return CapturedPiecesResult(
    whiteLost: toList(lostWhite),
    blackLost: toList(lostBlack),
  );
}

ChessSoundType soundForChessMove(String prevFen, String uci, {required bool mine}) {
  final prev = parseChessFen(prevFen);
  final mv = parseUciMove(uci);
  if (prev == null || mv == null || !prev.isLegal(mv)) {
    return mine ? ChessSoundType.moveSelf : ChessSoundType.moveOpponent;
  }
  final norm = prev.normalizeMove(mv) as NormalMove;
  final isPawn = prev.board.roleAt(norm.from) == Role.pawn;
  final isCapture =
      prev.board.pieceAt(norm.to) != null ||
      (isPawn && norm.from.file != norm.to.file);
  final isCastle =
      prev.board.roleAt(norm.from) == Role.king &&
      (norm.from.file.value - norm.to.file.value).abs() > 1;
  final isPromotion = norm.promotion != null;
  final next = prev.play(mv);
  return ChessSoundService.soundForMove(
    capture: isCapture,
    castle: isCastle,
    promotion: isPromotion,
    check: next.isCheck,
    mine: mine,
  );
}
