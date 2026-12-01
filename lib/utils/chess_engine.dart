import 'dart:math';

class ChessMove {
  final int from;
  final int to;
  final String? promotion;
  final bool isCapture;
  final bool isEnPassant;
  final bool isCastle;

  const ChessMove({
    required this.from,
    required this.to,
    this.promotion,
    this.isCapture = false,
    this.isEnPassant = false,
    this.isCastle = false,
  });

  String get uci {
    const files = 'abcdefgh';
    final fFile = files[from % 8];
    final fRank = 8 - (from ~/ 8);
    final tFile = files[to % 8];
    final tRank = 8 - (to ~/ 8);
    return '$fFile$fRank$tFile$tRank${promotion ?? ''}';
  }
}

class ChessBoardState {
  final List<String> board;
  final String turn;
  final bool whiteCastleK;
  final bool whiteCastleQ;
  final bool blackCastleK;
  final bool blackCastleQ;
  final int? enPassantSq;
  final int halfmoveClock;
  final int fullmoveNumber;

  const ChessBoardState({
    required this.board,
    required this.turn,
    required this.whiteCastleK,
    required this.whiteCastleQ,
    required this.blackCastleK,
    required this.blackCastleQ,
    required this.enPassantSq,
    required this.halfmoveClock,
    required this.fullmoveNumber,
  });

  static const String initialFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  factory ChessBoardState.fromFen(String fen) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    final placement = parts.isNotEmpty ? parts[0] : initialFen.split(' ')[0];
    final turnChar = parts.length > 1 ? parts[1] : 'w';
    final castling = parts.length > 2 ? parts[2] : 'KQkq';
    final ep = parts.length > 3 ? parts[3] : '-';
    final half = parts.length > 4 ? (int.tryParse(parts[4]) ?? 0) : 0;
    final full = parts.length > 5 ? (int.tryParse(parts[5]) ?? 1) : 1;

    final squares = List<String>.filled(64, '');
    final ranks = placement.split('/');
    for (var r = 0; r < 8 && r < ranks.length; r++) {
      var c = 0;
      for (var i = 0; i < ranks[r].length && c < 8; i++) {
        final ch = ranks[r][i];
        final digit = int.tryParse(ch);
        if (digit != null) {
          c += digit;
        } else {
          squares[r * 8 + c] = ch;
          c += 1;
        }
      }
    }

