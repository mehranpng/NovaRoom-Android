import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/emoji_text.dart';
import '../../widgets/encrypted_avatar.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/telegram_icons.dart';
import 'chat_theme.dart';

enum MessageMenuAction {
  seenBy,
  reactions,
  reply,
  quoteReply,
  pin,
  unpin,
  forward,
  select,
  edit,
  copy,
  download,
  delete,
}

Future<bool> showTelegramConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final nova = AppPalette.of(context);
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: nova.bgSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          title,
          style: TextStyle(
            color: nova.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          message,
          style: TextStyle(
            color: nova.textSecondary,
            fontSize: 14,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'انصراف',
              style: TextStyle(color: nova.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              confirmLabel,
              style: TextStyle(
                color: destructive ? AppPalette.danger(context) : nova.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  return res == true;
}

class _MenuItemDef {
  final MessageMenuAction action;
  final String label;
  final Widget icon;

  const _MenuItemDef({
    required this.action,
    required this.label,
    required this.icon,
  });
}

Future<({MessageMenuAction? action, String? reactionEmoji})> showTelegramMessageMenu({
  required BuildContext context,
  required ChatMessage message,
  required ChatThread chat,
  required AppState state,
  required Rect? anchorRect,
  required bool canManageGroup,
  required bool isOfficialAdmin,
  required bool isFileCached,
}) async {
  final nova = AppPalette.of(context);
  final palette = ChatBubblePalette.fromNova(nova);
  final myId = state.currentUser?.chatId ?? '';
  final isMe = message.senderId == myId;
  final isGame = message.ticTacToe != null || message.chessInvite != null;
  final canWrite = !chat.isOfficialChannel || isOfficialAdmin;
  final isPinned = chat.pinnedMessage?.id == message.id;

  final canDelete = isMe ||
      (chat.isGroup && !chat.isOfficialChannel && canManageGroup) ||
      (chat.isOfficialChannel && isOfficialAdmin);
  final canEdit = isMe &&
      message.forwardedFrom == null &&
      !isGame &&
      (message.systemType == null || message.systemType!.isEmpty) &&
      canWrite;
  final canCopy = !isGame && message.text.trim().isNotEmpty;
  final canForward = message.ticTacToe == null &&
      (message.chessInvite == null || message.chessInvite!.shared);
  final canQuote = canWrite && message.text.trim().length > 1 && !isGame;
  final canPinOrUnpin = (!chat.isGroup && !chat.isOfficialChannel) ||
      chat.isSavedMessages ||
      (chat.isGroup && !chat.isOfficialChannel && (canManageGroup || isPinned)) ||
      (chat.isOfficialChannel && isOfficialAdmin);

  final items = <_MenuItemDef>[];
  if (isMe && chat.isGroup && !chat.isOfficialChannel) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.seenBy,
        label: 'بازدیدها',
        icon: TgEyeIcon(size: 20, color: nova.textPrimary),
      ),
    );
  }
  if (!isMe && chat.isGroup && !chat.isOfficialChannel && message.reactions.isNotEmpty) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.reactions,
        label: 'واکنش‌ها',
        icon: TgHeartIcon(size: 20, color: nova.textPrimary),
      ),
    );
  }
  if (canWrite) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.reply,
        label: 'پاسخ',
        icon: TgReplyIcon(size: 20, color: nova.textPrimary),
      ),
    );
  }
  if (canQuote) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.quoteReply,
        label: 'نقل‌قول و پاسخ',
        icon: TgQuoteIcon(size: 19, color: nova.textPrimary),
      ),
    );
  }
  if (canCopy) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.copy,
        label: 'کپی',
        icon: TgCopyIcon(size: 20, color: nova.textPrimary),
      ),
    );
  }
  if (canForward) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.forward,
        label: 'فوروارد',
        icon: TgForwardIcon(size: 20, color: nova.textPrimary),
      ),
    );
  }
  if (canPinOrUnpin) {
    items.add(
      _MenuItemDef(
        action: isPinned ? MessageMenuAction.unpin : MessageMenuAction.pin,
        label: isPinned ? 'برداشتن سنجاق' : 'سنجاق کردن',
        icon: TgAssetIcon(
          isPinned ? TgAssets.msgUnpin : TgAssets.msgPin,
          size: 20,
          color: nova.textPrimary,
        ),
      ),
    );
  }
  if (canEdit) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.edit,
        label: 'ویرایش',
        icon: TgProfileEditIcon(size: 20, color: nova.textPrimary),
      ),
    );
  }
  items.add(
    _MenuItemDef(
      action: MessageMenuAction.select,
      label: 'انتخاب',
      icon: TgSelectCircleIcon(size: 20, color: nova.textPrimary),
    ),
  );
  if (message.file != null && isFileCached) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.download,
        label: 'دانلود',
        icon: TgDownloadIcon(size: 20, color: nova.textPrimary),
      ),
    );
  }
  if (canDelete) {
    items.add(
      _MenuItemDef(
        action: MessageMenuAction.delete,
        label: 'حذف',
        icon: TgTrashGlyphIcon(size: 20, color: nova.textPrimary),
      ),
    );
  }

  String? myReaction;
  for (final r in message.reactions) {
    if (r.userIds.contains(myId)) {
      myReaction = r.emoji;
      break;
    }
  }

  final res = await showGeneralDialog<({MessageMenuAction? action, String? reactionEmoji})>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'dismiss',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, anim, _) {
      return _TelegramContextMenuOverlay(
        anim: anim,
        nova: nova,
        palette: palette,
        message: message,
        chat: chat,
        isMe: isMe,
        anchorRect: anchorRect,
        items: items,
        myReaction: myReaction,
      );
    },
  );

  return res ?? (action: null, reactionEmoji: null);
}

