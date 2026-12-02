import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/emoji_text.dart';
import '../../widgets/encrypted_avatar.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/swipe_to_reply.dart';
import '../../widgets/telegram_icons.dart';
import 'chat_theme.dart';
import 'message_content_widgets.dart';
import 'telegram_bubble_shape.dart';

class MessageBubbleRow extends StatefulWidget {
  final ChatMessage message;
  final ChatThread chat;
  final AppState state;
  final BubbleGroupPosition groupPosition;
  final ChatBubblePalette palette;
  final bool isSelected;
  final bool selectionMode;
  final bool isHighlighted;
  final String? highlightQuoteText;
  final bool canSwipeReply;
  final VoidCallback onTapBubble;
  final VoidCallback onLongPressBubble;
  final VoidCallback onSwipeReply;
  final VoidCallback onToggleSelect;
  final ValueChanged<String> onJumpToMessage;
  final ValueChanged<String> onTapMention;
  final ValueChanged<String> onTapGroupInvite;
  final ValueChanged<String> onTapSender;
  final ValueChanged<ForwardedFrom> onTapForwardedFrom;
  final ValueChanged<String> onToggleReaction;
  final void Function(String gameId)? onOpenChessGame;

  const MessageBubbleRow({
    super.key,
    required this.message,
    required this.chat,
    required this.state,
    required this.groupPosition,
    required this.palette,
    required this.isSelected,
    required this.selectionMode,
    required this.isHighlighted,
    this.highlightQuoteText,
    required this.canSwipeReply,
    required this.onTapBubble,
    required this.onLongPressBubble,
    required this.onSwipeReply,
    required this.onToggleSelect,
    required this.onJumpToMessage,
    required this.onTapMention,
    required this.onTapGroupInvite,
    required this.onTapSender,
    required this.onTapForwardedFrom,
    required this.onToggleReaction,
    this.onOpenChessGame,
  });

  @override
  State<MessageBubbleRow> createState() => _MessageBubbleRowState();
}

class _MessageBubbleRowState extends State<MessageBubbleRow> {
  final _bubbleKey = GlobalKey();

  Rect? getBubbleRect() {
    final box = _bubbleKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final pos = box.localToGlobal(Offset.zero);
    return pos & box.size;
  }

  AppUser? _findGroupMember(String userId) {
    final members = widget.state.groupMembersByChat[widget.chat.id];
    if (members != null) {
      for (final m in members) {
        if (m.chatId == userId) return m;
      }
    }
    return null;
  }

