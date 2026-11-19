import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import '../widgets/shimmer_skeleton.dart';
import '../widgets/telegram_icons.dart';
import 'chat_room_screen.dart';
import 'new_chat_screen.dart';

class ChatListScreen extends StatefulWidget {
  final ValueChanged<bool>? onScrollCompactChanged;

  const ChatListScreen({
    super.key,
    this.onScrollCompactChanged,
  });

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _scrollController = ScrollController();
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  bool _searchOpen = false;
  bool _fabHidden = false;
  bool _isScrolled = false;
  double _lastScrollOffset = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  TextDirection _detectTextDirection(String text) {
    for (final rune in text.runes) {
      if ((rune >= 0x0590 && rune <= 0x08FF) ||
          (rune >= 0xFB50 && rune <= 0xFDFF) ||
          (rune >= 0xFE70 && rune <= 0xFEFF)) {
        return TextDirection.rtl;
      }
      if ((rune >= 0x0041 && rune <= 0x005A) ||
          (rune >= 0x0061 && rune <= 0x007A)) {
        return TextDirection.ltr;
      }
    }
    return TextDirection.rtl;
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.position.pixels;
    final scrolled = offset > 4;
    if (_isScrolled != scrolled) {
      setState(() => _isScrolled = scrolled);
    }
    final delta = offset - _lastScrollOffset;
    _lastScrollOffset = offset;

    if (offset <= 16 || _scrollController.position.userScrollDirection == ScrollDirection.forward) {
      if (delta < -8 || offset <= 16) {
        if (_fabHidden) setState(() => _fabHidden = false);
        widget.onScrollCompactChanged?.call(false);
      }
    } else if (delta > 8 && offset > 16) {
      if (!_fabHidden) setState(() => _fabHidden = true);
      widget.onScrollCompactChanged?.call(true);
    }
  }

  Future<void> _openChat(String chatId) async {
    final state = AppScope.read(context);
    await state.openChat(chatId);
    if (!mounted) return;
    await Navigator.of(context, rootNavigator: true).push(
      novaPageRoute(
        builder: (_) => ChatRoomScreen(chatId: chatId),
        visualEffects: state.visualEffects,
      ),
    );
    if (!mounted) return;
    state.closeActiveChat();
  }

  Future<void> _openSavedMessages() async {
    final state = AppScope.read(context);
    final existing = state.chats.where((c) => c.isSavedMessages).firstOrNull;
    if (existing != null) {
      await _openChat(existing.id);
      return;
    }
    final userId = state.currentUser?.chatId;
    if (userId != null && userId.isNotEmpty) {
      await _openChat('saved_messages_$userId');
    }
  }

  Future<void> _openNewChat() async {
    final state = AppScope.read(context);
    final chatId = await Navigator.of(context, rootNavigator: true).push<String>(
      novaPageRoute(
        builder: (_) => const NewChatScreen(),
        visualEffects: state.visualEffects,
      ),
    );
    if (chatId != null && chatId.isNotEmpty && mounted) {
      await _openChat(chatId);
    }
  }

