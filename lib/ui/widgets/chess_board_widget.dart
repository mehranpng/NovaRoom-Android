import 'package:cupertino_ui/cupertino_ui.dart';

import '../../utils/chess_engine.dart';
import 'ios_tap_button.dart';

class ChessBoardWidget extends StatefulWidget {
  final String fen;
  final String perspective;
  final bool interactive;
  final ({String from, String to})? lastMove;
  final bool inCheck;
  final void Function(String uci)? onMove;

  const ChessBoardWidget({
    super.key,
    required this.fen,
    this.perspective = 'white',
    this.interactive = true,
    this.lastMove,
    this.inCheck = false,
    this.onMove,
  });

  @override
  State<ChessBoardWidget> createState() => _ChessBoardWidgetState();
}

class _ChessBoardWidgetState extends State<ChessBoardWidget> {
  int? _selectedSq;
  List<ChessMove> _legalFromSelected = const [];

  @override
  void didUpdateWidget(covariant ChessBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fen != widget.fen) {
      _selectedSq = null;
      _legalFromSelected = const [];
    }
  }

  static const Map<String, String> _pieceGlyphs = {
    'K': '♔',
    'Q': '♕',
    'R': '♖',
    'B': '♗',
    'N': '♘',
    'P': '♙',
    'k': '♚',
    'q': '♛',
    'r': '♜',
    'b': '♝',
    'n': '♞',
    'p': '♟',
  };

  void _onSquareTap(int boardIdx, ChessBoardState state) {
    if (!widget.interactive || widget.onMove == null) return;

    final matched = _legalFromSelected.where((m) => m.to == boardIdx).toList();
    if (matched.isNotEmpty) {
      if (matched.length > 1) {
        _showPromotionPicker(matched);
      } else {
        widget.onMove!(matched.first.uci);
      }
      setState(() {
        _selectedSq = null;
        _legalFromSelected = const [];
      });
      return;
    }

    final piece = state.board[boardIdx];
    if (state.isOwnPiece(piece, state.turn) && state.turn == widget.perspective) {
      final allLegal = state.generateLegalMoves();
      final fromSq = allLegal.where((m) => m.from == boardIdx).toList();
      setState(() {
        _selectedSq = boardIdx;
        _legalFromSelected = fromSq;
      });
    } else {
      setState(() {
        _selectedSq = null;
        _legalFromSelected = const [];
      });
    }
  }

  void _showPromotionPicker(List<ChessMove> promoMoves) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('ارتقای پیاده'),
        actions: promoMoves.map((m) {
          final labels = {'q': 'وزیر ♕', 'r': 'رخ ♖', 'b': 'فیل ♗', 'n': 'اسب ♘'};
          return CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.onMove?.call(m.uci);
            },
            child: Text(labels[m.promotion] ?? m.promotion ?? ''),
          );
        }).toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('انصراف'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ChessBoardState.fromFen(widget.fen);
    final flipped = widget.perspective == 'black';
    final lastFromSq = widget.lastMove != null
        ? ChessBoardState.squareIndexFromAlgebraic(widget.lastMove!.from)
        : null;
    final lastToSq = widget.lastMove != null
        ? ChessBoardState.squareIndexFromAlgebraic(widget.lastMove!.to)
        : null;
    final checkKingSq = (widget.inCheck || state.isInCheck(state.turn)) ? state.findKing(state.turn) : -1;
    final targetSquares = _legalFromSelected.map((m) => m.to).toSet();

    return Directionality(
      textDirection: TextDirection.ltr,
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 8),
            itemCount: 64,
            itemBuilder: (ctx, viewIdx) {
              final r = viewIdx ~/ 8;
              final c = viewIdx % 8;
              final boardR = flipped ? 7 - r : r;
              final boardC = flipped ? 7 - c : c;
              final sq = boardR * 8 + boardC;

              final isLight = (boardR + boardC) % 2 == 0;
              Color bg = isLight ? const Color(0xFFEEEED2) : const Color(0xFF769656);
              if (sq == lastFromSq || sq == lastToSq) {
                bg = isLight ? const Color(0xFFF6F682) : const Color(0xFFBACA2B);
              }
              if (sq == _selectedSq) {
                bg = const Color(0xFF5FA8D3);
              }
              if (sq == checkKingSq) {
                bg = const Color(0xFFE53935);
              }

              final piece = state.board[sq];
              final isTarget = targetSquares.contains(sq);
              final isWhitePiece = ChessBoardState.isWhitePiece(piece);

              return IosTapButton(
                onPressed: () => _onSquareTap(sq, state),
                borderRadius: BorderRadius.zero,
                backgroundColor: bg,
                pressedColor: bg,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (isTarget && piece.isEmpty)
                      Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: Color(0x4D000000),
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (isTarget && piece.isNotEmpty)
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0x7A000000), width: 3),
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (piece.isNotEmpty)
                      Text(
                        _pieceGlyphs[piece] ?? '',
                        style: TextStyle(
                          fontSize: 30,
                          height: 1.0,
                          color: isWhitePiece ? const Color(0xFFFFFFFF) : const Color(0xFF1A1A1A),
                          shadows: isWhitePiece
                              ? const [Shadow(color: Color(0xAA000000), blurRadius: 2)]
                              : const [Shadow(color: Color(0x44FFFFFF), blurRadius: 1)],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
