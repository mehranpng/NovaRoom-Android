import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../../utils/chess_helpers.dart';

class NovaChessBoard extends StatefulWidget {
  final String fen;
  final Side orientation;
  final PlayerSide playerSide;
  final NormalMove? lastMove;
  final bool enablePremoves;
  final void Function(NormalMove move)? onMove;
  final void Function(NormalMove? premove)? onPremoveChange;
  final bool animate;
  final ChessboardColorScheme? colorScheme;
  final VoidCallback? onBoardTouched;
  final ValueChanged<bool>? onBoardPointerActive;

  const NovaChessBoard({
    super.key,
    required this.fen,
    required this.orientation,
    required this.playerSide,
    this.lastMove,
    this.enablePremoves = false,
    this.onMove,
    this.onPremoveChange,
    this.animate = true,
    this.colorScheme,
    this.onBoardTouched,
    this.onBoardPointerActive,
  });

  static const ChessboardColorScheme novaGreenScheme = ChessboardColorScheme(
    lightSquare: Color(0xFFEEEED2),
    darkSquare: Color(0xFF769656),
    background: SolidColorChessboardBackground(
      lightSquare: Color(0xFFEEEED2),
      darkSquare: Color(0xFF769656),
    ),
    whiteCoordBackground: SolidColorChessboardBackground(
      lightSquare: Color(0xFFEEEED2),
      darkSquare: Color(0xFF769656),
      coordinates: true,
    ),
    blackCoordBackground: SolidColorChessboardBackground(
      lightSquare: Color(0xFFEEEED2),
      darkSquare: Color(0xFF769656),
      coordinates: true,
    ),
    lastMove: HighlightDetails(solidColor: Color(0x66F5C542)),
    selected: HighlightDetails(solidColor: Color(0x6B4299E1)),
    validMoves: Color(0x42000000),
    validPremoves: Color(0x422563EB),
  );

  @override
  State<NovaChessBoard> createState() => _NovaChessBoardState();
}

class _NovaChessBoardState extends State<NovaChessBoard> {
  late final ChessboardController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ChessboardController(game: _buildGameData());
    _controller.premoveNotifier.addListener(_onPremoveChanged);
  }

  @override
  void didUpdateWidget(covariant NovaChessBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final fenChanged = oldWidget.fen != widget.fen;
    final sideChanged = oldWidget.playerSide != widget.playerSide;
    final lastMoveChanged = oldWidget.lastMove != widget.lastMove;
    if (fenChanged || sideChanged || lastMoveChanged) {
      final nextData = _buildGameData();
      _controller.updatePosition(
        nextData,
        animate: widget.animate && fenChanged,
        resetPremove: widget.playerSide == PlayerSide.none,
      );
      if (fenChanged && nextData.sideToMove == widget.orientation) {
        _tryExecutePremove(nextData);
      }
    }
  }

  void _onPremoveChanged() {
    final p = _controller.premove;
    widget.onPremoveChange?.call(p is NormalMove ? p : null);
  }

  void _tryExecutePremove(GameData data) {
    final premove = _controller.premove;
    if (premove is! NormalMove) return;
    if (widget.playerSide == PlayerSide.none) return;
    final canMoveSide =
        widget.playerSide == PlayerSide.both ||
        (widget.playerSide == PlayerSide.white && data.sideToMove == Side.white) ||
        (widget.playerSide == PlayerSide.black && data.sideToMove == Side.black);
    if (!canMoveSide) return;

    final dests = data.validMoves[premove.from];
    if (dests == null || !dests.contains(premove.to)) {
      _controller.premove = null;
      return;
    }

    final pos = parseChessFen(data.fen);
    if (pos == null) {
      _controller.premove = null;
      return;
    }

    final isPawn = pos.board.roleAt(premove.from) == Role.pawn;
    final promoRank = data.sideToMove == Side.white ? Rank.eighth : Rank.first;
    final resolvedMove = (isPawn && premove.to.rank == promoRank && premove.promotion == null)
        ? premove.withPromotion(Role.queen)
        : premove;

    _controller.premove = null;
    if (pos.isLegal(resolvedMove)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onMove?.call(resolvedMove);
      });
    }
  }

  GameData _buildGameData() {
    final pos = parseChessFen(widget.fen) ?? Chess.initial;
    final kingSquare = pos.isCheck ? pos.board.kingOf(pos.turn) : null;
    return GameData(
      fen: pos.fen,
      playerSide: widget.playerSide,
      sideToMove: pos.turn,
      validMoves: buildValidMoves(pos),
      lastMove: widget.lastMove,
      kingSquareInCheck: kingSquare,
    );
  }

  @override
  void dispose() {
    _controller.premoveNotifier.removeListener(_onPremoveChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 340.0;
          final size = maxW.clamp(220.0, 520.0);
          return Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) {},
              onHorizontalDragUpdate: (_) {},
              onHorizontalDragEnd: (_) {},
              onVerticalDragStart: (_) {},
              onVerticalDragUpdate: (_) {},
              onVerticalDragEnd: (_) {},
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) => widget.onBoardPointerActive?.call(true),
                onPointerUp: (_) => widget.onBoardPointerActive?.call(false),
                onPointerCancel: (_) => widget.onBoardPointerActive?.call(false),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Chessboard(
                    size: size,
                    controller: _controller,
                    orientation: widget.orientation,
                    settings: ChessboardSettings(
                      colorScheme: widget.colorScheme ?? NovaChessBoard.novaGreenScheme,
                      pieceAssets: PieceSet.cburnettAssets,
                      enableCoordinates: true,
                      animationDuration: const Duration(milliseconds: 160),
                      enablePremoves: widget.enablePremoves,
                      enablePremoveCastling: true,
                      autoQueenPromotion: false,
                      autoQueenPromotionOnPremove: true,
                      pieceShiftMethod: PieceShiftMethod.either,
                      drawShape: const DrawShapeOptions(enable: false),
                    ),
                    onTouchedSquare: (_) => widget.onBoardTouched?.call(),
                    onMove: (move, {viaDragAndDrop}) {
                      if (move is NormalMove) {
                        widget.onMove?.call(move);
                      }
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