  String _resolveSenderName(String senderId, String? fallbackName) {
    if (senderId == widget.state.currentUser?.chatId) {
      return widget.state.currentUser?.name ?? 'شما';
    }
    final member = _findGroupMember(senderId);
    if (member != null && member.name.isNotEmpty) return member.name;
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    if (!widget.chat.isGroup && senderId == widget.chat.otherUser.chatId) {
      return widget.chat.otherUser.name;
    }
    return 'کاربر';
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    if (msg.systemType != null && msg.systemType!.isNotEmpty) {
      return _buildSystemPill(msg);
    }

    final myId = widget.state.currentUser?.chatId ?? '';
    final isMe = !widget.chat.isOfficialChannel && msg.senderId == myId;
    final showGroupAvatarColumn = widget.chat.isGroup && !widget.chat.isOfficialChannel && !isMe;
    final showAvatar = showGroupAvatarColumn &&
        (widget.groupPosition == BubbleGroupPosition.single ||
            widget.groupPosition == BubbleGroupPosition.last);
    final showSenderName = showGroupAvatarColumn &&
        (widget.groupPosition == BubbleGroupPosition.single ||
            widget.groupPosition == BubbleGroupPosition.first);

    final emojiOnly = isEmojiOnlyMessage(msg);
    final isMediaOnly = msg.file != null &&
        (msg.file!.isImage || msg.file!.isVideo) &&
        msg.text.trim().isEmpty &&
        msg.replyTo == null &&
        msg.forwardedFrom == null &&
        msg.reactions.isEmpty;

    final maxW = (MediaQuery.sizeOf(context).width * (showGroupAvatarColumn ? 0.72 : 0.78))
        .clamp(200.0, 340.0);

    final member = showAvatar ? _findGroupMember(msg.senderId) : null;
    final senderName = _resolveSenderName(msg.senderId, msg.senderName);
    final topGap = (widget.groupPosition == BubbleGroupPosition.single ||
            widget.groupPosition == BubbleGroupPosition.first)
        ? 5.0
        : 2.0;

    final bubbleWidget = KeyedSubtree(
      key: _bubbleKey,
      child: emojiOnly
          ? _buildEmojiOnlyBubble(msg, isMe)
          : (isMediaOnly
              ? _buildMediaOnlyBubble(msg, isMe)
              : _buildStandardBubble(
                  context: context,
                  msg: msg,
                  isMe: isMe,
                  maxW: maxW,
                  showSenderName: showSenderName,
                  senderName: senderName,
                )),
    );

    final rowContent = AnimatedContainer(
      duration: MotionCurves.fast,
      color: widget.isSelected
          ? widget.palette.selectionOverlay
          : (widget.isHighlighted
              ? widget.palette.accent.withValues(alpha: 0.22)
              : Colors.transparent),
      padding: EdgeInsets.only(top: topGap, bottom: 1.5, left: 8, right: 8),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.selectionMode) ...[
              Padding(
                padding: const EdgeInsets.only(right: 10, left: 2),
                child: _SelectionCheckCircle(
                  selected: widget.isSelected,
                  green: widget.palette.selectionCheckGreen,
                  isDark: widget.palette.isDark,
                ),
              ),
            ],
            if (showGroupAvatarColumn) ...[
              SizedBox(
                width: 34,
                child: showAvatar
                    ? Align(
                        alignment: Alignment.bottomCenter,
                        child: GestureDetector(
                          onTap: () => widget.onTapSender(msg.senderId),
                          child: EncryptedAvatar(
                            avatar: member?.avatar,
                            name: senderName,
                            size: 32,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Align(
                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
                  child: bubbleWidget,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return widget.selectionMode
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onToggleSelect,
            child: rowContent,
          )
        : SwipeToReply(
            enabled: widget.canSwipeReply,
            onReply: widget.onSwipeReply,
            child: rowContent,
          );
  }

  Widget _buildSystemPill(ChatMessage msg) {
    final name = _resolveSenderName(msg.senderId, msg.senderName);
    final label = switch (msg.systemType) {
      'member_joined' => '$name به گروه پیوست.',
      'member_left' => '$name گروه را ترک کرد.',
      'member_removed' => '$name از گروه حذف شد.',
      _ => msg.text,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 20),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: widget.palette.servicePillBg,
            borderRadius: BorderRadius.circular(11),
          ),
          child: EmojiText(
            label,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmojiOnlyBubble(ChatMessage msg, bool isMe) {
    final count = countEmojiGraphemes(msg.text.trim().replaceAll(RegExp(r'\s+'), ''));
    final size = switch (count) {
      1 => 48.0,
      2 => 40.0,
      3 => 34.0,
      _ => 28.0,
    };

    return GestureDetector(
      onTap: widget.onTapBubble,
      onLongPress: widget.onLongPressBubble,
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: EmojiText(
              msg.text.trim(),
              emojiSize: size * 1.15,
              style: TextStyle(fontSize: size, height: 1.15),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: widget.palette.mediaTimePillBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: _MetaFooter(
              msg: msg,
              chat: widget.chat,
              isMe: isMe,
              textColor: Colors.white,
              checkColor: Colors.white,
              clockColor: Colors.white,
            ),
          ),
          if (msg.reactions.isNotEmpty) ...[
            const SizedBox(height: 4),
            _ReactionPillsRow(
              msg: msg,
              chat: widget.chat,
              isMe: isMe,
              state: widget.state,
              palette: widget.palette,
              onToggleReaction: widget.onToggleReaction,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMediaOnlyBubble(ChatMessage msg, bool isMe) {
    final mediaBorderRadius = buildTelegramMediaBorderRadius(
      isMe: isMe,
      position: widget.groupPosition,
      radius: widget.state.messageBubbleRadius,
    );
    final metaFooter = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: widget.palette.mediaTimePillBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: _MetaFooter(
        msg: msg,
        chat: widget.chat,
        isMe: isMe,
        textColor: Colors.white,
        checkColor: Colors.white,
        clockColor: Colors.white,
      ),
    );

    return Padding(
      padding: EdgeInsets.only(
        left: isMe ? 0.0 : 6.0,
        right: isMe ? 6.0 : 0.0,
      ),
      child: GestureDetector(
        onLongPress: widget.selectionMode ? null : widget.onLongPressBubble,
        onTap: widget.selectionMode ? widget.onToggleSelect : widget.onTapBubble,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: mediaBorderRadius,
            boxShadow: [
              BoxShadow(
                color: widget.palette.bubbleShadow,
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: TelegramMediaAttachmentWidget(
            message: msg,
            chatId: widget.chat.id,
            isMe: isMe,
            state: widget.state,
            palette: widget.palette,
            borderRadius: mediaBorderRadius,
            mediaOverlayMeta: metaFooter,
          ),
        ),
      ),
    );
  }

  Widget _buildStandardBubble({
    required BuildContext context,
    required ChatMessage msg,
    required bool isMe,
    required double maxW,
    required bool showSenderName,
    required String senderName,
  }) {
    final bgColor = isMe ? widget.palette.outBubble : widget.palette.inBubble;
    final outGradient = isMe
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [widget.palette.outBubbleTop, widget.palette.outBubbleBottom],
          )
        : null;
    final textColor = isMe ? widget.palette.outText : widget.palette.inText;
    final metaColor = isMe ? widget.palette.outTime : widget.palette.inTime;
    final linkColor = isMe && widget.palette.isDark
        ? const Color(0xFFFFFFFF)
        : widget.palette.accent;

    final hasText = msg.text.trim().isNotEmpty;
    final hasReactions = msg.reactions.isNotEmpty;
    final metaFooter = _MetaFooter(
      msg: msg,
      chat: widget.chat,
      isMe: isMe,
      textColor: metaColor,
      checkColor: isMe ? widget.palette.outCheck : metaColor,
      clockColor: isMe ? widget.palette.outClock : metaColor,
    );

    final canInlineMetaWithText = hasText &&
        !hasReactions &&
        msg.ticTacToe == null &&
        msg.chessInvite == null &&
        !hasMarkdownSyntax(msg.text);

    return TelegramBubble(
      isMe: isMe,
      position: widget.groupPosition,
      radius: widget.state.messageBubbleRadius,
      hasTail: true,
      color: bgColor,
      gradient: outGradient,
      shadowColor: widget.palette.bubbleShadow,
      onTap: widget.selectionMode ? widget.onToggleSelect : widget.onTapBubble,
      onLongPress: widget.selectionMode ? null : widget.onLongPressBubble,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 6, 11, 6),
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showSenderName)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: GestureDetector(
                    onTap: () => widget.onTapSender(msg.senderId),
                    child: EmojiText(
                      senderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: isLtrText(senderName) ? TextDirection.ltr : TextDirection.rtl,
                      style: TextStyle(
                        color: AppPalette.senderColor(context, msg.senderId),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (msg.forwardedFrom != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: GestureDetector(
                    onTap: () => widget.onTapForwardedFrom(msg.forwardedFrom!),
                    child: EmojiText(
                      'فوروارد شده از: ${msg.forwardedFrom!.displayName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        color: linkColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              if (msg.replyTo != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _TelegramReplyQuoteBox(
                    reply: msg.replyTo!,
                    senderName: _resolveSenderName(msg.replyTo!.senderId, msg.replyTo!.senderName),
                    isMe: isMe,
                    palette: widget.palette,
                    onTap: () => widget.onJumpToMessage(msg.replyTo!.id),
                  ),
                ),
              if (msg.file != null)
                TelegramMediaAttachmentWidget(
                  message: msg,
                  chatId: widget.chat.id,
                  isMe: isMe,
                  state: widget.state,
                  palette: widget.palette,
                ),
              if (msg.ticTacToe != null) ...[
                if (msg.file != null) const SizedBox(height: 6),
                TelegramTicTacToeCard(
                  message: msg,
                  chatId: widget.chat.id,
                  isMe: isMe,
                  state: widget.state,
                  palette: widget.palette,
                ),
              ],
              if (msg.chessInvite != null) ...[
                if (msg.file != null) const SizedBox(height: 6),
                TelegramChessInviteCard(
                  invite: msg.chessInvite!,
                  isMe: isMe,
                  state: widget.state,
                  palette: widget.palette,
                  onOpenChessGame: widget.onOpenChessGame,
                ),
              ],
              if (msg.reasoningContent != null || msg.searchSources.isNotEmpty) ...[
                const SizedBox(height: 4),
                TelegramAiForwardedSection(
                  message: msg,
                  isMe: isMe,
                  palette: widget.palette,
                ),
              ],
              if (hasText && msg.ticTacToe == null) ...[
                if (msg.file != null) const SizedBox(height: 5),
                if (canInlineMetaWithText)
                  _InlineTextWithMeta(
                    text: msg.text,
                    fontSize: widget.state.messageFontSize,
                    contentMaxWidth: (maxW - 28.0).clamp(120.0, 310.0),
                    richText: ChatRichText(
                      text: msg.text,
                      fontSize: widget.state.messageFontSize,
                      textColor: textColor,
                      linkColor: linkColor,
                      quoteHighlightBg: widget.palette.quoteHighlightBg,
                      highlightQuoteText: widget.highlightQuoteText,
                      isDark: widget.palette.isDark,
                      onTapMention: widget.onTapMention,
                      onTapGroupInvite: widget.onTapGroupInvite,
                    ),
                    metaFooter: metaFooter,
                    metaEstimatedWidth: _estimateMetaWidth(msg, widget.chat, isMe),
                  )
                else
                  ChatRichText(
                    text: msg.text,
                    fontSize: widget.state.messageFontSize,
                    textColor: textColor,
                    linkColor: linkColor,
                    quoteHighlightBg: widget.palette.quoteHighlightBg,
                    highlightQuoteText: widget.highlightQuoteText,
                    isDark: widget.palette.isDark,
                    onTapMention: widget.onTapMention,
                    onTapGroupInvite: widget.onTapGroupInvite,
                  ),
              ],
              if (hasReactions) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: _ReactionPillsRow(
                        msg: msg,
                        chat: widget.chat,
                        isMe: isMe,
                        state: widget.state,
                        palette: widget.palette,
                        onToggleReaction: widget.onToggleReaction,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: metaFooter,
                    ),
                  ],
                ),
              ] else if (!canInlineMetaWithText) ...[
                const SizedBox(height: 2),
                Align(
                  alignment: Alignment.centerRight,
                  child: metaFooter,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  double _estimateMetaWidth(ChatMessage msg, ChatThread chat, bool isMe) {
    var w = 36.0;
    if (isMe && !chat.isOfficialChannel) w += 18.0;
    if (msg.edited) w += 52.0;
    if (chat.isOfficialChannel) w += 26.0;
    if (msg.aiModelName != null && msg.aiModelName!.isNotEmpty) w += 52.0;
    return w;
  }
}

class _InlineTextWithMeta extends StatelessWidget {
  final String text;
  final double fontSize;
  final double contentMaxWidth;
  final Widget richText;
  final Widget metaFooter;
  final double metaEstimatedWidth;

  const _InlineTextWithMeta({
    required this.text,
    required this.fontSize,
    required this.contentMaxWidth,
    required this.richText,
    required this.metaFooter,
    required this.metaEstimatedWidth,
  });

  @override
  Widget build(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: fontSize, height: 1.42),
      ),
      textDirection: isLtrText(text) ? TextDirection.ltr : TextDirection.rtl,
    )..layout(maxWidth: contentMaxWidth);

    final lines = painter.computeLineMetrics();
    if (lines.length <= 1 && !text.contains('\n')) {
      final textW = painter.width;
      if (textW + 8.0 + metaEstimatedWidth <= contentMaxWidth) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(child: richText),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 1),
              child: metaFooter,
            ),
          ],
        );
      }
    }

    if (lines.isNotEmpty) {
      final lastLineW = lines.last.width;
      if (lastLineW + 10.0 + metaEstimatedWidth <= contentMaxWidth) {
        return Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 1),
              child: richText,
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: metaFooter,
            ),
          ],
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        richText,
        const SizedBox(height: 2),
        metaFooter,
      ],
    );
  }
}

class _TelegramReplyQuoteBox extends StatelessWidget {
  final MessageReply reply;
  final String senderName;
  final bool isMe;
  final ChatBubblePalette palette;
  final VoidCallback onTap;

