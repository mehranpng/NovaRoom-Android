import 'package:chessground/chessground.dart' show PieceSet;
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/chess_sound_service.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/chess_helpers.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/encrypted_avatar.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/screen_transition.dart';

class ChessEmoteMeta {
  final String id;
  final String label;

  const ChessEmoteMeta({required this.id, required this.label});
}

const List<ChessEmoteMeta> kChessEmotes = [
  ChessEmoteMeta(id: 'trol', label: 'ترول'),
  ChessEmoteMeta(id: 'cunning', label: 'حیله‌گر'),
  ChessEmoteMeta(id: 'nice', label: 'آفرین'),
  ChessEmoteMeta(id: 'mad', label: 'عصبانی'),
  ChessEmoteMeta(id: 'cry', label: 'گریه'),
  ChessEmoteMeta(id: 'laugh', label: 'خنده'),
];

class ChessPingBars extends StatelessWidget {
  final bool online;
  final int? latency;

  const ChessPingBars({
    super.key,
    required this.online,
    this.latency,
  });

  int get _level {
    if (!online || latency == null) return 0;
    if (latency! <= 80) return 4;
    if (latency! <= 160) return 3;
    if (latency! <= 300) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final level = _level;
    final activeColor = level >= 3
        ? AppPalette.success(context)
        : (level == 2 ? const Color(0xFFF59E0B) : AppPalette.danger(context));
    final inactiveColor = nova.textTertiary.withValues(alpha: 0.35);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(4, (i) {
          final lit = i < level;
          return Container(
            width: 2.8,
            height: 5.0 + i * 2.5,
            margin: const EdgeInsets.symmetric(horizontal: 0.9),
            decoration: BoxDecoration(
              color: lit ? activeColor : inactiveColor,
              borderRadius: BorderRadius.circular(1.5),
            ),
          );
        }),
      ),
    );
  }
}

class ChessCapturedRow extends StatelessWidget {
  final List<CapturedPieceCount> pieces;
  final Side color;

  const ChessCapturedRow({
    super.key,
    required this.pieces,
    required this.color,
  });

  PieceKind _pieceKind(Role role) {
    return switch ((color, role)) {
      (Side.white, Role.queen) => PieceKind.whiteQueen,
      (Side.white, Role.rook) => PieceKind.whiteRook,
      (Side.white, Role.bishop) => PieceKind.whiteBishop,
      (Side.white, Role.knight) => PieceKind.whiteKnight,
      (Side.white, Role.pawn) => PieceKind.whitePawn,
      (Side.white, Role.king) => PieceKind.whiteKing,
      (Side.black, Role.queen) => PieceKind.blackQueen,
      (Side.black, Role.rook) => PieceKind.blackRook,
      (Side.black, Role.bishop) => PieceKind.blackBishop,
      (Side.black, Role.knight) => PieceKind.blackKnight,
      (Side.black, Role.pawn) => PieceKind.blackPawn,
      (Side.black, Role.king) => PieceKind.blackKing,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (pieces.isEmpty) return const SizedBox.shrink();
    final nova = AppPalette.of(context);

    return Wrap(
      spacing: 4,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: pieces.map((item) {
        final asset = PieceSet.cburnettAssets[_pieceKind(item.role)];
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (asset != null)
              Image(image: asset, width: 16, height: 16, filterQuality: FilterQuality.medium),
            if (item.count > 1)
              Text(
                '×${toPersianDigits(item.count)}',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: nova.textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        );
      }).toList(),
    );
  }
}

class ChessEmoteOverlay extends StatelessWidget {
  final String? emoteKey;
  final bool fromTop;

  const ChessEmoteOverlay({
    super.key,
    required this.emoteKey,
    required this.fromTop,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: MotionCurves.standardDuration,
        switchInCurve: MotionCurves.easeOutBack,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final dy = fromTop ? -0.35 : 0.35;
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(0, dy),
                end: Offset.zero,
              ).animate(animation),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.45, end: 1.0).animate(animation),
                child: child,
              ),
            ),
          );
        },
        child: emoteKey == null
            ? const SizedBox.shrink(key: ValueKey('emote_empty'))
            : Image.asset(
                'assets/gifs/chess/$emoteKey.webp',
                key: ValueKey('emote_img_$emoteKey'),
                width: 72,
                height: 72,
                fit: BoxFit.contain,
              ),
      ),
    );
  }
}

class ChessEmotePopup extends StatefulWidget {
  final ValueChanged<String> onSelectEmote;
  final VoidCallback onClose;

