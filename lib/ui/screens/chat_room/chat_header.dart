import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/encrypted_avatar.dart';
import '../../widgets/nova_icons.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/screen_transition.dart';
import '../../widgets/telegram_icons.dart';

class ChatHeader extends StatefulWidget {
  final ChatThread chat;
  final AppState state;
  final ValueListenable<double> scrollProgressListenable;
  final int selectedCount;
  final bool canCopySelected;
  final bool canForwardSelected;
  final bool canDeleteSelected;
  final bool canManageGroup;
  final bool isBlocked;
  final bool blockedByOther;
  final double topInset;
  final VoidCallback onBack;
  final VoidCallback onOpenInfo;
  final VoidCallback onCancelSelection;
  final VoidCallback onCopySelected;
  final VoidCallback onForwardSelected;
  final VoidCallback onDeleteSelected;
  final Future<void> Function() onDeleteChat;
  final Future<void> Function() onLeaveGroup;
  final VoidCallback onJumpToPinned;
  final Future<void> Function() onUnpinMessage;

  const ChatHeader({
    super.key,
    required this.chat,
    required this.state,
    required this.scrollProgressListenable,
    required this.selectedCount,
    required this.canCopySelected,
    required this.canForwardSelected,
    required this.canDeleteSelected,
    required this.canManageGroup,
    required this.isBlocked,
    required this.blockedByOther,
    required this.topInset,
    required this.onBack,
    required this.onOpenInfo,
    required this.onCancelSelection,
    required this.onCopySelected,
    required this.onForwardSelected,
    required this.onDeleteSelected,
    required this.onDeleteChat,
    required this.onLeaveGroup,
    required this.onJumpToPinned,
    required this.onUnpinMessage,
  });

  @override
  State<ChatHeader> createState() => _ChatHeaderState();
}

class _ChatHeaderState extends State<ChatHeader> {
  final _menuKey = GlobalKey();

  String _resolveUserName(String userId) {
    final members = widget.state.groupMembersByChat[widget.chat.id];
    if (members != null) {
      for (final m in members) {
        if (m.chatId == userId) return m.name;
      }
    }
    return 'کاربر';
  }

  ({String text, bool isAccent, bool showDots}) _buildSubtitle() {
    final chat = widget.chat;
    final state = widget.state;

    if (chat.isSavedMessages) {
      return (text: '', isAccent: false, showDots: false);
    }

    if (chat.isOfficialChannel) {
      final stats = state.chatStatsByChat[chat.id];
      final total = stats?.total ?? chat.participantIds.length;
      if (total > 0) {
        return (text: '${toPersianDigits(total)} عضو', isAccent: false, showDots: false);
      }
      return (text: 'کانال رسمی', isAccent: false, showDots: false);
    }

    final typingUsers = state.typingUsersByChat[chat.id] ?? const <String>{};
    final uploadingUsers = state.uploadingUsersByChat[chat.id] ?? const <String>{};
    final hidePresence = !chat.isGroup && (widget.isBlocked || widget.blockedByOther);

    if (!hidePresence && typingUsers.isNotEmpty) {
      if (!chat.isGroup) {
        return (text: 'درحال تایپ', isAccent: true, showDots: true);
      }
      if (typingUsers.length == 1) {
        final name = _resolveUserName(typingUsers.first);
        return (text: '$name درحال تایپ', isAccent: true, showDots: true);
      }
      return (
        text: '${toPersianDigits(typingUsers.length)} کاربر درحال تایپ هستند',
        isAccent: true,
        showDots: true,
      );
    }

    if (!hidePresence && uploadingUsers.isNotEmpty) {
      if (!chat.isGroup) {
        return (text: 'درحال آپلود فایل', isAccent: true, showDots: true);
      }
      if (uploadingUsers.length == 1) {
        final name = _resolveUserName(uploadingUsers.first);
        return (text: '$name درحال آپلود فایل', isAccent: true, showDots: true);
      }
      return (
        text: '${toPersianDigits(uploadingUsers.length)} کاربر درحال آپلود فایل هستند',
        isAccent: true,
        showDots: true,
      );
    }

    if (chat.isGroup) {
      final stats = state.chatStatsByChat[chat.id];
      final members = state.groupMembersByChat[chat.id];
      final total = stats?.total ?? members?.length ?? chat.participantIds.length;
      final online = stats?.online ?? (total > 0 ? 1 : 0);
      if (total > 0) {
        return (
          text: '${toPersianDigits(online)} آنلاین • ${toPersianDigits(total)} عضو',
          isAccent: false,
          showDots: false,
        );
      }
      return (text: 'گروه', isAccent: false, showDots: false);
    }

    if (hidePresence) {
      return (text: 'آخرین بازدید مدت‌ها پیش', isAccent: false, showDots: false);
    }

    final other = chat.otherUser;
    final label = formatLastSeenText(
      online: other.online,
      lastSeen: other.lastSeen,
      lastSeenCategory: other.lastSeenCategory,
    );
    return (
      text: label,
      isAccent: other.online && label == 'آنلاین',
      showDots: false,
    );
  }

