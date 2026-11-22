import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api_service.dart';
import 'e2ee_service.dart';

class WsService {
  final ApiService api;
  final E2eeService e2ee;

  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  Timer? _pongTimeoutTimer;
  bool _shouldReconnect = false;
  bool _connected = false;
  bool _connecting = false;
  int _connectGeneration = 0;
  int _requestCounter = 0;
  String? _activeChatId;

  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};
  final Map<String, String> _pendingSeenByChat = {};

  void Function(bool connected)? onConnectionChange;
  void Function(String chatId, Map<String, dynamic> message)? onNewMessage;
  void Function(String chatId, Map<String, dynamic> message)? onMessageEdited;
  void Function(String chatId, String messageId, Map<String, dynamic>? lastMessage, List<String>? messageIds)?
      onMessageDeleted;
  void Function(String userId, bool online, int? lastSeen)? onUserStatusChange;
  void Function(String chatId, String? byUserId, String? maxMessageId)? onMessagesSeen;
  void Function(String chatId, String messageId, List<dynamic> reactions, List<String>? unreadReactionUserIds)?
      onReactionUpdated;
  void Function(String chatId, String userId, bool isTyping)? onTypingStatus;
  void Function(String chatId, String userId, bool isUploading)? onUploadStatus;
  void Function(String chatId, Map<String, dynamic> pinnedMessage)? onMessagePinned;
  void Function(String chatId)? onMessageUnpinned;
  void Function(String chatId)? onGroupBanned;
  void Function(String chatId)? onGroupE2eeUpdated;
  void Function(String userId)? onPrivacyUpdated;
  void Function(Map<String, dynamic>? champion)? onChessChampionUpdated;
  void Function(String gameId, String opponentName)? onChessMatchFound;
  void Function(String gameId, String opponentName)? onChessJoined;
  void Function(String gameId, String senderName, String creatorId)? onChessOnlineSearching;
  void Function(String gameId, String reason, int remainingSeconds)? onChessTimerWarning;
  void Function(String gameId)? onChessSearchExpired;
  void Function(String chatId, String messageId, Map<String, dynamic> ticTacToe)? onTicTacToeUpdated;
  void Function()? onBlockStatusChanged;
  void Function()? onNotifySettingsChanged;
  void Function(int? scheduledFor)? onAccountDeletion;

  WsService({
    required this.api,
    required this.e2ee,
  });

  bool get isConnected => _connected;

  static const Map<String, String> _eventTypeAliases = {
    'newMessage': 'new_message',
    'messageEdited': 'message_edited',
    'messageDeleted': 'message_deleted',
    'messagesSeen': 'messages_seen',
    'reactionUpdate': 'reaction_updated',
    'reactionChanged': 'reaction_updated',
    'messagePinned': 'message_pinned',
    'messageUnpinned': 'message_unpinned',
  };

  void connect() {
    final token = api.token;
    if (token == null || token.isEmpty) return;
    _shouldReconnect = true;
    if (_channel != null || _connecting) return;

    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    unawaited(_openConnection(token));
  }

  void verifyConnection() {
    if ((api.token ?? '').isEmpty) return;
    if (_channel == null) {
      connect();
      return;
    }
    if (_connected) {
      _sendPingWithTimeout();
    }
  }

  void _sendPingWithTimeout() {
    if (_channel == null) return;
    if (!_sendRaw({'type': 'ping'})) return;
    if (_pongTimeoutTimer?.isActive ?? false) return;
    _pongTimeoutTimer = Timer(const Duration(seconds: 8), () {
      if (_channel != null) {
        _handleDisconnect();
      }
    });
  }

  Future<void> _openConnection(String token) async {
    if (_connecting || _channel != null || !_shouldReconnect) return;
    _connecting = true;
    final gen = ++_connectGeneration;
    final wsUrl = '${api.wsBaseUrl}/ws?token=${Uri.encodeQueryComponent(token)}';
    final wsUri = Uri.parse(wsUrl);

    try {
      await api.ensureCookies();
      if (!_shouldReconnect || gen != _connectGeneration || _channel != null) {
        return;
      }

      final headers = <String, dynamic>{};
      final cookieHeader = api.cookieHeaderFor(wsUri);
      if (cookieHeader != null && cookieHeader.isNotEmpty) {
        headers[HttpHeaders.cookieHeader] = cookieHeader;
      }

      final socket = await WebSocket.connect(
        wsUrl,
        headers: headers.isEmpty ? null : headers,
      ).timeout(const Duration(seconds: 12));

      if (!_shouldReconnect || gen != _connectGeneration || _channel != null) {
        try {
          await socket.close();
        } catch (_) {}
        return;
      }

      final channel = IOWebSocketChannel(socket);
      _channel = channel;
      _connected = true;
      onConnectionChange?.call(true);

      _sendRaw({
        'type': 'active_chat',
        'chatId': _activeChatId,
      });

      if (_pendingSeenByChat.isNotEmpty) {
        final entries = _pendingSeenByChat.entries.toList();
        _pendingSeenByChat.clear();
        for (final entry in entries) {
          _sendRaw({
            'type': 'seen',
            'chatId': entry.key,
            'maxMessageId': entry.value,
          });
        }
      }

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        _sendPingWithTimeout();
      });

      _sub = channel.stream.listen(
        (raw) {
          if (raw is String) {
            unawaited(_handleIncoming(raw, token));
          }
        },
        onDone: _handleDisconnect,
        onError: (_) => _handleDisconnect(),
      );
    } catch (_) {
      unawaited(api.ensureCookies(force: true));
      _handleDisconnect();
    } finally {
      if (gen == _connectGeneration) {
        _connecting = false;
      }
    }
  }

  void _handleDisconnect() {
    _connecting = false;
    _pingTimer?.cancel();
    _pingTimer = null;
    _pongTimeoutTimer?.cancel();
    _pongTimeoutTimer = null;
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    if (_connected) {
      _connected = false;
      onConnectionChange?.call(false);
    }
    _rejectAllPending('WebSocket disconnected');
    if (_shouldReconnect && (api.token ?? '').isNotEmpty) {
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(const Duration(milliseconds: 1800), () {
        _reconnectTimer = null;
        connect();
      });
    }
  }

  void disconnect() {
    _shouldReconnect = false;
    _connectGeneration += 1;
    _connecting = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _pongTimeoutTimer?.cancel();
    _pongTimeoutTimer = null;
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    _connected = false;
    onConnectionChange?.call(false);
    _rejectAllPending('WebSocket disconnected');
  }

  void _rejectAllPending(String reason) {
    for (final entry in _pendingRequests.values) {
      if (!entry.isCompleted) {
        entry.completeError(Exception(reason));
      }
    }
    _pendingRequests.clear();
  }

  bool _sendRaw(Map<String, dynamic> event) {
    final ch = _channel;
    if (ch == null) return false;
    try {
      ch.sink.add(jsonEncode(event));
      return true;
    } catch (_) {
      _handleDisconnect();
      return false;
    }
  }

  Future<Map<String, dynamic>> sendRequest(
    Map<String, dynamic> event, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    _requestCounter += 1;
    final reqId = '${DateTime.now().millisecondsSinceEpoch}_$_requestCounter';
    event['requestId'] = reqId;
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests[reqId] = completer;

    if (!_sendRaw(event)) {
      connect();
    }

    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pendingRequests.remove(reqId);
        throw TimeoutException('WebSocket request timeout');
      },
    );
  }

  Future<void> _handleIncoming(String raw, String token) async {
    _pongTimeoutTimer?.cancel();
    _pongTimeoutTimer = null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final data = Map<String, dynamic>.from(decoded);
      final rawType = (data['type'] ?? '').toString().trim();
      final dataType = _eventTypeAliases[rawType] ?? rawType;
      final payloadMap = data['payload'] is Map ? Map<String, dynamic>.from(data['payload']) : null;
      final msgMap = data['message'] is Map ? Map<String, dynamic>.from(data['message']) : null;

      final resolvedChatId = (data['chatId'] ??
              data['chat_id'] ??
              payloadMap?['chatId'] ??
              payloadMap?['chat_id'] ??
              msgMap?['chatId'] ??
              msgMap?['chat_id'] ??
              '')
          .toString()
          .trim();

      if (dataType == 'new_message') {
        if (resolvedChatId.isEmpty || msgMap == null) return;
        final decrypted = await e2ee.decryptMessageMap(msgMap, token, resolvedChatId);
        onNewMessage?.call(resolvedChatId, decrypted);
        if (msgMap['systemType']?.toString() == 'member_joined' && resolvedChatId.startsWith('grp_')) {
          unawaited(e2ee.syncGroupE2EEKeys(resolvedChatId, token));
        }
      } else if (dataType == 'group_e2ee_updated') {
        if (resolvedChatId.isEmpty) return;
        await e2ee.syncGroupE2EEKeys(resolvedChatId, token);
        onGroupE2eeUpdated?.call(resolvedChatId);
      } else if (dataType == 'message_edited') {
        if (resolvedChatId.isEmpty || msgMap == null) return;
        final decrypted = await e2ee.decryptMessageMap(msgMap, token, resolvedChatId);
        onMessageEdited?.call(resolvedChatId, decrypted);
      } else if (dataType == 'message_deleted') {
        if (resolvedChatId.isEmpty) return;
        Map<String, dynamic>? lastMsg =
            data['lastMessage'] is Map ? Map<String, dynamic>.from(data['lastMessage']) : null;
        if (lastMsg != null) {
          lastMsg = await e2ee.decryptMessageMap(lastMsg, token, resolvedChatId);
        }
        final rawIds = data['messageIds'] is List
            ? (data['messageIds'] as List).map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
            : null;
        final messageId = (data['messageId'] ?? data['message_id'] ?? msgMap?['id'] ?? '').toString();
        onMessageDeleted?.call(resolvedChatId, messageId, lastMsg, rawIds);
      } else if (dataType == 'user_status' || dataType == 'presence' || dataType == 'status_update') {
        final userId = (data['userId'] ??
                data['user_id'] ??
                data['chatUserId'] ??
                data['memberId'] ??
                data['username'] ??
                data['chatId'] ??
                payloadMap?['userId'] ??
                '')
            .toString()
            .trim();
        final rawStatus = (data['status'] ?? data['state'] ?? payloadMap?['status'] ?? '').toString().toLowerCase();
        final online = data['online'] ??
            data['isOnline'] ??
            data['is_online'] ??
            payloadMap?['online'] ??
            (rawStatus.isNotEmpty ? rawStatus == 'online' : false);
        final lastSeen = (data['lastSeen'] is num)
            ? (data['lastSeen'] as num).toInt()
            : (payloadMap?['lastSeen'] is num ? (payloadMap!['lastSeen'] as num).toInt() : null);
        if (userId.isNotEmpty) {
          onUserStatusChange?.call(userId, online == true, lastSeen);
        }
      } else if (dataType == 'messages_seen') {
        if (resolvedChatId.isEmpty) return;
        final byUserId = (data['byUserId'] ?? data['by_user_id'] ?? payloadMap?['byUserId'] ?? '').toString();
        final maxId = (data['maxMessageId'] ?? payloadMap?['maxMessageId'] ?? '').toString();
        onMessagesSeen?.call(
          resolvedChatId,
          byUserId.isNotEmpty ? byUserId : null,
          maxId.isNotEmpty ? maxId : null,
        );
      } else if (dataType == 'reaction_updated') {
        final msgId = (data['messageId'] ?? data['message_id'] ?? payloadMap?['messageId'] ?? '').toString();
        if (resolvedChatId.isNotEmpty && msgId.isNotEmpty) {
          final unread = data['unreadReactionUserIds'] is List
              ? (data['unreadReactionUserIds'] as List).map((e) => e.toString()).toList()
              : null;
          onReactionUpdated?.call(
            resolvedChatId,
            msgId,
            data['reactions'] is List ? data['reactions'] as List : const [],
            unread,
          );
        }
      } else if (dataType == 'typing' || dataType == 'typing_status' || dataType == 'user_typing') {
        final userId = (data['userId'] ?? data['chatUserId'] ?? data['username'] ?? '').toString().trim();
        final flag = data['isTyping'] == true || data['is_typing'] == true || data['typing'] == true;
        if (resolvedChatId.isNotEmpty && userId.isNotEmpty) {
          onTypingStatus?.call(resolvedChatId, userId, flag);
        }
      } else if (dataType == 'upload_status' || dataType == 'uploading_status' || dataType == 'user_uploading') {
        final userId = (data['userId'] ?? data['chatUserId'] ?? data['username'] ?? '').toString().trim();
        final flag = data['isUploading'] == true || data['is_uploading'] == true || data['uploading'] == true;
        if (resolvedChatId.isNotEmpty && userId.isNotEmpty) {
          onUploadStatus?.call(resolvedChatId, userId, flag);
        }
      } else if (dataType == 'message_pinned') {
        if (resolvedChatId.isNotEmpty && data['pinnedMessage'] is Map) {
          final decPinned = await e2ee.decryptMessageMap(
            Map<String, dynamic>.from(data['pinnedMessage']),
            token,
            resolvedChatId,
          );
          onMessagePinned?.call(resolvedChatId, decPinned);
        }
      } else if (dataType == 'message_unpinned') {
        if (resolvedChatId.isNotEmpty) {
          onMessageUnpinned?.call(resolvedChatId);
        }
      } else if (dataType == 'group_banned') {
        if (resolvedChatId.isNotEmpty) {
          onGroupBanned?.call(resolvedChatId);
        }
      } else if (dataType == 'chess_champion_updated') {
        onChessChampionUpdated?.call(
          data['champion'] is Map ? Map<String, dynamic>.from(data['champion']) : null,
        );
      } else if (dataType == 'chess_match_found' && data['gameId'] != null) {
        onChessMatchFound?.call(data['gameId'].toString(), (data['opponentName'] ?? '').toString());
      } else if (dataType == 'chess_joined' && data['gameId'] != null) {
        onChessJoined?.call(data['gameId'].toString(), (data['opponentName'] ?? '').toString());
      } else if (dataType == 'chess_online_searching' && data['gameId'] != null) {
        onChessOnlineSearching?.call(
          data['gameId'].toString(),
          (data['senderName'] ?? '').toString(),
          (data['creatorId'] ?? '').toString(),
        );
      } else if (dataType == 'chess_timer_warning' && data['gameId'] != null) {
        final rem = data['remainingSeconds'] is num ? (data['remainingSeconds'] as num).toInt() : 0;
        onChessTimerWarning?.call(
          data['gameId'].toString(),
          (data['reason'] ?? '').toString(),
          rem,
        );
      } else if (dataType == 'chess_search_expired' && data['gameId'] != null) {
        onChessSearchExpired?.call(data['gameId'].toString());
      } else if (dataType == 'tictactoe_updated') {
        final msgId = (data['messageId'] ?? '').toString();
        if (resolvedChatId.isNotEmpty && msgId.isNotEmpty && data['ticTacToe'] is Map) {
          onTicTacToeUpdated?.call(
            resolvedChatId,
            msgId,
            Map<String, dynamic>.from(data['ticTacToe']),
          );
        }
      } else if (dataType == 'block_status_changed') {
        onBlockStatusChanged?.call();
      } else if (dataType == 'privacy_updated') {
        onPrivacyUpdated?.call((data['userId'] ?? '').toString().trim());
      } else if (dataType == 'notify_settings_changed') {
        onNotifySettingsChanged?.call();
      } else if (dataType == 'account_deletion') {
        final sf = data['scheduledFor'] is num ? (data['scheduledFor'] as num).toInt() : null;
        onAccountDeletion?.call(sf);
      } else if (dataType == 'ping') {
        _sendRaw({'type': 'pong'});
      } else if (dataType == 'pong') {
      } else if (data['requestId'] != null) {
        final reqId = data['requestId'].toString();
        final completer = _pendingRequests.remove(reqId);
        if (completer != null && !completer.isCompleted) {
          if (dataType == 'error') {
            completer.completeError(Exception(data['error'] ?? 'WebSocket request failed'));
          } else {
            completer.complete(data);
          }
        }
      }
    } catch (_) {}
  }

  Future<bool> sendMessage({
    required String chatId,
    required String text,
    String? replyToId,
    String? replyQuoteText,
    bool replyIsQuote = false,
    Map<String, dynamic>? file,
    String? clientId,
  }) async {
    final token = api.token ?? '';
    if (text.trim().isEmpty && file == null) return false;
    final mentions = text.trim().isNotEmpty ? E2eeService.extractMentionedUsernames(text) : null;
    final encryptedText = text.trim().isNotEmpty ? await e2ee.encryptChatTextClientSide(text, token, chatId) : '';
    final quoteText = replyIsQuote ? (replyQuoteText ?? '').trim() : '';
    final encryptedQuote = quoteText.isNotEmpty ? await e2ee.encryptChatTextClientSide(quoteText, token, chatId) : null;
    return _sendRaw({
      'type': 'message',
      'chatId': chatId,
      'text': encryptedText,
      'replyToId': ?replyToId,
      'replyQuoteText': ?encryptedQuote,
      if (encryptedQuote != null) 'replyIsQuote': true,
      'file': ?file,
      'clientId': ?clientId,
      if (mentions != null && mentions.isNotEmpty) 'mentions': mentions,
    });
  }

  Future<bool> editMessage({
    required String chatId,
    required String messageId,
    required String text,
  }) async {
    final token = api.token ?? '';
    if (text.trim().isEmpty) return false;
    final mentions = E2eeService.extractMentionedUsernames(text);
    final encryptedText = await e2ee.encryptChatTextClientSide(text, token, chatId);
    return _sendRaw({
      'type': 'edit_message',
      'chatId': chatId,
      'messageId': messageId,
      'text': encryptedText,
      'mentions': mentions,
    });
  }

  bool deleteMessage(String chatId, String messageId) {
    return _sendRaw({
      'type': 'delete_message',
      'chatId': chatId,
      'messageId': messageId,
    });
  }

  void sendSeen(String chatId, String maxMessageId) {
    if (chatId.isEmpty || maxMessageId.isEmpty) return;
    final sent = _sendRaw({'type': 'seen', 'chatId': chatId, 'maxMessageId': maxMessageId});
    if (!sent) {
      _pendingSeenByChat[chatId] = maxMessageId;
    } else {
      _pendingSeenByChat.remove(chatId);
    }
  }

  void sendTyping(String chatId, bool isTyping) {
    _sendRaw({'type': 'typing', 'chatId': chatId, 'isTyping': isTyping});
  }

  void sendUploadStatus(String chatId, bool isUploading) {
    _sendRaw({'type': 'upload_status', 'chatId': chatId, 'isUploading': isUploading});
  }

  void sendActiveChat(String? chatId) {
    _activeChatId = chatId;
    _sendRaw({'type': 'active_chat', 'chatId': chatId});
  }

  Future<void> reactMessage(String chatId, String messageId, String emoji) async {
    await sendRequest({
      'type': 'react_message',
      'chatId': chatId,
      'messageId': messageId,
      'emoji': emoji,
    });
  }

  Future<void> unreactMessage(String chatId, String messageId) async {
    await sendRequest({
      'type': 'unreact_message',
      'chatId': chatId,
      'messageId': messageId,
    });
  }
}
