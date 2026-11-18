import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/media_viewers.dart';
import '../widgets/screen_transition.dart';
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

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _scrollCtrl = ScrollController();
  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();

  MessageReply? _replyTo;
  ChatMessage? _editingMessage;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  bool _isTypingLocal = false;
  Timer? _typingStopTimer;
  List<AppUser> _groupMembers = [];
  String _mentionQuery = '';
  bool _showMentionOverlay = false;

  static const List<String> _reactionEmojis = ['👍', '❤️', '😂', '😮', '😢', '🙏', '🔥'];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
    _typingStopTimer?.cancel();
    _scrollCtrl.dispose();
    _textCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadGroupMembers() async {
    final state = AppScope.read(context);
    try {
      final res = await state.api.get('/chats/${Uri.encodeComponent(widget.chatId)}/members');
      if (!mounted) return;
      if (res is Map) {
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
      }
    } catch (_) {}
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 140) {
      AppScope.read(context).loadOlderMessages(widget.chatId);
    }
  }

  void _onTextChanged(String val) {
    final state = AppScope.read(context);
    state.chatDrafts[widget.chatId] = val;

    if (val.trim().isNotEmpty && !_isTypingLocal) {
      _isTypingLocal = true;
      state.ws.sendTyping(widget.chatId, true);
    }
    _typingStopTimer?.cancel();
    _typingStopTimer = Timer(const Duration(seconds: 3), () {
      if (_isTypingLocal) {
        _isTypingLocal = false;
        state.ws.sendTyping(widget.chatId, false);
      }
    });

    if (widget.chatId.startsWith('grp_') && _groupMembers.isNotEmpty) {
      final match = RegExp(r'(?:^|\s)@([a-zA-Z0-9_]*)$').firstMatch(val);
      if (match != null) {
        setState(() {
          _mentionQuery = (match.group(1) ?? '').toLowerCase();
          _showMentionOverlay = true;
        });
      } else if (_showMentionOverlay) {
        setState(() => _showMentionOverlay = false);
      }
    }
    setState(() {});
  }

  void _insertMention(AppUser member) {
    final text = _textCtrl.text;
    final updated = text.replaceFirst(RegExp(r'@([a-zA-Z0-9_]*)$'), '@${member.username} ');
    _textCtrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: updated.length),
    );
    setState(() => _showMentionOverlay = false);
  }

  Future<void> _sendOrSaveEdit() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;
    final state = AppScope.read(context);

    if (_editingMessage != null) {
      final msgId = _editingMessage!.id;
      _textCtrl.clear();
      state.chatDrafts.remove(widget.chatId);
      setState(() => _editingMessage = null);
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
  }

  Future<void> _pickAttachment() async {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('ارسال فایل یا رسانه'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () async {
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
            child: const Text('تصویر از گالری'),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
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
            child: const Text('دوربین'),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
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
            child: const Text('ویدیو از گالری'),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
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
            child: const Text('فایل یا موسیقی'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('انصراف'),
        ),
      ),
    );
  }

  void _showAttachmentPreviewDialog({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) {
    final captionCtrl = TextEditingController();
    final state = AppScope.read(context);
    final accent = state.accentColorFor(context);
    final isImage = mimeType.startsWith('image/');

    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(isImage ? 'ارسال تصویر' : 'ارسال فایل'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isImage)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppPalette.bgPrimary(ctx),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.doc_fill, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                            Text(formatFileSize(bytes.length), style: TextStyle(fontSize: 11, color: AppPalette.textSecondary(ctx))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              CupertinoTextField(
                controller: captionCtrl,
                placeholder: 'توضیحات (اختیاری)...',
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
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

  void _showGamesMenu(ChatThread chat) {
    final state = AppScope.read(context);
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('شروع بازی در گفتگو'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await state.api.post('/tictactoe/games', body: {
                  'chatId': widget.chatId,
                });
              } catch (_) {
                state.showToast('شروع بازی دوز ممکن نشد', type: 'error');
              }
            },
            child: const Text('⭕ بازی دوز (Tic-Tac-Toe)'),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                final createRes = await state.api.post('/chess/games', body: {
                  'color': 'random',
                  'timeControl': '10+0',
                });
                final gameId = (createRes['game']?['id'] ?? '').toString();
                if (gameId.isEmpty) return;
                if (chat.isGroup) {
                  await state.api.post('/chess/games/${Uri.encodeComponent(gameId)}/invite-group', body: {
                    'targetChatId': widget.chatId,
                  });
                } else {
                  await state.api.post('/chess/games/${Uri.encodeComponent(gameId)}/invite', body: {
                    'targetChatId': chat.otherUser.chatId,
                  });
                }
                widget.onOpenChessGame?.call(gameId);
              } catch (e) {
                state.showToast('ارسال دعوت شطرنج ممکن نشد: $e', type: 'error');
              }
            },
            child: const Text('♟ دعوت به بازی شطرنج (۱۰+۰)'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('انصراف'),
        ),
      ),
    );
  }

  void _showMessageMenu(ChatMessage msg, ChatThread chat, bool isMine) {
    final state = AppScope.read(context);
    final isOfficial = chat.isOfficialChannel;
    final canEdit = isMine && msg.text.isNotEmpty && msg.ticTacToe == null && msg.chessInvite == null;
    final canPin = !isOfficial && (chat.isSavedMessages || !chat.isGroup || state.currentUser?.adminLevel != null);

    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: _reactionEmojis.map((emoji) {
                  return IosTapButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      state.toggleReaction(widget.chatId, msg.id, emoji);
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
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
            child: const Text('پاسخ (Reply)'),
          ),
          if (msg.text.isNotEmpty)
            CupertinoActionSheetAction(
              onPressed: () {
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
              child: const Text('نقل‌قول (Quote)'),
            ),
          if (msg.text.isNotEmpty)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                Clipboard.setData(ClipboardData(text: msg.text));
                state.showToast('متن پیام کپی شد', type: 'success');
              },
              child: const Text('کپی متن'),
            ),
          if (canEdit)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                setState(() {
                  _replyTo = null;
                  _editingMessage = msg;
                  _textCtrl.text = msg.text;
                });
                _focusNode.requestFocus();
              },
              child: const Text('ویرایش پیام'),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _showForwardSheet([msg]);
            },
            child: const Text('فوروارد'),
          ),
          if (canPin)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                if (chat.pinnedMessage?.id == msg.id) {
                  state.unpinChatMessage(widget.chatId);
                } else {
                  state.pinChatMessage(widget.chatId, msg.id);
                }
              },
              child: Text(chat.pinnedMessage?.id == msg.id ? 'برداشتن پین' : 'پین کردن پیام'),
            ),
          if (chat.isGroup && isMine)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _showSeenByDialog(msg);
              },
              child: const Text('بازدیدکنندگان پیام'),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _selectionMode = true;
                _selectedIds.add(msg.id);
              });
            },
            child: const Text('انتخاب چندتایی'),
          ),
          if (isMine || state.currentUser?.adminLevel == 'admin0')
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                state.batchDeleteMessages(widget.chatId, [msg.id]);
              },
              child: const Text('حذف پیام'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('انصراف'),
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
          ? (res['seenBy'] as List)
              .whereType<Map>()
              .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : <AppUser>[];
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: Text('دیده شده توسط (${toPersianDigits(viewers.length)})'),
          content: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: viewers.isEmpty
                ? const Text('هنوز کسی این پیام را ندیده است')
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: viewers
                        .map((u) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text('${u.name} (@${u.username})', style: const TextStyle(fontSize: 13)),
                            ))
                        .toList(),
                  ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('بستن'),
            ),
          ],
        ),
      );
    } catch (_) {}
  }

  void _showForwardSheet(List<ChatMessage> msgs) {
    final state = AppScope.read(context);
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        height: 440,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        decoration: BoxDecoration(
          color: AppPalette.bgSecondary(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Text(
                'فوروارد ${toPersianDigits(msgs.length)} پیام به...',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(ctx)),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: state.chats.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final target = state.chats[i];
                    if (target.isOfficialChannel) return const SizedBox.shrink();
                    return IosTapButton(
                      onPressed: () async {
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
                      padding: const EdgeInsets.all(10),
                      backgroundColor: AppPalette.bgPrimary(ctx),
                      borderRadius: BorderRadius.circular(14),
                      child: Row(
                        children: [
                          EncryptedAvatar(
                            avatar: target.otherUser.avatar,
                            name: target.otherUser.name,
                            size: 38,
                            isGroup: target.isGroup,
                            isSavedMessages: target.isSavedMessages,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              target.isSavedMessages ? 'پیام‌های ذخیره شده' : target.otherUser.name,
                              style: TextStyle(color: AppPalette.textPrimary(ctx), fontWeight: FontWeight.w600),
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

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);
    final chat = state.chats.firstWhere(
      (c) => c.id == widget.chatId,
      orElse: () => ChatThread(
        id: widget.chatId,
        otherUser: const AppUser(chatId: '', username: '', name: 'گفتگو'),
      ),
    );
    final messages = state.messagesByChat[widget.chatId] ?? const [];
    final isBlocked = !chat.isGroup && state.isUserBlocked(chat.otherUser.chatId);
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final wallpaper = AppPalette.wallpaperById(state.wallpaperId);
    final bgColors = isDark ? wallpaper.darkColors : wallpaper.lightColors;

    final typingSet = state.typingUsersByChat[widget.chatId];
    final uploadingSet = state.uploadingUsersByChat[widget.chatId];
    String subtitle;
    if (uploadingSet != null && uploadingSet.isNotEmpty) {
      subtitle = 'در حال ارسال فایل...';
    } else if (typingSet != null && typingSet.isNotEmpty) {
      subtitle = 'در حال نوشتن...';
    } else if (chat.isSavedMessages) {
      subtitle = 'فضای ذخیره شخصی';
    } else if (chat.isOfficialChannel) {
      subtitle = 'کانال رسمی نواروم';
    } else if (chat.isGroup) {
      subtitle = '${toPersianDigits(chat.participantIds.length)} عضو';
    } else {
      subtitle = formatLastSeenText(
        lastSeen: chat.otherUser.lastSeen,
        lastSeenCategory: chat.otherUser.lastSeenCategory,
        online: chat.otherUser.online,
        hideOnline: chat.otherUser.hideOnlineStatus || isBlocked || chat.otherUser.blockedByOther,
      );
    }

    final canWrite = !chat.isOfficialChannel && !isBlocked && !chat.otherUser.blockedByOther;
    final mentionCandidates = _showMentionOverlay
        ? _groupMembers
            .where((m) =>
                m.chatId != state.currentUser?.chatId &&
                (m.username.toLowerCase().contains(_mentionQuery) ||
                    m.name.toLowerCase().contains(_mentionQuery)))
            .take(6)
            .toList()
        : const <AppUser>[];

    return CupertinoPageScaffold(
      navigationBar: _selectionMode
          ? CupertinoNavigationBar(
              backgroundColor: AppPalette.glassBar(context),
              middle: Text('${toPersianDigits(_selectedIds.length)} انتخاب شده'),
              leading: IosTapButton(
                onPressed: () => setState(() {
                  _selectionMode = false;
                  _selectedIds.clear();
                }),
                padding: const EdgeInsets.all(6),
                child: const Text('لغو'),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IosTapButton(
                    onPressed: () {
                      final selected = messages.where((m) => _selectedIds.contains(m.id)).toList();
                      if (selected.isNotEmpty) _showForwardSheet(selected);
                    },
                    padding: const EdgeInsets.all(6),
                    child: Icon(CupertinoIcons.arrowshape_turn_up_left, size: 20, color: accent),
                  ),
                  IosTapButton(
                    onPressed: () {
                      final ids = _selectedIds.toList();
                      setState(() {
                        _selectionMode = false;
                        _selectedIds.clear();
                      });
                      state.batchDeleteMessages(widget.chatId, ids);
                    },
                    padding: const EdgeInsets.all(6),
                    child: Icon(CupertinoIcons.trash, size: 20, color: AppPalette.danger(context)),
                  ),
                ],
              ),
            )
          : CupertinoNavigationBar(
              backgroundColor: AppPalette.glassBar(context),
              leading: IosTapButton(
                onPressed: () {
                  state.closeActiveChat();
                  Navigator.of(context).pop();
                },
                padding: const EdgeInsets.all(6),
                child: Icon(CupertinoIcons.chevron_right, color: accent, size: 22),
              ),
              middle: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (chat.isSavedMessages || chat.isOfficialChannel) return;
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) => ContactGroupInfoScreen(
                        user: chat.otherUser,
                        chatId: chat.id,
                        membershipClosed: chat.membershipClosed,
                        onOpenChat: widget.onSwitchChat,
                        onLeftGroup: () => Navigator.of(context).pop(),
                      ),
                    ),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EncryptedAvatar(
                      avatar: chat.otherUser.avatar,
                      name: chat.otherUser.name,
                      size: 34,
                      online: chat.otherUser.online && !chat.otherUser.hideOnlineStatus,
                      showOnlineDot: !chat.isGroup && !chat.isSavedMessages && !chat.isOfficialChannel,
                      isGroup: chat.isGroup,
                      isSavedMessages: chat.isSavedMessages,
                      isOfficialChannel: chat.isOfficialChannel,
                    ),
                    const SizedBox(width: 8),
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
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                ),
                              ),
                              if (chat.otherUser.verified) ...[
                                const SizedBox(width: 4),
                                const VerifiedBadgeIcon(size: 14),
                              ],
                            ],
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: (typingSet?.isNotEmpty ?? false) || (uploadingSet?.isNotEmpty ?? false)
                                  ? accent
                                  : AppPalette.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              trailing: (!chat.isSavedMessages && !chat.isOfficialChannel)
                  ? IosTapButton(
                      onPressed: () => _showGamesMenu(chat),
                      padding: const EdgeInsets.all(6),
                      child: Icon(CupertinoIcons.game_controller, size: 21, color: accent),
                    )
                  : null,
            ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: bgColors,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: ScreenTransitionWrapper(
            child: Column(
              children: [
                if (chat.pinnedMessage != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppPalette.glassBar(context),
                      border: Border(bottom: BorderSide(color: AppPalette.border(context), width: 0.5)),
                    ),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.pin_fill, size: 15, color: accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('پیام پین شده', style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w600)),
                              Text(
                                chat.pinnedMessage!.text.isNotEmpty
                                    ? chat.pinnedMessage!.text
                                    : (chat.pinnedMessage!.file?.fileName ?? 'فایل'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, color: AppPalette.textPrimary(context)),
                              ),
                            ],
                          ),
                        ),
                        if (chat.isSavedMessages || !chat.isGroup || state.currentUser?.adminLevel != null)
                          IosTapButton(
                            onPressed: () => state.unpinChatMessage(widget.chatId),
                            padding: const EdgeInsets.all(4),
                            child: Icon(CupertinoIcons.xmark, size: 15, color: AppPalette.textSecondary(context)),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: messages.isEmpty
                      ? Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppPalette.bgSecondary(context).withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              'هنوز پیامی ارسال نشده است. گفتگو را شروع کنید!',
                              style: TextStyle(fontSize: 13.5, color: AppPalette.textSecondary(context)),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollCtrl,
                          reverse: true,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          itemCount: messages.length + (state.loadingOlderByChat[widget.chatId] == true ? 1 : 0),
                          itemBuilder: (ctx, revIdx) {
                            if (state.loadingOlderByChat[widget.chatId] == true && revIdx == messages.length) {
                              return const Padding(
                                padding: EdgeInsets.all(12),
                                child: Center(child: CupertinoActivityIndicator()),
                              );
                            }
                            final idx = messages.length - 1 - revIdx;
                            final msg = messages[idx];
                            final prevMsg = idx > 0 ? messages[idx - 1] : null;
                            final showDateChip = prevMsg == null ||
                                formatChatDateLabel(prevMsg.timestamp) != formatChatDateLabel(msg.timestamp);
                            final isMine = msg.senderId == state.currentUser?.chatId;

                            return Column(
                              children: [
                                if (showDateChip)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppPalette.bgSecondary(ctx).withValues(alpha: 0.85),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        formatChatDateLabel(msg.timestamp),
                                        style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary(ctx)),
                                      ),
                                    ),
                                  ),
                                if (msg.systemType == 'member_joined')
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: AppPalette.bgSecondary(ctx).withValues(alpha: 0.7),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        msg.text,
                                        style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(ctx)),
                                      ),
                                    ),
                                  )
                                else
                                  _buildMessageRow(ctx, state, chat, msg, isMine, accent),
                              ],
                            );
                          },
                        ),
                ),
                if (mentionCandidates.isNotEmpty)
                  Container(
                    constraints: const BoxConstraints(maxHeight: 170),
                    decoration: BoxDecoration(
                      color: AppPalette.bgSecondary(context),
                      border: Border(top: BorderSide(color: AppPalette.border(context), width: 0.5)),
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: mentionCandidates.length,
                      itemBuilder: (ctx, i) {
                        final m = mentionCandidates[i];
                        return IosTapButton(
                          onPressed: () => _insertMention(m),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Row(
                            children: [
                              EncryptedAvatar(avatar: m.avatar, name: m.name, size: 28),
                              const SizedBox(width: 10),
                              Text(m.name, style: TextStyle(fontSize: 13.5, color: AppPalette.textPrimary(ctx))),
                              const SizedBox(width: 6),
                              Text('@${m.username}', style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(ctx))),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                if (!canWrite)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppPalette.glassBar(context),
                      border: Border(top: BorderSide(color: AppPalette.border(context), width: 0.5)),
                    ),
                    child: Text(
                      chat.isOfficialChannel
                          ? 'فقط مدیران امکان ارسال پیام در کانال رسمی را دارند'
                          : 'امکان ارسال پیام در این گفتگو وجود ندارد',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: AppPalette.textSecondary(context)),
                    ),
                  )
                else
                  _buildComposer(context, accent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(BuildContext context, Color accent) {
    final hasText = _textCtrl.text.trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: AppPalette.glassBar(context),
        border: Border(top: BorderSide(color: AppPalette.border(context), width: 0.5)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyTo != null || _editingMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppPalette.bgSecondary(context),
                borderRadius: BorderRadius.circular(10),
                border: Border(right: BorderSide(color: accent, width: 3)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _editingMessage != null
                              ? 'ویرایش پیام'
                              : (_replyTo!.isQuote ? 'نقل‌قول' : 'پاسخ'),
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: accent),
                        ),
                        Text(
                          _editingMessage?.text ?? _replyTo?.text ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary(context)),
                        ),
                      ],
                    ),
                  ),
                  IosTapButton(
                    onPressed: () {
                      setState(() {
                        _replyTo = null;
                        if (_editingMessage != null) {
                          _editingMessage = null;
                          _textCtrl.clear();
                        }
                      });
                    },
                    padding: const EdgeInsets.all(4),
                    child: Icon(CupertinoIcons.xmark, size: 16, color: AppPalette.textSecondary(context)),
                  ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IosTapButton(
                onPressed: _pickAttachment,
                padding: const EdgeInsets.all(9),
                backgroundColor: AppPalette.bgSecondary(context),
                borderRadius: BorderRadius.circular(20),
                child: Icon(CupertinoIcons.paperclip, size: 20, color: AppPalette.textSecondary(context)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CupertinoTextField(
                  controller: _textCtrl,
                  focusNode: _focusNode,
                  placeholder: 'پیام خود را بنویسید...',
                  minLines: 1,
                  maxLines: 5,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppPalette.bgSecondary(context),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppPalette.border(context), width: 0.6),
                  ),
                  onChanged: _onTextChanged,
                ),
              ),
              const SizedBox(width: 8),
              IosTapButton(
                onPressed: hasText ? _sendOrSaveEdit : null,
                disabled: !hasText,
                padding: const EdgeInsets.all(10),
                backgroundColor: hasText ? accent : AppPalette.bgTertiary(context),
                borderRadius: BorderRadius.circular(22),
                child: Icon(
                  _editingMessage != null ? CupertinoIcons.checkmark : CupertinoIcons.arrow_up,
                  size: 19,
                  color: hasText ? CupertinoColors.white : AppPalette.textTertiary(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMessageRow(
    BuildContext context,
    dynamic state,
    ChatThread chat,
    ChatMessage msg,
    bool isMine,
    Color accent,
  ) {
    final selected = _selectedIds.contains(msg.id);
    final bubbleBg = isMine ? accent : AppPalette.incomingBubble(context);
    final textColor = isMine ? CupertinoColors.white : AppPalette.textPrimary(context);
    final subColor = isMine ? const Color(0xCCFFFFFF) : AppPalette.textSecondary(context);

    String senderLabel = '';
    if (chat.isGroup && !isMine) {
      final matched = _groupMembers.where((m) => m.chatId == msg.senderId).toList();
      senderLabel = msg.senderName ?? (matched.isNotEmpty ? matched.first.name : '');
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _selectionMode
          ? () {
              setState(() {
                if (selected) {
                  _selectedIds.remove(msg.id);
                  if (_selectedIds.isEmpty) _selectionMode = false;
                } else {
                  _selectedIds.add(msg.id);
                }
              });
            }
          : null,
      onLongPress: () {
        if (_selectionMode) return;
        _showMessageMenu(msg, chat, isMine);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: _selectionMode ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2) : EdgeInsets.zero,
        decoration: _selectionMode && selected
            ? BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              )
            : null,
        child: Row(
          mainAxisAlignment: isMine ? MainAxisAlignment.start : MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (_selectionMode) ...[
              Icon(
                selected ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                size: 20,
                color: selected ? accent : AppPalette.textTertiary(context),
              ),
              const SizedBox(width: 6),
            ],
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: bubbleBg,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isMine ? 18 : 5),
                    bottomRight: Radius.circular(isMine ? 5 : 18),
                  ),
                  border: isMine ? null : Border.all(color: AppPalette.border(context), width: 0.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (senderLabel.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          senderLabel,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent),
                        ),
                      ),
                    if (msg.forwardedFrom != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          'فوروارد از ${msg.forwardedFrom!.displayName}',
                          style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: subColor),
                        ),
                      ),
                    if (msg.replyTo != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: isMine ? const Color(0x26FFFFFF) : AppPalette.bgPrimary(context),
                          borderRadius: BorderRadius.circular(8),
                          border: Border(
                            right: BorderSide(color: isMine ? CupertinoColors.white : accent, width: 2.5),
                          ),
                        ),
                        child: Text(
                          msg.replyTo!.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: isMine ? CupertinoColors.white : AppPalette.textSecondary(context)),
                        ),
                      ),
                    if (msg.ticTacToe != null)
                      _TicTacToeBubble(
                        chatId: widget.chatId,
                        messageId: msg.id,
                        game: msg.ticTacToe!,
                        currentUserId: state.currentUser?.chatId ?? '',
                        isMine: isMine,
                        onUpdated: (next) {
                          final list = state.messagesByChat[widget.chatId];
                          if (list != null) {
                            final idx = list.indexWhere((m) => m.id == msg.id);
                            if (idx != -1) {
                              list[idx] = list[idx].copyWith(ticTacToe: next);
                              state.notifyListeners();
                            }
                          }
                        },
                      )
                    else if (msg.chessInvite != null)
                      _ChessInviteBubble(
                        invite: msg.chessInvite!,
                        isMine: isMine,
                        accent: accent,
                        onOpenGame: widget.onOpenChessGame,
                      )
                    else if (msg.file != null)
                      _EncryptedFileBubble(
                        chatId: widget.chatId,
                        file: msg.file!,
                        isMine: isMine,
                        uploadPhase: msg.uploadPhase,
                        uploadProgress: msg.uploadProgress,
                      ),
                    if (msg.text.isNotEmpty && msg.ticTacToe == null && msg.chessInvite == null)
                      Padding(
                        padding: EdgeInsets.only(top: msg.file != null ? 6 : 0),
                        child: Text(
                          msg.text,
                          textDirection: isLtrText(msg.text) ? TextDirection.ltr : TextDirection.rtl,
                          style: TextStyle(
                            fontSize: state.messageFontSize,
                            height: 1.4,
                            color: textColor,
                          ),
                        ),
                      ),
                    if (msg.reactions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: msg.reactions.map((r) {
                          final reactedByMe = r.userIds.contains(state.currentUser?.chatId);
                          return IosTapButton(
                            onPressed: () => state.toggleReaction(widget.chatId, msg.id, r.emoji),
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            backgroundColor: reactedByMe
                                ? (isMine ? const Color(0x44FFFFFF) : accent.withValues(alpha: 0.16))
                                : (isMine ? const Color(0x22FFFFFF) : AppPalette.bgPrimary(context)),
                            borderRadius: BorderRadius.circular(12),
                            child: Text(
                              '${r.emoji} ${toPersianDigits(r.count > 0 ? r.count : r.userIds.length)}',
                              style: TextStyle(fontSize: 11.5, color: textColor),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (msg.edited) ...[
                          Text('ویرایش شده • ', style: TextStyle(fontSize: 10, color: subColor)),
                        ],
                        Text(
                          formatTimeHm(msg.timestamp),
                          style: TextStyle(fontSize: 10.5, color: subColor),
                        ),
                        if (isMine) ...[
                          const SizedBox(width: 4),
                          Icon(
                            msg.deliveryStatus == 'sending'
                                ? CupertinoIcons.clock
                                : (msg.seen ? CupertinoIcons.checkmark_alt_circle_fill : CupertinoIcons.checkmark_alt),
                            size: 13,
                            color: subColor,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadImage());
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
      state.showToast('دانلود ویدیو ناموفق بود', type: 'error');
      return;
    }
    final temp = await state.files.ensureLocalTempFile(widget.file.fileName, bytes);
    if (!mounted) return;
    setState(() => _loading = false);
    await Navigator.of(context).push(
      CupertinoPageRoute(
        fullscreenDialog: true,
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
      state.showToast('دانلود فایل ناموفق بود', type: 'error');
      return;
    }
    final savedFile = await state.files.ensureLocalTempFile(widget.file.fileName, bytes);
    if (!mounted) return;
    if (widget.file.mimeType.startsWith('text/') || widget.file.fileName.endsWith('.txt') || widget.file.fileName.endsWith('.json')) {
      final content = utf8.decode(bytes, allowMalformed: true);
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: Text(widget.file.fileName),
          content: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                child: Text(content, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12)),
              ),
            ),
          ),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('بستن')),
          ],
        ),
      );
    } else {
      state.showToast('فایل رمزگشایی و آماده شد: ${savedFile.path.split('/').last}', type: 'success');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);
    final fg = widget.isMine ? CupertinoColors.white : AppPalette.textPrimary(context);
    final sub = widget.isMine ? const Color(0xCCFFFFFF) : AppPalette.textSecondary(context);

    if (widget.uploadPhase != null) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: widget.isMine ? const Color(0x26FFFFFF) : AppPalette.bgPrimary(context),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoActivityIndicator(color: fg, radius: 9),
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
              CupertinoPageRoute(
                fullscreenDialog: true,
                builder: (_) => ImageMediaViewerScreen(bytes: _imageBytes!, title: widget.file.fileName),
              ),
            );
          } else {
            _loadImage();
          }
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _imageBytes != null
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280, minWidth: 160),
                  child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                )
              : Container(
                  width: 210,
                  height: 150,
                  color: widget.isMine ? const Color(0x22FFFFFF) : AppPalette.bgPrimary(context),
                  child: Center(
                    child: _loading
                        ? CupertinoActivityIndicator(color: fg)
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_failed ? CupertinoIcons.exclamationmark_triangle : CupertinoIcons.photo, color: fg, size: 28),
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
      return IosTapButton(
        onPressed: () => state.playAudioFile(widget.chatId, widget.file),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        backgroundColor: widget.isMine ? const Color(0x24FFFFFF) : AppPalette.bgPrimary(context),
        borderRadius: BorderRadius.circular(12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: widget.isMine ? CupertinoColors.white : accent,
                shape: BoxShape.circle,
              ),
              child: isThisLoading
                  ? CupertinoActivityIndicator(radius: 9, color: widget.isMine ? accent : CupertinoColors.white)
                  : Icon(
                      isThisPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                      size: 18,
                      color: widget.isMine ? accent : CupertinoColors.white,
                    ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.file.title?.isNotEmpty == true ? widget.file.title! : widget.file.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: fg),
                  ),
                  Text(
                    '${formatFileSize(widget.file.fileSize)}${widget.file.duration != null ? ' • ${formatDurationSec(widget.file.duration)}' : ''}',
                    style: TextStyle(fontSize: 11, color: sub),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (widget.file.isVideo) {
      return IosTapButton(
        onPressed: _loading ? null : _openVideo,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        backgroundColor: widget.isMine ? const Color(0x24FFFFFF) : AppPalette.bgPrimary(context),
        borderRadius: BorderRadius.circular(12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _loading
                ? CupertinoActivityIndicator(color: fg)
                : Icon(CupertinoIcons.play_rectangle_fill, size: 30, color: fg),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: fg)),
                  Text(formatFileSize(widget.file.fileSize), style: TextStyle(fontSize: 11, color: sub)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return IosTapButton(
      onPressed: _loading ? null : _saveOrInspectFile,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      backgroundColor: widget.isMine ? const Color(0x24FFFFFF) : AppPalette.bgPrimary(context),
      borderRadius: BorderRadius.circular(12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _loading
              ? CupertinoActivityIndicator(color: fg)
              : Icon(CupertinoIcons.doc_fill, size: 26, color: fg),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: fg)),
                Text(formatFileSize(widget.file.fileSize), style: TextStyle(fontSize: 11, color: sub)),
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
    final fg = isMine ? CupertinoColors.white : AppPalette.textPrimary(context);
    final sub = isMine ? const Color(0xCCFFFFFF) : AppPalette.textSecondary(context);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isMine ? const Color(0x22FFFFFF) : AppPalette.bgPrimary(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('♟', style: TextStyle(fontSize: 22, color: fg)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invite.shared ? 'بازی شطرنج' : 'دعوت به بازی شطرنج',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg),
                    ),
                    Text(
                      'زمان: ${toPersianDigits(invite.timeControl)}',
                      style: TextStyle(fontSize: 12, color: sub),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          IosTapButton(
            onPressed: () async {
              final state = AppScope.read(context);
              if (!invite.shared && !isMine) {
                try {
                  await state.api.post('/chess/games/${Uri.encodeComponent(invite.gameId)}/accept');
                } catch (_) {}
              }
              onOpenGame?.call(invite.gameId);
            },
            backgroundColor: isMine ? CupertinoColors.white : accent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: Text(
                invite.shared ? 'مشاهده بازی' : (isMine ? 'ورود به میز بازی' : 'قبول دعوت و بازی'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isMine ? accent : CupertinoColors.white,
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
    final isX = g.playerX == widget.currentUserId;
    final isO = g.playerO == widget.currentUserId;
    final mySymbol = isX ? 'X' : (isO ? 'O' : null);
    final canJoinAsO = g.status == 'playing' && g.playerO == null && !isX && g.turn == 'O';
    final isMyTurn = g.status == 'playing' && (mySymbol == g.turn || canJoinAsO);

    final fg = widget.isMine ? CupertinoColors.white : AppPalette.textPrimary(context);
    final sub = widget.isMine ? const Color(0xCCFFFFFF) : AppPalette.textSecondary(context);

    final turnName = g.turn == 'X' ? g.playerXName : (g.playerOName ?? 'حریف');
    final winnerName = g.winner == 'X' ? g.playerXName : (g.playerOName ?? 'حریف');
    final statusText = g.status == 'finished'
        ? (g.winner == 'draw' ? 'مساوی شد' : 'برنده: $winnerName')
        : (isMyTurn ? 'نوبت شما (${canJoinAsO ? 'O' : mySymbol})' : 'نوبت $turnName');

    return SizedBox(
      width: 210,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('⭕ بازی دوز', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: fg)),
              Text(statusText, style: TextStyle(fontSize: 11.5, color: sub)),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: 9,
            itemBuilder: (ctx, i) {
              final cell = i < g.board.length ? g.board[i] : '';
              final isWinCell = g.winLine?.contains(i) == true;
              final cellBg = isWinCell
                  ? const Color(0xFF34C759)
                  : (widget.isMine ? const Color(0x28FFFFFF) : AppPalette.bgPrimary(ctx));
              return IosTapButton(
                onPressed: (isMyTurn && cell.isEmpty && !_busy) ? () => _tapCell(i) : null,
                backgroundColor: cellBg,
                borderRadius: BorderRadius.circular(10),
                child: Center(
                  child: Text(
                    cell == 'X' ? '✕' : (cell == 'O' ? '◯' : ''),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: isWinCell
                          ? CupertinoColors.white
                          : (cell == 'X' ? const Color(0xFFFF9F0A) : const Color(0xFF5AC8FA)),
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
