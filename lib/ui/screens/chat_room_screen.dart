import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/chat_wallpaper_layer.dart';
import '../widgets/emoji_text.dart';
import '../widgets/mini_music_player.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import '../widgets/shimmer_skeleton.dart';
import '../widgets/telegram_icons.dart';
import 'chat_room/chat_composer.dart';
import 'chat_room/chat_header.dart';
import 'chat_room/chat_theme.dart';
import 'chat_room/message_bubble_row.dart';
import 'chat_room/telegram_bubble_shape.dart';
import 'chat_room/telegram_context_menu.dart';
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
  final _inputCtrl = EmojiTextEditingController();
  final _inputFocus = FocusNode();

  final _headerScrollProgress = ValueNotifier<double>(0.0);
  final _floatingDateNotifier = ValueNotifier<String?>(null);
  final _showScrollDownNotifier = ValueNotifier<bool>(false);
  final _newIncomingNotifier = ValueNotifier<int>(0);

  final Map<String, GlobalKey> _rowKeys = {};
  final Set<String> _selectedIds = {};

  ChatMessage? _editingMessage;
  MessageReply? _replyTo;
  PendingAttachment? _pendingAttachment;
  String? _highlightedMessageId;
  String? _highlightQuoteText;
  String? _firstUnreadId;
  bool _capturedFirstUnread = false;
  bool _isJumping = false;
  bool _jumpCancelled = false;
  bool _poppingBanned = false;
  int _lastKnownMsgCount = 0;

  Timer? _dateHideTimer;
  Timer? _seenDebounceTimer;
  Timer? _statsPollTimer;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final state = AppScope.read(context);

    final draft = state.chatDrafts[widget.chatId];
    if (draft != null && draft.isNotEmpty) {
      _inputCtrl.text = draft;
    }
    _replyTo = state.chatReplyDrafts[widget.chatId];

    if (state.activeChatId != widget.chatId) {
      unawaited(state.openChat(widget.chatId));
    }

    final chat = _resolveChat(state);
    if (chat.unreadCount > 0 && !_capturedFirstUnread) {
      _capturedFirstUnread = true;
      _firstUnreadId = state.firstUnreadIdByChat[widget.chatId];
    }

    if (chat.isGroup && !chat.isOfficialChannel) {
      unawaited(state.loadGroupMembers(widget.chatId));
      unawaited(state.loadChatStats(widget.chatId));
      _statsPollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted) unawaited(state.loadChatStats(widget.chatId));
      });
    } else if (chat.isOfficialChannel) {
      unawaited(state.loadChatStats(widget.chatId));
      _statsPollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted) unawaited(state.loadChatStats(widget.chatId));
      });
    }
  }

  @override
  void dispose() {
    _dateHideTimer?.cancel();
    _seenDebounceTimer?.cancel();
    _statsPollTimer?.cancel();
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _inputCtrl.dispose();
    _inputFocus.dispose();
    _headerScrollProgress.dispose();
    _floatingDateNotifier.dispose();
    _showScrollDownNotifier.dispose();
    _newIncomingNotifier.dispose();
    super.dispose();
  }

  ChatThread _resolveChat(AppState state) {
    final idx = state.chats.indexWhere((c) => c.id == widget.chatId);
    if (idx != -1) return state.chats[idx];
    final pending = state.pendingDirectThreads[widget.chatId];
    if (pending != null) return pending;
    if (widget.chatId.startsWith('saved_messages_')) {
      return ChatThread(
        id: widget.chatId,
        otherUser: AppUser(
          chatId: 'saved',
          name: 'پیام‌های ذخیره شده',
          username: 'saved',
        ),
        chatType: 'direct',
      );
    }
    if (widget.chatId == 'official-channel') {
      return const ChatThread(
        id: 'official-channel',
        otherUser: AppUser(
          chatId: 'official-channel',
          name: 'کانال رسمی نوا',
          username: 'novaroom',
          verified: true,
          isGroup: true,
        ),
        chatType: 'group',
      );
    }
    return ChatThread(
      id: widget.chatId,
      otherUser: const AppUser(chatId: '', name: 'گفتگو', username: ''),
    );
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    final offset = pos.pixels;
    final state = AppScope.read(context);

    _headerScrollProgress.value = (offset / 48.0).clamp(0.0, 1.0);
    final hasNewer = state.hasNewerByChat[widget.chatId] == true;
    final showDown = offset > 180.0 || hasNewer;
    if (_showScrollDownNotifier.value != showDown) {
      _showScrollDownNotifier.value = showDown;
    }
    if (offset <= 40.0 && !hasNewer && _newIncomingNotifier.value != 0) {
      _newIncomingNotifier.value = 0;
    }

    if (offset >= pos.maxScrollExtent - 280) {
      if (state.hasOlderByChat[widget.chatId] == true &&
          state.loadingOlderByChat[widget.chatId] != true) {
        unawaited(state.loadOlderMessages(widget.chatId));
      }
    }

    if (offset <= 120 && hasNewer && state.loadingNewerByChat[widget.chatId] != true) {
      unawaited(state.loadNewerMessages(widget.chatId));
    }

    final messages = state.messagesByChat[widget.chatId] ?? const [];
    if (messages.isNotEmpty) {
      final approxIdx = ((offset / (pos.maxScrollExtent.clamp(1.0, double.infinity))) *
              (messages.length - 1))
          .round()
          .clamp(0, messages.length - 1);
      final targetMsg = messages[messages.length - 1 - approxIdx];
      _floatingDateNotifier.value = formatChatDateLabel(targetMsg.timestamp);
      _dateHideTimer?.cancel();
      _dateHideTimer = Timer(const Duration(seconds: 1), () {
        if (mounted) _floatingDateNotifier.value = null;
      });
    }

    _scheduleSeenCheck();
  }

  void _scheduleSeenCheck() {
    _seenDebounceTimer?.cancel();
    _seenDebounceTimer = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      final state = AppScope.read(context);
      final messages = state.messagesByChat[widget.chatId] ?? const [];
      if (messages.isEmpty) return;
      final myId = state.currentUser?.chatId ?? '';
      final isNearBottom = !_scrollCtrl.hasClients || _scrollCtrl.position.pixels < 220;
      if (isNearBottom && state.hasNewerByChat[widget.chatId] != true) {
        final lastOther = messages.lastWhere(
          (m) => m.senderId != myId && m.deliveryStatus != 'sending',
          orElse: () => messages.last,
        );
        if (lastOther.id.isNotEmpty && lastOther.deliveryStatus != 'sending') {
          state.ws.sendSeen(widget.chatId, lastOther.id);
        }
      }
      _ackVisibleBadges(state);
    });
  }

  void _ackVisibleBadges(AppState state) {
    final chat = _resolveChat(state);
    if (chat.isOfficialChannel || chat.isSavedMessages) return;
    if (chat.unreadMentionIds.isEmpty && chat.unreadReactionIds.isEmpty) return;
    final screenH = MediaQuery.sizeOf(context).height;

    bool isVisibleOnScreen(String msgId) {
      final key = _rowKeys[msgId];
      final box = key?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return false;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      return bottom > 80 && top < screenH - 80;
    }

    for (final mid in List<String>.from(chat.unreadMentionIds)) {
      if (isVisibleOnScreen(mid)) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) unawaited(state.ackMention(widget.chatId, mid));
        });
      }
    }
    for (final mid in List<String>.from(chat.unreadReactionIds)) {
      if (isVisibleOnScreen(mid)) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) unawaited(state.ackReaction(widget.chatId, mid));
        });
      }
    }
  }

  String _resolveSenderName(AppState state, ChatThread chat, String senderId, String? fallback) {
    if (senderId == state.currentUser?.chatId) return state.currentUser?.name ?? 'شما';
    final members = state.groupMembersByChat[chat.id];
    if (members != null) {
      for (final m in members) {
        if (m.chatId == senderId) return m.name;
      }
    }
    if (fallback != null && fallback.isNotEmpty) return fallback;
    if (!chat.isGroup && senderId == chat.otherUser.chatId) return chat.otherUser.name;
    return 'کاربر';
  }

  Future<void> _jumpToMessage(String messageId, {String? quoteText}) async {
    if (messageId.isEmpty) return;
    final state = AppScope.read(context);
    var list = state.messagesByChat[widget.chatId] ?? const [];
    var idx = list.indexWhere((m) => m.id == messageId);

    if (idx == -1) {
      setState(() {
        _isJumping = true;
        _jumpCancelled = false;
      });
      final found = await state.loadMessagesAround(widget.chatId, messageId);
      if (!mounted || _jumpCancelled) {
        if (mounted) setState(() => _isJumping = false);
        return;
      }
      setState(() => _isJumping = false);
      if (!found) return;
      list = state.messagesByChat[widget.chatId] ?? const [];
      idx = list.indexWhere((m) => m.id == messageId);
      if (idx == -1) return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final keyCtx = _rowKeys[messageId]?.currentContext;
      if (keyCtx != null) {
        Scrollable.ensureVisible(
          keyCtx,
          duration: const Duration(milliseconds: 320),
          curve: MotionCurves.easeOutQuint,
          alignment: 0.45,
        );
      } else if (_scrollCtrl.hasClients) {
        final revIdx = list.length - 1 - idx;
        final est = (revIdx * 76.0).clamp(0.0, _scrollCtrl.position.maxScrollExtent);
        _scrollCtrl.animateTo(
          est,
          duration: const Duration(milliseconds: 320),
          curve: MotionCurves.easeOutQuint,
        );
      }
      setState(() {
        _highlightedMessageId = messageId;
        _highlightQuoteText = quoteText;
      });
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted && _highlightedMessageId == messageId) {
          setState(() {
            _highlightedMessageId = null;
            _highlightQuoteText = null;
          });
        }
      });
    });
  }

  Future<void> _scrollToBottom() async {
    final state = AppScope.read(context);
    _newIncomingNotifier.value = 0;
    if (state.hasNewerByChat[widget.chatId] == true) {
      await state.loadChatMessages(widget.chatId);
    }
    if (!mounted || !_scrollCtrl.hasClients) return;
    await _scrollCtrl.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: MotionCurves.easeOutQuint,
    );
  }

  Future<void> _handleSend() async {
    final state = AppScope.read(context);
    final chat = _resolveChat(state);
    final text = _inputCtrl.text.trim();
    final att = _pendingAttachment;
    final fwd = state.pendingForwardByChat[widget.chatId];

    if (_editingMessage != null) {
      if (text.isEmpty) return;
      final editingId = _editingMessage!.id;
      _inputCtrl.clear();
      state.setChatDraft(widget.chatId, '');
      setState(() => _editingMessage = null);
      await state.editChatMessage(widget.chatId, editingId, text);
      return;
    }

    if (text.isEmpty && att == null && fwd == null) return;

    var targetChatId = widget.chatId;
    if (targetChatId == 'pending' && chat.otherUser.chatId.isNotEmpty) {
      final created = await state.openDirectChatWithUser(chat.otherUser);
      if (created == null || !mounted) return;
      targetChatId = created;
    }

    final reply = _replyTo;
    _inputCtrl.clear();
    state.setChatDraft(widget.chatId, '');
    state.setChatReplyDraft(widget.chatId, null);
    setState(() {
      _replyTo = null;
      _pendingAttachment = null;
    });

    if (att != null) {
      await state.sendChatFileMessage(
        chatId: targetChatId,
        bytes: att.bytes,
        fileName: att.fileName,
        mimeType: att.mimeType,
        caption: text,
        replyTo: reply,
      );
    } else if (text.isNotEmpty) {
      await state.sendChatMessage(
        chatId: targetChatId,
        text: text,
        replyTo: reply,
      );
    }

    if (fwd != null) {
      state.pendingForwardByChat.remove(widget.chatId);
      await state.forwardMessages(
        sourceChatId: fwd.sourceChatId,
        sourceMessages: fwd.messages,
        targetChatId: targetChatId,
      );
    }

    if (_scrollCtrl.hasClients && _scrollCtrl.position.pixels > 100) {
      unawaited(_scrollToBottom());
    }
  }

  Future<void> _sendAttachmentImmediately(PendingAttachment att, String caption) async {
    final state = AppScope.read(context);
    final chat = _resolveChat(state);
    var targetChatId = widget.chatId;
    if (targetChatId == 'pending' && chat.otherUser.chatId.isNotEmpty) {
      final created = await state.openDirectChatWithUser(chat.otherUser);
      if (created == null || !mounted) return;
      targetChatId = created;
    }

    final reply = _replyTo;
    state.setChatReplyDraft(widget.chatId, null);
    setState(() {
      _replyTo = null;
      _pendingAttachment = null;
    });

    await state.sendChatFileMessage(
      chatId: targetChatId,
      bytes: att.bytes,
      fileName: att.fileName,
      mimeType: att.mimeType,
      caption: caption.trim(),
      replyTo: reply,
    );

    if (_scrollCtrl.hasClients && _scrollCtrl.position.pixels > 100) {
      unawaited(_scrollToBottom());
    }
  }

  Future<void> _startTicTacToe() async {
    final state = AppScope.read(context);
    try {
      await state.api.post('/tictactoe/games', body: {'chatId': widget.chatId});
    } catch (_) {}
  }

  Future<void> _openUserInfoById(String userId) async {
    final state = AppScope.read(context);
    final myId = state.currentUser?.chatId ?? '';
    if (userId == myId) {
      final saved = state.chats.where((c) => c.isSavedMessages).firstOrNull;
      final savedId = saved?.id ?? 'saved_messages_$myId';
      await _switchToChat(savedId);
      return;
    }
    AppUser? found;
    final members = state.groupMembersByChat[widget.chatId];
    if (members != null) {
      for (final m in members) {
        if (m.chatId == userId) {
          found = m;
          break;
        }
      }
    }
    found ??= AppUser(chatId: userId, name: 'کاربر', username: userId);
    if (!mounted) return;
    await _pushContactInfo(found);
  }

  Future<void> _openUserByUsername(String username) async {
    final state = AppScope.read(context);
    setState(() {
      _isJumping = true;
      _jumpCancelled = false;
    });
    try {
      final res = await state.api.get('/users/by-username/${Uri.encodeComponent(username)}');
      if (!mounted || _jumpCancelled) {
        if (mounted) setState(() => _isJumping = false);
        return;
      }
      setState(() => _isJumping = false);
      if (res is Map) {
        final userMap = res['user'] is Map
            ? Map<String, dynamic>.from(res['user'] as Map)
            : Map<String, dynamic>.from(res);
        final user = AppUser.fromJson(userMap);
        if (user.chatId == state.currentUser?.chatId) {
          await _openUserInfoById(user.chatId);
          return;
        }
        await _pushContactInfo(user);
      }
    } catch (_) {
      if (mounted) setState(() => _isJumping = false);
    }
  }

  Future<void> _handleForwardedFromTap(ForwardedFrom fwd) async {
    if (fwd.originalSenderId == 'ai') return;
    if (fwd.originalSenderId == 'official-channel') {
      await _switchToChat('official-channel');
      return;
    }
    await _openUserInfoById(fwd.originalSenderId);
  }

  Future<void> _pushContactInfo(AppUser user, {String? chatId, bool membershipClosed = false}) async {
    final state = AppScope.read(context);
    await Navigator.of(context).push(
      novaPageRoute(
        builder: (_) => ContactGroupInfoScreen(
          user: user,
          chatId: chatId,
          membershipClosed: membershipClosed,
          onOpenChat: (newId) {
            unawaited(state.openChat(newId));
            Navigator.of(context).pushReplacement(
              novaPageRoute(
                builder: (_) => ChatRoomScreen(
                  chatId: newId,
                  onOpenChessGame: widget.onOpenChessGame,
                  onSwitchChat: widget.onSwitchChat,
                ),
                visualEffects: state.visualEffects,
              ),
            );
          },
          onLeftGroup: () {
            if (mounted) Navigator.of(context).pop();
          },
        ),
        visualEffects: state.visualEffects,
      ),
    );
  }

  Future<void> _switchToChat(String targetId) async {
    if (targetId == widget.chatId) return;
    if (widget.onSwitchChat != null) {
      widget.onSwitchChat!(targetId);
      return;
    }
    final state = AppScope.read(context);
    unawaited(state.openChat(targetId));
    await Navigator.of(context).pushReplacement(
      novaPageRoute(
        builder: (_) => ChatRoomScreen(
          chatId: targetId,
          onOpenChessGame: widget.onOpenChessGame,
          onSwitchChat: widget.onSwitchChat,
        ),
        visualEffects: state.visualEffects,
      ),
    );
  }

  Future<void> _openGroupInvite(String code) async {
    final state = AppScope.read(context);
    final joinedId = await showGroupJoinSheet(
      context: context,
      state: state,
      inviteCode: code,
    );
    if (joinedId != null && joinedId.isNotEmpty && mounted) {
      await _switchToChat(joinedId);
    }
  }

  Future<void> _onTapBubble(ChatMessage msg, ChatThread chat, bool canManageGroup, bool isOfficialAdmin) async {
    final state = AppScope.read(context);
    Rect? anchorRect;
    final keyCtx = _rowKeys[msg.id]?.currentContext;
    if (keyCtx != null) {
      final box = keyCtx.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        anchorRect = box.localToGlobal(Offset.zero) & box.size;
      }
    }
    final isCached = msg.file != null && await state.files.isFileCached(widget.chatId, msg.file!);
    if (!mounted) return;

    final result = await showTelegramMessageMenu(
      context: context,
      message: msg,
      chat: chat,
      state: state,
      anchorRect: anchorRect,
      canManageGroup: canManageGroup,
      isOfficialAdmin: isOfficialAdmin,
      isFileCached: isCached,
    );

    if (!mounted) return;
    if (result.reactionEmoji != null) {
      unawaited(state.toggleReaction(widget.chatId, msg.id, result.reactionEmoji!));
      return;
    }
    switch (result.action) {
      case MessageMenuAction.seenBy:
        await showSeenByAndReactionsSheet(
          context: context,
          state: state,
          chat: chat,
          message: msg,
          showSeenTab: true,
          onTapUser: (u) => _pushContactInfo(u),
        );
        break;
      case MessageMenuAction.reactions:
        await showSeenByAndReactionsSheet(
          context: context,
          state: state,
          chat: chat,
          message: msg,
          showSeenTab: false,
          onTapUser: (u) => _pushContactInfo(u),
        );
        break;
      case MessageMenuAction.reply:
        _startReply(msg, chat, state);
        break;
      case MessageMenuAction.quoteReply:
        final quote = await showQuoteSelectionSheet(context, fullText: msg.text);
        if (quote != null && quote.isNotEmpty && mounted) {
          _startReply(msg, chat, state, quoteText: quote);
        }
        break;
      case MessageMenuAction.pin:
        final okPin = await showTelegramConfirmDialog(
          context,
          title: 'سنجاق کردن پیام',
          message: 'آیا می‌خواهید این پیام را در بالای گفتگو سنجاق کنید؟',
          confirmLabel: 'سنجاق کن',
        );
        if (okPin && mounted) {
          unawaited(state.pinChatMessage(widget.chatId, msg.id));
        }
        break;
      case MessageMenuAction.unpin:
        await _confirmUnpin(chat, state);
        break;
      case MessageMenuAction.forward:
        await _openForwardFlow([msg]);
        break;
      case MessageMenuAction.select:
        setState(() => _selectedIds.add(msg.id));
        break;
      case MessageMenuAction.edit:
        setState(() {
          _editingMessage = msg;
          _replyTo = null;
          _pendingAttachment = null;
          _inputCtrl.text = msg.text;
          _inputCtrl.selection = TextSelection.collapsed(offset: msg.text.length);
        });
        _inputFocus.requestFocus();
        break;
      case MessageMenuAction.copy:
        await Clipboard.setData(ClipboardData(text: msg.text));
        break;
      case MessageMenuAction.download:
        if (msg.file != null) {
          final bytes = await state.files.fetchAndDecryptChatFile(chatId: widget.chatId, file: msg.file!);
          if (bytes != null) {
            await state.files.saveFileToDevice(
              bytes,
              fileName: msg.file!.fileName,
              mimeType: msg.file!.mimeType,
            );
          }
        }
        break;
      case MessageMenuAction.delete:
        final okDel = await showTelegramConfirmDialog(
          context,
          title: 'حذف پیام',
          message: 'این پیام برای همه اعضای گفتگو حذف خواهد شد.',
          confirmLabel: 'حذف',
          destructive: true,
        );
        if (okDel && mounted) {
          unawaited(state.batchDeleteMessages(widget.chatId, [msg.id]));
        }
        break;
      case null:
        break;
    }
  }

  void _startReply(ChatMessage msg, ChatThread chat, AppState state, {String? quoteText}) {
    final senderName = _resolveSenderName(state, chat, msg.senderId, msg.senderName);
    final preview = quoteText ??
        (msg.text.trim().isNotEmpty
            ? msg.text.trim()
            : (msg.file != null ? msg.file!.fileName : 'پیام'));
    final reply = MessageReply(
      id: msg.id,
      senderId: msg.senderId,
      senderName: senderName,
      text: preview,
      isQuote: quoteText != null && quoteText.isNotEmpty,
    );
    state.setChatReplyDraft(widget.chatId, reply);
    setState(() {
      _editingMessage = null;
      _replyTo = reply;
    });
    _inputFocus.requestFocus();
  }

  Future<void> _confirmUnpin(ChatThread chat, AppState state) async {
    final ok = await showTelegramConfirmDialog(
      context,
      title: 'برداشتن سنجاق',
      message: 'آیا می‌خواهید سنجاق این پیام برداشته شود؟',
      confirmLabel: 'برداشتن سنجاق',
    );
    if (ok && mounted) {
      unawaited(state.unpinChatMessage(widget.chatId));
    }
  }

  Future<void> _openForwardFlow(List<ChatMessage> msgs) async {
    if (msgs.isEmpty) return;
    final state = AppScope.read(context);
    final targetId = await showForwardTargetSheet(context: context, state: state);
    if (targetId == null || targetId.isEmpty || !mounted) return;
    state.pendingForwardByChat[targetId] = PendingForwardDraft(
      sourceChatId: widget.chatId,
      messages: msgs,
    );
    setState(() => _selectedIds.clear());
    await _switchToChat(targetId);
  }

  void _toggleSelection(String msgId) {
    setState(() {
      if (_selectedIds.contains(msgId)) {
        _selectedIds.remove(msgId);
      } else if (_selectedIds.length < 30) {
        _selectedIds.add(msgId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final palette = ChatBubblePalette.fromNova(nova);
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;

    final chatExists = state.chats.any((c) => c.id == widget.chatId) ||
        state.pendingDirectThreads.containsKey(widget.chatId) ||
        widget.chatId.startsWith('saved_messages_') ||
        widget.chatId == 'official-channel' ||
        widget.chatId == 'pending';

    if (!chatExists && !_poppingBanned && !state.chatsLoading) {
      _poppingBanned = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      });
    }

    final chat = _resolveChat(state);
    final messages = state.messagesByChat[widget.chatId] ?? const <ChatMessage>[];
    final isLoadingInitial = state.loadingInitialByChat[widget.chatId] == true;
    final myId = state.currentUser?.chatId ?? '';
    final isOfficialAdmin = state.currentUser?.adminLevel != null;
    final canManageGroup = chat.isGroup &&
        !chat.isOfficialChannel &&
        (chat.otherUser.createdBy == myId || isOfficialAdmin);
    final isBlocked = !chat.isGroup &&
        !chat.isSavedMessages &&
        (state.isUserBlocked(chat.otherUser.chatId) || chat.otherUser.blockedByMe);
    final blockedByOther = !chat.isGroup && !chat.isSavedMessages && chat.otherUser.blockedByOther;
    final canWrite = (!chat.isOfficialChannel || isOfficialAdmin) && !isBlocked && !blockedByOther;

    if (messages.length > _lastKnownMsgCount && _lastKnownMsgCount > 0) {
      final added = messages.length - _lastKnownMsgCount;
      if (_scrollCtrl.hasClients && _scrollCtrl.position.pixels > 180) {
        _newIncomingNotifier.value += added;
      }
    }
    _lastKnownMsgCount = messages.length;

    final selectedMessages = messages.where((m) => _selectedIds.contains(m.id)).toList();
    final canCopySelected = selectedMessages.any(
      (m) => m.ticTacToe == null && m.chessInvite == null && (m.text.trim().isNotEmpty || m.file != null),
    );
    final canForwardSelected = selectedMessages.isNotEmpty &&
        selectedMessages.every(
          (m) => m.ticTacToe == null && (m.chessInvite == null || m.chessInvite!.shared),
        );
    final canDeleteSelected = selectedMessages.isNotEmpty &&
        selectedMessages.every(
          (m) =>
              (m.systemType == null || m.systemType!.isEmpty) &&
              (m.senderId == myId || canManageGroup || (chat.isOfficialChannel && isOfficialAdmin)),
        );

    final hasPinned = chat.pinnedMessage != null && _selectedIds.isEmpty;
    final musicOffset = hasMusic ? 56.0 : 0.0;
    final headerHeight = pad.top + 60.0 + (hasPinned ? 54.0 : 0.0) + musicOffset;
    final composerBottomSpace = 76.0 + pad.bottom;

    return ScreenTransitionWrapper(
      child: Scaffold(
        resizeToAvoidBottomInset: true,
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
                baseColor: nova.bgPrimary,
                accentTint: nova.accent,
              ),
            ),
            Positioned.fill(
              child: isLoadingInitial && messages.isEmpty
                  ? Padding(
                      padding: EdgeInsets.only(top: headerHeight, bottom: composerBottomSpace),
                      child: const ChatMessagesSkeleton(),
                    )
                  : messages.isEmpty
                      ? Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 32),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            decoration: BoxDecoration(
                              color: palette.servicePillBg,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              chat.isSavedMessages
                                  ? 'پیام‌ها، فایل‌ها و یادداشت‌های شخصی خود را اینجا ذخیره کنید.'
                                  : 'هنوز پیامی ارسال نشده است.\nاولین پیام را ارسال کنید!',
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                height: 1.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollCtrl,
                          reverse: true,
                          physics: const ClampingScrollPhysics(),
                          padding: EdgeInsets.only(
                            top: headerHeight + 12,
                            bottom: composerBottomSpace + 12,
                          ),
                          itemCount: messages.length,
                          itemBuilder: (context, revIdx) {
                            final idx = messages.length - 1 - revIdx;
                            final msg = messages[idx];
                            final key = _rowKeys.putIfAbsent(msg.id, () => GlobalKey());
                            final showDatePill = idx == 0 ||
                                !isSameJalaliDay(messages[idx - 1].timestamp, msg.timestamp);
                            final showUnreadDivider =
                                _firstUnreadId != null && msg.id == _firstUnreadId;
                            final groupPos = computeGroupPosition(messages, idx);

                            return Column(
                              key: key,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (showDatePill)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.servicePillBg,
                                          borderRadius: BorderRadius.circular(11),
                                        ),
                                        child: Text(
                                          formatChatDateLabel(msg.timestamp),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (showUnreadDivider)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      decoration: BoxDecoration(
                                        color: palette.servicePillBg,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text(
                                        'پیام‌های خوانده نشده',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                MessageBubbleRow(
                                  message: msg,
                                  chat: chat,
                                  state: state,
                                  groupPosition: groupPos,
                                  palette: palette,
                                  isSelected: _selectedIds.contains(msg.id),
                                  selectionMode: _selectedIds.isNotEmpty,
                                  isHighlighted: _highlightedMessageId == msg.id,
                                  highlightQuoteText: _highlightedMessageId == msg.id
                                      ? _highlightQuoteText
                                      : null,
                                  canSwipeReply: canWrite &&
                                      _selectedIds.isEmpty &&
                                      msg.uploadPhase == null,
                                  onTapBubble: () => _onTapBubble(
                                    msg,
                                    chat,
                                    canManageGroup,
                                    isOfficialAdmin,
                                  ),
                                  onLongPressBubble: () {
                                    HapticFeedback.mediumImpact();
                                    _toggleSelection(msg.id);
                                  },
                                  onSwipeReply: () => _startReply(msg, chat, state),
                                  onToggleSelect: () => _toggleSelection(msg.id),
                                  onJumpToMessage: (targetId) => _jumpToMessage(
                                    targetId,
                                    quoteText: msg.replyTo?.isQuote == true ? msg.replyTo!.text : null,
                                  ),
                                  onTapMention: _openUserByUsername,
                                  onTapGroupInvite: _openGroupInvite,
                                  onTapSender: _openUserInfoById,
                                  onTapForwardedFrom: _handleForwardedFromTap,
                                  onToggleReaction: (emoji) =>
                                      state.toggleReaction(widget.chatId, msg.id, emoji),
                                  onOpenChessGame: widget.onOpenChessGame,
                                ),
                              ],
                            );
                          },
                        ),
            ),
            Positioned(
              top: headerHeight + 8,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: ValueListenableBuilder<String?>(
                  valueListenable: _floatingDateNotifier,
                  builder: (context, label, _) => AnimatedOpacity(
                    opacity: label != null ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    child: label == null
                        ? const SizedBox.shrink()
                        : Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: palette.servicePillBg,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Text(
                                label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              bottom: composerBottomSpace + 10,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!chat.isOfficialChannel &&
                      !chat.isSavedMessages &&
                      chat.unreadReactionIds.isNotEmpty) ...[
                    _FloatingCircleBadgeButton(
                      icon: TgHeartIcon(size: 20, color: nova.textPrimary),
                      count: chat.unreadReactionIds.length,
                      accent: nova.accent,
                      onPressed: () {
                        final id = chat.unreadReactionIds.first;
                        unawaited(state.ackReaction(widget.chatId, id));
                        unawaited(_jumpToMessage(id));
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (chat.isGroup &&
                      !chat.isOfficialChannel &&
                      chat.unreadMentionIds.isNotEmpty) ...[
                    _FloatingCircleBadgeButton(
                      icon: TgMentionAtIcon(size: 20, color: nova.textPrimary),
                      count: chat.unreadMentionIds.length,
                      accent: nova.accent,
                      onPressed: () {
                        final id = chat.unreadMentionIds.first;
                        unawaited(state.ackMention(widget.chatId, id));
                        unawaited(_jumpToMessage(id));
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  ValueListenableBuilder<bool>(
                    valueListenable: _showScrollDownNotifier,
                    builder: (context, show, _) => ValueListenableBuilder<int>(
                      valueListenable: _newIncomingNotifier,
                      builder: (context, newCount, _) => AnimatedScale(
                        scale: show ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 240),
                        curve: MotionCurves.easeOutQuint,
                        child: AnimatedOpacity(
                          opacity: show ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: _FloatingCircleBadgeButton(
                            icon: TgArrowDownIcon(size: 22, color: nova.textPrimary),
                            count: newCount,
                            accent: nova.accent,
                            onPressed: _scrollToBottom,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ChatHeader(
                chat: chat,
                state: state,
                scrollProgressListenable: _headerScrollProgress,
                selectedCount: _selectedIds.length,
                canCopySelected: canCopySelected,
                canForwardSelected: canForwardSelected,
                canDeleteSelected: canDeleteSelected,
                canManageGroup: canManageGroup,
                isBlocked: isBlocked,
                blockedByOther: blockedByOther,
                topInset: pad.top,
                onBack: () => Navigator.of(context).pop(),
                onOpenInfo: () => _pushContactInfo(
                  chat.otherUser,
                  chatId: chat.isGroup ? chat.id : null,
                  membershipClosed: chat.membershipClosed,
                ),
                onCancelSelection: () => setState(() => _selectedIds.clear()),
                onCopySelected: () async {
                  final text = selectedMessages
                      .map((m) => m.text.trim().isNotEmpty
                          ? m.text.trim()
                          : '[فایل: ${m.file?.fileName ?? ''}]')
                      .join('\n\n');
                  await Clipboard.setData(ClipboardData(text: text));
                  if (mounted) setState(() => _selectedIds.clear());
                },
                onForwardSelected: () => _openForwardFlow(selectedMessages),
                onDeleteSelected: () async {
                  final ok = await showTelegramConfirmDialog(
                    context,
                    title: 'حذف پیام‌ها',
                    message:
                        '${toPersianDigits(_selectedIds.length)} پیام انتخاب شده برای همه حذف خواهد شد.',
                    confirmLabel: 'حذف',
                    destructive: true,
                  );
                  if (ok && mounted) {
                    final ids = _selectedIds.toList();
                    setState(() => _selectedIds.clear());
                    await state.batchDeleteMessages(widget.chatId, ids);
                  }
                },
                onDeleteChat: () async {
                  final nav = Navigator.of(context);
                  final ok = await showTelegramConfirmDialog(
                    context,
                    title: chat.isGroup ? 'حذف گروه' : 'حذف گفتگو',
                    message: chat.isGroup
                        ? 'این گروه و تمام پیام‌های آن برای همه اعضا حذف خواهد شد.'
                        : 'این گفتگو و تمام پیام‌های آن برای هر دو طرف حذف خواهد شد.',
                    confirmLabel: 'حذف',
                    destructive: true,
                  );
                  if (ok && mounted) {
                    await state.deleteChat(widget.chatId);
                    if (mounted) nav.pop();
                  }
                },
                onLeaveGroup: () async {
                  final nav = Navigator.of(context);
                  final ok = await showTelegramConfirmDialog(
                    context,
                    title: 'خروج از گروه',
                    message: 'آیا مطمئن هستید که می‌خواهید از این گروه خارج شوید؟',
                    confirmLabel: 'خروج',
                    destructive: true,
                  );
                  if (ok && mounted) {
                    final left = await state.leaveGroup(widget.chatId);
                    if (left && mounted) nav.pop();
                  }
                },
                onJumpToPinned: () {
                  if (chat.pinnedMessage != null) {
                    unawaited(_jumpToMessage(chat.pinnedMessage!.id));
                  }
                },
                onUnpinMessage: () => _confirmUnpin(chat, state),
              ),
            ),
            if (hasMusic)
              Positioned(
                top: pad.top + 56.0 + (hasPinned ? 54.0 : 0.0),
                left: 0,
                right: 0,
                child: const MiniMusicPlayer(),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: MotionCurves.easeOutQuint,
                switchOutCurve: Curves.easeInCubic,
                child: _selectedIds.isNotEmpty
                    ? _SelectionBottomPillsBar(
                        key: const ValueKey('sel_bottom_bar'),
                        bottomPad: pad.bottom,
                        canReply: _selectedIds.length == 1 && canWrite,
                        canForward: canForwardSelected,
                        nova: nova,
                        onReply: () {
                          final msg = selectedMessages.first;
                          setState(() => _selectedIds.clear());
                          _startReply(msg, chat, state);
                        },
                        onForward: () => _openForwardFlow(selectedMessages),
                      )
                    : ChatComposer(
                        key: const ValueKey('composer_bar'),
                        chat: chat,
                        state: state,
                        controller: _inputCtrl,
                        focusNode: _inputFocus,
                        editingMessage: _editingMessage,
                        replyTo: _replyTo,
                        pendingForward: state.pendingForwardByChat[widget.chatId],
                        pendingAttachment: _pendingAttachment,
                        isBlocked: isBlocked,
                        blockedByOther: blockedByOther,
                        isOfficialAdmin: isOfficialAdmin,
                        onSend: _handleSend,
                        onSendAttachmentImmediately: _sendAttachmentImmediately,
                        onCancelEdit: () {
                          _inputCtrl.clear();
                          state.setChatDraft(widget.chatId, '');
                          setState(() => _editingMessage = null);
                        },
                        onCancelReply: () {
                          state.setChatReplyDraft(widget.chatId, null);
                          setState(() => _replyTo = null);
                        },
                        onCancelForward: () {
                          state.pendingForwardByChat.remove(widget.chatId);
                          setState(() {});
                        },
                        onCancelAttachment: () => setState(() => _pendingAttachment = null),
                        onAttachPicked: (att) => setState(() => _pendingAttachment = att),
                        onStartTicTacToe: _startTicTacToe,
                      ),
              ),
            ),
            if (_isJumping)
              Positioned.fill(
                child: Container(
                  color: const Color(0x44000000),
                  child: Center(
                    child: TelegramHeaderGlassBox(
                      height: 48,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2.2),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'در حال بارگذاری...',
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 10),
                            NovaTapButton(
                              onPressed: () => setState(() {
                                _jumpCancelled = true;
                                _isJumping = false;
                              }),
                              padding: const EdgeInsets.all(4),
                              child: TgCloseIcon(size: 26, color: nova.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FloatingCircleBadgeButton extends StatelessWidget {
  final Widget icon;
  final int count;
  final Color accent;
  final VoidCallback onPressed;

  const _FloatingCircleBadgeButton({
    required this.icon,
    required this.count,
    required this.accent,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        NovaHeaderIconButton(
          onPressed: onPressed,
          child: icon,
        ),
        if (count > 0)
          Positioned(
            top: -10,
            child: Container(
              height: 22,
              constraints: const BoxConstraints(minWidth: 22),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: Text(
                  toPersianDigits(count),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SelectionBottomPillsBar extends StatelessWidget {
  final double bottomPad;
  final bool canReply;
  final bool canForward;
  final NovaColors nova;
  final VoidCallback onReply;
  final VoidCallback onForward;

  const _SelectionBottomPillsBar({
    super.key,
    required this.bottomPad,
    required this.canReply,
    required this.canForward,
    required this.nova,
    required this.onReply,
    required this.onForward,
  });

  @override
  Widget build(BuildContext context) {
    if (!canReply && !canForward) {
      return SizedBox(height: bottomPad + 10);
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 4, 10, bottomPad + 10),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            if (canReply)
              Expanded(
                child: TelegramHeaderGlassBox(
                  height: 48,
                  borderRadius: BorderRadius.circular(24),
                  child: NovaTapButton(
                    onPressed: onReply,
                    borderRadius: BorderRadius.circular(24),
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'پاسخ',
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TgReplyIcon(size: 20, color: nova.textPrimary),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (canReply && canForward) const SizedBox(width: 10),
            if (canForward)
              Expanded(
                child: TelegramHeaderGlassBox(
                  height: 48,
                  borderRadius: BorderRadius.circular(24),
                  child: NovaTapButton(
                    onPressed: onForward,
                    borderRadius: BorderRadius.circular(24),
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'فوروارد',
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TgForwardIcon(size: 20, color: nova.textPrimary),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
