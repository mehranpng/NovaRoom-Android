import 'package:cupertino_ui/cupertino_ui.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/screen_transition.dart';
import 'new_chat_screen.dart';

class ChatListScreen extends StatefulWidget {
  final void Function(String chatId) onOpenChat;

  const ChatListScreen({
    super.key,
    required this.onOpenChat,
  });

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _filter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openNewChat() async {
    final res = await Navigator.of(context).push<String>(
      CupertinoPageRoute(builder: (_) => const NewChatScreen()),
    );
    if (res != null && res.isNotEmpty) {
      widget.onOpenChat(res);
    }
  }

  void _showChatActions(ChatThread chat) {
    final state = AppScope.read(context);
    final isPinned = state.pinnedChatIds.contains(chat.id);

    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(chat.otherUser.name),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              state.togglePinChat(chat.id);
            },
            child: Text(isPinned ? 'برداشتن پین' : 'پین کردن گفتگو'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              state.toggleMuteChat(chat.id);
            },
            child: Text(chat.muted ? 'فعال کردن اعلان' : 'بی‌صدا کردن گفتگو'),
          ),
          if (!chat.isSavedMessages && !chat.isOfficialChannel)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                _confirmDeleteChat(chat);
              },
              child: const Text('حذف گفتگو'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('انصراف'),
        ),
      ),
    );
  }

  void _confirmDeleteChat(ChatThread chat) {
    final state = AppScope.read(context);
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('حذف گفتگو'),
        content: Text('آیا مطمئن هستید که می‌خواهید گفتگوی ${chat.otherUser.name} را حذف کنید؟'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              state.deleteChat(chat.id);
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  String _previewText(ChatThread chat, dynamic state) {
    final typing = state.typingUsersByChat[chat.id] as Set<String>?;
    if (typing != null && typing.isNotEmpty) {
      return 'در حال نوشتن...';
    }
    final uploading = state.uploadingUsersByChat[chat.id] as Set<String>?;
    if (uploading != null && uploading.isNotEmpty) {
      return 'در حال ارسال فایل...';
    }
    final draft = state.chatDrafts[chat.id] as String?;
    if (draft != null && draft.trim().isNotEmpty) {
      return 'پیش‌نویس: ${draft.trim()}';
    }
    final last = chat.lastMessage;
    if (last == null) return 'هنوز پیامی ارسال نشده';
    if (last.file != null) {
      final prefix = last.file!.isImage
          ? '🖼 تصویر'
          : (last.file!.isVideo
              ? '🎬 ویدیو'
              : (last.file!.isAudio ? '🎵 صوت' : '📎 ${last.file!.fileName}'));
      return last.text.isNotEmpty ? '$prefix • ${last.text}' : prefix;
    }
    if (last.ticTacToe != null) return '⭕ بازی دوز';
    if (last.chessInvite != null) return '♟ دعوت بازی شطرنج';
    return last.text;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    final filtered = state.chats.where((c) {
      if (_filter == 'unread' && c.unreadCount <= 0) return false;
      if (_filter == 'groups' && !c.isGroup) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final nameMatch = c.otherUser.name.toLowerCase().contains(q);
        final userMatch = c.otherUser.username.toLowerCase().contains(q);
        final textMatch = (c.lastMessage?.text ?? '').toLowerCase().contains(q);
        if (!nameMatch && !userMatch && !textMatch) return false;
      }
      return true;
    }).toList();

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        middle: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('نواروم', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: state.wsConnected ? const Color(0xFF34C759) : const Color(0xFFFF9500),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
        trailing: IosTapButton(
          onPressed: _openNewChat,
          padding: const EdgeInsets.all(6),
          child: Icon(CupertinoIcons.square_pencil, size: 22, color: accent),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          child: CustomScrollView(
            slivers: [
              CupertinoSliverRefreshControl(
                onRefresh: () => state.loadChats(),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Column(
                    children: [
                      CupertinoSearchTextField(
                        controller: _searchCtrl,
                        placeholder: 'جستجو در گفتگوها...',
                        onChanged: (v) => setState(() => _query = v.trim()),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _filterPill(context, 'all', 'همه', accent),
                          const SizedBox(width: 8),
                          _filterPill(context, 'unread', 'خوانده‌نشده', accent),
                          const SizedBox(width: 8),
                          _filterPill(context, 'groups', 'گروه‌ها', accent),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 80),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.chat_bubble_2,
                            size: 52,
                            color: AppPalette.textTertiary(context),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'گفتگویی یافت نشد',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppPalette.textSecondary(context),
                            ),
                          ),
                          const SizedBox(height: 14),
                          IosTapButton(
                            onPressed: _openNewChat,
                            backgroundColor: accent,
                            borderRadius: BorderRadius.circular(14),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            child: const Text(
                              'شروع گفتگوی جدید',
                              style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (ctx, idx) {
                      final chat = filtered[idx];
                      final isPinned = state.pinnedChatIds.contains(chat.id);
                      final isTyping = (state.typingUsersByChat[chat.id]?.isNotEmpty ?? false) ||
                          (state.uploadingUsersByChat[chat.id]?.isNotEmpty ?? false);
                      final preview = _previewText(chat, state);
                      final lastTs = chat.lastMessage?.timestamp ?? chat.updatedAt;
                      final timeText = lastTs > 0 ? formatTimeHm(lastTs) : '';
                      final isChamp = state.chessChampion?.chatId == chat.otherUser.chatId;

                      return IosTapButton(
                        onPressed: () => widget.onOpenChat(chat.id),
                        onLongPress: () => _showChatActions(chat),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        backgroundColor: AppPalette.bgSecondary(ctx),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppPalette.border(ctx), width: 0.4),
                        child: Row(
                          children: [
                            EncryptedAvatar(
                              avatar: chat.otherUser.avatar,
                              name: chat.otherUser.name,
                              size: 52,
                              online: chat.otherUser.online && !chat.otherUser.hideOnlineStatus,
                              showOnlineDot: !chat.isGroup && !chat.isSavedMessages && !chat.isOfficialChannel,
                              isGroup: chat.isGroup,
                              isSavedMessages: chat.isSavedMessages,
                              isOfficialChannel: chat.isOfficialChannel,
                              isChessChampion: isChamp,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                chat.isSavedMessages ? 'پیام‌های ذخیره شده' : chat.otherUser.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppPalette.textPrimary(ctx),
                                                ),
                                              ),
                                            ),
                                            if (chat.otherUser.verified) ...[
                                              const SizedBox(width: 4),
                                              const VerifiedBadgeIcon(size: 15),
                                            ],
                                            if (chat.muted) ...[
                                              const SizedBox(width: 4),
                                              Icon(
                                                CupertinoIcons.speaker_slash_fill,
                                                size: 13,
                                                color: AppPalette.textTertiary(ctx),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (timeText.isNotEmpty)
                                        Text(
                                          timeText,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: chat.unreadCount > 0
                                                ? accent
                                                : AppPalette.textTertiary(ctx),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          preview,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: isTyping ? accent : AppPalette.textSecondary(ctx),
                                            fontWeight: isTyping ? FontWeight.w500 : FontWeight.w400,
                                          ),
                                        ),
                                      ),
                                      if (isPinned) ...[
                                        const SizedBox(width: 6),
                                        Icon(CupertinoIcons.pin_fill, size: 13, color: AppPalette.textTertiary(ctx)),
                                      ],
                                      if (chat.unreadMentionIds.isNotEmpty) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: accent,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: const Text(
                                            '@',
                                            style: TextStyle(
                                              color: CupertinoColors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (chat.unreadReactionIds.isNotEmpty) ...[
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFF375F),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: const Text(
                                            '♥',
                                            style: TextStyle(color: CupertinoColors.white, fontSize: 11),
                                          ),
                                        ),
                                      ],
                                      if (chat.unreadCount > 0) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          constraints: const BoxConstraints(minWidth: 22),
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: chat.muted ? AppPalette.textTertiary(ctx) : accent,
                                            borderRadius: BorderRadius.circular(11),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            toPersianDigits(chat.unreadCount),
                                            style: const TextStyle(
                                              color: CupertinoColors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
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

  Widget _filterPill(BuildContext context, String id, String label, Color accent) {
    final active = _filter == id;
    return IosTapButton(
      onPressed: () => setState(() => _filter = id),
      backgroundColor: active ? accent : AppPalette.bgSecondary(context),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: active ? accent : AppPalette.border(context),
        width: 0.6,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          color: active ? CupertinoColors.white : AppPalette.textSecondary(context),
        ),
      ),
    );
  }
}