    return ChessBoardState(
      board: squares,
      turn: turnChar == 'b' ? 'black' : 'white',
      whiteCastleK: castling.contains('K'),
      whiteCastleQ: castling.contains('Q'),
      blackCastleK: castling.contains('k'),
      blackCastleQ: castling.contains('q'),
      enPassantSq: ep == '-' ? null : squareIndexFromAlgebraic(ep),
      halfmoveClock: half,
      fullmoveNumber: full,
    );
  }

  static int? squareIndexFromAlgebraic(String sq) {
    if (sq.length != 2) return null;
    final file = sq.codeUnitAt(0) - 'a'.codeUnitAt(0);
    final rank = int.tryParse(sq[1]);
    if (file < 0 || file > 7 || rank == null || rank < 1 || rank > 8) return null;
    return (8 - rank) * 8 + file;
  }

  static String algebraicFromIndex(int idx) {
    const files = 'abcdefgh';
    return '${files[idx % 8]}${8 - (idx ~/ 8)}';
  }

  static bool isWhitePiece(String p) => p.isNotEmpty && p == p.toUpperCase();
  static bool isBlackPiece(String p) => p.isNotEmpty && p == p.toLowerCase();

  bool isOwnPiece(String p, String color) {
    if (p.isEmpty) return false;
    return color == 'white' ? isWhitePiece(p) : isBlackPiece(p);
  }

  String toFen() {
    final sb = StringBuffer();
    for (var r = 0; r < 8; r++) {
      var empty = 0;
      for (var c = 0; c < 8; c++) {
        final p = board[r * 8 + c];
        if (p.isEmpty) {
          empty += 1;
        } else {
          if (empty > 0) {
            sb.write(empty);
            empty = 0;
          }
          sb.write(p);
        }
      }
      if (empty > 0) sb.write(empty);
      if (r < 7) sb.write('/');
    }
    sb.write(turn == 'white' ? ' w ' : ' b ');
    final cStr = StringBuffer();
    if (whiteCastleK) cStr.write('K');
    if (whiteCastleQ) cStr.write('Q');
    if (blackCastleK) cStr.write('k');
    if (blackCastleQ) cStr.write('q');
    sb.write(cStr.isEmpty ? '-' : cStr.toString());
    sb.write(' ');
    sb.write(enPassantSq == null ? '-' : algebraicFromIndex(enPassantSq!));
    sb.write(' $halfmoveClock $fullmoveNumber');
    return sb.toString();
  }

  int findKing(String color) {
    final target = color == 'white' ? 'K' : 'k';
    for (var i = 0; i < 64; i++) {
      if (board[i] == target) return i;
    }
    return -1;
  }

  bool isSquareAttackedBy(int sq, String attackerColor) {
    final r = sq ~/ 8;
    final c = sq % 8;
    final isAttackerWhite = attackerColor == 'white';

    final pawn = isAttackerWhite ? 'P' : 'p';
    final pawnDir = isAttackerWhite ? 1 : -1;
    final pr = r + pawnDir;
    if (pr >= 0 && pr < 8) {
      if (c - 1 >= 0 && board[pr * 8 + c - 1] == pawn) return true;
      if (c + 1 < 8 && board[pr * 8 + c + 1] == pawn) return true;
    }

    final knight = isAttackerWhite ? 'N' : 'n';
    const knightOffsets = [
      [-2, -1], [-2, 1], [-1, -2], [-1, 2],
      [1, -2], [1, 2], [2, -1], [2, 1],
    ];
    for (final o in knightOffsets) {
      final nr = r + o[0];
      final nc = c + o[1];
      if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8 && board[nr * 8 + nc] == knight) {
        return true;
      }
    }

    final king = isAttackerWhite ? 'K' : 'k';
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr;
        final nc = c + dc;
        if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8 && board[nr * 8 + nc] == king) {
          return true;
        }
      }
    }

    final rook = isAttackerWhite ? 'R' : 'r';
    final queen = isAttackerWhite ? 'Q' : 'q';
    const ortho = [[-1, 0], [1, 0], [0, -1], [0, 1]];
    for (final d in ortho) {
      var nr = r + d[0];
      var nc = c + d[1];
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr * 8 + nc];
        if (p.isNotEmpty) {
          if (p == rook || p == queen) return true;
          break;
        }
        nr += d[0];
        nc += d[1];
      }
    }

    final bishop = isAttackerWhite ? 'B' : 'b';
    const diag = [[-1, -1], [-1, 1], [1, -1], [1, 1]];
    for (final d in diag) {
      var nr = r + d[0];
      var nc = c + d[1];
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr * 8 + nc];
        if (p.isNotEmpty) {
          if (p == bishop || p == queen) return true;
          break;
        }
        nr += d[0];
        nc += d[1];
      }
    }

    return false;
  }

  bool isInCheck(String color) {
    final kingSq = findKing(color);
    if (kingSq < 0) return false;
    final opp = color == 'white' ? 'black' : 'white';
    return isSquareAttackedBy(kingSq, opp);
  }

  List<ChessMove> generateLegalMoves() {
    final pseudo = <ChessMove>[];
    final isWhite = turn == 'white';
    final opp = isWhite ? 'black' : 'white';

    for (var sq = 0; sq < 64; sq++) {
      final p = board[sq];
      if (!isOwnPiece(p, turn)) continue;
      final r = sq ~/ 8;
      final c = sq % 8;
      final lower = p.toLowerCase();

      if (lower == 'p') {
        final dir = isWhite ? -1 : 1;
        final startRank = isWhite ? 6 : 1;
        final promoRank = isWhite ? 0 : 7;
        final nr = r + dir;
        if (nr >= 0 && nr < 8) {
          final fwd = nr * 8 + c;
          if (board[fwd].isEmpty) {
            if (nr == promoRank) {
              for (final pr in ['q', 'r', 'b', 'n']) {
                pseudo.add(ChessMove(from: sq, to: fwd, promotion: pr));
              }
            } else {
              pseudo.add(ChessMove(from: sq, to: fwd));
              if (r == startRank) {
                final fwd2 = (r + dir * 2) * 8 + c;
                if (board[fwd2].isEmpty) {
                  pseudo.add(ChessMove(from: sq, to: fwd2));
                }
              }
            }
          }
          for (final dc in [-1, 1]) {
            final nc = c + dc;
            if (nc < 0 || nc >= 8) continue;
            final diagSq = nr * 8 + nc;
            final target = board[diagSq];
            if (target.isNotEmpty && isOwnPiece(target, opp)) {
              if (nr == promoRank) {
                for (final pr in ['q', 'r', 'b', 'n']) {
                  pseudo.add(ChessMove(from: sq, to: diagSq, promotion: pr, isCapture: true));
                }
              } else {
                pseudo.add(ChessMove(from: sq, to: diagSq, isCapture: true));
              }
            } else if (enPassantSq != null && diagSq == enPassantSq) {
              pseudo.add(ChessMove(from: sq, to: diagSq, isCapture: true, isEnPassant: true));
            }
          }
        }
      } else if (lower == 'n') {
        const offsets = [
          [-2, -1], [-2, 1], [-1, -2], [-1, 2],
          [1, -2], [1, 2], [2, -1], [2, 1],
        ];
        for (final o in offsets) {
          final nr = r + o[0];
          final nc = c + o[1];
          if (nr < 0 || nr >= 8 || nc < 0 || nc >= 8) continue;
          final to = nr * 8 + nc;
          final t = board[to];
          if (t.isEmpty || isOwnPiece(t, opp)) {
            pseudo.add(ChessMove(from: sq, to: to, isCapture: t.isNotEmpty));
          }
        }
      } else if (lower == 'k') {
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final nr = r + dr;
            final nc = c + dc;
            if (nr < 0 || nr >= 8 || nc < 0 || nc >= 8) continue;
            final to = nr * 8 + nc;
            final t = board[to];
            if (t.isEmpty || isOwnPiece(t, opp)) {
              pseudo.add(ChessMove(from: sq, to: to, isCapture: t.isNotEmpty));
            }
          }
        }
        if (isWhite && sq == 60 && !isSquareAttackedBy(60, 'black')) {
          if (whiteCastleK &&
              board[61].isEmpty &&
              board[62].isEmpty &&
              board[63] == 'R' &&
              !isSquareAttackedBy(61, 'black') &&
              !isSquareAttackedBy(62, 'black')) {
            pseudo.add(const ChessMove(from: 60, to: 62, isCastle: true));
          }
          if (whiteCastleQ &&
              board[59].isEmpty &&
              board[58].isEmpty &&
              board[57].isEmpty &&
              board[56] == 'R' &&
              !isSquareAttackedBy(59, 'black') &&
              !isSquareAttackedBy(58, 'black')) {
            pseudo.add(const ChessMove(from: 60, to: 58, isCastle: true));
          }
        } else if (!isWhite && sq == 4 && !isSquareAttackedBy(4, 'white')) {
          if (blackCastleK &&
              board[5].isEmpty &&
              board[6].isEmpty &&
              board[7] == 'r' &&
              !isSquareAttackedBy(5, 'white') &&
              !isSquareAttackedBy(6, 'white')) {
            pseudo.add(const ChessMove(from: 4, to: 6, isCastle: true));
          }
          if (blackCastleQ &&
              board[3].isEmpty &&
              board[2].isEmpty &&
              board[1].isEmpty &&
              board[0] == 'r' &&
              !isSquareAttackedBy(3, 'white') &&
              !isSquareAttackedBy(2, 'white')) {
            pseudo.add(const ChessMove(from: 4, to: 2, isCastle: true));
          }
        }
      } else {
        final dirs = <List<int>>[];
        if (lower == 'b' || lower == 'q') {
          dirs.addAll([[-1, -1], [-1, 1], [1, -1], [1, 1]]);
        }
        if (lower == 'r' || lower == 'q') {
          dirs.addAll([[-1, 0], [1, 0], [0, -1], [0, 1]]);
        }
        for (final d in dirs) {
          var nr = r + d[0];
          var nc = c + d[1];
          while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
            final to = nr * 8 + nc;
            final t = board[to];
            if (t.isEmpty) {
              pseudo.add(ChessMove(from: sq, to: to));
            } else {
              if (isOwnPiece(t, opp)) {
                pseudo.add(ChessMove(from: sq, to: to, isCapture: true));
              }
              break;
            }
            nr += d[0];
            nc += d[1];
          }
        }
      }
    }

    final legal = <ChessMove>[];
    for (final m in pseudo) {
      final next = applyMove(m);
      if (!next.isInCheck(turn)) {
        legal.add(m);
      }
    }
    return legal;
  }

  ChessBoardState applyMove(ChessMove move) {
    final nextBoard = List<String>.from(board);
    final piece = nextBoard[move.from];
    final lower = piece.toLowerCase();
    final isWhite = turn == 'white';

    nextBoard[move.from] = '';
    if (move.isEnPassant) {
      final capSq = isWhite ? move.to + 8 : move.to - 8;
      nextBoard[capSq] = '';
    }
    if (move.promotion != null) {
      nextBoard[move.to] = isWhite ? move.promotion!.toUpperCase() : move.promotion!.toLowerCase();
    } else {
      nextBoard[move.to] = piece;
    }

    if (move.isCastle) {
      if (move.to == 62) {
        nextBoard[63] = '';
        nextBoard[61] = 'R';
      } else if (move.to == 58) {
        nextBoard[56] = '';
        nextBoard[59] = 'R';
      } else if (move.to == 6) {
        nextBoard[7] = '';
        nextBoard[5] = 'r';
      } else if (move.to == 2) {
        nextBoard[0] = '';
        nextBoard[3] = 'r';
      }
    }

    var wk = whiteCastleK;
    var wq = whiteCastleQ;
    var bk = blackCastleK;
    var bq = blackCastleQ;

    if (move.from == 60 || move.to == 60) {
      wk = false;
      wq = false;
    }
    if (move.from == 4 || move.to == 4) {
      bk = false;
      bq = false;
    }
    if (move.from == 63 || move.to == 63) wk = false;
    if (move.from == 56 || move.to == 56) wq = false;
    if (move.from == 7 || move.to == 7) bk = false;
    if (move.from == 0 || move.to == 0) bq = false;

    int? nextEp;
    if (lower == 'p' && (move.from - move.to).abs() == 16) {
      nextEp = (move.from + move.to) ~/ 2;
    }

    final resetHalf = lower == 'p' || move.isCapture;
    return ChessBoardState(
      board: nextBoard,
      turn: isWhite ? 'black' : 'white',
      whiteCastleK: wk,
      whiteCastleQ: wq,
      blackCastleK: bk,
      blackCastleQ: bq,
      enPassantSq: nextEp,
      halfmoveClock: resetHalf ? 0 : halfmoveClock + 1,
      fullmoveNumber: isWhite ? fullmoveNumber : fullmoveNumber + 1,
    );
  }

  static const Map<String, int> _pieceValues = {
    'p': 100,
    'n': 320,
    'b': 330,
    'r': 500,
    'q': 900,
    'k': 20000,
  };

  int evaluateMaterial() {
    var score = 0;
    for (var i = 0; i < 64; i++) {
      final p = board[i];
      if (p.isEmpty) continue;
      final val = _pieceValues[p.toLowerCase()] ?? 0;
      final r = i ~/ 8;
      final c = i % 8;
      final centerBonus = ((3.5 - (r - 3.5).abs()) + (3.5 - (c - 3.5).abs())).round() * 4;
      if (isWhitePiece(p)) {
        score += val + centerBonus;
      } else {
        score -= val + centerBonus;
      }
    }
    return score;
  }

  ChessMove? pickBestMove({
    int depth = 2,
    int multiPv = 1,
    double minRankRatio = 0.0,
  }) {
    final legal = generateLegalMoves();
    if (legal.isEmpty) return null;
    final rng = Random();
    legal.shuffle(rng);
    legal.sort((a, b) => (b.isCapture ? 1 : 0).compareTo(a.isCapture ? 1 : 0));

    final maximizing = turn == 'white';
    final scored = <({ChessMove move, int score})>[];

    for (final m in legal) {
      final next = applyMove(m);
      final score = _minimax(next, depth - 1, -9999999, 9999999, !maximizing);
      scored.add((move: m, score: score));
    }

    scored.sort(
      (a, b) => maximizing
          ? b.score.compareTo(a.score)
          : a.score.compareTo(b.score),
    );

    if (multiPv > 1 && scored.length > 1) {
      final candidates = scored.take(multiPv).toList();
      final start = min(
        candidates.length - 1,
        (candidates.length * minRankRatio).floor(),
      );
      final pool = candidates.sublist(start);
      return pool[rng.nextInt(pool.length)].move;
    }

    return scored.first.move;
  }

  int _minimax(ChessBoardState state, int depth, int alpha, int beta, bool maximizing) {
    final legal = state.generateLegalMoves();
    if (legal.isEmpty) {
      if (state.isInCheck(state.turn)) {
        return maximizing ? -100000 - depth : 100000 + depth;
      }
      return 0;
    }
    if (depth <= 0) return state.evaluateMaterial();

    legal.sort((a, b) => (b.isCapture ? 1 : 0).compareTo(a.isCapture ? 1 : 0));
    var a = alpha;
    var b = beta;

    if (maximizing) {
      var maxEval = -9999999;
      for (final m in legal) {
        final ev = _minimax(state.applyMove(m), depth - 1, a, b, false);
        if (ev > maxEval) maxEval = ev;
        if (ev > a) a = ev;
        if (b <= a) break;
      }
      return maxEval;
    } else {
      var minEval = 9999999;
      for (final m in legal) {
        final ev = _minimax(state.applyMove(m), depth - 1, a, b, true);
        if (ev < minEval) minEval = ev;
        if (ev < b) b = ev;
        if (b <= a) break;
      }
      return minEval;
    }
  }
}
