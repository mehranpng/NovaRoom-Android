import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/edge_blur.dart';
import '../../widgets/encrypted_avatar.dart';
import '../../widgets/media_viewers.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/screen_transition.dart';
import '../../widgets/telegram_icons.dart';
import 'chat_theme.dart';
import 'telegram_media_picker_sheet.dart';

class PendingAttachment {
  final Uint8List bytes;
  final String fileName;
  final String mimeType;
  final bool isImage;

  const PendingAttachment({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.isImage,
  });
}

class ChatComposer extends StatefulWidget {
  final ChatThread chat;
  final AppState state;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ChatMessage? editingMessage;
  final MessageReply? replyTo;
  final PendingForwardDraft? pendingForward;
  final PendingAttachment? pendingAttachment;
  final bool isBlocked;
  final bool blockedByOther;
  final bool isOfficialAdmin;
  final VoidCallback onSend;
  final Future<void> Function(PendingAttachment attachment, String caption)
      onSendAttachmentImmediately;
  final VoidCallback onCancelEdit;
  final VoidCallback onCancelReply;
  final VoidCallback onCancelForward;
  final VoidCallback onCancelAttachment;
  final ValueChanged<PendingAttachment> onAttachPicked;
  final Future<void> Function() onStartTicTacToe;

  const ChatComposer({
    super.key,
    required this.chat,
    required this.state,
    required this.controller,
    required this.focusNode,
    this.editingMessage,
    this.replyTo,
    this.pendingForward,
    this.pendingAttachment,
    required this.isBlocked,
    required this.blockedByOther,
    required this.isOfficialAdmin,
    required this.onSend,
    required this.onSendAttachmentImmediately,
    required this.onCancelEdit,
    required this.onCancelReply,
    required this.onCancelForward,
    required this.onCancelAttachment,
    required this.onAttachPicked,
    required this.onStartTicTacToe,
  });

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _hasContentNotifier = ValueNotifier<bool>(false);
  final _inputDirNotifier = ValueNotifier<TextDirection>(TextDirection.rtl);
  final _mentionQueryNotifier = ValueNotifier<String?>(null);
  Timer? _typingIdleTimer;
  DateTime? _lastTypingSentAt;
  bool _currentlyTyping = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
    _syncStateFromController();
  }

  @override
  void didUpdateWidget(covariant ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
    _syncStateFromController();
  }

  @override
  void dispose() {
    _typingIdleTimer?.cancel();
    if (_currentlyTyping) {
      widget.state.ws.sendTyping(widget.chat.id, false);
    }
    widget.controller.removeListener(_onTextChanged);
    _hasContentNotifier.dispose();
    _inputDirNotifier.dispose();
    _mentionQueryNotifier.dispose();
    super.dispose();
  }

  void _syncStateFromController() {
    final text = widget.controller.text;
    _hasContentNotifier.value = text.trim().isNotEmpty ||
        widget.pendingAttachment != null ||
        widget.pendingForward != null;
    if (text.trim().isNotEmpty) {
      _inputDirNotifier.value = isLtrText(text) ? TextDirection.ltr : TextDirection.rtl;
    } else {
      _inputDirNotifier.value = TextDirection.rtl;
    }
  }

  void _onTextChanged() {
    _syncStateFromController();
    final text = widget.controller.text;
    widget.state.setChatDraft(widget.chat.id, text);
    _updateMentionQuery();
    _handleTypingSignal(text);
  }

  void _handleTypingSignal(String text) {
    if (widget.chat.isSavedMessages ||
        widget.chat.isOfficialChannel ||
        widget.isBlocked ||
        widget.blockedByOther) {
      return;
    }
    if (text.trim().isEmpty) {
      _typingIdleTimer?.cancel();
      if (_currentlyTyping) {
        _currentlyTyping = false;
        widget.state.ws.sendTyping(widget.chat.id, false);
      }
      return;
    }
    final now = DateTime.now();
    if (!_currentlyTyping ||
        _lastTypingSentAt == null ||
        now.difference(_lastTypingSentAt!) > const Duration(milliseconds: 2000)) {
      _currentlyTyping = true;
      _lastTypingSentAt = now;
      widget.state.ws.sendTyping(widget.chat.id, true);
    }
    _typingIdleTimer?.cancel();
    _typingIdleTimer = Timer(const Duration(milliseconds: 3000), () {
      if (_currentlyTyping) {
        _currentlyTyping = false;
        widget.state.ws.sendTyping(widget.chat.id, false);
      }
    });
  }

  void _updateMentionQuery() {
    if (!widget.chat.isGroup || widget.chat.isOfficialChannel) {
      _mentionQueryNotifier.value = null;
      return;
    }
    final sel = widget.controller.selection;
    final text = widget.controller.text;
    final cursor = sel.isValid ? sel.baseOffset.clamp(0, text.length) : text.length;
    final before = text.substring(0, cursor);
    final match = RegExp(r'(?:^|\s)@([a-zA-Z0-9_]{0,32})$').firstMatch(before);
    _mentionQueryNotifier.value = match?.group(1);
  }

  void _insertMention(AppUser user) {
    final text = widget.controller.text;
    final sel = widget.controller.selection;
    final cursor = sel.isValid ? sel.baseOffset.clamp(0, text.length) : text.length;
    final before = text.substring(0, cursor);
    final after = text.substring(cursor);
    final replaced = before.replaceFirst(
      RegExp(r'@([a-zA-Z0-9_]{0,32})$'),
      '@${user.username} ',
    );
    widget.controller.value = TextEditingValue(
      text: '$replaced$after',
      selection: TextSelection.collapsed(offset: replaced.length),
    );
    _mentionQueryNotifier.value = null;
  }

  Future<void> _openAttachMenu() async {
    final allowGame = !widget.chat.isSavedMessages &&
        !widget.chat.isOfficialChannel &&
        !widget.isBlocked &&
        !widget.blockedByOther;

    final res = await showTelegramMediaPickerSheet(
      context: context,
      state: widget.state,
      allowTicTacToe: allowGame,
    );

    if (!mounted || res == null) return;
    if (res.startTicTacToe) {
      await widget.onStartTicTacToe();
      return;
    }
    final att = res.attachment;
    if (att == null) return;
    if (res.sendImmediately) {
      await widget.onSendAttachmentImmediately(att, res.caption);
      return;
    }
    if (res.caption.isNotEmpty && widget.controller.text.trim().isEmpty) {
      widget.controller.text = res.caption;
      widget.controller.selection = TextSelection.collapsed(offset: res.caption.length);
    }
    widget.onAttachPicked(att);
  }

  Future<void> _reEditAttachedImage(PendingAttachment att) async {
    final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List>(
      telegramPhotoEditorRoute(
        builder: (_) => DrawingCanvasScreen(initialImageBytes: att.bytes),
        visualEffects: widget.state.visualEffects,
      ),
    );
    if (!mounted || edited == null) return;
    widget.onAttachPicked(
      PendingAttachment(
        bytes: edited,
        fileName: att.fileName,
        mimeType: att.mimeType,
        isImage: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final palette = ChatBubblePalette.fromNova(nova);
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    if (widget.chat.isOfficialChannel && !widget.isOfficialAdmin) {
      final isMuted = widget.state.getChatNotifyMode(widget.chat.id) == 'muted';
      return _buildChannelBottomBar(nova, bottomPad, isMuted);
    }

    if (widget.isBlocked || widget.blockedByOther) {
      final label = widget.isBlocked
          ? 'شما این کاربر را بلاک کرده‌اید.'
          : 'این کاربر شما را بلاک کرده است.';
      return _buildBlockedBottomBar(nova, bottomPad, label);
    }

    final hasBanner = widget.editingMessage != null ||
        widget.replyTo != null ||
        widget.pendingForward != null ||
        widget.pendingAttachment != null;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: EdgeBlur(
            edge: BlurEdge.bottom,
            sigma: nova.blurEffect ? 12 : 0,
            fadeExtent: 64,
            fallbackColor: nova.bgPrimary.withValues(alpha: 0.7),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(10, 4, 10, bottomPad + 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<String?>(
                valueListenable: _mentionQueryNotifier,
                builder: (context, query, _) {
                  if (query == null) return const SizedBox.shrink();
                  final members = widget.state.groupMembersByChat[widget.chat.id] ?? const [];
                  final q = query.toLowerCase();
                  final filtered = members.where((m) {
                    if (m.chatId == widget.state.currentUser?.chatId) return false;
                    if (q.isEmpty) return true;
                    return m.username.toLowerCase().contains(q) ||
                        m.name.toLowerCase().contains(q);
                  }).take(5).toList();
                  if (filtered.isEmpty) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: palette.composerBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: palette.composerBorder, width: 0.8),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x24000000),
                          blurRadius: 16,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final m in filtered)
                            NovaTapButton(
                              onPressed: () => _insertMention(m),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Row(
                                children: [
                                  EncryptedAvatar(avatar: m.avatar, name: m.name, size: 32),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      m.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: nova.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '@${m.username}',
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(
                                      color: nova.accent,
                                      fontSize: 12.5,
                                      fontFamily: 'Nunito',
                                    ),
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
              Container(
                decoration: BoxDecoration(
                  color: palette.composerBg,
                  borderRadius: BorderRadius.circular(hasBanner ? 22 : 26),
                  border: Border.all(color: palette.composerBorder, width: 0.8),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x20000000),
                      blurRadius: 14,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: MotionCurves.standard,
                      alignment: Alignment.bottomCenter,
                      child: !hasBanner
                          ? const SizedBox.shrink()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
                                  child: Directionality(
                                    textDirection: TextDirection.rtl,
                                    child: _buildBannerInner(nova),
                                  ),
                                ),
                                Divider(
                                  height: 0.5,
                                  thickness: 0.5,
                                  color: nova.borderPrimary.withValues(alpha: 0.45),
                                ),
                              ],
                            ),
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (widget.editingMessage == null)
                            Padding(
                              padding: const EdgeInsets.all(4),
                              child: NovaTapButton(
                                onPressed: _openAttachMenu,
                                borderRadius: BorderRadius.circular(999),
                                child: SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: Center(
                                    child: TgAttachClipIcon(
                                      size: 22,
                                      color: nova.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 12),
                          Expanded(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Align(
                                alignment: Alignment.center,
                                child: ValueListenableBuilder<TextDirection>(
                                  valueListenable: _inputDirNotifier,
                                  builder: (context, dir, _) => TextField(
                                    controller: widget.controller,
                                    focusNode: widget.focusNode,
                                    minLines: 1,
                                    maxLines: 6,
                                    maxLength: 6000,
                                    textDirection: dir,
                                    textAlign: dir == TextDirection.ltr
                                        ? TextAlign.left
                                        : TextAlign.right,
                                    textAlignVertical: TextAlignVertical.center,
                                    textInputAction: widget.state.sendByEnter
                                        ? TextInputAction.send
                                        : TextInputAction.newline,
                                    onSubmitted: widget.state.sendByEnter
                                        ? (_) => widget.onSend()
                                        : null,
                                    strutStyle: const StrutStyle(
                                      fontSize: 15.5,
                                      height: 1.3,
                                      forceStrutHeight: true,
                                    ),
                                    style: TextStyle(
                                      color: nova.textPrimary,
                                      fontSize: 15.5,
                                      height: 1.3,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'پیام...',
                                      hintTextDirection: TextDirection.rtl,
                                      hintStyle: TextStyle(
                                        color: nova.textTertiary,
                                        fontSize: 15.5,
                                      ),
                                      counterText: '',
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.fromLTRB(4, 10, 10, 10),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: ValueListenableBuilder<bool>(
                              valueListenable: _hasContentNotifier,
                              builder: (context, hasContent, _) {
                                final isEditing = widget.editingMessage != null;
                                final active = hasContent || isEditing;
                                return NovaTapButton(
                                  onPressed: active ? widget.onSend : null,
                                  minScale: 0.90,
                                  borderRadius: BorderRadius.circular(999),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    curve: MotionCurves.easeOutQuint,
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: active
                                          ? LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                nova.accent,
                                                AppPalette.darken(nova.accent, 0.09),
                                              ],
                                            )
                                          : null,
                                      color: active ? null : nova.bgTertiary,
                                    ),
                                    child: Center(
                                      child: isEditing
                                          ? TgCheckIcon(
                                              size: 20,
                                              color: active ? Colors.white : nova.textTertiary,
                                            )
                                          : NovaWebSendIcon(
                                              size: 18,
                                              color: active ? Colors.white : nova.textTertiary,
                                            ),
                                    ),
                                  ),
                                );
                              },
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
      ],
    );
  }

  Widget _buildBannerInner(NovaColors nova) {
    if (widget.editingMessage != null) {
      return _BannerRow(
        nova: nova,
        icon: TgProfileEditIcon(size: 18, color: nova.accent),
        title: 'ویرایش پیام',
        subtitle: widget.editingMessage!.text,
        onClose: widget.onCancelEdit,
      );
    }
    if (widget.replyTo != null) {
      final r = widget.replyTo!;
      return _BannerRow(
        nova: nova,
        icon: r.isQuote
            ? TgQuoteIcon(size: 16, color: nova.accent)
            : TgReplyIcon(size: 18, color: nova.accent),
        title: r.isQuote
            ? 'نقل‌قول از ${r.senderName ?? 'پیام'}'
            : 'پاسخ به ${r.senderName ?? 'پیام'}',
        subtitle: r.text,
        onClose: widget.onCancelReply,
      );
    }
    if (widget.pendingAttachment != null) {
      final att = widget.pendingAttachment!;
      return Row(
        children: [
          if (att.isImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.memory(att.bytes, width: 34, height: 34, fit: BoxFit.cover),
            )
          else
            TgFileGlyphIcon(size: 20, color: nova.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  att.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: nova.accent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  formatFileSize(att.bytes.length),
                  style: TextStyle(color: nova.textSecondary, fontSize: 11.5),
                ),
              ],
            ),
          ),
          if (att.isImage)
            NovaTapButton(
              onPressed: () => _reEditAttachedImage(att),
              padding: const EdgeInsets.all(6),
              borderRadius: BorderRadius.circular(999),
              child: TgProfileEditIcon(size: 18, color: nova.accent),
            ),
          NovaTapButton(
            onPressed: widget.onCancelAttachment,
            padding: const EdgeInsets.all(4),
            borderRadius: BorderRadius.circular(999),
            child: TgCloseIcon(size: 26, color: nova.textSecondary),
          ),
        ],
      );
    }
    final fwd = widget.pendingForward!;
    return _BannerRow(
      nova: nova,
      icon: TgForwardIcon(size: 18, color: nova.accent),
      title: 'فوروارد ${toPersianDigits(fwd.messages.length)} پیام',
      subtitle: fwd.messages.first.text.isNotEmpty
          ? fwd.messages.first.text
          : (fwd.messages.first.file?.fileName ?? 'پیام'),
      onClose: widget.onCancelForward,
    );
  }

  Widget _buildChannelBottomBar(NovaColors nova, double bottomPad, bool isMuted) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 6, 12, bottomPad + 10),
      child: TelegramHeaderGlassBox(
        height: 46,
        borderRadius: BorderRadius.circular(23),
        child: NovaTapButton(
          onPressed: () => widget.state.toggleMuteChat(widget.chat.id),
          borderRadius: BorderRadius.circular(23),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: Row(
                key: ValueKey(isMuted),
                mainAxisSize: MainAxisSize.min,
                children: [
                  isMuted
                      ? TgProfileUnmuteIcon(size: 18, color: nova.accent)
                      : TgProfileMuteIcon(size: 18, color: nova.accent),
                  const SizedBox(width: 8),
                  Text(
                    isMuted ? 'باصدا کردن اعلان‌ها' : 'بی‌صدا کردن اعلان‌ها',
                    style: TextStyle(
                      color: nova.accent,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBlockedBottomBar(NovaColors nova, double bottomPad, String label) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 6, 12, bottomPad + 10),
      child: TelegramHeaderGlassBox(
        height: 46,
        borderRadius: BorderRadius.circular(23),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: nova.textSecondary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _BannerRow extends StatelessWidget {
  final NovaColors nova;
  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onClose;

  const _BannerRow({
    required this.nova,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        icon,
        const SizedBox(width: 8),
        Container(
          width: 2.5,
          height: 30,
          decoration: BoxDecoration(
            color: nova.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: nova.accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: isLtrText(subtitle) ? TextDirection.ltr : TextDirection.rtl,
                  style: TextStyle(
                    color: nova.textSecondary,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        NovaTapButton(
          onPressed: onClose,
          padding: const EdgeInsets.all(4),
          borderRadius: BorderRadius.circular(999),
          child: TgCloseIcon(size: 26, color: nova.textSecondary),
        ),
      ],
    );
  }
}
