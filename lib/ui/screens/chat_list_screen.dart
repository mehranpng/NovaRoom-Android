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

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.position.pixels;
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: [
                      EncryptedAvatar(
                        avatar: chat.otherUser.avatar,
                        name: chat.otherUser.name,
                        size: 38,
                        isGroup: chat.isGroup,
                        isSavedMessages: chat.isSavedMessages,
                        isOfficialChannel: chat.isOfficialChannel,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          chat.otherUser.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: nova.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: Icon(
                    isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                    color: nova.accent,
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
                    leading: Icon(
                      chat.muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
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
                    leading: Icon(
                      Icons.delete_outline_rounded,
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
          Text(
            'در حال نوشتن...',
            style: TextStyle(color: nova.accent, fontSize: 13.5, fontWeight: FontWeight.w500),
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
          Text(
            'در حال ارسال فایل...',
            style: TextStyle(color: nova.accent, fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
        ],
      );
    }

    final draft = state.chatDrafts[chat.id];
    if (draft != null && draft.trim().isNotEmpty) {
      return RichText(
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        text: TextSpan(
          style: TextStyle(fontFamily: 'Vazir', fontSize: 13.5, color: nova.textSecondary),
          children: [
            TextSpan(
              text: 'پیش‌نویس: ',
              style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600),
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
        style: TextStyle(color: nova.textTertiary, fontSize: 13.5),
      );
    }

    final isMe = state.currentUser != null && last.senderId == state.currentUser!.chatId;
    final mediaTag = switch (last.file) {
      final f? when f.isImage => '🖼️ تصویر',
      final f? when f.isVideo => '🎥 ویدیو',
      final f? when f.isAudio => '🎵 آهنگ',
      final f? when f.fileId.isNotEmpty => '📎 ${f.fileName}',
      _ => '',
    };

    final bodyText = last.text.trim().isNotEmpty
        ? last.text.replaceAll('\n', ' ').trim()
        : (last.chessInvite != null
            ? '♟️ دعوت به بازی شطرنج'
            : (last.ticTacToe != null ? '🎮 بازی دوز' : mediaTag));

    final spans = <TextSpan>[];
    if (isMe && !chat.isOfficialChannel) {
      spans.add(
        TextSpan(
          text: 'شما: ',
          style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600),
        ),
      );
    } else if (chat.isGroup && last.senderName != null && last.senderName!.isNotEmpty) {
      spans.add(
        TextSpan(
          text: '${last.senderName}: ',
          style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600),
        ),
      );
    }
    if (mediaTag.isNotEmpty && last.text.trim().isNotEmpty) {
      spans.add(TextSpan(text: '$mediaTag · '));
    }
    spans.add(TextSpan(text: bodyText));

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(fontFamily: 'Vazir', fontSize: 13.5, color: nova.textSecondary),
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
    final headerTopOffset = pad.top + (hasMusic ? 60.0 : 8.0);
    final q = _query.trim().toLowerCase();

    final visibleChats = state.chats.where((c) {
      if (q.isEmpty) return true;
      return c.otherUser.name.toLowerCase().contains(q) ||
          c.otherUser.username.toLowerCase().contains(q) ||
          (c.lastMessage?.text.toLowerCase().contains(q) ?? false);
    }).toList();

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: Stack(
        children: [
          if (!state.initialized && state.chats.isEmpty)
            const ChatListSkeleton()
          else if (visibleChats.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NovaLogoIcon(size: 58, color: nova.textTertiary.withValues(alpha: 0.45)),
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
            RefreshIndicator(
              color: nova.accent,
              edgeOffset: headerTopOffset + 56,
              onRefresh: () => state.loadChats(),
              child: ListView.separated(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: EdgeInsets.only(
                  top: headerTopOffset + 66,
                  bottom: 104 + pad.bottom,
                ),
                itemCount: visibleChats.length,
                separatorBuilder: (context, _) => Divider(
                  height: 0.7,
                  thickness: 0.7,
                  indent: 80,
                  color: nova.borderPrimary,
                ),
                itemBuilder: (context, index) {
                  final chat = visibleChats[index];
                  final isPinned = state.pinnedChatIds.contains(chat.id);
                  final last = chat.lastMessage;
                  final isMeLast = last != null &&
                      state.currentUser != null &&
                      last.senderId == state.currentUser!.chatId;
                  final status = last == null
                      ? ''
                      : (last.deliveryStatus == 'sending'
                          ? 'sending'
                          : (last.seen ? 'seen' : 'sent'));

                  return InkWell(
                    onTap: () => _openChat(chat.id),
                    onLongPress: () => _showChatContextSheet(chat),
                    splashColor: nova.accent.withValues(alpha: 0.08),
                    highlightColor: nova.accent.withValues(alpha: 0.04),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (chat.isOfficialChannel)
                                      Padding(
                                        padding: const EdgeInsetsDirectional.only(end: 4),
                                        child: Icon(Icons.campaign_rounded, size: 17, color: nova.accent),
                                      )
                                    else if (chat.isGroup)
                                      Padding(
                                        padding: const EdgeInsetsDirectional.only(end: 4),
                                        child: Icon(Icons.group_rounded, size: 17, color: nova.textSecondary),
                                      ),
                                    Flexible(
                                      child: Text(
                                        chat.otherUser.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: nova.textPrimary,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (chat.otherUser.verified) ...[
                                      const SizedBox(width: 4),
                                      const VerifiedBadge(size: 14),
                                    ],
                                    if (chat.muted) ...[
                                      const SizedBox(width: 4),
                                      Icon(Icons.volume_off_rounded, size: 15, color: nova.textTertiary),
                                    ],
                                    const Spacer(),
                                    if (isMeLast && !chat.isSavedMessages && !chat.isOfficialChannel) ...[
                                      TelegramCheckmark(
                                        status: status,
                                        color: status == 'seen' ? nova.accent : nova.textTertiary,
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    if (last != null)
                                      Text(
                                        formatChatListTime(last.timestamp),
                                        style: TextStyle(
                                          color: chat.unreadCount > 0 && !chat.muted
                                              ? nova.accent
                                              : nova.textTertiary,
                                          fontSize: 12,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Expanded(child: _buildSubtitle(chat, state, nova)),
                                    const SizedBox(width: 8),
                                    if (chat.unreadReactionIds.isNotEmpty)
                                      Container(
                                        width: 22,
                                        height: 22,
                                        margin: const EdgeInsetsDirectional.only(start: 4),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFE11D48),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 13),
                                      ),
                                    if (chat.unreadMentionIds.isNotEmpty)
                                      Container(
                                        width: 22,
                                        height: 22,
                                        margin: const EdgeInsetsDirectional.only(start: 4),
                                        decoration: BoxDecoration(
                                          color: nova.accent,
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: const Text(
                                          '@',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            fontFamily: 'Nunito',
                                          ),
                                        ),
                                      ),
                                    if (chat.unreadCount > 0)
                                      Container(
                                        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                                        margin: const EdgeInsetsDirectional.only(start: 4),
                                        padding: const EdgeInsets.symmetric(horizontal: 6),
                                        decoration: BoxDecoration(
                                          color: chat.muted
                                              ? (nova.isDark ? const Color(0xFF5A5A5E) : const Color(0xFFC4C9CC))
                                              : nova.accent,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          toPersianDigits(chat.unreadCount),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      )
                                    else if (isPinned)
                                      Icon(Icons.push_pin_rounded, size: 15, color: nova.textTertiary),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: headerTopOffset + 72,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.65, 1.0],
                    colors: [
                      nova.bgPrimary,
                      nova.bgPrimary.withValues(alpha: 0.72),
                      nova.bgPrimary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: headerTopOffset,
            left: 12,
            right: 12,
            child: GlassSurface(
              borderRadius: BorderRadius.circular(9999),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: nova.isDark ? 0.36 : 0.07),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
              child: SizedBox(
                height: 42,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: MotionCurves.standard,
                  child: _searchOpen
                      ? Row(
                          key: const ValueKey('search-bar'),
                          children: [
                            NovaTapButton(
                              onPressed: () {
                                setState(() {
                                  _searchOpen = false;
                                  _query = '';
                                  _searchCtrl.clear();
                                });
                              },
                              padding: const EdgeInsets.all(6),
                              borderRadius: BorderRadius.circular(999),
                              child: Icon(Icons.arrow_back_rounded, size: 20, color: nova.textPrimary),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: _searchCtrl,
                                focusNode: _searchFocus,
                                onChanged: (v) => setState(() => _query = v),
                                style: TextStyle(color: nova.textPrimary, fontSize: 14.5),
                                decoration: InputDecoration(
                                  hintText: 'جستجوی گفتگو...',
                                  hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                                ),
                              ),
                            ),
                            if (_query.isNotEmpty)
                              NovaTapButton(
                                onPressed: () {
                                  setState(() {
                                    _query = '';
                                    _searchCtrl.clear();
                                  });
                                },
                                padding: const EdgeInsets.all(6),
                                borderRadius: BorderRadius.circular(999),
                                child: Icon(Icons.close_rounded, size: 18, color: nova.textSecondary),
                              ),
                          ],
                        )
                      : Row(
                          key: const ValueKey('brand-bar'),
                          children: [
                            const SizedBox(width: 6),
                            NovaLogoIcon(size: 23, color: nova.textPrimary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    state.wsConnected ? 'NovaRoom' : 'در حال اتصال...',
                                    style: TextStyle(
                                      color: nova.textPrimary,
                                      fontSize: state.wsConnected ? 17.5 : 14.5,
                                      fontWeight: FontWeight.w800,
                                      fontFamily: state.wsConnected ? 'Nunito' : 'Vazir',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            NovaTapButton(
                              onPressed: _openSavedMessages,
                              padding: const EdgeInsets.all(8),
                              borderRadius: BorderRadius.circular(999),
                              child: Icon(Icons.bookmark_border_rounded, size: 21, color: nova.textPrimary),
                            ),
                            NovaTapButton(
                              onPressed: () {
                                setState(() => _searchOpen = true);
                                Future.delayed(const Duration(milliseconds: 60), () {
                                  if (mounted) _searchFocus.requestFocus();
                                });
                              },
                              padding: const EdgeInsets.all(8),
                              borderRadius: BorderRadius.circular(999),
                              child: Icon(Icons.search_rounded, size: 21, color: nova.textPrimary),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 84 + pad.bottom,
            left: 18,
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
                    child: NovaTapButton(
                      onPressed: _openNewChat,
                      haptic: true,
                      borderRadius: BorderRadius.circular(9999),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: nova.accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: nova.accent.withValues(alpha: 0.42),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.edit_rounded, color: Colors.white, size: 24),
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
