import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/chat_wallpaper_layer.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/media_viewers.dart';
import '../widgets/mini_music_player.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import '../widgets/shimmer_skeleton.dart';
import '../widgets/swipe_to_reply.dart';
import 'contact_group_info_screen.dart';

class ChatRoomScreen extends StatefulWidget {
  final String chatId;
  final void Function(String gameId)? onOpenChessGame;
  final void Function(String chatId)? onSwitchChat;

  const ChatRoomScreen({
    super.key,
    required this.chatId,
    this.onOpenChessGame,
    this.onSwitchChat,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

enum _BubbleShape { single, first, middle, last }

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _scrollCtrl = ScrollController();
  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();

  MessageReply? _replyTo;
  ChatMessage? _editingMessage;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};
  bool _showScrollToBottom = false;

  List<AppUser> _groupMembers = [];
  String _mentionQuery = '';
  bool _showMentionOverlay = false;

  Timer? _typingThrottleTimer;
  bool _isTypingLocal = false;

  static const List<String> _reactionEmojis = [
    '👍',
    '👎',
    '🤣',
    '😢',
    '❤️',
    '💔',
    '🙏',
    '😐',
    '🫩',
    '😍',
    '🤔',
    '🤯',
    '🔥',
    '💯',
    '✅️',
    '❌️',
    '💩',
    '😡',
    '😭',
    '😨',
  ];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      final draft = state.chatDrafts[widget.chatId];
      if (draft != null && draft.isNotEmpty) {
        _textCtrl.text = draft;
      }
      state.openChat(widget.chatId);
      if (widget.chatId.startsWith('grp_')) {
        _loadGroupMembers();
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _textCtrl.dispose();
    _focusNode.dispose();
    _typingThrottleTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadGroupMembers() async {
    final state = AppScope.read(context);
    try {
      final res = await state.api.get('/chats/${Uri.encodeComponent(widget.chatId)}/members');
      if (!mounted || res is! Map) return;
      final raw = res['members'];
      final list = <AppUser>[];
      if (raw is Map) {
        raw.forEach((_, v) {
          if (v is Map) list.add(AppUser.fromJson(Map<String, dynamic>.from(v)));
        });
      } else if (raw is List) {
        for (final v in raw) {
          if (v is Map) list.add(AppUser.fromJson(Map<String, dynamic>.from(v)));
        }
      }
      setState(() => _groupMembers = list);
    } catch (_) {}
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final showFab = _scrollCtrl.offset > 220;
    if (showFab != _showScrollToBottom) {
      setState(() => _showScrollToBottom = showFab);
    }
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 140) {
      AppScope.read(context).loadOlderMessages(widget.chatId);
    }
  }

  void _onTextChanged(String val) {
    final state = AppScope.read(context);
    state.chatDrafts[widget.chatId] = val;

    if (!_isTypingLocal && val.trim().isNotEmpty) {
      _isTypingLocal = true;
      state.ws.sendTyping(widget.chatId, true);
    }
    _typingThrottleTimer?.cancel();
    _typingThrottleTimer = Timer(const Duration(seconds: 3), () {
      if (_isTypingLocal) {
        _isTypingLocal = false;
        state.ws.sendTyping(widget.chatId, false);
      }
    });

    if (widget.chatId.startsWith('grp_')) {
      final m = RegExp(r'(?:^|\s)@([a-zA-Z0-9_]*)$').firstMatch(val);
      if (m != null) {
        setState(() {
          _mentionQuery = (m.group(1) ?? '').toLowerCase();
          _showMentionOverlay = true;
        });
      } else if (_showMentionOverlay) {
        setState(() => _showMentionOverlay = false);
      }
    }
    setState(() {});
  }

  void _insertMention(AppUser member) {
    final cur = _textCtrl.text;
    final next = cur.replaceFirst(RegExp(r'@([a-zA-Z0-9_]*)$'), '@${member.username} ');
    _textCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    setState(() => _showMentionOverlay = false);
  }

  Future<void> _sendOrSaveEdit() async {
    final state = AppScope.read(context);
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;

    if (_editingMessage != null) {
      final msgId = _editingMessage!.id;
      setState(() => _editingMessage = null);
      _textCtrl.clear();
      state.chatDrafts.remove(widget.chatId);
      await state.editChatMessage(widget.chatId, msgId, text);
      return;
    }

    final reply = _replyTo;
    _textCtrl.clear();
    state.chatDrafts.remove(widget.chatId);
    if (_isTypingLocal) {
      _isTypingLocal = false;
      state.ws.sendTyping(widget.chatId, false);
    }
    setState(() {
      _replyTo = null;
      _showMentionOverlay = false;
    });
    await state.sendChatMessage(chatId: widget.chatId, text: text, replyTo: reply);
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        0,
        duration: MotionCurves.fast,
        curve: MotionCurves.standard,
      );
    }
  }

  Future<void> _openAttachmentsSheet(ChatThread chat) async {
    final state = AppScope.read(context);
    final nova = AppPalette.of(context);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: SettingsIconBadge(icon: Icons.photo_library_rounded, backgroundColor: nova.accent, size: 34),
                title: const Text('تصویر از گالری'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final xfile = await ImagePicker().pickImage(source: ImageSource.gallery);
                  if (xfile == null || !mounted) return;
                  final bytes = await xfile.readAsBytes();
                  _showAttachmentPreviewDialog(
                    bytes: bytes,
                    fileName: xfile.name,
                    mimeType: lookupMimeType(xfile.name) ?? 'image/jpeg',
                  );
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const SettingsIconBadge(icon: Icons.camera_alt_rounded, backgroundColor: Color(0xFF0EA5E9), size: 34),
                title: const Text('دوربین'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final xfile = await ImagePicker().pickImage(source: ImageSource.camera);
                  if (xfile == null || !mounted) return;
                  final bytes = await xfile.readAsBytes();
                  _showAttachmentPreviewDialog(
                    bytes: bytes,
                    fileName: xfile.name,
                    mimeType: lookupMimeType(xfile.name) ?? 'image/jpeg',
                  );
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const SettingsIconBadge(icon: Icons.videocam_rounded, backgroundColor: Color(0xFF8B5CF6), size: 34),
                title: const Text('ویدیو از گالری'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final xfile = await ImagePicker().pickVideo(source: ImageSource.gallery);
                  if (xfile == null || !mounted) return;
                  final bytes = await xfile.readAsBytes();
                  _showAttachmentPreviewDialog(
                    bytes: bytes,
                    fileName: xfile.name,
                    mimeType: lookupMimeType(xfile.name) ?? 'video/mp4',
                  );
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const SettingsIconBadge(icon: Icons.brush_rounded, backgroundColor: Color(0xFFEC4899), size: 34),
                title: const Text('نقاشی و ویرایشگر تصویر'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final pngBytes = await Navigator.of(context).push<Uint8List?>(
                    novaPageRoute(
                      fromBottom: true,
                      visualEffects: state.visualEffects,
                      builder: (_) => const DrawingCanvasScreen(),
                    ),
                  );
                  if (pngBytes == null || !mounted) return;
                  _showAttachmentPreviewDialog(
                    bytes: pngBytes,
                    fileName: 'drawing_${DateTime.now().millisecondsSinceEpoch}.png',
                    mimeType: 'image/png',
                  );
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const SettingsIconBadge(icon: Icons.attach_file_rounded, backgroundColor: Color(0xFF22C55E), size: 34),
                title: const Text('فایل یا آهنگ'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final result = await FilePicker.platform.pickFiles(withData: true);
                  if (result == null || result.files.isEmpty || !mounted) return;
                  final f = result.files.first;
                  final bytes = f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
                  if (bytes == null) return;
                  _showAttachmentPreviewDialog(
                    bytes: bytes,
                    fileName: f.name,
                    mimeType: lookupMimeType(f.name) ?? 'application/octet-stream',
                  );
                },
              ),
              if (!chat.isOfficialChannel && !chat.isSavedMessages) ...[
                const Divider(),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: const SettingsIconBadge(icon: Icons.grid_3x3_rounded, backgroundColor: Color(0xFFF59E0B), size: 34),
                  title: const Text('شروع بازی دوز (Tic-Tac-Toe)'),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    try {
                      await state.api.post('/tictactoe/games', body: {'chatId': widget.chatId});
                    } catch (_) {}
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: const SettingsIconBadge(icon: Icons.extension_rounded, backgroundColor: Color(0xFF0F766E), size: 34),
                  title: const Text('دعوت به بازی شطرنج (۱۰+۰)'),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    try {
                      final createRes = await state.api.post('/chess/games', body: {
                        'color': 'random',
                        'timeControl': '10+0',
                      });
                      final gameId = (createRes['game']?['id'] ?? '').toString();
                      if (gameId.isEmpty) return;
                      if (chat.isGroup) {
                        await state.api.post(
                          '/chess/games/${Uri.encodeComponent(gameId)}/invite-group',
                          body: {'targetChatId': widget.chatId},
                        );
                      } else {
                        await state.api.post(
                          '/chess/games/${Uri.encodeComponent(gameId)}/invite',
                          body: {'targetChatId': chat.otherUser.chatId},
                        );
                      }
                      _openChessGame(gameId);
                    } catch (_) {}
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openChessGame(String gameId) {
    if (widget.onOpenChessGame != null) {
      widget.onOpenChessGame!(gameId);
      return;
    }
    final state = AppScope.read(context);
    state.activeChessGameId = gameId;
    state.closeActiveChat();
    Navigator.of(context).pop();
    state.setSelectedTab(1);
  }

  void _showAttachmentPreviewDialog({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) {
    final captionCtrl = TextEditingController();
    final state = AppScope.read(context);
    final nova = AppPalette.of(context);
    final isImage = mimeType.startsWith('image/');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isImage ? 'ارسال تصویر' : 'ارسال فایل'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 190),
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: nova.bgTertiary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.insert_drive_file_rounded, color: nova.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                          Text(formatFileSize(bytes.length), style: TextStyle(fontSize: 11, color: nova.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: captionCtrl,
              decoration: InputDecoration(
                hintText: 'توضیحات (اختیاری)...',
                filled: true,
                fillColor: nova.inputBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
          FilledButton(
            onPressed: () {
              final cap = captionCtrl.text;
              final reply = _replyTo;
              Navigator.of(ctx).pop();
              setState(() => _replyTo = null);
              state.sendChatFileMessage(
                chatId: widget.chatId,
                bytes: bytes,
                fileName: fileName,
                mimeType: mimeType,
                caption: cap,
                replyTo: reply,
              );
            },
            child: const Text('ارسال'),
          ),
        ],
      ),
    );
  }

  void _showMessageMenu(ChatMessage msg, ChatThread chat, bool isMine) {
    final state = AppScope.read(context);
    final nova = AppPalette.of(context);
    final isOfficial = chat.isOfficialChannel;
    final canPin = !isOfficial && (chat.isSavedMessages || !chat.isGroup || state.currentUser?.adminLevel != null);
    final canEdit = isMine && msg.text.isNotEmpty && msg.ticTacToe == null && msg.chessInvite == null;
    final myReactions = msg.reactions
        .where((r) => r.userIds.contains(state.currentUser?.chatId))
        .map((r) => r.emoji)
        .toSet();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassSurface(
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _reactionEmojis.map((emoji) {
                      final active = myReactions.contains(emoji);
                      return NovaTapButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          state.toggleReaction(widget.chatId, msg.id, emoji);
                        },
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        borderRadius: BorderRadius.circular(999),
                        color: active ? nova.accentSoft : Colors.transparent,
                        child: Text(emoji, style: const TextStyle(fontSize: 24)),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: nova.bgSecondary,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: nova.borderPrimary, width: 0.7),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.reply_rounded),
                      title: const Text('پاسخ'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        setState(() {
                          _editingMessage = null;
                          _replyTo = MessageReply(
                            id: msg.id,
                            senderId: msg.senderId,
                            text: msg.text.isNotEmpty ? msg.text : (msg.file?.fileName ?? 'فایل'),
                            isQuote: false,
                          );
                        });
                        _focusNode.requestFocus();
                      },
                    ),
                    if (msg.text.isNotEmpty)
                      ListTile(
                        leading: const Icon(Icons.format_quote_rounded),
                        title: const Text('نقل‌قول و پاسخ'),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          setState(() {
                            _editingMessage = null;
                            _replyTo = MessageReply(
                              id: msg.id,
                              senderId: msg.senderId,
                              text: msg.text,
                              isQuote: true,
                            );
                          });
                          _focusNode.requestFocus();
                        },
                      ),
                    if (msg.text.isNotEmpty)
                      ListTile(
                        leading: const Icon(Icons.copy_rounded),
                        title: const Text('کپی'),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          Clipboard.setData(ClipboardData(text: msg.text));
                        },
                      ),
                    if (canEdit)
                      ListTile(
                        leading: const Icon(Icons.edit_outlined),
                        title: const Text('ویرایش'),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          setState(() {
                            _replyTo = null;
                            _editingMessage = msg;
                            _textCtrl.text = msg.text;
                          });
                          _focusNode.requestFocus();
                        },
                      ),
                    ListTile(
                      leading: const Icon(Icons.forward_rounded),
                      title: const Text('فوروارد'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _showForwardSheet([msg]);
                      },
                    ),
                    if (canPin)
                      ListTile(
                        leading: const Icon(Icons.push_pin_outlined),
                        title: Text(chat.pinnedMessage?.id == msg.id ? 'برداشتن سنجاق' : 'سنجاق کردن'),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          if (chat.pinnedMessage?.id == msg.id) {
                            state.unpinChatMessage(widget.chatId);
                          } else {
                            state.pinChatMessage(widget.chatId, msg.id);
                          }
                        },
                      ),
                    if (chat.isGroup && isMine)
                      ListTile(
                        leading: const Icon(Icons.visibility_outlined),
                        title: const Text('دیده شده توسط'),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _showSeenByDialog(msg);
                        },
                      ),
                    ListTile(
                      leading: const Icon(Icons.check_circle_outline_rounded),
                      title: const Text('انتخاب'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        setState(() {
                          _selectionMode = true;
                          _selectedIds.add(msg.id);
                        });
                      },
                    ),
                    if (isMine || state.currentUser?.adminLevel == 'admin0')
                      ListTile(
                        leading: Icon(Icons.delete_outline_rounded, color: AppPalette.danger(context)),
                        title: Text('حذف', style: TextStyle(color: AppPalette.danger(context))),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          state.batchDeleteMessages(widget.chatId, [msg.id]);
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSeenByDialog(ChatMessage msg) async {
    final state = AppScope.read(context);
    try {
      final res = await state.api.get(
        '/chats/${Uri.encodeComponent(widget.chatId)}/messages/${Uri.encodeComponent(msg.id)}/seen-by',
      );
      if (!mounted) return;
      final viewers = (res is Map && res['seenBy'] is List)
          ? (res['seenBy'] as List).whereType<Map>().map((e) => AppUser.fromJson(Map<String, dynamic>.from(e))).toList()
          : <AppUser>[];
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('دیده شده توسط (${toPersianDigits(viewers.length)})'),
          content: viewers.isEmpty
              ? const Text('هنوز کسی این پیام را ندیده است')
              : SizedBox(
                  width: 280,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: viewers
                        .map((u) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: EncryptedAvatar(avatar: u.avatar, name: u.name, size: 32),
                              title: Text(u.name),
                              subtitle: Text('@${u.username}', textDirection: TextDirection.ltr),
                            ))
                        .toList(),
                  ),
                ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('بستن')),
          ],
        ),
      );
    } catch (_) {}
  }

  void _showForwardSheet(List<ChatMessage> msgs) {
    final state = AppScope.read(context);
    final nova = AppPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: 430,
          child: Column(
            children: [
              Text(
                'فوروارد ${toPersianDigits(msgs.length)} پیام به...',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: nova.textPrimary),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: state.chats.length,
                  itemBuilder: (_, i) {
                    final target = state.chats[i];
                    if (target.isOfficialChannel) return const SizedBox.shrink();
                    return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      leading: EncryptedAvatar(
                        avatar: target.otherUser.avatar,
                        name: target.otherUser.name,
                        size: 40,
                        isGroup: target.isGroup,
                        isSavedMessages: target.isSavedMessages,
                      ),
                      title: Text(
                        target.isSavedMessages ? 'پیام‌های ذخیره شده' : target.otherUser.name,
                        style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      trailing: Icon(Icons.send_rounded, size: 18, color: nova.accent),
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        await state.forwardMessages(
                          sourceChatId: widget.chatId,
                          sourceMessages: msgs,
                          targetChatId: target.id,
                        );
                        setState(() {
                          _selectionMode = false;
                          _selectedIds.clear();
                        });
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

  void _showChatHeaderMenu(ChatThread chat) {
    final state = AppScope.read(context);
    final nova = AppPalette.of(context);
    final notifyMode = state.getChatNotifyMode(widget.chatId);
    final isMuted = notifyMode == 'muted';
    final isGroupNotifications = chat.isGroup && !chat.isSavedMessages && !chat.isOfficialChannel;
    var showNotificationsMenu = false;

    final animDuration = state.visualEffects ? const Duration(milliseconds: 240) : Duration.zero;
    final switchDuration = state.visualEffects ? const Duration(milliseconds: 240) : Duration.zero;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: AnimatedSize(
              duration: animDuration,
              curve: MotionCurves.standard,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.hardEdge,
              child: AnimatedSwitcher(
                duration: switchDuration,
                switchInCurve: const Interval(0.5, 1.0, curve: Curves.easeOutCubic),
                switchOutCurve: const Interval(0.5, 1.0, curve: Curves.easeInCubic),
                layoutBuilder: (currentChild, previousChildren) {
                  return Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      ...previousChildren,
                      ?currentChild,
                    ],
                  );
                },
                transitionBuilder: (child, anim) {
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.04),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  );
                },
                child: showNotificationsMenu
                    ? Column(
                        key: const ValueKey('room-notifications-menu'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            leading: const Icon(Icons.arrow_back_rounded),
                            title: const Text('بازگشت'),
                            onTap: () => setSheetState(() => showNotificationsMenu = false),
                          ),
                          ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            leading: const Icon(Icons.notifications_active_outlined),
                            title: const Text('همه پیام‌ها'),
                            trailing: notifyMode == 'all' ? Icon(Icons.check_rounded, color: nova.accent) : null,
                            onTap: () {
                              Navigator.of(ctx).pop();
                              state.setChatNotifyMode(widget.chatId, 'all');
                            },
                          ),
                          ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            leading: const Icon(Icons.alternate_email_rounded),
                            title: const Text('فقط منشن و پاسخ'),
                            trailing: notifyMode == 'mentions' ? Icon(Icons.check_rounded, color: nova.accent) : null,
                            onTap: () {
                              Navigator.of(ctx).pop();
                              state.setChatNotifyMode(widget.chatId, 'mentions');
                            },
                          ),
                          ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            leading: const Icon(Icons.notifications_off_outlined),
                            title: const Text('بی‌صدا'),
                            trailing: notifyMode == 'muted' ? Icon(Icons.check_rounded, color: nova.accent) : null,
                            onTap: () {
                              Navigator.of(ctx).pop();
                              state.setChatNotifyMode(widget.chatId, 'muted');
                            },
                          ),
                        ],
                      )
                    : Column(
                        key: const ValueKey('room-main-menu'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isGroupNotifications)
                            ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 12),
                              leading: const Icon(Icons.notifications_outlined),
                              title: const Text('اعلان‌ها'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    notifyMode == 'muted'
                                        ? 'بی‌صدا'
                                        : (notifyMode == 'mentions' ? 'فقط منشن و پاسخ' : 'همه پیام‌ها'),
                                    style: TextStyle(color: nova.textSecondary, fontSize: 13),
                                  ),
                                  const SizedBox(width: 4),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Icon(Icons.chevron_left_rounded, color: nova.textTertiary, size: 20),
                                  ),
                                ],
                              ),
                              onTap: () => setSheetState(() => showNotificationsMenu = true),
                            )
                          else
                            ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              leading: Icon(isMuted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined),
                              title: Text(isMuted ? 'باصدا کردن اعلان‌ها' : 'بی‌صدا کردن اعلان‌ها'),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                state.setChatNotifyMode(widget.chatId, isMuted ? 'all' : 'muted');
                              },
                            ),
                          if (!chat.isGroup && !chat.isSavedMessages && !chat.isOfficialChannel)
                            ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              leading: Icon(Icons.block_rounded, color: AppPalette.danger(context)),
                              title: Text(
                                state.isUserBlocked(chat.otherUser.chatId) ? 'آنبلاک کردن' : 'بلاک کردن',
                                style: TextStyle(color: AppPalette.danger(context)),
                              ),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                state.toggleBlockUser(chat.otherUser);
                              },
                            ),
                          if (chat.isGroup && !chat.isOfficialChannel) ...[
                            ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              leading: Icon(Icons.logout_rounded, color: nova.textPrimary),
                              title: const Text('خروج از گروه'),
                              onTap: () async {
                                Navigator.of(ctx).pop();
                                await state.leaveGroup(widget.chatId);
                                if (mounted) Navigator.of(context).pop();
                              },
                            ),
                            if (chat.otherUser.createdBy == state.currentUser?.chatId ||
                                (state.currentUser?.adminLevel ?? '').isNotEmpty)
                              ListTile(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                leading: Icon(Icons.delete_outline_rounded, color: AppPalette.danger(context)),
                                title: Text(
                                  'حذف گروه',
                                  style: TextStyle(color: AppPalette.danger(context)),
                                ),
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  state.deleteChat(widget.chatId);
                                  Navigator.of(context).pop();
                                },
                              ),
                          ] else if (!chat.isSavedMessages && !chat.isOfficialChannel)
                            ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              leading: Icon(Icons.delete_outline_rounded, color: AppPalette.danger(context)),
                              title: Text(
                                'حذف گفتگو',
                                style: TextStyle(color: AppPalette.danger(context)),
                              ),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                state.deleteChat(widget.chatId);
                                Navigator.of(context).pop();
                              },
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  _BubbleShape _shapeForIndex(List<ChatMessage> messages, int chronologicalIdx) {
    final cur = messages[chronologicalIdx];
    if (cur.systemType != null && cur.systemType!.isNotEmpty) return _BubbleShape.single;
    final prevSame = chronologicalIdx > 0 &&
        messages[chronologicalIdx - 1].senderId == cur.senderId &&
        messages[chronologicalIdx - 1].systemType == null &&
        (cur.timestamp - messages[chronologicalIdx - 1].timestamp).abs() < 300000;
    final nextSame = chronologicalIdx < messages.length - 1 &&
        messages[chronologicalIdx + 1].senderId == cur.senderId &&
        messages[chronologicalIdx + 1].systemType == null &&
        (messages[chronologicalIdx + 1].timestamp - cur.timestamp).abs() < 300000;

    if (!prevSame && !nextSame) return _BubbleShape.single;
    if (!prevSame && nextSame) return _BubbleShape.first;
    if (prevSame && nextSame) return _BubbleShape.middle;
    return _BubbleShape.last;
  }

  static final RegExp _emojiRunRegex = RegExp(
    r'^(?:[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}️]+|\s)+$',
    unicode: true,
  );

  bool _isPureEmojiMessage(ChatMessage msg) {
    if (msg.file != null || msg.ticTacToe != null || msg.chessInvite != null || msg.replyTo != null) {
      return false;
    }
    final t = msg.text.trim();
    if (t.isEmpty || t.characters.length > 5) return false;
    return _emojiRunRegex.hasMatch(t);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;
    final headerTop = pad.top + (hasMusic ? 60.0 : 8.0);

    final chat = state.chats.firstWhere(
      (c) => c.id == widget.chatId,
      orElse: () =>
          state.pendingDirectThreads[widget.chatId] ??
          ChatThread(
            id: widget.chatId,
            otherUser: AppUser(chatId: widget.chatId, username: '', name: 'گفتگو'),
          ),
    );
    final messages = state.messagesByChat[widget.chatId] ?? const <ChatMessage>[];
    final isBlocked = !chat.isGroup && state.isUserBlocked(chat.otherUser.chatId);
    final isReadOnly = chat.isOfficialChannel && state.currentUser?.adminLevel != 'admin0';

    final typingSet = state.typingUsersByChat[widget.chatId];
    final uploadingSet = state.uploadingUsersByChat[widget.chatId];
    final isActivity = (typingSet != null && typingSet.isNotEmpty) || (uploadingSet != null && uploadingSet.isNotEmpty);

    String subtitle = '';
    if (typingSet != null && typingSet.isNotEmpty) {
      subtitle = 'در حال نوشتن...';
    } else if (uploadingSet != null && uploadingSet.isNotEmpty) {
      subtitle = 'در حال ارسال فایل...';
    } else if (chat.isOfficialChannel) {
      subtitle = 'کانال رسمی NovaRoom';
    } else if (chat.isGroup) {
      subtitle = _groupMembers.isNotEmpty
          ? '${toPersianDigits(_groupMembers.where((m) => m.online).length)} آنلاین • ${toPersianDigits(_groupMembers.length)} عضو'
          : 'گروه';
    } else if (!chat.isSavedMessages) {
      subtitle = formatLastSeenText(
        lastSeen: chat.otherUser.lastSeen,
        lastSeenCategory: chat.otherUser.lastSeenCategory,
        online: chat.otherUser.online,
        hideOnline: chat.otherUser.hideOnlineStatus || isBlocked || chat.otherUser.blockedByOther,
      );
    }

    final mentionCandidates = _showMentionOverlay
        ? _groupMembers
            .where((m) =>
                m.chatId != state.currentUser?.chatId &&
                (m.username.toLowerCase().contains(_mentionQuery) || m.name.toLowerCase().contains(_mentionQuery)))
            .take(5)
            .toList()
        : const <AppUser>[];

    final pinnedOffset = chat.pinnedMessage != null ? 56.0 : 0.0;

    return PopScope(
      canPop: !_selectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionMode) {
          setState(() {
            _selectionMode = false;
            _selectedIds.clear();
          });
        } else if (didPop) {
          state.closeActiveChat();
        }
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        body: Stack(
          children: [
            Positioned.fill(
              child: ChatWallpaperLayer(
                patternId: state.wallpaperId,
                intensity: state.wallpaperIntensity,
                scale: state.wallpaperScale,
                tintId: state.wallpaperTintId,
                blur: state.wallpaperBlur,
              ),
            ),
            Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      messages.isEmpty && state.loadingOlderByChat[widget.chatId] == true
                          ? const ChatMessagesSkeleton()
                          : ListView.builder(
                              controller: _scrollCtrl,
                              reverse: true,
                              physics: const AlwaysScrollableScrollPhysics(parent: NovaBouncingScrollPhysics()),
                              padding: EdgeInsets.fromLTRB(
                                10,
                                headerTop + 68 + pinnedOffset,
                                10,
                                14,
                              ),
                              itemCount: messages.length + (state.loadingOlderByChat[widget.chatId] == true ? 1 : 0),
                              itemBuilder: (ctx, revIdx) {
                                if (state.loadingOlderByChat[widget.chatId] == true && revIdx == messages.length) {
                                  return Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Center(child: CircularProgressIndicator(color: nova.accent)),
                                  );
                                }
                                final idx = messages.length - 1 - revIdx;
                                final msg = messages[idx];
                                final prev = idx > 0 ? messages[idx - 1] : null;
                                final showDate = prev == null || !isSameJalaliDay(prev.timestamp, msg.timestamp);
                                final shape = _shapeForIndex(messages, idx);

                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (showDate) _datePill(nova, msg.timestamp),
                                    _buildMessageRow(context, state, nova, chat, msg, shape),
                                  ],
                                );
                              },
                            ),
                      if (_showScrollToBottom)
                        Positioned(
                          right: 14,
                          bottom: 14,
                          child: GlassSurface(
                            borderRadius: BorderRadius.circular(999),
                            child: NovaTapButton(
                              onPressed: () {
                                _scrollCtrl.animateTo(
                                  0,
                                  duration: MotionCurves.standardDuration,
                                  curve: MotionCurves.standard,
                                );
                              },
                              padding: const EdgeInsets.all(10),
                              borderRadius: BorderRadius.circular(999),
                              child: Icon(Icons.keyboard_arrow_down_rounded, color: nova.textPrimary, size: 22),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (mentionCandidates.isNotEmpty)
                  _buildMentionOverlay(nova, mentionCandidates),
                _buildComposerArea(context, state, nova, chat, isBlocked, isReadOnly, pad),
              ],
            ),
            if (hasMusic)
              Positioned(
                top: pad.top + 4,
                left: 0,
                right: 0,
                child: const MiniMusicPlayer(),
              ),
            Positioned(
              top: headerTop,
              left: 12,
              right: 12,
              child: _selectionMode
                  ? _buildSelectionHeader(state, nova, messages)
                  : _buildFloatingHeader(context, state, nova, chat, subtitle, isActivity),
            ),
            if (chat.pinnedMessage != null)
              Positioned(
                top: headerTop + 60,
                left: 14,
                right: 14,
                child: _buildPinnedBar(state, nova, chat),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingHeader(
    BuildContext context,
    AppState state,
    NovaColors nova,
    ChatThread chat,
    String subtitle,
    bool isActivity,
  ) {
    return Row(
      children: [
        if (!chat.isSavedMessages && !chat.isOfficialChannel)
          GlassSurface(
            borderRadius: BorderRadius.circular(999),
            child: NovaTapButton(
              onPressed: () => _showChatHeaderMenu(chat),
              padding: const EdgeInsets.all(11),
              borderRadius: BorderRadius.circular(999),
              child: Icon(Icons.more_vert_rounded, color: nova.textPrimary, size: 22),
            ),
          )
        else
          const SizedBox(width: 44),
        const SizedBox(width: 8),
        Expanded(
          child: Center(
            child: GlassSurface(
              borderRadius: BorderRadius.circular(999),
              child: NovaTapButton(
                onPressed: () {
                  if (chat.isSavedMessages || chat.isOfficialChannel) return;
                  Navigator.of(context).push(
                    novaPageRoute(
                      visualEffects: state.visualEffects,
                      builder: (_) => ContactGroupInfoScreen(
                        user: chat.otherUser,
                        chatId: chat.id,
                        membershipClosed: chat.membershipClosed,
                        onOpenChat: (newId) {
                          if (widget.onSwitchChat != null) {
                            widget.onSwitchChat!(newId);
                          } else {
                            state.openChat(newId);
                            Navigator.of(context).pushReplacement(
                              novaPageRoute(
                                visualEffects: state.visualEffects,
                                builder: (_) => ChatRoomScreen(chatId: newId),
                              ),
                            );
                          }
                        },
                        onLeftGroup: () => Navigator.of(context).pop(),
                      ),
                    ),
                  );
                },
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                borderRadius: BorderRadius.circular(999),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EncryptedAvatar(
                      avatar: chat.otherUser.avatar,
                      name: chat.otherUser.name,
                      size: 38,
                      online: chat.otherUser.online && !chat.otherUser.hideOnlineStatus,
                      showOnlineDot: !chat.isGroup && !chat.isSavedMessages && !chat.isOfficialChannel,
                      isGroup: chat.isGroup,
                      isSavedMessages: chat.isSavedMessages,
                      isOfficialChannel: chat.isOfficialChannel,
                      isChessChampion: chat.otherUser.isChessChampion,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  chat.isSavedMessages ? 'پیام‌های ذخیره شده' : chat.otherUser.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: nova.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (chat.otherUser.verified) ...[
                                const SizedBox(width: 4),
                                const VerifiedBadge(size: 14),
                              ],
                              if (!chat.isGroup &&
                                  !chat.isSavedMessages &&
                                  !chat.isOfficialChannel &&
                                  (chat.otherUser.isChessChampion ||
                                      state.chessChampion?.chatId == chat.otherUser.chatId)) ...[
                                const SizedBox(width: 4),
                                const ChessChampionBadge(size: 17.5),
                              ],
                            ],
                          ),
                          if (subtitle.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isActivity) ...[
                                  PulseTypingDots(color: nova.accent, dotSize: 3.5),
                                  const SizedBox(width: 5),
                                ],
                                Flexible(
                                  child: Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isActivity || chat.otherUser.online
                                          ? nova.accent
                                          : nova.textSecondary,
                                    ),
                                  ),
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
          ),
        ),
        const SizedBox(width: 8),
        GlassSurface(
          borderRadius: BorderRadius.circular(999),
          child: NovaTapButton(
            onPressed: () {
              state.closeActiveChat();
              Navigator.of(context).pop();
            },
            padding: const EdgeInsets.all(11),
            borderRadius: BorderRadius.circular(999),
            child: Icon(Icons.chevron_right_rounded, color: nova.textPrimary, size: 24),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectionHeader(AppState state, NovaColors nova, List<ChatMessage> messages) {
    return GlassSurface(
      borderRadius: BorderRadius.circular(999),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          NovaTapButton(
            onPressed: () {
              setState(() {
                _selectionMode = false;
                _selectedIds.clear();
              });
            },
            padding: const EdgeInsets.all(8),
            borderRadius: BorderRadius.circular(999),
            child: Icon(Icons.close_rounded, color: nova.textPrimary, size: 21),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${toPersianDigits(_selectedIds.length)} پیام انتخاب شده',
              style: TextStyle(color: nova.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
          ),
          NovaTapButton(
            onPressed: _selectedIds.isEmpty
                ? null
                : () {
                    final selectedTexts = messages
                        .where((m) => _selectedIds.contains(m.id) && m.text.isNotEmpty)
                        .map((m) => m.text)
                        .join('\n');
                    if (selectedTexts.isNotEmpty) {
                      Clipboard.setData(ClipboardData(text: selectedTexts));
                    }
                    setState(() {
                      _selectionMode = false;
                      _selectedIds.clear();
                    });
                  },
            padding: const EdgeInsets.all(8),
            borderRadius: BorderRadius.circular(999),
            child: Icon(Icons.copy_rounded, color: nova.textPrimary, size: 20),
          ),
          NovaTapButton(
            onPressed: _selectedIds.isEmpty
                ? null
                : () {
                    final selectedMsgs = messages.where((m) => _selectedIds.contains(m.id)).toList();
                    _showForwardSheet(selectedMsgs);
                  },
            padding: const EdgeInsets.all(8),
            borderRadius: BorderRadius.circular(999),
            child: Icon(Icons.forward_rounded, color: nova.textPrimary, size: 20),
          ),
          NovaTapButton(
            onPressed: _selectedIds.isEmpty
                ? null
                : () {
                    final ids = _selectedIds.toList();
                    setState(() {
                      _selectionMode = false;
                      _selectedIds.clear();
                    });
                    state.batchDeleteMessages(widget.chatId, ids);
                  },
            padding: const EdgeInsets.all(8),
            borderRadius: BorderRadius.circular(999),
            child: Icon(Icons.delete_outline_rounded, color: AppPalette.danger(context), size: 21),
          ),
        ],
      ),
    );
  }

  Widget _buildPinnedBar(AppState state, NovaColors nova, ChatThread chat) {
    final pinned = chat.pinnedMessage!;
    final canUnpin = !chat.isOfficialChannel &&
        (chat.isSavedMessages || !chat.isGroup || state.currentUser?.adminLevel != null);

    return GlassSurface(
      borderRadius: BorderRadius.circular(18),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 28,
            decoration: BoxDecoration(
              color: nova.accent,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.push_pin_rounded, size: 15, color: nova.accent),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'پیام سنجاق شده',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: nova.accent),
                ),
                Text(
                  pinned.text.isNotEmpty ? pinned.text : 'فایل یا رسانه',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: nova.textPrimary),
                ),
              ],
            ),
          ),
          if (canUnpin)
            NovaTapButton(
              onPressed: () => state.unpinChatMessage(widget.chatId),
              padding: const EdgeInsets.all(6),
              borderRadius: BorderRadius.circular(999),
              child: Icon(Icons.close_rounded, size: 17, color: nova.textSecondary),
            ),
        ],
      ),
    );
  }

  Widget _datePill(NovaColors nova, int timestamp) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: nova.isDark ? 0.56 : 0.44),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            formatChatDateLabel(timestamp),
            style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageRow(
    BuildContext context,
    AppState state,
    NovaColors nova,
    ChatThread chat,
    ChatMessage msg,
    _BubbleShape shape,
  ) {
    if (msg.systemType != null && msg.systemType!.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              msg.text,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
      );
    }

    final isMine = msg.senderId == state.currentUser?.chatId;
    final selected = _selectedIds.contains(msg.id);
    final hasTail = shape == _BubbleShape.single || shape == _BubbleShape.last;
    final showSenderName = chat.isGroup &&
        !isMine &&
        (shape == _BubbleShape.single || shape == _BubbleShape.first) &&
        msg.senderName != null &&
        msg.senderName!.isNotEmpty;
    final showGroupAvatar = chat.isGroup && !isMine && hasTail;
    final pureEmoji = _isPureEmojiMessage(msg);

    final topGap = (shape == _BubbleShape.first || shape == _BubbleShape.single) ? 6.0 : 2.0;
    final outerR = state.messageBubbleRadius;
    final innerR = outerR < 10 ? outerR * 0.6 : 6.0;
    final tailR = outerR < 8 ? outerR * 0.5 : 4.0;

    final radius = isMine
        ? BorderRadius.only(
            topLeft: Radius.circular(outerR),
            topRight: Radius.circular(shape == _BubbleShape.middle || shape == _BubbleShape.last ? innerR : outerR),
            bottomLeft: Radius.circular(outerR),
            bottomRight: Radius.circular(
              shape == _BubbleShape.single || shape == _BubbleShape.last ? tailR : innerR,
            ),
          )
        : BorderRadius.only(
            topLeft: Radius.circular(shape == _BubbleShape.middle || shape == _BubbleShape.last ? innerR : outerR),
            topRight: Radius.circular(outerR),
            bottomLeft: Radius.circular(
              shape == _BubbleShape.single || shape == _BubbleShape.last ? tailR : innerR,
            ),
            bottomRight: Radius.circular(outerR),
          );

    final bubbleColor = isMine ? nova.accent : nova.incomingBubble;

    Widget bubbleContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSenderName)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              msg.senderName!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppPalette.senderColor(context, msg.senderId),
              ),
            ),
          ),
        if (msg.forwardedFrom != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'فوروارد شده از ${msg.forwardedFrom!.name}',
              style: TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: isMine ? Colors.white.withValues(alpha: 0.85) : nova.accent,
              ),
            ),
          ),
        if (msg.replyTo != null)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isMine ? Colors.white.withValues(alpha: 0.18) : nova.bgTertiary,
              borderRadius: BorderRadius.circular(10),
              border: Border(
                right: BorderSide(color: isMine ? Colors.white : nova.accent, width: 3),
              ),
            ),
            child: Text(
              msg.replyTo!.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: isMine ? Colors.white : nova.textPrimary,
              ),
            ),
          ),
        if (msg.file != null)
          Padding(
            padding: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 6 : 2),
            child: _EncryptedFileBubble(
              chatId: widget.chatId,
              file: msg.file!,
              isMine: isMine,
              uploadPhase: msg.uploadPhase,
              uploadProgress: msg.uploadProgress,
            ),
          ),
        if (msg.chessInvite != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _ChessInviteBubble(
              invite: msg.chessInvite!,
              isMine: isMine,
              accent: nova.accent,
              onOpenGame: _openChessGame,
            ),
          ),
        if (msg.ticTacToe != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _TicTacToeBubble(
              chatId: widget.chatId,
              messageId: msg.id,
              game: msg.ticTacToe!,
              currentUserId: state.currentUser?.chatId ?? '',
              isMine: isMine,
              onUpdated: (next) {
                final list = state.messagesByChat[widget.chatId];
                if (list != null) {
                  final i = list.indexWhere((m) => m.id == msg.id);
                  if (i != -1) {
                    list[i] = list[i].copyWith(ticTacToe: next);
                    state.refreshUi();
                  }
                }
              },
            ),
          ),
        if (msg.text.isNotEmpty)
          Text(
            msg.text,
            textDirection: isLtrText(msg.text) ? TextDirection.ltr : TextDirection.rtl,
            style: pureEmoji
                ? TextStyle(fontSize: msg.text.characters.length == 1 ? 56 : 42, height: 1.15)
                : TextStyle(
                    color: isMine ? Colors.white : nova.textPrimary,
                    fontSize: state.messageFontSize,
                    height: 1.45,
                  ),
          ),
        if (msg.reactions.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: msg.reactions.map((r) {
              final reactedByMe = r.userIds.contains(state.currentUser?.chatId);
              return NovaTapButton(
                onPressed: () => state.toggleReaction(widget.chatId, msg.id, r.emoji),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                borderRadius: BorderRadius.circular(999),
                color: reactedByMe
                    ? (isMine ? Colors.white.withValues(alpha: 0.28) : nova.accentSoft)
                    : (isMine ? Colors.white.withValues(alpha: 0.14) : nova.bgTertiary),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(r.emoji, style: const TextStyle(fontSize: 13)),
                    const SizedBox(width: 4),
                    Text(
                      toPersianDigits(r.userIds.length),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isMine ? Colors.white : (reactedByMe ? nova.accent : nova.textSecondary),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 3),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (msg.edited)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 4),
                child: Text(
                  'ویرایش شده',
                  style: TextStyle(
                    fontSize: 10,
                    color: pureEmoji
                        ? nova.textSecondary
                        : (isMine ? Colors.white70 : nova.textTertiary),
                  ),
                ),
              ),
            if (chat.isOfficialChannel && msg.seenCount > 0) ...[
              Icon(Icons.visibility_outlined, size: 12, color: isMine ? Colors.white70 : nova.textTertiary),
              const SizedBox(width: 2),
              Text(
                toPersianDigits(msg.seenCount),
                style: TextStyle(fontSize: 10.5, color: isMine ? Colors.white70 : nova.textTertiary),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              formatChatListTime(msg.timestamp),
              style: TextStyle(
                fontSize: 10.5,
                color: pureEmoji
                    ? nova.textSecondary
                    : (isMine ? Colors.white70 : nova.textTertiary),
              ),
            ),
            if (isMine && !chat.isOfficialChannel) ...[
              const SizedBox(width: 4),
              TelegramCheckmark(
                status: msg.deliveryStatus == 'sending' ? 'sending' : (msg.seen ? 'seen' : 'sent'),
                color: pureEmoji ? nova.accent : Colors.white.withValues(alpha: 0.85),
                size: 13.5,
              ),
            ],
          ],
        ),
      ],
    );

    final Widget styledBubble = pureEmoji
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: bubbleContent,
          )
        : Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  gradient: isMine
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [nova.accent, AppPalette.darken(nova.accent, 0.08)],
                        )
                      : null,
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: nova.isDark ? 0.25 : 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: bubbleContent,
              ),
              if (hasTail)
                Positioned(
                  bottom: 0,
                  right: isMine ? -6 : null,
                  left: isMine ? null : -6,
                  child: CustomPaint(
                    size: const Size(10, 16),
                    painter: _BubbleTailPainter(
                      color: isMine ? AppPalette.darken(nova.accent, 0.07) : nova.incomingBubble,
                      isMine: isMine,
                    ),
                  ),
                ),
            ],
          );

    return SwipeToReply(
      enabled: !_selectionMode,
      onReply: () {
        setState(() {
          _editingMessage = null;
          _replyTo = MessageReply(
            id: msg.id,
            senderId: msg.senderId,
            text: msg.text.isNotEmpty ? msg.text : (msg.file?.fileName ?? 'فایل'),
            isQuote: false,
          );
        });
        _focusNode.requestFocus();
      },
      child: Padding(
        padding: EdgeInsets.only(top: topGap, left: 4, right: 4),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisAlignment: isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (_selectionMode)
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 8),
                  child: Icon(
                    selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: selected ? nova.accent : nova.textTertiary,
                    size: 22,
                  ),
                ),
              if (chat.isGroup && !isMine)
                SizedBox(
                  width: 38,
                  child: showGroupAvatar
                      ? Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: EncryptedAvatar(
                            avatar: null,
                            name: msg.senderName ?? '?',
                            size: 32,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              GestureDetector(
                onTap: () {
                  if (_selectionMode) {
                    setState(() {
                      if (selected) {
                        _selectedIds.remove(msg.id);
                      } else if (_selectedIds.length < 30) {
                        _selectedIds.add(msg.id);
                      }
                    });
                  } else {
                    _showMessageMenu(msg, chat, isMine);
                  }
                },
                onLongPress: () {
                  if (!_selectionMode) {
                    HapticFeedback.mediumImpact();
                    setState(() {
                      _selectionMode = true;
                      _selectedIds.add(msg.id);
                    });
                  }
                },
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: styledBubble,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMentionOverlay(NovaColors nova, List<AppUser> candidates) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: nova.borderSecondary, width: 0.7),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 14),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: candidates.map((m) {
          return ListTile(
            dense: true,
            leading: EncryptedAvatar(avatar: m.avatar, name: m.name, size: 32),
            title: Text(m.name, style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600)),
            trailing: Text('@${m.username}', textDirection: TextDirection.ltr, style: TextStyle(color: nova.accent, fontSize: 12)),
            onTap: () => _insertMention(m),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildComposerArea(
    BuildContext context,
    AppState state,
    NovaColors nova,
    ChatThread chat,
    bool isBlocked,
    bool isReadOnly,
    EdgeInsets pad,
  ) {
    if (isBlocked) {
      return Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, pad.bottom + 12),
        color: nova.bgSecondary,
        child: Center(
          child: Text(
            'امکان ارسال پیام وجود ندارد',
            style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
    if (isReadOnly) {
      final isMuted = state.getChatNotifyMode(widget.chatId) == 'muted';
      return Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, pad.bottom + 12),
        color: nova.bgSecondary,
        child: NovaTapButton(
          onPressed: () => state.setChatNotifyMode(widget.chatId, isMuted ? 'all' : 'muted'),
          color: nova.accentSoft,
          borderRadius: BorderRadius.circular(9999),
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Center(
            child: Text(
              isMuted ? 'باصدا کردن اعلان‌ها' : 'بی‌صدا کردن اعلان‌ها',
              style: TextStyle(color: nova.accent, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
    }

    final hasText = _textCtrl.text.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.fromLTRB(10, 4, 10, pad.bottom + 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyTo != null || _editingMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: GlassSurface(
                borderRadius: BorderRadius.circular(18),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 28,
                      decoration: BoxDecoration(color: nova.accent, borderRadius: BorderRadius.circular(999)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _editingMessage != null
                                ? 'در حال ویرایش'
                                : (_replyTo!.isQuote ? 'در حال پاسخ به نقل‌قول' : 'در حال پاسخ'),
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: nova.accent),
                          ),
                          Text(
                            _editingMessage != null ? _editingMessage!.text : _replyTo!.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: nova.textPrimary),
                          ),
                        ],
                      ),
                    ),
                    NovaTapButton(
                      onPressed: () {
                        setState(() {
                          _replyTo = null;
                          if (_editingMessage != null) {
                            _editingMessage = null;
                            _textCtrl.clear();
                          }
                        });
                      },
                      padding: const EdgeInsets.all(6),
                      borderRadius: BorderRadius.circular(999),
                      child: Icon(Icons.close_rounded, size: 18, color: nova.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GlassSurface(
                borderRadius: BorderRadius.circular(999),
                child: NovaTapButton(
                  onPressed: () => _openAttachmentsSheet(chat),
                  padding: const EdgeInsets.all(11),
                  borderRadius: BorderRadius.circular(999),
                  child: Icon(Icons.attach_file_rounded, color: nova.textPrimary, size: 22),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(25),
                  child: TextField(
                    controller: _textCtrl,
                    focusNode: _focusNode,
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: state.sendByEnter ? TextInputAction.send : TextInputAction.newline,
                    onSubmitted: state.sendByEnter ? (_) => _sendOrSaveEdit() : null,
                    onChanged: _onTextChanged,
                    style: TextStyle(color: nova.textPrimary, fontSize: state.messageFontSize),
                    decoration: InputDecoration(
                      hintText: 'پیام...',
                      hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14.5),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              NovaTapButton(
                onPressed: hasText ? _sendOrSaveEdit : null,
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: MotionCurves.fast,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: hasText ? nova.accent : nova.glassElevated,
                    shape: BoxShape.circle,
                    border: hasText ? null : Border.all(color: nova.glassBorder, width: 0.7),
                  ),
                  child: Icon(
                    _editingMessage != null ? Icons.check_rounded : Icons.arrow_upward_rounded,
                    color: hasText ? Colors.white : nova.textTertiary,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  final Color color;
  final bool isMine;

  const _BubbleTailPainter({required this.color, required this.isMine});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path();
    if (isMine) {
      path.moveTo(0, size.height);
      path.quadraticBezierTo(size.width * 0.55, size.height, size.width, size.height);
      path.quadraticBezierTo(size.width * 0.35, size.height * 0.6, size.width * 0.25, 0);
      path.lineTo(0, 0);
      path.close();
    } else {
      path.moveTo(size.width, size.height);
      path.quadraticBezierTo(size.width * 0.45, size.height, 0, size.height);
      path.quadraticBezierTo(size.width * 0.65, size.height * 0.6, size.width * 0.75, 0);
      path.lineTo(size.width, 0);
      path.close();
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.isMine != isMine;
}

class _EncryptedFileBubble extends StatefulWidget {
  final String chatId;
  final FileMetadata file;
  final bool isMine;
  final String? uploadPhase;
  final int uploadProgress;

  const _EncryptedFileBubble({
    required this.chatId,
    required this.file,
    required this.isMine,
    this.uploadPhase,
    this.uploadProgress = 0,
  });

  @override
  State<_EncryptedFileBubble> createState() => _EncryptedFileBubbleState();
}

class _EncryptedFileBubbleState extends State<_EncryptedFileBubble> {
  Uint8List? _imageBytes;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.file.isImage && widget.uploadPhase == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (AppScope.read(context).autoDownloadImages) {
          _loadImage();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant _EncryptedFileBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.fileId != widget.file.fileId && widget.file.isImage && widget.uploadPhase == null) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final state = AppScope.read(context);
    final bytes = await state.files.fetchAndDecryptChatFile(chatId: widget.chatId, file: widget.file);
    if (!mounted) return;
    setState(() {
      _imageBytes = bytes;
      _loading = false;
      _failed = bytes == null;
    });
  }

  Future<void> _openVideo() async {
    final state = AppScope.read(context);
    setState(() => _loading = true);
    final bytes = await state.files.fetchAndDecryptChatFile(chatId: widget.chatId, file: widget.file);
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _loading = false);
      return;
    }
    final temp = await state.files.ensureLocalTempFile(widget.file.fileName, bytes);
    if (!mounted) return;
    setState(() => _loading = false);
    await Navigator.of(context).push(
      novaPageRoute(
        fromBottom: true,
        visualEffects: state.visualEffects,
        builder: (_) => VideoMediaViewerScreen(file: temp, title: widget.file.fileName),
      ),
    );
  }

  Future<void> _saveOrInspectFile() async {
    final state = AppScope.read(context);
    setState(() => _loading = true);
    final bytes = await state.files.fetchAndDecryptChatFile(chatId: widget.chatId, file: widget.file);
    if (!mounted) return;
    setState(() => _loading = false);
    if (bytes == null) {
      return;
    }
    await state.files.ensureLocalTempFile(widget.file.fileName, bytes);
    if (!mounted) return;
    if (widget.file.mimeType.startsWith('text/') ||
        widget.file.fileName.endsWith('.txt') ||
        widget.file.fileName.endsWith('.json')) {
      final content = utf8.decode(bytes, allowMalformed: true);
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(widget.file.fileName),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: SingleChildScrollView(
              child: Text(content, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12)),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('بستن')),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final fg = widget.isMine ? Colors.white : nova.textPrimary;
    final sub = widget.isMine ? Colors.white70 : nova.textSecondary;

    if (widget.uploadPhase != null) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: widget.isMine ? Colors.white.withValues(alpha: 0.16) : nova.bgTertiary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg)),
            const SizedBox(width: 8),
            Text(
              widget.uploadPhase == 'encrypting'
                  ? 'در حال رمزنگاری...'
                  : 'آپلود ${toPersianDigits(widget.uploadProgress)}%',
              style: TextStyle(fontSize: 12.5, color: fg),
            ),
          ],
        ),
      );
    }

    if (widget.file.isImage) {
      return GestureDetector(
        onTap: () {
          if (_imageBytes != null) {
            Navigator.of(context).push(
              novaPageRoute(
                fromBottom: true,
                visualEffects: state.visualEffects,
                builder: (_) => ImageMediaViewerScreen(bytes: _imageBytes!, title: widget.file.fileName),
              ),
            );
          } else {
            _loadImage();
          }
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: _imageBytes != null
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280, minWidth: 160),
                  child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                )
              : Container(
                  width: 210,
                  height: 150,
                  color: widget.isMine ? Colors.white.withValues(alpha: 0.16) : nova.bgTertiary,
                  child: Center(
                    child: _loading
                        ? CircularProgressIndicator(strokeWidth: 2.2, color: fg)
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_failed ? Icons.warning_amber_rounded : Icons.image_outlined, color: fg, size: 28),
                              const SizedBox(height: 6),
                              Text(_failed ? 'تلاش مجدد' : 'مشاهده تصویر', style: TextStyle(color: fg, fontSize: 12)),
                            ],
                          ),
                  ),
                ),
        ),
      );
    }

    if (widget.file.isAudio) {
      final isThisPlaying = state.playingAudioFile?.fileId == widget.file.fileId && state.audioIsPlaying;
      final isThisLoading = state.playingAudioFile?.fileId == widget.file.fileId && state.audioLoading;
      return NovaTapButton(
        onPressed: () => state.playAudioFile(widget.chatId, widget.file),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        color: widget.isMine ? Colors.white.withValues(alpha: 0.18) : nova.bgTertiary,
        borderRadius: BorderRadius.circular(14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: widget.isMine ? Colors.white : nova.accent,
                shape: BoxShape.circle,
              ),
              child: isThisLoading
                  ? Padding(
                      padding: const EdgeInsets.all(8),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: widget.isMine ? nova.accent : Colors.white,
                      ),
                    )
                  : Icon(
                      isThisPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: widget.isMine ? nova.accent : Colors.white,
                      size: 20,
                    ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 165),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600)),
                  Text(
                    '${formatFileSize(widget.file.fileSize)}${widget.file.duration != null ? ' • ${formatDurationSec(widget.file.duration!)}' : ''}',
                    style: TextStyle(color: sub, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (widget.file.isVideo) {
      return NovaTapButton(
        onPressed: _openVideo,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        color: widget.isMine ? Colors.white.withValues(alpha: 0.18) : nova.bgTertiary,
        borderRadius: BorderRadius.circular(14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: widget.isMine ? Colors.white : nova.accent, shape: BoxShape.circle),
              child: _loading
                  ? Padding(
                      padding: const EdgeInsets.all(9),
                      child: CircularProgressIndicator(strokeWidth: 2, color: widget.isMine ? nova.accent : Colors.white),
                    )
                  : Icon(Icons.play_arrow_rounded, color: widget.isMine ? nova.accent : Colors.white, size: 22),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 165),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600)),
                  Text('ویدیو • ${formatFileSize(widget.file.fileSize)}', style: TextStyle(color: sub, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return NovaTapButton(
      onPressed: _saveOrInspectFile,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      color: widget.isMine ? Colors.white.withValues(alpha: 0.18) : nova.bgTertiary,
      borderRadius: BorderRadius.circular(14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: widget.isMine ? Colors.white : nova.accent, borderRadius: BorderRadius.circular(10)),
            child: _loading
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: CircularProgressIndicator(strokeWidth: 2, color: widget.isMine ? nova.accent : Colors.white),
                  )
                : Icon(Icons.insert_drive_file_rounded, color: widget.isMine ? nova.accent : Colors.white, size: 19),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 165),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600)),
                Text(formatFileSize(widget.file.fileSize), style: TextStyle(color: sub, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChessInviteBubble extends StatelessWidget {
  final ChessInvite invite;
  final bool isMine;
  final Color accent;
  final void Function(String gameId)? onOpenGame;

  const _ChessInviteBubble({
    required this.invite,
    required this.isMine,
    required this.accent,
    this.onOpenGame,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final fg = isMine ? Colors.white : nova.textPrimary;
    final sub = isMine ? Colors.white70 : nova.textSecondary;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isMine ? Colors.white.withValues(alpha: 0.14) : nova.bgTertiary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('♟', style: TextStyle(fontSize: 24, color: fg)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invite.shared ? 'بازی شطرنج' : 'دعوت به بازی شطرنج',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg),
                    ),
                    Text('زمان: ${toPersianDigits(invite.timeControl)}', style: TextStyle(fontSize: 12, color: sub)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          NovaTapButton(
            onPressed: () async {
              final state = AppScope.read(context);
              if (!invite.shared && !isMine) {
                try {
                  await state.api.post('/chess/games/${Uri.encodeComponent(invite.gameId)}/accept');
                } catch (_) {}
              }
              onOpenGame?.call(invite.gameId);
            },
            color: isMine ? Colors.white : accent,
            borderRadius: BorderRadius.circular(9999),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: Text(
                invite.shared ? 'مشاهده بازی' : (isMine ? 'ورود به میز بازی' : 'قبول دعوت و بازی'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isMine ? accent : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicTacToeBubble extends StatefulWidget {
  final String chatId;
  final String messageId;
  final TicTacToeData game;
  final String currentUserId;
  final bool isMine;
  final void Function(TicTacToeData next) onUpdated;

  const _TicTacToeBubble({
    required this.chatId,
    required this.messageId,
    required this.game,
    required this.currentUserId,
    required this.isMine,
    required this.onUpdated,
  });

  @override
  State<_TicTacToeBubble> createState() => _TicTacToeBubbleState();
}

class _TicTacToeBubbleState extends State<_TicTacToeBubble> {
  bool _busy = false;

  Future<void> _tapCell(int idx) async {
    if (_busy || widget.game.status != 'playing' || widget.game.board[idx].isNotEmpty) return;
    final state = AppScope.read(context);
    setState(() => _busy = true);
    try {
      final res = await state.api.post(
        '/tictactoe/games/${Uri.encodeComponent(widget.messageId)}/move',
        body: {'cell': idx},
      );
      if (res is Map && res['ticTacToe'] is Map) {
        widget.onUpdated(TicTacToeData.fromJson(Map<String, dynamic>.from(res['ticTacToe'])));
      }
    } on ApiException catch (e) {
      if (e.data != null && e.data!['ticTacToe'] is Map) {
        widget.onUpdated(TicTacToeData.fromJson(Map<String, dynamic>.from(e.data!['ticTacToe'])));
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final nova = AppPalette.of(context);
    final isX = g.playerX == widget.currentUserId;
    final isO = g.playerO == widget.currentUserId;
    final mySymbol = isX ? 'X' : (isO ? 'O' : null);
    final canJoinAsO = g.status == 'playing' && g.playerO == null && !isX && g.turn == 'O';
    final isMyTurn = g.status == 'playing' && (mySymbol == g.turn || canJoinAsO);

    final fg = widget.isMine ? Colors.white : nova.textPrimary;
    final sub = widget.isMine ? Colors.white70 : nova.textSecondary;

    final turnName = g.turn == 'X' ? g.playerXName : (g.playerOName ?? 'حریف');
    final winnerName = g.winner == 'X' ? g.playerXName : (g.playerOName ?? 'حریف');
    final statusText = g.status == 'finished'
        ? (g.winner == 'draw' ? 'مساوی شد' : 'برنده: $winnerName')
        : (isMyTurn ? 'نوبت شما (${canJoinAsO ? 'O' : mySymbol})' : 'نوبت $turnName');

    return SizedBox(
      width: 204,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('دوز', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: fg)),
              Text(statusText, style: TextStyle(fontSize: 11.5, color: sub)),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
            ),
            itemCount: 9,
            itemBuilder: (ctx, i) {
              final cell = i < g.board.length ? g.board[i] : '';
              final isWinCell = g.winLine?.contains(i) == true;
              final cellBg = isWinCell
                  ? const Color(0xFF22C55E)
                  : (widget.isMine ? Colors.white.withValues(alpha: 0.18) : nova.bgTertiary);
              return NovaTapButton(
                onPressed: (isMyTurn && cell.isEmpty && !_busy) ? () => _tapCell(i) : null,
                color: cellBg,
                borderRadius: BorderRadius.circular(12),
                child: Center(
                  child: Text(
                    cell == 'X' ? '✕' : (cell == 'O' ? '◯' : ''),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: isWinCell
                          ? Colors.white
                          : (cell == 'X' ? const Color(0xFFE11D48) : nova.accent),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