  const ChessEmotePopup({
    super.key,
    required this.onSelectEmote,
    required this.onClose,
  });

  @override
  State<ChessEmotePopup> createState() => _ChessEmotePopupState();
}

class _ChessEmotePopupState extends State<ChessEmotePopup> {
  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final sound = ChessSoundService.instance;

    return Material(
      color: nova.bgSecondary,
      elevation: 6,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: nova.borderPrimary, width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in kChessEmotes)
              NovaTapButton(
                onPressed: () {
                  widget.onClose();
                  widget.onSelectEmote(item.id);
                },
                padding: const EdgeInsets.all(4),
                borderRadius: BorderRadius.circular(999),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Image.asset(
                    'assets/gifs/chess/${item.id}.webp',
                    width: 34,
                    height: 34,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: nova.borderPrimary,
            ),
            NovaTapButton(
              onPressed: () {
                setState(() {
                  final next = !sound.emoteSoundMuted;
                  sound.emoteSoundMuted = next;
                  sound.moveSoundMuted = next;
                });
              },
              padding: const EdgeInsets.all(6),
              borderRadius: BorderRadius.circular(999),
              color: sound.emoteSoundMuted ? nova.bgTertiary : nova.accentSoft,
              child: Icon(
                sound.emoteSoundMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                size: 18,
                color: sound.emoteSoundMuted ? nova.textSecondary : nova.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChessPlayerBar extends StatelessWidget {
  final String name;
  final String? avatar;
  final int? elo;
  final Side color;
  final String? clockText;
  final bool active;
  final bool isWinner;
  final int? ratingDelta;
  final bool? online;
  final int? latency;
  final bool isGuest;
  final bool isBot;
  final bool isWaiting;
  final bool isThinking;
  final bool showPing;
  final bool lowTime;
  final List<CapturedPieceCount> captured;
  final VoidCallback? onEmoteTap;
  final bool emoteDisabled;
  final LayerLink? emoteButtonLink;

  const ChessPlayerBar({
    super.key,
    required this.name,
    this.avatar,
    this.elo,
    required this.color,
    this.clockText,
    required this.active,
    this.isWinner = false,
    this.ratingDelta,
    this.online,
    this.latency,
    this.isGuest = false,
    this.isBot = false,
    this.isWaiting = false,
    this.isThinking = false,
    this.showPing = true,
    this.lowTime = false,
    this.captured = const [],
    this.onEmoteTap,
    this.emoteDisabled = false,
    this.emoteButtonLink,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final danger = AppPalette.danger(context);
    final success = AppPalette.success(context);

    final clockBg = active ? (lowTime ? danger : nova.accent) : nova.bgTertiary;
    final clockFg = active ? Colors.white : nova.textPrimary;

    return AnimatedContainer(
      duration: MotionCurves.fast,
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active ? nova.accent : nova.borderPrimary,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          if (isBot)
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Image.asset('assets/images/stockfish.webp', width: 38, height: 38, fit: BoxFit.cover),
            )
          else if (isWaiting)
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: nova.bgTertiary,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.hourglass_top_rounded, color: nova.textSecondary, size: 19),
            )
          else if (isGuest)
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: nova.bgTertiary,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.person_outline_rounded, color: nova.textSecondary, size: 20),
            )
          else
            EncryptedAvatar(
              avatar: avatar,
              name: name,
              size: 38,
              online: online == true,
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
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: nova.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isWaiting)
                      ChessAnimatedEllipsis(
                        color: nova.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    const SizedBox(width: 5),
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color == Side.white ? const Color(0xFFF5F5F5) : const Color(0xFF222222),
                        border: Border.all(color: nova.borderPrimary, width: 1),
                      ),
                    ),
                    if (elo != null && !isGuest && !isBot) ...[
                      const SizedBox(width: 5),
                      Text(
                        '(${toPersianDigits(elo!)})',
                        style: TextStyle(color: nova.textSecondary, fontSize: 11.5),
                      ),
                    ],
                    if (isWinner) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: success.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'برنده',
                          style: TextStyle(color: success, fontSize: 10, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    if (ratingDelta != null && ratingDelta != 0) ...[
                      const SizedBox(width: 5),
                      Text(
                        '${ratingDelta! > 0 ? '+' : '−'}${toPersianDigits(ratingDelta!.abs())}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: ratingDelta! > 0 ? success : danger,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (showPing && !isBot) ...[
                      const SizedBox(width: 6),
                      ChessPingBars(online: online == true, latency: latency),
                    ],
                  ],
                ),
                if (captured.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  ChessCapturedRow(pieces: captured, color: color == Side.white ? Side.black : Side.white),
                ],
              ],
            ),
          ),
          if (onEmoteTap != null) ...[
            const SizedBox(width: 6),
            _wrapEmoteTarget(
              NovaTapButton(
                onPressed: emoteDisabled ? null : onEmoteTap,
                padding: const EdgeInsets.all(7),
                color: nova.bgTertiary,
                borderRadius: BorderRadius.circular(999),
                child: Icon(
                  Icons.emoji_emotions_outlined,
                  size: 19,
                  color: emoteDisabled ? nova.textTertiary : nova.textSecondary,
                ),
              ),
            ),
          ],
          if (isThinking)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8, end: 6),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: nova.accent),
              ),
            ),
          if (clockText != null) ...[
            const SizedBox(width: 8),
            AnimatedContainer(
              duration: MotionCurves.fast,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: clockBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                clockText!,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: clockFg,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _wrapEmoteTarget(Widget child) {
    if (emoteButtonLink == null) return child;
    return CompositedTransformTarget(link: emoteButtonLink!, child: child);
  }
}

class ChessMoveHistoryBar extends StatefulWidget {
  final List<({String uci, String san})> moves;
  final int effectivePly;
  final bool interactive;
  final ValueChanged<int> onSelectPly;

  const ChessMoveHistoryBar({
    super.key,
    required this.moves,
    required this.effectivePly,
    required this.interactive,
    required this.onSelectPly,
  });

  @override
  State<ChessMoveHistoryBar> createState() => _ChessMoveHistoryBarState();
}

class _ChessMoveHistoryBarState extends State<ChessMoveHistoryBar> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _activeChipKey = GlobalKey();
  final GlobalKey _trackKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.moves.isNotEmpty) {
      _scrollToEnd(animate: false);
    }
  }

  @override
  void didUpdateWidget(covariant ChessMoveHistoryBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moves.length != widget.moves.length && widget.moves.isNotEmpty) {
      _scrollToEnd(animate: oldWidget.moves.isNotEmpty);
    } else if (oldWidget.effectivePly != widget.effectivePly) {
      _scrollToActivePly();
    }
  }

  void _scrollToEnd({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          target,
          duration: MotionCurves.fast,
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    });
  }

  void _scrollToActivePly() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      if (widget.effectivePly <= 0) {
        _scrollController.animateTo(
          0.0,
          duration: MotionCurves.fast,
          curve: Curves.easeOut,
        );
        return;
      }
      final chipBox = _activeChipKey.currentContext?.findRenderObject() as RenderBox?;
      final trackBox = _trackKey.currentContext?.findRenderObject() as RenderBox?;
      if (chipBox != null && trackBox != null && chipBox.attached && trackBox.attached) {
        final chipPos = chipBox.localToGlobal(Offset.zero, ancestor: trackBox);
        final chipCenter = chipPos.dx + chipBox.size.width * 0.5;
        final viewportCenter = trackBox.size.width * 0.5;
        final target = (_scrollController.offset + chipCenter - viewportCenter)
            .clamp(0.0, _scrollController.position.maxScrollExtent);
        _scrollController.animateTo(
          target,
          duration: MotionCurves.fast,
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.moves.isEmpty) return const SizedBox.shrink();
    final nova = AppPalette.of(context);
    final maxPly = widget.moves.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: nova.borderPrimary, width: 0.7),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            if (widget.interactive)
              NovaTapButton(
                onPressed: widget.effectivePly > 0 ? () => widget.onSelectPly(widget.effectivePly - 1) : null,
                padding: const EdgeInsets.all(6),
                borderRadius: BorderRadius.circular(999),
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 20,
                  color: widget.effectivePly > 0 ? nova.textPrimary : nova.textTertiary,
                ),
              ),
            Expanded(
              child: Stack(
                key: _trackKey,
                children: [
                  SingleChildScrollView(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        for (var i = 0; i < widget.moves.length; i += 2)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${(i ~/ 2) + 1}.',
                                  style: TextStyle(
                                    color: nova.textTertiary,
                                    fontSize: 12,
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                                const SizedBox(width: 2),
                                _moveChip(nova, widget.moves[i].san, i + 1),
                                if (i + 1 < widget.moves.length) ...[
                                  const SizedBox(width: 2),
                                  _moveChip(nova, widget.moves[i + 1].san, i + 2),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 20,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              nova.bgSecondary,
                              nova.bgSecondary.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: 20,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [
                              nova.bgSecondary,
                              nova.bgSecondary.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.interactive)
              NovaTapButton(
                onPressed: widget.effectivePly < maxPly ? () => widget.onSelectPly(widget.effectivePly + 1) : null,
                padding: const EdgeInsets.all(6),
                borderRadius: BorderRadius.circular(999),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: widget.effectivePly < maxPly ? nova.textPrimary : nova.textTertiary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _moveChip(NovaColors nova, String san, int ply) {
    final active = widget.effectivePly == ply;
    return NovaTapButton(
      key: active ? _activeChipKey : null,
      onPressed: widget.interactive ? () => widget.onSelectPly(ply) : null,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      borderRadius: BorderRadius.circular(999),
      color: active ? nova.accentSoft : Colors.transparent,
      child: Text(
        san,
        style: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: active ? nova.accent : nova.textPrimary,
        ),
      ),
    );
  }
}

void showChessShareChatSheet(
  BuildContext context, {
  required AppState state,
  required String gameId,
  required bool isShareFinished,
}) {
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
        height: 400,
        child: Column(
          children: [
            Text(
              isShareFinished ? 'اشتراک‌گذاری بازی در گفتگو' : 'ارسال دعوت به گفتگو',
              style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: candidates.isEmpty
                  ? Center(
                      child: Text('گفتگویی یافت نشد', style: TextStyle(color: nova.textSecondary)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: candidates.length,
                      itemBuilder: (cCtx, i) {
                        final chat = candidates[i];
                        return ListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          leading: EncryptedAvatar(
                            avatar: chat.otherUser.avatar,
                            name: chat.otherUser.name,
                            size: 40,
                            isGroup: chat.isGroup,
                          ),
                          title: Text(
                            chat.otherUser.name,
                            style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600),
                          ),
                          trailing: Icon(Icons.send_rounded, color: nova.accent, size: 19),
                          onTap: () async {
                            Navigator.of(ctx).pop();
                            final targetId = chat.isGroup ? chat.id : chat.otherUser.chatId;
                            try {
                              if (isShareFinished) {
                                await state.api.post(
                                  '/chess/games/${Uri.encodeComponent(gameId)}/share',
                                  body: {'targetChatId': targetId},
                                );
                              } else if (chat.isGroup) {
                                await state.api.post(
                                  '/chess/games/${Uri.encodeComponent(gameId)}/invite-group',
                                  body: {'targetChatId': targetId},
                                );
                              } else {
                                await state.api.post(
                                  '/chess/games/${Uri.encodeComponent(gameId)}/invite',
                                  body: {'targetChatId': targetId},
                                );
                              }
                            } catch (_) {}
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

Widget buildChessInfoBanner(
  BuildContext context, {
  required String text,
  IconData icon = Icons.info_outline_rounded,
  Color? color,
  Widget? trailing,
}) {
  final nova = AppPalette.of(context);
  final tint = color ?? nova.accent;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
    decoration: BoxDecoration(
      color: tint.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: tint.withValues(alpha: 0.3), width: 0.8),
    ),
    child: Row(
      children: [
        Icon(icon, size: 18, color: tint),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: nova.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

Future<void> pushChessSubpage(BuildContext context, AppState state, Widget page) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    novaPageRoute(
      visualEffects: state.visualEffects,
      builder: (_) => ScreenTransitionWrapper(child: page),
    ),
  );
}

class ChessAnimatedEllipsis extends StatefulWidget {
  final Color? color;
  final double fontSize;
  final FontWeight fontWeight;

  const ChessAnimatedEllipsis({
    super.key,
    this.color,
    this.fontSize = 15,
    this.fontWeight = FontWeight.w700,
  });

  @override
  State<ChessAnimatedEllipsis> createState() => _ChessAnimatedEllipsisState();
}

class _ChessAnimatedEllipsisState extends State<ChessAnimatedEllipsis>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _dotOpacity(int index, double ms) {
    final start = index * 150.0;
    final end = start + 300.0;
    if (ms < start) return 0.0;
    if (ms < end) return Curves.easeInOut.transform((ms - start) / 300.0);
    if (ms < 1000.0) return 1.0;
    if (ms < 1400.0) return 1.0 - Curves.easeInOut.transform((ms - 1000.0) / 400.0);
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? AppPalette.of(context).textPrimary;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final ms = _controller.value * 1700.0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            return Opacity(
              opacity: _dotOpacity(i, ms),
              child: Text(
                '.',
                style: TextStyle(
                  color: color,
                  fontSize: widget.fontSize,
                  fontWeight: widget.fontWeight,
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
