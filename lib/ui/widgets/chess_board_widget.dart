import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../utils/chess_engine.dart';
import 'nova_tap_button.dart';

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
  List<ChessMove>? _pendingPromotion;

  @override
  void didUpdateWidget(covariant ChessBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fen != widget.fen) {
      _selectedSq = null;
      _legalFromSelected = const [];
      _pendingPromotion = null;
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
    if (!widget.interactive || widget.onMove == null || _pendingPromotion != null) return;

    final matched = _legalFromSelected.where((m) => m.to == boardIdx).toList();
    if (matched.isNotEmpty) {
      HapticFeedback.lightImpact();
      if (matched.length > 1) {
        setState(() {
          _pendingPromotion = matched;
          _selectedSq = null;
          _legalFromSelected = const [];
        });
      } else {
        widget.onMove!(matched.first.uci);
        setState(() {
          _selectedSq = null;
          _legalFromSelected = const [];
        });
      }
      return;
    }

    final piece = state.board[boardIdx];
    if (state.isOwnPiece(piece, state.turn) && state.turn == widget.perspective) {
      HapticFeedback.selectionClick();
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

  @override
  Widget build(BuildContext context) {
    final state = ChessBoardState.fromFen(widget.fen);
    final isBlackView = widget.perspective == 'black';
    final fromIdx = widget.lastMove != null ? ChessBoardState.squareIndexFromAlgebraic(widget.lastMove!.from) : null;
    final toIdx = widget.lastMove != null ? ChessBoardState.squareIndexFromAlgebraic(widget.lastMove!.to) : null;
    final kingTarget = state.turn == 'white' ? 'K' : 'k';
    final nova = AppPalette.of(context);

    return AspectRatio(
      aspectRatio: 1,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: nova.isDark ? 0.45 : 0.16),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final sqSize = constraints.maxWidth / 8;
                    return Column(
                      children: List.generate(8, (visualRow) {
                        final rank = isBlackView ? (7 - visualRow) : visualRow;
                        return Row(
                          children: List.generate(8, (visualCol) {
                            final file = isBlackView ? (7 - visualCol) : visualCol;
                            final idx = rank * 8 + file;
                            final isLight = (rank + file) % 2 == 0;
                            final piece = state.board[idx];
                            final isSelected = _selectedSq == idx;
                            final isLast = idx == fromIdx || idx == toIdx;
                            final isLegalDest = _legalFromSelected.any((m) => m.to == idx);
                            final isCheckKing = widget.inCheck && piece == kingTarget;

                            Color bg = isLight ? const Color(0xFFEEEED2) : const Color(0xFF769656);
                            if (isLast) {
                              bg = isLight ? const Color(0xFFF6F669) : const Color(0xFFBACA2B);
                            }
                            if (isSelected) {
                              bg = const Color(0xFFD6D148);
                            }

                            final coordColor = isLight
                                ? const Color(0xFF769656)
                                : const Color(0xFFEEEED2);
                            final isWhitePiece = piece.isNotEmpty && piece.toUpperCase() == piece;

                            return GestureDetector(
                              onTap: () => _onSquareTap(idx, state),
                              child: Container(
                                width: sqSize,
                                height: sqSize,
                                decoration: BoxDecoration(
                                  color: bg,
                                  gradient: isCheckKing
                                      ? const RadialGradient(
                                          colors: [Color(0xFFFF4D4F), Color(0x00FF4D4F)],
                                        )
                                      : null,
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (visualCol == 0)
                                      Positioned(
                                        top: 2,
                                        left: 3,
                                        child: Text(
                                          '${8 - rank}',
                                          style: TextStyle(
                                            fontSize: sqSize * 0.22,
                                            fontWeight: FontWeight.w700,
                                            color: coordColor,
                                            fontFamily: 'Nunito',
                                          ),
                                        ),
                                      ),
                                    if (visualRow == 7)
                                      Positioned(
                                        bottom: 1,
                                        right: 3,
                                        child: Text(
                                          String.fromCharCode('a'.codeUnitAt(0) + file),
                                          style: TextStyle(
                                            fontSize: sqSize * 0.22,
                                            fontWeight: FontWeight.w700,
                                            color: coordColor,
                                            fontFamily: 'Nunito',
                                          ),
                                        ),
                                      ),
                                    if (piece.isNotEmpty)
                                      AnimatedScale(
                                        duration: const Duration(milliseconds: 140),
                                        scale: isSelected ? 1.1 : 1.0,
                                        child: Text(
                                          _pieceGlyphs[piece] ?? '',
                                          style: TextStyle(
                                            fontSize: sqSize * 0.72,
                                            height: 1.0,
                                            color: isWhitePiece ? Colors.white : const Color(0xFF1E2228),
                                            shadows: [
                                              Shadow(
                                                color: isWhitePiece
                                                    ? Colors.black.withValues(alpha: 0.72)
                                                    : Colors.white.withValues(alpha: 0.28),
                                                blurRadius: isWhitePiece ? 3 : 1,
                                                offset: const Offset(0, 1),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    if (isLegalDest && piece.isEmpty)
                                      Container(
                                        width: sqSize * 0.28,
                                        height: sqSize * 0.28,
                                        decoration: const BoxDecoration(
                                          color: Color(0x45000000),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    if (isLegalDest && piece.isNotEmpty)
                                      Container(
                                        width: sqSize * 0.88,
                                        height: sqSize * 0.88,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: const Color(0x55000000),
                                            width: sqSize * 0.08,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        );
                      }),
                    );
                  },
                ),
              ),
            ),
            if (_pendingPromotion != null)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() => _pendingPromotion = null),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () {},
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: nova.bgSecondary,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: _pendingPromotion!.map((m) {
                            final isWhite = widget.perspective == 'white';
                            final pKey = isWhite ? (m.promotion ?? 'q').toUpperCase() : (m.promotion ?? 'q');
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: NovaTapButton(
                                onPressed: () {
                                  final uci = m.uci;
                                  setState(() => _pendingPromotion = null);
                                  widget.onMove?.call(uci);
                                },
                                padding: const EdgeInsets.all(10),
                                color: nova.bgTertiary,
                                borderRadius: BorderRadius.circular(12),
                                child: Text(
                                  _pieceGlyphs[pKey] ?? '♕',
                                  style: TextStyle(
                                    fontSize: 32,
                                    color: isWhite ? Colors.white : const Color(0xFF1E2228),
                                    shadows: isWhite
                                        ? const [Shadow(color: Colors.black54, blurRadius: 2)]
                                        : null,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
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