  void _showChatContextSheet(ChatThread chat) {
    final state = AppScope.read(context);
    final nova = AppPalette.of(context);
    final isPinned = state.pinnedChatIds.contains(chat.id);
    final isOwner = state.currentUser != null && chat.otherUser.createdBy == state.currentUser!.chatId;
    final subLabel = chat.isOfficialChannel
        ? 'کانال رسمی'
        : (chat.isGroup
            ? 'گروه'
            : (chat.otherUser.username.isNotEmpty ? '@${chat.otherUser.username}' : ''));

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                    child: Row(
                      children: [
                        EncryptedAvatar(
                          avatar: chat.otherUser.avatar,
                          name: chat.otherUser.name,
                          size: 42,
                          isGroup: chat.isGroup,
                          isSavedMessages: chat.isSavedMessages,
                          isOfficialChannel: chat.isOfficialChannel,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                chat.otherUser.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textDirection: _detectTextDirection(chat.otherUser.name),
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: nova.textPrimary,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (subLabel.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  subLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: _detectTextDirection(subLabel),
                                  textAlign: TextAlign.left,
                                  style: TextStyle(
                                    color: nova.textSecondary,
                                    fontSize: 12.5,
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
                const Divider(),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: TgAssetIcon(
                    isPinned ? TgAssets.msgUnpin : TgAssets.msgPin,
                    size: 22,
                    color: nova.textPrimary,
                  ),
                  title: Text(isPinned ? 'برداشتن سنجاق' : 'سنجاق کردن'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    state.togglePinChat(chat.id);
                  },
                ),
                if (!chat.isSavedMessages)
                  ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    leading: TgAssetIcon(
                      chat.muted ? TgAssets.msgUnmute : TgAssets.msgMute,
                      size: 22,
                      color: nova.textPrimary,
                    ),
                    title: Text(chat.muted ? 'باصدا کردن' : 'بی‌صدا کردن'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      state.toggleMuteChat(chat.id);
                    },
                  ),
                if (!chat.isSavedMessages && !chat.isOfficialChannel)
                  ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    leading: TgAssetIcon(
                      TgAssets.msgDelete,
                      size: 22,
                      color: AppPalette.danger(context),
                    ),
                    title: Text(
                      chat.isGroup && !isOwner ? 'خروج از گروه' : (chat.isGroup ? 'حذف گروه' : 'حذف گفتگو'),
                      style: TextStyle(color: AppPalette.danger(context)),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _confirmDeleteChat(chat, isOwner: isOwner);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDeleteChat(ChatThread chat, {required bool isOwner}) {
    final state = AppScope.read(context);
    final actionLabel = chat.isGroup && !isOwner ? 'خروج' : 'حذف';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(chat.isGroup && !isOwner ? 'خروج از گروه' : 'حذف گفتگو'),
        content: Text(
          chat.isGroup && !isOwner
              ? 'آیا از خروج از گروه «${chat.otherUser.name}» مطمئن هستید؟'
              : 'آیا از حذف گفتگوی «${chat.otherUser.name}» مطمئن هستید؟ این کار قابل بازگشت نیست.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger(context)),
            onPressed: () {
              Navigator.of(ctx).pop();
              state.deleteChat(chat.id);
            },
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }

  Widget _buildSubtitle(ChatThread chat, AppState state, NovaColors nova) {
    final typing = state.typingUsersByChat[chat.id];
    if (typing != null && typing.isNotEmpty) {
      return Row(
        children: [
          PulseTypingDots(color: nova.accent, dotSize: 4),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'در حال نوشتن...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.left,
              style: TextStyle(
                color: nova.accent,
                fontSize: 14.2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    final uploading = state.uploadingUsersByChat[chat.id];
    if (uploading != null && uploading.isNotEmpty) {
      return Row(
        children: [
          PulseTypingDots(color: nova.accent, dotSize: 4),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'در حال ارسال فایل...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.left,
              style: TextStyle(
                color: nova.accent,
                fontSize: 14.2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    final draft = state.chatDrafts[chat.id];
    if (draft != null && draft.trim().isNotEmpty) {
      return RichText(
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.left,
        text: TextSpan(
          style: TextStyle(
            fontFamily: 'Vazir',
            fontSize: 14.2,
            color: nova.textSecondary,
            height: 1.3,
          ),
          children: [
            TextSpan(
              text: 'پیش‌نویس: ',
              style: TextStyle(
                color: AppPalette.danger(context),
                fontWeight: FontWeight.w500,
              ),
            ),
            TextSpan(text: draft.trim()),
          ],
        ),
      );
    }

    final last = chat.lastMessage;
    if (last == null) {
      return Text(
        chat.isGroup ? 'گروه جدید' : 'شروع گفتگو',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.left,
        style: TextStyle(
          color: nova.textTertiary,
          fontSize: 14.2,
          height: 1.3,
        ),
      );
    }

    final isMe = state.currentUser != null && last.senderId == state.currentUser!.chatId;
    final mediaTag = switch (last.file) {
      final f? when f.isImage => 'تصویر',
      final f? when f.isVideo => 'ویدیو',
      final f? when f.isAudio => 'موسیقی',
      final f? when f.fileId.isNotEmpty => f.fileName,
      _ => '',
    };

    final cleanText = last.text.replaceAll('\n', ' ').trim();
    final gameInvite = last.chessInvite != null
        ? 'دعوت به شطرنج'
        : (last.ticTacToe != null ? 'بازی دوز' : '');
    final isStandaloneSpecial =
        cleanText.isEmpty && (gameInvite.isNotEmpty || mediaTag.isNotEmpty);
    final bodyText = cleanText.isNotEmpty
        ? cleanText
        : (gameInvite.isNotEmpty ? gameInvite : mediaTag);

    final spans = <TextSpan>[];
    var hasPersianMeta = false;
    var prefixName = '';
    if (isMe && !chat.isOfficialChannel) {
      hasPersianMeta = true;
      spans.add(
        TextSpan(
          text: 'شما: ',
          style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w500),
        ),
      );
    } else if (chat.isGroup && last.senderName != null && last.senderName!.isNotEmpty) {
      prefixName = last.senderName!;
      spans.add(
        TextSpan(
          text: '${last.senderName}: ',
          style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w500),
        ),
      );
    }
    if (mediaTag.isNotEmpty && cleanText.isNotEmpty) {
      hasPersianMeta = true;
      spans.add(
        TextSpan(
          text: '$mediaTag · ',
          style: TextStyle(color: nova.accent, fontWeight: FontWeight.w400),
        ),
      );
    }
    if (gameInvite.isNotEmpty && cleanText.isEmpty) {
      hasPersianMeta = true;
    } else if (isStandaloneSpecial && last.file != null && (last.file!.isImage || last.file!.isVideo || last.file!.isAudio)) {
      hasPersianMeta = true;
    }
    spans.add(
      TextSpan(
        text: bodyText,
        style: isStandaloneSpecial
            ? TextStyle(color: nova.accent, fontWeight: FontWeight.w400)
            : null,
      ),
    );

    final effectiveDir = hasPersianMeta
        ? TextDirection.rtl
        : _detectTextDirection(prefixName.isNotEmpty ? '$prefixName $bodyText' : bodyText);

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textDirection: effectiveDir,
      textAlign: TextAlign.left,
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'Vazir',
          fontSize: 14.3,
          color: nova.textSecondary,
          height: 1.3,
        ),
        children: spans,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;
    final topBarPaddingTop = pad.top + (hasMusic ? 88.0 : 0.0);
    final topBarTotalHeight = topBarPaddingTop + 56.0;
    final q = _query.trim().toLowerCase();

    final visibleChats = state.chats.where((c) {
      if (q.isEmpty) return true;
      return c.otherUser.name.toLowerCase().contains(q) ||
          c.otherUser.username.toLowerCase().contains(q) ||
          (c.lastMessage?.text.toLowerCase().contains(q) ?? false);
    }).toList();

    final pinnedBg = nova.isDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.035), nova.bgPrimary)
        : const Color(0xFFF7F8FA);

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: Stack(
        children: [
          if (!state.initialized && state.chats.isEmpty)
            ChatListSkeleton(topPadding: topBarTotalHeight)
          else if (visibleChats.isEmpty)
            Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(32, topBarTotalHeight, 32, 32 + pad.bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (q.isNotEmpty)
                      TgHeaderSearchIcon(
                        size: 48,
                        color: nova.textTertiary.withValues(alpha: 0.45),
                      )
                    else
                      NovaLogoIcon(
                        size: 54,
                        color: nova.textTertiary.withValues(alpha: 0.45),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      q.isNotEmpty ? 'گفتگویی یافت نشد' : 'هنوز گفتگویی ندارید',
                      style: TextStyle(
                        color: nova.textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      q.isNotEmpty ? 'عبارت دیگری را جستجو کنید' : 'برای شروع روی دکمه گفتگوی جدید بزنید',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: nova.textSecondary, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
            )
          else
            Directionality(
              textDirection: TextDirection.ltr,
              child: RefreshIndicator(
                color: nova.accent,
                backgroundColor: nova.bgSecondary,
                edgeOffset: topBarTotalHeight,
                onRefresh: () => state.loadChats(),
                child: ListView.separated(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  padding: EdgeInsets.only(
                    top: topBarTotalHeight,
                    bottom: 100 + pad.bottom,
                  ),
                  itemCount: visibleChats.length,
                  separatorBuilder: (context, index) {
                    final isPinnedBoundary = state.pinnedChatIds.contains(visibleChats[index].id) &&
                        index + 1 < visibleChats.length &&
                        !state.pinnedChatIds.contains(visibleChats[index + 1].id);
                    return Divider(
                      height: 0.6,
                      thickness: 0.6,
                      indent: isPinnedBoundary ? 0 : 78,
                      endIndent: 0,
                      color: nova.borderPrimary,
                    );
                  },
                  itemBuilder: (context, index) {
                    final chat = visibleChats[index];
                    final isPinned = state.pinnedChatIds.contains(chat.id);
                    final rowBg = isPinned ? pinnedBg : nova.bgPrimary;
                    final last = chat.lastMessage;
                    final isMeLast = last != null &&
                        state.currentUser != null &&
                        last.senderId == state.currentUser!.chatId;
                    final status = last == null
                        ? ''
                        : (last.deliveryStatus == 'sending'
                            ? 'sending'
                            : (last.seen ? 'seen' : 'sent'));
                    final hasTrailingBadge = chat.unreadReactionIds.isNotEmpty ||
                        chat.unreadMentionIds.isNotEmpty ||
                        chat.unreadCount > 0 ||
                        isPinned;

                    return Material(
                      color: rowBg,
                      child: InkWell(
                        onTap: () => _openChat(chat.id),
                        onLongPress: () => _showChatContextSheet(chat),
                        splashColor: nova.accent.withValues(alpha: 0.08),
                        highlightColor: nova.textPrimary.withValues(alpha: 0.04),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
                          child: Row(
                            children: [
                              EncryptedAvatar(
                                avatar: chat.otherUser.avatar,
                                name: chat.otherUser.name,
                                size: 54,
                                online: chat.otherUser.online && !chat.isGroup && !chat.isSavedMessages,
                                showOnlineDot: !chat.isGroup && !chat.isSavedMessages && !chat.isOfficialChannel,
                                isGroup: chat.isGroup,
                                isSavedMessages: chat.isSavedMessages,
                                isOfficialChannel: chat.isOfficialChannel,
                                isChessChampion: chat.otherUser.isChessChampion,
                                onlineBorderColor: rowBg,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        if (chat.isOfficialChannel)
                                          Padding(
                                            padding: const EdgeInsets.only(right: 5),
                                            child: TgChannelBadgeIcon(
                                              size: 16,
                                              color: nova.textPrimary.withValues(alpha: 0.85),
                                            ),
                                          )
                                        else if (chat.isGroup)
                                          Padding(
                                            padding: const EdgeInsets.only(right: 5),
                                            child: TgGroupBadgeIcon(
                                              size: 16,
                                              color: nova.textPrimary.withValues(alpha: 0.78),
                                            ),
                                          ),
                                        Flexible(
                                          child: Text(
                                            chat.otherUser.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textDirection: _detectTextDirection(chat.otherUser.name),
                                            textAlign: TextAlign.left,
                                            style: TextStyle(
                                              color: nova.textPrimary,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              height: 1.25,
                                            ),
                                          ),
                                        ),
                                        if (chat.otherUser.verified) ...[
                                          const SizedBox(width: 4),
                                          const VerifiedBadge(size: 14.5),
                                        ],
                                        if (chat.muted) ...[
                                          const SizedBox(width: 5),
                                          TgAssetIcon(
                                            TgAssets.listMute,
                                            size: 13,
                                            color: nova.textTertiary,
                                          ),
                                        ],
                                        const Spacer(),
                                        const SizedBox(width: 8),
                                        if (isMeLast && !chat.isSavedMessages && !chat.isOfficialChannel) ...[
                                          TelegramCheckmark(
                                            status: status,
                                            color: status == 'sending'
                                                ? nova.textTertiary
                                                : (nova.isDark
                                                    ? const Color(0xFF62C056)
                                                    : const Color(0xFF46AA36)),
                                            size: 15,
                                          ),
                                          const SizedBox(width: 4),
                                        ],
                                        if (last != null)
                                          Text(
                                            formatChatListTime(last.timestamp),
                                            style: TextStyle(
                                              color: nova.textTertiary,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w400,
                                              height: 1.2,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3.5),
                                    Row(
                                      children: [
                                        Expanded(child: _buildSubtitle(chat, state, nova)),
                                        if (hasTrailingBadge) const SizedBox(width: 8),
                                        if (chat.unreadReactionIds.isNotEmpty)
                                          Container(
                                            width: 22,
                                            height: 22,
                                            margin: const EdgeInsets.only(left: 4),
                                            decoration: const BoxDecoration(
                                              color: Color(0xFFF1485B),
                                              shape: BoxShape.circle,
                                            ),
                                            alignment: Alignment.center,
                                            child: const TgChatlistReactionIcon(
                                              size: 13,
                                              color: Colors.white,
                                            ),
                                          ),
                                        if (chat.unreadMentionIds.isNotEmpty)
                                          Container(
                                            width: 22,
                                            height: 22,
                                            margin: const EdgeInsets.only(left: 4),
                                            decoration: BoxDecoration(
                                              color: nova.accent,
                                              shape: BoxShape.circle,
                                            ),
                                            alignment: Alignment.center,
                                            child: const TgChatlistMentionIcon(
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        if (chat.unreadCount > 0)
                                          Container(
                                            constraints: const BoxConstraints(minWidth: 23, minHeight: 23),
                                            margin: const EdgeInsets.only(left: 4),
                                            padding: const EdgeInsets.symmetric(horizontal: 6.5),
                                            decoration: BoxDecoration(
                                              color: chat.muted
                                                  ? (nova.isDark
                                                      ? const Color(0xFF4C525A)
                                                      : const Color(0xFFC5C9CC))
                                                  : nova.accent,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              toPersianDigits(chat.unreadCount),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          )
                                        else if (isPinned)
                                          TgAssetIcon(
                                            TgAssets.listPin,
                                            size: 20,
                                            color: nova.textTertiary,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.only(top: topBarPaddingTop),
              decoration: BoxDecoration(
                color: nova.isDark ? nova.bgSecondary : nova.bgPrimary,
                border: Border(
                  bottom: BorderSide(
                    color: (_isScrolled || _searchOpen) ? nova.borderPrimary : Colors.transparent,
                    width: 0.6,
                  ),
                ),
                boxShadow: (_isScrolled || _searchOpen)
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: nova.isDark ? 0.24 : 0.06),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: SizedBox(
                  height: 56,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    switchInCurve: MotionCurves.standard,
                    child: _searchOpen
                        ? Row(
                            key: const ValueKey('search-bar'),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: NovaTapButton(
                                  onPressed: () {
                                    setState(() {
                                      _searchOpen = false;
                                      _query = '';
                                      _searchCtrl.clear();
                                    });
                                  },
                                  padding: const EdgeInsets.all(10),
                                  borderRadius: BorderRadius.circular(999),
                                  child: TgAssetIcon(
                                    TgAssets.back,
                                    size: 22,
                                    color: nova.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: TextField(
                                  controller: _searchCtrl,
                                  focusNode: _searchFocus,
                                  onChanged: (v) => setState(() => _query = v),
                                  cursorColor: nova.accent,
                                  textDirection: _query.isEmpty
                                      ? TextDirection.rtl
                                      : _detectTextDirection(_query),
                                  textAlign: TextAlign.left,
                                  style: TextStyle(color: nova.textPrimary, fontSize: 16.5),
                                  decoration: InputDecoration(
                                    hintText: 'جستجو...',
                                    hintStyle: TextStyle(color: nova.textTertiary, fontSize: 16),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                                  ),
                                ),
                              ),
                              if (_query.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: NovaTapButton(
                                    onPressed: () {
                                      setState(() {
                                        _query = '';
                                        _searchCtrl.clear();
                                      });
                                    },
                                    padding: const EdgeInsets.all(10),
                                    borderRadius: BorderRadius.circular(999),
                                    child: TgCloseIcon(size: 20, color: nova.textSecondary),
                                  ),
                                ),
                            ],
                          )
                        : Row(
                            key: const ValueKey('brand-bar'),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(left: 16),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    NovaLogoIcon(size: 22, color: nova.accent),
                                    const SizedBox(width: 12),
                                    if (state.wsConnected)
                                      Text(
                                        'NovaRoom',
                                        style: TextStyle(
                                          color: nova.textPrimary,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'Nunito',
                                          letterSpacing: -0.2,
                                        ),
                                      )
                                    else
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 15,
                                            height: 15,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: nova.accent,
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Text(
                                            'در حال اتصال...',
                                            style: TextStyle(
                                              color: nova.textPrimary,
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    NovaTapButton(
                                      onPressed: _openSavedMessages,
                                      padding: const EdgeInsets.all(10),
                                      borderRadius: BorderRadius.circular(999),
                                      child: TgSavedMessagesIcon(
                                        size: 22,
                                        color: nova.textPrimary.withValues(alpha: 0.86),
                                      ),
                                    ),
                                    NovaTapButton(
                                      onPressed: () {
                                        setState(() => _searchOpen = true);
                                        Future.delayed(const Duration(milliseconds: 60), () {
                                          if (mounted) _searchFocus.requestFocus();
                                        });
                                      },
                                      padding: const EdgeInsets.all(10),
                                      borderRadius: BorderRadius.circular(999),
                                      child: TgHeaderSearchIcon(
                                        size: 22,
                                        color: nova.textPrimary.withValues(alpha: 0.86),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 84 + pad.bottom,
            right: 16,
            child: IgnorePointer(
              ignoring: _fabHidden,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 240),
                curve: MotionCurves.standard,
                offset: _fabHidden ? const Offset(0, 0.45) : Offset.zero,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 240),
                  curve: MotionCurves.standard,
                  scale: _fabHidden ? 0.65 : 1.0,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: _fabHidden ? 0.0 : 1.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: nova.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: nova.isDark ? 0.42 : 0.22),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: NovaTapButton(
                        onPressed: _openNewChat,
                        haptic: true,
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(9999),
                        child: const SizedBox(
                          width: 56,
                          height: 56,
                          child: Center(
                            child: TgFabComposeIcon(size: 28, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