class _TelegramContextMenuOverlay extends StatefulWidget {
  final Animation<double> anim;
  final NovaColors nova;
  final ChatBubblePalette palette;
  final ChatMessage message;
  final ChatThread chat;
  final bool isMe;
  final Rect? anchorRect;
  final List<_MenuItemDef> items;
  final String? myReaction;

  const _TelegramContextMenuOverlay({
    required this.anim,
    required this.nova,
    required this.palette,
    required this.message,
    required this.chat,
    required this.isMe,
    required this.anchorRect,
    required this.items,
    required this.myReaction,
  });

  @override
  State<_TelegramContextMenuOverlay> createState() => _TelegramContextMenuOverlayState();
}

class _TelegramContextMenuOverlayState extends State<_TelegramContextMenuOverlay> {
  bool _reactionsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final menuWidth = 216.0;
    final statusHeaderH = widget.isMe ? 42.0 : 0.0;
    final menuHeight = (widget.items.length * 46.0 + statusHeaderH + 10.0)
        .clamp(120.0, size.height * 0.56);
    final targetY = widget.anchorRect?.top ?? (size.height * 0.38);
    final reactionBarTop = (targetY - 62.0).clamp(
      pad.top + 12.0,
      size.height - menuHeight - 104.0,
    );
    final menuTop = (reactionBarTop + 62.0).clamp(
      pad.top + 74.0,
      size.height - menuHeight - pad.bottom - 16.0,
    );
    final alignRight =
        widget.isMe || ((widget.anchorRect?.center.dx ?? size.width / 2) > size.width / 2);