  const _TelegramReplyQuoteBox({
    required this.reply,
    required this.senderName,
    required this.isMe,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final barColor = isMe ? palette.outReplyBar : palette.inReplyBar;
    final bgColor = isMe ? palette.outReplyBg : palette.inReplyBg;
    final textColor = isMe ? palette.outText : palette.inText;
    final preview = reply.text.trim().isNotEmpty ? reply.text.trim() : 'پیام';

    return NovaTapButton(
      onPressed: onTap,
      minScale: 0.98,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border(
            left: BorderSide(color: barColor, width: 3),
          ),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (reply.isQuote) ...[
                    TgQuoteIcon(size: 12, color: barColor),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: EmojiText(
                      senderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: barColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              EmojiText(
                preview,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: isLtrText(preview) ? TextDirection.ltr : TextDirection.rtl,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.88),
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaFooter extends StatelessWidget {
  final ChatMessage msg;
  final ChatThread chat;
  final bool isMe;
  final Color textColor;
  final Color checkColor;
  final Color clockColor;

  const _MetaFooter({
    required this.msg,
    required this.chat,
    required this.isMe,
    required this.textColor,
    required this.checkColor,
    required this.clockColor,
  });

  @override
  Widget build(BuildContext context) {
    final isSending = msg.deliveryStatus == 'sending' || msg.uploadPhase != null;
    final showViews = chat.isOfficialChannel;
    final viewCount = math.max(1, msg.seenCount);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (msg.aiModelName != null && msg.aiModelName!.isNotEmpty) ...[
          Text(
            msg.aiModelName!,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.85),
              fontSize: 10.5,
              fontFamily: 'Nunito',
            ),
          ),
          const SizedBox(width: 4),
        ],
        if (msg.edited) ...[
          Text(
            'ویرایش شده',
            style: TextStyle(
              color: textColor.withValues(alpha: 0.9),
              fontSize: 10.5,
            ),
          ),
          const SizedBox(width: 4),
        ],
        if (showViews) ...[
          TgEyeIcon(size: 13, color: textColor),
          const SizedBox(width: 3),
          Text(
            toPersianDigits(viewCount),
            style: TextStyle(
              color: textColor,
              fontSize: 11,
            ),
          ),
          const SizedBox(width: 5),
        ],
        Text(
          formatTimeHm(msg.timestamp),
          style: TextStyle(
            color: textColor,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (isMe && !showViews) ...[
          const SizedBox(width: 3),
          if (isSending)
            TgSendingClockIcon(size: 12, color: clockColor)
          else if (msg.seen || chat.isSavedMessages)
            TgDoubleCheckIcon(size: 15, color: checkColor)
          else
            TgSingleCheckIcon(size: 14, color: checkColor),
        ] else if (showViews && isSending) ...[
          const SizedBox(width: 3),
          TgSendingClockIcon(size: 12, color: clockColor),
        ],
      ],
    );
  }
}

class _ReactionPillsRow extends StatelessWidget {
  final ChatMessage msg;
  final ChatThread chat;
  final bool isMe;
  final AppState state;
  final ChatBubblePalette palette;
  final ValueChanged<String> onToggleReaction;

  const _ReactionPillsRow({
    required this.msg,
    required this.chat,
    required this.isMe,
    required this.state,
    required this.palette,
    required this.onToggleReaction,
  });

  AppUser? _findUser(String uid) {
    if (uid == state.currentUser?.chatId) return state.currentUser;
    if (!chat.isGroup && uid == chat.otherUser.chatId) return chat.otherUser;
    final members = state.groupMembersByChat[chat.id];
    if (members != null) {
      for (final m in members) {
        if (m.chatId == uid) return m;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final myId = state.currentUser?.chatId ?? '';
    final sorted = List<MessageReaction>.from(msg.reactions)
      ..sort((a, b) => b.count.compareTo(a.count));

    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final r in sorted)
          Builder(
            builder: (context) {
              final mine = myId.isNotEmpty && r.userIds.contains(myId);
              final bg = mine
                  ? (isMe ? palette.reactionSelectedOut : palette.reactionSelectedIn)
                  : (isMe ? palette.reactionUnselectedOut : palette.reactionUnselectedIn);
              final countColor = mine
                  ? (isMe && palette.isDark ? const Color(0xFF0F172A) : Colors.white)
                  : (isMe ? palette.outText : palette.inText);
              final showAvatars = !chat.isOfficialChannel &&
                  r.count <= 3 &&
                  r.userIds.isNotEmpty;

              return NovaTapButton(
                onPressed: () => onToggleReaction(r.emoji),
                color: bg,
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EmojiText(r.emoji, style: const TextStyle(fontSize: 16)),
                    const SizedBox(width: 4),
                    if (showAvatars)
                      SizedBox(
                        width: 20.0 + (math.min(3, r.userIds.length) - 1) * 12.0,
                        height: 20,
                        child: Stack(
                          children: [
                            for (var i = 0; i < math.min(3, r.userIds.length); i++)
                              Positioned(
                                left: i * 12.0,
                                child: EncryptedAvatar(
                                  avatar: _findUser(r.userIds[i])?.avatar,
                                  name: _findUser(r.userIds[i])?.name ?? 'کاربر',
                                  size: 20,
                                ),
                              ),
                          ],
                        ),
                      )
                    else
                      Text(
                        toPersianDigits(r.count),
                        style: TextStyle(
                          color: countColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class _SelectionCheckCircle extends StatelessWidget {
  final bool selected;
  final Color green;
  final bool isDark;

  const _SelectionCheckCircle({
    required this.selected,
    required this.green,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: MotionCurves.fast,
      width: 23,
      height: 23,
      decoration: BoxDecoration(
        color: selected ? green : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black38),
          width: 1.7,
        ),
      ),
      child: selected
          ? const Center(child: TgCheckIcon(size: 13, color: Colors.white))
          : null,
    );
  }
}