  Future<void> _openMoreMenu(NovaColors nova) async {
    final box = _menuKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final pos = box.localToGlobal(Offset.zero, ancestor: overlay);
    final top = pos.dy + box.size.height + 4;
    final isRight = (pos.dx + box.size.width / 2) >= overlay.size.width / 2;
    final right = isRight
        ? (overlay.size.width - (pos.dx + box.size.width)).clamp(12.0, overlay.size.width - 230.0)
        : null;
    final left = isRight ? null : pos.dx.clamp(12.0, overlay.size.width - 230.0);

    final chat = widget.chat;
    final notifyMode = widget.state.getChatNotifyMode(chat.id);
    final isMuted = notifyMode == 'muted';

    final selected = await ThemeRevealHost.showPopupMenu<String>(
      context,
      builder: (popupCtx, close, animation) {
        return Stack(
          children: [
            Positioned(
              top: top,
              left: left,
              right: right,
              child: BlurredPopupMenuBox(
                animation: animation,
                alignment: isRight ? Alignment.topRight : Alignment.topLeft,
                borderRadius: BorderRadius.circular(22),
                minWidth: 215,
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!chat.isGroup) ...[
                        _HeaderPopupRow(
                          icon: isMuted
                              ? TgProfileUnmuteIcon(size: 20, color: nova.textPrimary)
                              : TgProfileMuteIcon(size: 20, color: nova.textPrimary),
                          label: isMuted ? 'باصدا کردن' : 'بی‌صدا کردن',
                          nova: nova,
                          onTap: () => close('toggle_mute'),
                        ),
                        Divider(height: 0.6, thickness: 0.6, color: nova.borderPrimary),
                        _HeaderPopupRow(
                          icon: TgTrashGlyphIcon(size: 20, color: AppPalette.danger(context)),
                          label: 'حذف گفتگو',
                          color: AppPalette.danger(context),
                          nova: nova,
                          onTap: () => close('delete_chat'),
                        ),
                      ] else ...[
                        _HeaderPopupRow(
                          icon: TgCheckIcon(
                            size: 18,
                            color: notifyMode == 'all' ? nova.accent : Colors.transparent,
                          ),
                          label: 'اعلان: همه پیام‌ها',
                          nova: nova,
                          onTap: () => close('notify_all'),
                        ),
                        _HeaderPopupRow(
                          icon: TgCheckIcon(
                            size: 18,
                            color: notifyMode == 'mentions' ? nova.accent : Colors.transparent,
                          ),
                          label: 'اعلان: فقط منشن و پاسخ',
                          nova: nova,
                          onTap: () => close('notify_mentions'),
                        ),
                        _HeaderPopupRow(
                          icon: TgCheckIcon(
                            size: 18,
                            color: notifyMode == 'muted' ? nova.accent : Colors.transparent,
                          ),
                          label: 'اعلان: بی‌صدا',
                          nova: nova,
                          onTap: () => close('notify_muted'),
                        ),
                        Divider(height: 0.6, thickness: 0.6, color: nova.borderPrimary),
                        _HeaderPopupRow(
                          icon: TgProfileLeaveIcon(size: 20, color: AppPalette.danger(context)),
                          label: 'خروج از گروه',
                          color: AppPalette.danger(context),
                          nova: nova,
                          onTap: () => close('leave_group'),
                        ),
                        if (widget.canManageGroup) ...[
                          Divider(height: 0.6, thickness: 0.6, color: nova.borderPrimary),
                          _HeaderPopupRow(
                            icon: TgTrashGlyphIcon(size: 20, color: AppPalette.danger(context)),
                            label: 'حذف گروه',
                            color: AppPalette.danger(context),
                            nova: nova,
                            onTap: () => close('delete_chat'),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted || selected == null) return;
    switch (selected) {
      case 'toggle_mute':
        unawaited(widget.state.toggleMuteChat(chat.id));
        break;
      case 'notify_all':
        unawaited(widget.state.setChatNotifyMode(chat.id, 'all'));
        break;
      case 'notify_mentions':
        unawaited(widget.state.setChatNotifyMode(chat.id, 'mentions'));
        break;
      case 'notify_muted':
        unawaited(widget.state.setChatNotifyMode(chat.id, 'muted'));
        break;
      case 'leave_group':
        await widget.onLeaveGroup();
        break;
      case 'delete_chat':
        await widget.onDeleteChat();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final chat = widget.chat;
    final pinned = chat.pinnedMessage;
    final showMenu = !chat.isSavedMessages && !chat.isOfficialChannel && chat.id != 'pending';
    final isSelectionMode = widget.selectedCount > 0;
    final topPad = widget.topInset;
    final fadeHeight = topPad + 54 + (pinned != null ? 54 : 0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: widget.scrollProgressListenable,
            builder: (context, progress, _) => TelegramTopScrollFade(
              progress: progress.clamp(0.35, 1.0),
              height: fadeHeight,
            ),
          ),
        ),
        BackdropGroup(
          child: Padding(
            padding: EdgeInsets.fromLTRB(8, topPad + 5, 8, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: MotionCurves.easeOutQuint,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                      child: child,
                    ),
                  ),
                  child: isSelectionMode
                      ? _buildSelectionBar(nova)
                      : _buildNormalBar(nova, showMenu),
                ),
                AnimatedSize(
                  duration: MotionCurves.standardDuration,
                  curve: MotionCurves.standard,
                  alignment: Alignment.topCenter,
                  child: pinned != null && !isSelectionMode
                      ? Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: _PinnedMessageBar(
                            pinned: pinned,
                            chatId: chat.id,
                            state: widget.state,
                            nova: nova,
                            onTap: widget.onJumpToPinned,
                            onUnpin: widget.onUnpinMessage,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectionBar(NovaColors nova) {
    final hasAnyAction = widget.canCopySelected || widget.canForwardSelected || widget.canDeleteSelected;
    return SizedBox(
      key: const ValueKey('selection_bar'),
      height: 46,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            NovaHeaderIconButton(
              onPressed: widget.onCancelSelection,
              child: TgCloseIcon(size: 30, color: nova.textPrimary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TelegramHeaderGlassBox(
                height: 46,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${toPersianDigits(widget.selectedCount)} انتخاب شده',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        color: nova.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (hasAnyAction) ...[
              const SizedBox(width: 8),
              TelegramHeaderGlassBox(
                height: 46,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.canCopySelected)
                        NovaTapButton(
                          onPressed: widget.onCopySelected,
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
                          borderRadius: BorderRadius.circular(999),
                          child: TgCopyIcon(size: 21, color: nova.textPrimary),
                        ),
                      if (widget.canForwardSelected)
                        NovaTapButton(
                          onPressed: widget.onForwardSelected,
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
                          borderRadius: BorderRadius.circular(999),
                          child: TgForwardIcon(size: 21, color: nova.textPrimary),
                        ),
                      if (widget.canDeleteSelected)
                        NovaTapButton(
                          onPressed: widget.onDeleteSelected,
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
                          borderRadius: BorderRadius.circular(999),
                          child: TgTrashGlyphIcon(size: 21, color: nova.textPrimary),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNormalBar(NovaColors nova, bool showMenu) {
    final chat = widget.chat;
    final sub = _buildSubtitle();
    final isInteractiveInfo = !chat.isSavedMessages && !chat.isOfficialChannel;
    final titleText = chat.isSavedMessages ? 'پیام‌های ذخیره شده' : chat.otherUser.name;
    final titleDir = isLtrText(titleText) ? TextDirection.ltr : TextDirection.rtl;
    final isChampion = !chat.isGroup &&
        !chat.isSavedMessages &&
        !chat.isOfficialChannel &&
        widget.state.chessChampion?.chatId == chat.otherUser.chatId;

    return SizedBox(
      key: const ValueKey('normal_bar'),
      height: 46,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            NovaHeaderIconButton(
              onPressed: widget.onBack,
              child: TgAssetIcon(
                TgAssets.back,
                size: 22,
                color: nova.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TelegramHeaderGlassBox(
                height: 46,
                child: NovaTapButton(
                  onPressed: isInteractiveInfo ? widget.onOpenInfo : null,
                  borderRadius: BorderRadius.circular(999),
                  minScale: 0.98,
                  padding: const EdgeInsets.fromLTRB(4, 3, 14, 3),
                  child: Row(
                    children: [
                      EncryptedAvatar(
                        avatar: chat.otherUser.avatar,
                        name: titleText,
                        size: 38,
                        online: false,
                        isSavedMessages: chat.isSavedMessages,
                        isOfficialChannel: chat.isOfficialChannel,
                        isChessChampion: isChampion,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    titleText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textDirection: titleDir,
                                    style: TextStyle(
                                      color: nova.textPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      height: 1.15,
                                    ),
                                  ),
                                ),
                                if (chat.otherUser.verified && !chat.isSavedMessages) ...[
                                  const SizedBox(width: 4),
                                  const VerifiedBadge(size: 15),
                                ],
                              ],
                            ),
                            if (sub.text.isNotEmpty)
                              AnimatedSwitcher(
                                duration: MotionCurves.fast,
                                child: Row(
                                  key: ValueKey('${sub.text}_${sub.showDots}'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (sub.showDots) ...[
                                      TelegramTypingDots(color: nova.accent),
                                      const SizedBox(width: 5),
                                    ],
                                    Flexible(
                                      child: Text(
                                        sub.text,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textDirection: TextDirection.rtl,
                                        style: TextStyle(
                                          color: sub.isAccent ? nova.accent : nova.textSecondary,
                                          fontSize: 12,
                                          height: 1.2,
                                          fontWeight: sub.isAccent ? FontWeight.w600 : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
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
            if (showMenu) ...[
              const SizedBox(width: 8),
              NovaHeaderIconButton(
                key: _menuKey,
                onPressed: () => _openMoreMenu(nova),
                child: TgMoreVertIcon(size: 22, color: nova.textPrimary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeaderPopupRow extends StatelessWidget {
  final Widget icon;
  final String label;
  final Color? color;
  final NovaColors nova;
  final VoidCallback onTap;

  const _HeaderPopupRow({
    required this.icon,
    required this.label,
    this.color,
    required this.nova,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NovaTapButton(
      onPressed: onTap,
      minScale: 0.98,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color ?? nova.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PinnedMessageBar extends StatefulWidget {
  final PinnedMessage pinned;
  final String chatId;
  final AppState state;
  final NovaColors nova;
  final VoidCallback onTap;
  final Future<void> Function() onUnpin;

  const _PinnedMessageBar({
    required this.pinned,
    required this.chatId,
    required this.state,
    required this.nova,
    required this.onTap,
    required this.onUnpin,
  });

  @override
  State<_PinnedMessageBar> createState() => _PinnedMessageBarState();
}

class _PinnedMessageBarState extends State<_PinnedMessageBar> {
  Uint8List? _thumbBytes;

  @override
  void initState() {
    super.initState();
    _loadThumb();
  }

  @override
  void didUpdateWidget(covariant _PinnedMessageBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pinned.id != widget.pinned.id) {
      _thumbBytes = null;
      _loadThumb();
    }
  }

  Future<void> _loadThumb() async {
    final file = widget.pinned.file;
    if (file == null || (!file.isImage && !file.isVideo)) return;
    final cached = widget.state.files.getCachedFileSync(widget.chatId, file);
    if (cached != null) {
      if (mounted) setState(() => _thumbBytes = cached);
      return;
    }
    final previewId = file.previewFileId ?? file.previewUrl;
    if (previewId != null && previewId.isNotEmpty) {
      final bytes = await widget.state.files.fetchAndDecryptPreview(previewFileIdOrUrl: previewId);
      if (mounted && bytes != null) setState(() => _thumbBytes = bytes);
    }
  }

  String _previewLabel(PinnedMessage p) {
    final t = p.text.trim();
    if (p.file != null) {
      final f = p.file!;
      final iconLabel = f.isImage
          ? '🖼️ تصویر'
          : (f.isVideo ? '🎥 ویدیو' : (f.isAudio ? '🎵 آهنگ' : '📎 فایل'));
      return t.isNotEmpty ? '$iconLabel: $t' : iconLabel;
    }
    if (t.isEmpty) return 'پیام';
    return t;
  }

  @override
  Widget build(BuildContext context) {
    final nova = widget.nova;
    final p = widget.pinned;
    final senderSuffix = (p.senderName != null && p.senderName!.trim().isNotEmpty)
        ? ' • ${p.senderName!.trim()}'
        : '';

    return TelegramHeaderGlassBox(
      height: 48,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            children: [
              Container(
                width: 3,
                height: 30,
                decoration: BoxDecoration(
                  color: nova.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              if (_thumbBytes != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Image.memory(
                    _thumbBytes!,
                    width: 32,
                    height: 32,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: NovaTapButton(
                  onPressed: widget.onTap,
                  minScale: 0.99,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TgAssetIcon(TgAssets.msgPinMini, size: 13, color: nova.accent),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'پیام سنجاق شده$senderSuffix',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: nova.accent,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _previewLabel(p),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: nova.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              NovaTapButton(
                onPressed: widget.onUnpin,
                padding: const EdgeInsets.all(4),
                borderRadius: BorderRadius.circular(999),
                child: TgCloseIcon(size: 28, color: nova.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TelegramTypingDots extends StatefulWidget {
  final Color color;

  const TelegramTypingDots({super.key, required this.color});

  @override
  State<TelegramTypingDots> createState() => _TelegramTypingDotsState();
}

class _TelegramTypingDotsState extends State<TelegramTypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 12,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            painter: _TelegramTypingDotsPainter(
              progress: _ctrl.value,
              color: widget.color,
            ),
          );
        },
      ),
    );
  }
}

class _TelegramTypingDotsPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _TelegramTypingDotsPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    const delays = [0.0, 0.1875, 0.375];
    const xs = [3.0, 9.0, 15.0];
    final cy = size.height / 2.0;

    for (var i = 0; i < 3; i++) {
      var t = (progress - delays[i]) % 1.0;
      if (t < 0) t += 1.0;
      final double r;
      if (t < 0.4) {
        r = 1.33 + Curves.decelerate.transform(t / 0.4) * 1.0;
      } else if (t < 0.8) {
        r = 2.33 - Curves.decelerate.transform((t - 0.4) / 0.4) * 1.0;
      } else {
        r = 1.33;
      }
      canvas.drawCircle(Offset(xs[i], cy), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TelegramTypingDotsPainter old) =>
      old.progress != progress || old.color != color;
}