    const quickEmojis = ['🤣', '👍', '😭', '😡', '😨', '❤️', '😍'];
    final displayedEmojis =
        _reactionsExpanded ? ChatBubblePalette.reactionEmojis : quickEmojis;

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: FadeTransition(
              opacity: widget.anim,
              child: Container(
                color: Colors.black.withValues(alpha: widget.nova.isDark ? 0.28 : 0.14),
              ),
            ),
          ),
        ),
        Positioned(
          top: reactionBarTop,
          left: 16,
          right: 16,
          child: Align(
            alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
            child: ScaleTransition(
              scale: CurvedAnimation(parent: widget.anim, curve: MotionCurves.easeOutQuint),
              alignment: alignRight ? Alignment.bottomRight : Alignment.bottomLeft,
              child: Material(
                color: Colors.transparent,
                child: Column(
                  crossAxisAlignment:
                      alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: MotionCurves.fast,
                      height: 48,
                      constraints: BoxConstraints(maxWidth: size.width - 32),
                      decoration: BoxDecoration(
                        color: widget.palette.menuBg,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x36000000),
                            blurRadius: 18,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final emoji in displayedEmojis)
                                    NovaTapButton(
                                      onPressed: () => Navigator.of(context)
                                          .pop((action: null, reactionEmoji: emoji)),
                                      color: emoji == widget.myReaction
                                          ? widget.nova.accent.withValues(alpha: 0.22)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(18),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 6),
                                      child: EmojiText(emoji, style: const TextStyle(fontSize: 23)),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 8, left: 2),
                            child: NovaTapButton(
                              onPressed: () =>
                                  setState(() => _reactionsExpanded = !_reactionsExpanded),
                              color: widget.nova.isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : Colors.black.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(15),
                              child: SizedBox(
                                width: 30,
                                height: 30,
                                child: Center(
                                  child: Icon(
                                    _reactionsExpanded
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 20,
                                    color: widget.nova.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(
                        left: alignRight ? 0 : 28,
                        right: alignRight ? 28 : 0,
                        top: 2,
                      ),
                      child: Column(
                        crossAxisAlignment: alignRight
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: widget.palette.menuBg,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Padding(
                            padding: EdgeInsets.only(
                              left: alignRight ? 0 : 6,
                              right: alignRight ? 6 : 0,
                            ),
                            child: Container(
                              width: 4.5,
                              height: 4.5,
                              decoration: BoxDecoration(
                                color: widget.palette.menuBg,
                                shape: BoxShape.circle,
                              ),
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
        Positioned(
          top: menuTop,
          left: alignRight ? null : 24,
          right: alignRight ? 24 : null,
          child: ScaleTransition(
            scale: CurvedAnimation(parent: widget.anim, curve: MotionCurves.easeOutQuint),
            alignment: alignRight ? Alignment.topRight : Alignment.topLeft,
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: menuWidth,
                constraints: BoxConstraints(maxHeight: size.height * 0.56),
                decoration: BoxDecoration(
                  color: widget.palette.menuBg,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.isMe) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            child: Row(
                              children: [
                                if (widget.message.deliveryStatus == 'sending')
                                  TgSendingClockIcon(
                                    size: 14,
                                    color: widget.nova.textSecondary,
                                  )
                                else if (widget.message.seen || widget.chat.isSavedMessages)
                                  TgDoubleCheckIcon(
                                    size: 16,
                                    color: widget.nova.textPrimary,
                                  )
                                else
                                  TgSingleCheckIcon(
                                    size: 15,
                                    color: widget.nova.textSecondary,
                                  ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '${formatChatDateLabel(widget.message.timestamp)} ساعت ${formatTimeHm(widget.message.timestamp)}',
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.left,
                                    style: TextStyle(
                                      color: widget.nova.textPrimary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            height: 6,
                            color: widget.palette.menuDivider,
                          ),
                        ],
                        for (final item in widget.items)
                          NovaTapButton(
                            onPressed: () => Navigator.of(context)
                                .pop((action: item.action, reactionEmoji: null)),
                            minScale: 0.98,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                            child: Row(
                              children: [
                                item.icon,
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    item.label,
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.left,
                                    style: TextStyle(
                                      color: widget.nova.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                    ),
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
        ),
      ],
    );
  }
}

Future<String?> showQuoteSelectionSheet(
  BuildContext context, {
  required String fullText,
}) async {
  final nova = AppPalette.of(context);
  var selectedText = fullText;

  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: nova.bgSecondary,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'بخش مورد نظر را برای نقل‌قول انتخاب کنید',
                      style: TextStyle(
                        color: nova.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 240),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: nova.bgTertiary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText.rich(
                          TextSpan(
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: 15,
                              height: 1.5,
                            ),
                            children: buildEmojiSpans(
                              fullText,
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 15,
                                height: 1.5,
                              ),
                            ),
                          ),
                          textDirection: isLtrText(fullText) ? TextDirection.ltr : TextDirection.rtl,
                          onSelectionChanged: (sel, _) {
                            if (sel.isValid && !sel.isCollapsed) {
                              final sub = fullText
                                  .substring(
                                    sel.start.clamp(0, fullText.length),
                                    sel.end.clamp(0, fullText.length),
                                  )
                                  .trim();
                              if (sub.isNotEmpty) {
                                setSheetState(() => selectedText = sub);
                              }
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('انصراف'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(selectedText),
                            child: const Text('نقل‌قول و پاسخ'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

Future<void> showSeenByAndReactionsSheet({
  required BuildContext context,
  required AppState state,
  required ChatThread chat,
  required ChatMessage message,
  required bool showSeenTab,
  required ValueChanged<AppUser> onTapUser,
}) async {
  final nova = AppPalette.of(context);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: nova.bgSecondary,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _SeenBySheetBody(
      state: state,
      chat: chat,
      message: message,
      showSeenTab: showSeenTab,
      onTapUser: (u) {
        Navigator.of(ctx).pop();
        onTapUser(u);
      },
    ),
  );
}

class _SeenBySheetBody extends StatefulWidget {
  final AppState state;
  final ChatThread chat;
  final ChatMessage message;
  final bool showSeenTab;
  final ValueChanged<AppUser> onTapUser;

  const _SeenBySheetBody({
    required this.state,
    required this.chat,
    required this.message,
    required this.showSeenTab,
    required this.onTapUser,
  });

  @override
  State<_SeenBySheetBody> createState() => _SeenBySheetBodyState();
}

class _SeenBySheetBodyState extends State<_SeenBySheetBody> {
  bool _loading = true;
  List<({AppUser user, String? reaction})> _entries = [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      if (widget.showSeenTab) {
        final res = await widget.state.api.get(
          '/chats/${Uri.encodeComponent(widget.chat.id)}/messages/${Uri.encodeComponent(widget.message.id)}/seen-by',
        );
        if (res is Map && res['users'] is List) {
          final parsed = <({AppUser user, String? reaction})>[];
          for (final item in res['users'] as List) {
            if (item is Map) {
              final map = Map<String, dynamic>.from(item);
              final user = AppUser.fromJson(map);
              final reaction = map['reaction']?.toString();
              parsed.add((user: user, reaction: reaction));
            }
          }
          if (mounted) {
            setState(() {
              _entries = parsed;
              _loading = false;
            });
          }
          return;
        }
      }
      final members = widget.state.groupMembersByChat[widget.chat.id] ?? const [];
      final parsed = <({AppUser user, String? reaction})>[];
      for (final r in widget.message.reactions) {
        for (final uid in r.userIds) {
          final user = members.firstWhere(
            (m) => m.chatId == uid,
            orElse: () => AppUser(chatId: uid, name: 'کاربر', username: uid),
          );
          parsed.add((user: user, reaction: r.emoji));
        }
      }
      if (mounted) {
        setState(() {
          _entries = parsed;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.65),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.showSeenTab ? 'بازدیدها و واکنش‌ها' : 'واکنش‌ها',
                style: TextStyle(
                  color: nova.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
                )
              else if (_entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'موردی ثبت نشده است',
                      style: TextStyle(color: nova.textSecondary, fontSize: 13.5),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _entries.length,
                    itemBuilder: (_, i) {
                      final entry = _entries[i];
                      return NovaTapButton(
                        onPressed: () => widget.onTapUser(entry.user),
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        child: Row(
                          children: [
                            EncryptedAvatar(
                              avatar: entry.user.avatar,
                              name: entry.user.name,
                              size: 38,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                entry.user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: nova.textPrimary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (entry.reaction != null && entry.reaction!.isNotEmpty)
                              EmojiText(entry.reaction!, style: const TextStyle(fontSize: 20)),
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
}

Future<String?> showForwardTargetSheet({
  required BuildContext context,
  required AppState state,
}) async {
  final nova = AppPalette.of(context);
  final isAdmin = state.currentUser?.adminLevel != null;
  final targets = state.chats.where((c) => !c.isOfficialChannel || isAdmin).toList()
    ..sort((a, b) {
      if (a.isSavedMessages && !b.isSavedMessages) return -1;
      if (!a.isSavedMessages && b.isSavedMessages) return 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
  var query = '';

  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: nova.bgPrimary,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = query.trim().isEmpty
              ? targets
              : targets.where((c) {
                  final name = c.isSavedMessages ? 'پیام‌های ذخیره شده' : c.otherUser.name;
                  return name.toLowerCase().contains(query.trim().toLowerCase());
                }).toList();

          return Directionality(
            textDirection: TextDirection.ltr,
            child: SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.92,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 10, 14, 6),
                      child: Row(
                        children: [
                          NovaTapButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            padding: const EdgeInsets.all(10),
                            borderRadius: BorderRadius.circular(999),
                            child: TgAssetIcon(
                              TgAssets.back,
                              size: 22,
                              color: nova.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'ارسال به...',
                              textDirection: TextDirection.rtl,
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                      child: TextField(
                        onChanged: (v) => setSheetState(() => query = v),
                        textDirection: TextDirection.rtl,
                        style: TextStyle(color: nova.textPrimary, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: 'جستجوی گفتگو...',
                          hintTextDirection: TextDirection.rtl,
                          prefixIcon: Padding(
                            padding: const EdgeInsets.all(12),
                            child: TgHeaderSearchIcon(size: 18, color: nova.textSecondary),
                          ),
                          filled: true,
                          fillColor: nova.bgTertiary,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final c = filtered[i];
                          final name = c.isSavedMessages ? 'پیام‌های ذخیره شده' : c.otherUser.name;
                          final sub = c.isSavedMessages
                              ? 'برای ذخیره اینجا ارسال کنید'
                              : (c.lastMessage?.text.trim().isNotEmpty == true
                                  ? c.lastMessage!.text.trim()
                                  : (c.lastMessage?.file?.fileName ?? ''));
                          final timeLabel = !c.isSavedMessages && c.lastMessage != null
                              ? formatChatListTime(c.lastMessage!.timestamp)
                              : '';

                          return NovaTapButton(
                            onPressed: () => Navigator.of(ctx).pop(c.id),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            child: Row(
                              children: [
                                if (c.isSavedMessages)
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: nova.accent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: TgSavedMessagesFilledIcon(
                                        size: 24,
                                        color: Colors.white,
                                      ),
                                    ),
                                  )
                                else
                                  EncryptedAvatar(
                                    avatar: c.otherUser.avatar,
                                    name: name,
                                    size: 48,
                                    isSavedMessages: c.isSavedMessages,
                                    isOfficialChannel: c.isOfficialChannel,
                                  ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: EmojiText(
                                              name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textDirection: isLtrText(name)
                                                  ? TextDirection.ltr
                                                  : TextDirection.rtl,
                                              textAlign: TextAlign.left,
                                              style: TextStyle(
                                                color: nova.textPrimary,
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          if (timeLabel.isNotEmpty) ...[
                                            const SizedBox(width: 8),
                                            Text(
                                              timeLabel,
                                              style: TextStyle(
                                                color: nova.textTertiary,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      if (sub.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        EmojiText(
                                          sub,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textDirection: isLtrText(sub)
                                              ? TextDirection.ltr
                                              : TextDirection.rtl,
                                          textAlign: TextAlign.left,
                                          style: TextStyle(
                                            color: nova.textSecondary,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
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
        },
      );
    },
  );
}

Future<String?> showGroupJoinSheet({
  required BuildContext context,
  required AppState state,
  required String inviteCode,
}) async {
  final nova = AppPalette.of(context);
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: nova.bgSecondary,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _GroupJoinSheetBody(
      state: state,
      inviteCode: inviteCode,
      nova: nova,
    ),
  );
}

class _GroupJoinSheetBody extends StatefulWidget {
  final AppState state;
  final String inviteCode;
  final NovaColors nova;

  const _GroupJoinSheetBody({
    required this.state,
    required this.inviteCode,
    required this.nova,
  });

  @override
  State<_GroupJoinSheetBody> createState() => _GroupJoinSheetBodyState();
}

class _GroupJoinSheetBodyState extends State<_GroupJoinSheetBody> {
  bool _loading = true;
  bool _joining = false;
  GroupPreview? _preview;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final res = await widget.state.api.get(
        '/groups/preview/${Uri.encodeComponent(widget.inviteCode)}',
      );
      if (res is Map) {
        if (mounted) {
          setState(() {
            _preview = GroupPreview.fromJson(Map<String, dynamic>.from(res));
            _loading = false;
          });
        }
        return;
      }
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _join() async {
    if (_joining) return;
    setState(() => _joining = true);
    try {
      final cid = await widget.state.joinGroup(widget.inviteCode);
      if (mounted) Navigator.of(context).pop(cid);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _joining = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final nova = widget.nova;
    final p = _preview;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: _loading
              ? const SizedBox(
                  height: 140,
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              : p == null
                  ? SizedBox(
                      height: 120,
                      child: Center(
                        child: Text(
                          _error ?? 'لینک دعوت نامعتبر است',
                          style: TextStyle(color: nova.textSecondary),
                        ),
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        EncryptedAvatar(avatar: p.avatar, name: p.name, size: 68),
                        const SizedBox(height: 12),
                        Text(
                          p.name,
                          style: TextStyle(
                            color: nova.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${toPersianDigits(p.totalMembers)} عضو • ${toPersianDigits(p.onlineMembers)} آنلاین',
                          style: TextStyle(color: nova.textSecondary, fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        if (p.isBanned)
                          Text(
                            'شما از این گروه مسدود شده‌اید',
                            style: TextStyle(
                              color: AppPalette.danger(context),
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else if (p.alreadyMember)
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () => Navigator.of(context).pop(p.chatId),
                              child: const Text('ورود به گروه'),
                            ),
                          )
                        else if (p.membershipClosed)
                          Text(
                            'عضویت در این گروه بسته است',
                            style: TextStyle(
                              color: nova.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _joining ? null : _join,
                              child: _joining
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('عضویت در گروه'),
                            ),
                          ),
                      ],
                    ),
        ),
      ),
    );
  }
}
