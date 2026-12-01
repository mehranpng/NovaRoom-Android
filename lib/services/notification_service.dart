import 'package:flutter/services.dart';

import '../models/models.dart';
import '../utils/persian_format.dart';

class _NotifLineEntry {
  final String id;
  final String line;

  const _NotifLineEntry({required this.id, required this.line});
}

class NotificationService {
  static const MethodChannel _channel = MethodChannel('co.novaroom.novaroom_android/notifications');
  static const int _chatNotifId = 1001;
  static const int _chessGameNotifId = 2001;
  static const int _chessOnlineNotifId = 2002;
  static const int _testNotifId = 3001;
  static const int _smartCooldownMs = 30000;

  String permissionStatus = 'unknown';
  bool nativeAvailable = true;
  void Function(String payload)? onNotificationTap;

  final Map<String, List<_NotifLineEntry>> _activeChatEntries = {};
  final Map<String, int> _lastSoundAtByChat = {};
  final Map<String, String> _lastChatTitles = {};

  NotificationService() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNotificationTap') {
        final payload = call.arguments?.toString() ?? '';
        if (payload.isNotEmpty) {
          onNotificationTap?.call(payload);
        }
      }
    });
  }

  Future<void> init() async {
    await _stopLegacyBackgroundService();
    await promptPermissionOnLaunch();
    await consumeInitialPayload();
  }

  Future<String> promptPermissionOnLaunch() async {
    try {
      final res = await _channel.invokeMethod<String>('promptPermissionOnLaunch');
      nativeAvailable = true;
      permissionStatus = res ?? 'unknown';
    } on MissingPluginException {
      nativeAvailable = false;
      permissionStatus = 'unknown';
    } catch (_) {
      permissionStatus = 'unknown';
    }
    return permissionStatus;
  }

  Future<String> refreshPermissionStatus() async {
    try {
      final res = await _channel.invokeMethod<String>('getPermissionStatus');
      nativeAvailable = true;
      permissionStatus = res ?? 'unknown';
    } on MissingPluginException {
      nativeAvailable = false;
      permissionStatus = 'unknown';
    } catch (_) {
      permissionStatus = 'unknown';
    }
    return permissionStatus;
  }

  Future<String> requestPermission() async {
    try {
      final res = await _channel.invokeMethod<String>('requestPermission');
      nativeAvailable = true;
      permissionStatus = res ?? 'denied';
    } on MissingPluginException {
      nativeAvailable = false;
      permissionStatus = 'unknown';
    } catch (_) {
      permissionStatus = 'denied';
    }
    return permissionStatus;
  }

  Future<void> openSystemSettings() async {
    try {
      await _channel.invokeMethod('openNotificationSettings');
    } catch (_) {}
  }

  Future<void> consumeInitialPayload() async {
    try {
      final payload = await _channel.invokeMethod<String>('consumeInitialPayload');
      if (payload != null && payload.isNotEmpty) {
        onNotificationTap?.call(payload);
      }
    } catch (_) {}
  }

  static bool isUserMentioned(
    ChatMessage message, {
    required String myUserId,
    required String myUsername,
  }) {
    if (message.unreadMentionUserIds.contains(myUserId)) return true;
    if (message.replyTo?.senderId == myUserId) return true;
    final cleanUser = myUsername.trim().toLowerCase();
    if (cleanUser.isNotEmpty && message.text.toLowerCase().contains('@$cleanUser')) {
      return true;
    }
    return false;
  }

  String _formatMessageBody(
    ChatMessage message, {
    required bool isGroup,
    required String myUserId,
    required String myUsername,
  }) {
    String base;
    if (message.ticTacToe != null) {
      base = '🎮 بازی دوز';
    } else if (message.chessInvite != null) {
      base = '♟️ دعوت به بازی شطرنج';
    } else if (message.file != null) {
      final mime = message.file!.mimeType.toLowerCase();
      final label = mime.startsWith('image/')
          ? '📷 تصویر'
          : (mime.startsWith('video/')
              ? '📹 ویدیو'
              : (mime.startsWith('audio/') ? '🎵 فایل صوتی' : '📎 فایل'));
      final caption = message.text.trim();
      base = caption.isNotEmpty ? '$label: $caption' : label;
    } else {
      final t = message.text.trim();
      base = t.isNotEmpty ? t : 'پیام جدید';
    }

    if (isGroup && isUserMentioned(message, myUserId: myUserId, myUsername: myUsername)) {
      base = '$base (شما را منشن کرد)';
    }

    if (isGroup) {
      final sender = (message.senderName ?? '').trim();
      if (sender.isNotEmpty) {
        return '$sender: $base';
      }
    }
    return base;
  }

  Future<void> showChatNotification({
    required ChatThread? chat,
    required String chatId,
    required ChatMessage message,
    required String myUserId,
    required String myUsername,
    required bool playSound,
  }) async {
    final isGroup = chat?.isGroup ?? chatId.startsWith('grp_');
    final title = (chat?.otherUser.name.trim().isNotEmpty == true)
        ? chat!.otherUser.name.trim()
        : ((message.senderName ?? '').trim().isNotEmpty ? message.senderName!.trim() : 'نواروم');
    final line = _formatMessageBody(
      message,
      isGroup: isGroup,
      myUserId: myUserId,
      myUsername: myUsername,
    );

    final list = List<_NotifLineEntry>.from(_activeChatEntries[chatId] ?? const []);
    list.removeWhere((e) => e.id == message.id);
    list.add(_NotifLineEntry(id: message.id, line: line));
    while (list.length > 5) {
      list.removeAt(0);
    }
    _activeChatEntries[chatId] = list;
    _lastChatTitles[chatId] = title;

    final now = DateTime.now().millisecondsSinceEpoch;
    final lastSoundAt = _lastSoundAtByChat[chatId] ?? 0;
    final inSmartCooldown = (now - lastSoundAt) < _smartCooldownMs;
    final silent = !playSound || inSmartCooldown;
    if (!silent) {
      _lastSoundAtByChat[chatId] = now;
    }

    await _invokeShow(
      tag: 'chat:$chatId',
      id: _chatNotifId,
      title: title,
      body: line,
      lines: list.map((e) => e.line).toList(),
      summaryText: list.length > 1 ? '${list.length} پیام جدید' : null,
      payload: 'chat:$chatId',
      silent: silent,
      number: list.length,
    );
  }

  Future<void> onMessageEditedInChat({
    required ChatThread? chat,
    required String chatId,
    required ChatMessage updated,
    required String myUserId,
    required String myUsername,
  }) async {
    final list = _activeChatEntries[chatId];
    if (list == null || list.isEmpty) return;
    final idx = list.indexWhere((e) => e.id == updated.id);
    if (idx == -1) return;

    final isGroup = chat?.isGroup ?? chatId.startsWith('grp_');
    final newLine = _formatMessageBody(
      updated,
      isGroup: isGroup,
      myUserId: myUserId,
      myUsername: myUsername,
    );
    list[idx] = _NotifLineEntry(id: updated.id, line: newLine);
    final title = _lastChatTitles[chatId] ?? chat?.otherUser.name ?? 'نواروم';

    await _invokeShow(
      tag: 'chat:$chatId',
      id: _chatNotifId,
      title: title,
      body: list.last.line,
      lines: list.map((e) => e.line).toList(),
      summaryText: list.length > 1 ? '${list.length} پیام جدید' : null,
      payload: 'chat:$chatId',
      silent: true,
      number: list.length,
    );
  }

  Future<void> onMessagesDeletedInChat(String chatId, Set<String> deletedIds) async {
    final list = _activeChatEntries[chatId];
    if (list == null || list.isEmpty || deletedIds.isEmpty) return;
    final before = list.length;
    list.removeWhere((e) => deletedIds.contains(e.id));
    if (list.length == before) return;

    if (list.isEmpty) {
      await cancelChatNotification(chatId);
      return;
    }

    final title = _lastChatTitles[chatId] ?? 'نواروم';
    await _invokeShow(
      tag: 'chat:$chatId',
      id: _chatNotifId,
      title: title,
      body: list.last.line,
      lines: list.map((e) => e.line).toList(),
      summaryText: list.length > 1 ? '${list.length} پیام جدید' : null,
      payload: 'chat:$chatId',
      silent: true,
      number: list.length,
    );
  }

  Future<void> cancelChatNotification(String chatId) async {
    _activeChatEntries.remove(chatId);
    _lastChatTitles.remove(chatId);
    await _invokeCancel(tag: 'chat:$chatId', id: _chatNotifId);
  }

  Future<void> showChessNotification({
    required String event,
    required String gameId,
    String senderName = '',
    int remainingSeconds = 0,
    String reason = '',
    required bool playSound,
  }) async {
    String title = 'شطرنج نواروم';
    String body = 'به‌روزرسانی بازی شطرنج';
    String tag = 'chess:$gameId';
    String payload = 'chess:$gameId';
    int id = _chessGameNotifId;

    if (event == 'matchmaking_matched' || event == 'joined') {
      title = 'حریف پیدا شد!';
      final name = senderName.trim().isNotEmpty ? senderName.trim() : 'حریف';
      body = 'بازی شطرنج با $name آماده است.';
      await cancelChessOnlineNotification();
    } else if (event == 'matchmaking_searching') {
      title = 'شطرنج آنلاین';
      final name = senderName.trim().isNotEmpty ? senderName.trim() : 'یک بازیکن';
      body = '$name منتظر حریف در شطرنج آنلاین است.';
      tag = 'chess:online-search';
      payload = 'chess:online-search';
      id = _chessOnlineNotifId;
    } else if (event == 'timer_warning') {
      title = 'هشدار زمان شطرنج';
      final secText = toPersianDigits(remainingSeconds);
      if (reason == 'first_move_timeout') {
        body = 'فقط $secText ثانیه تا پایان مهلت حرکت اول باقی مانده است!';
      } else if (reason == 'long_move_abandonment') {
        body = 'فقط $secText ثانیه تا پایان مهلت حرکت شما باقی مانده است!';
      } else if (reason == 'disconnect_abandonment') {
        body = 'حریف در انتظار اتصال شماست! $secText ثانیه باقی مانده است.';
      } else if (reason == 'turn_expire') {
        body = 'فقط $secText ثانیه تا پایان نوبت شما باقی مانده است!';
      } else {
        body = 'فقط $secText ثانیه زمان دارید!';
      }
    }

    await _invokeShow(
      tag: tag,
      id: id,
      title: title,
      body: body,
      payload: payload,
      silent: !playSound,
      number: 1,
    );
  }

  Future<void> cancelChessNotification(String gameId) async {
    await _invokeCancel(tag: 'chess:$gameId', id: _chessGameNotifId);
  }

  Future<void> cancelChessOnlineNotification() async {
    await _invokeCancel(tag: 'chess:online-search', id: _chessOnlineNotifId);
  }

  Future<bool> showTestNotification({required bool playSound}) async {
    final shown = await _invokeShow(
      tag: 'novaroom:test',
      id: _testNotifId,
      title: 'اعلان آزمایشی نواروم',
      body: 'اعلان‌های هوشمند دستگاه شما فعال و آماده هستند.',
      payload: '',
      silent: !playSound,
      number: 1,
    );
    if (playSound) {
      await SystemSound.play(SystemSoundType.alert);
    }
    return shown;
  }

  Future<void> cancelAll() async {
    _activeChatEntries.clear();
    _lastChatTitles.clear();
    _lastSoundAtByChat.clear();
    try {
      await _channel.invokeMethod('cancelAll');
    } catch (_) {}
  }

  Future<void> _stopLegacyBackgroundService() async {
    try {
      await _channel.invokeMethod('setBackgroundServiceEnabled', {'enabled': false});
    } catch (_) {}
  }

  Future<bool> _invokeShow({
    required String tag,
    required int id,
    required String title,
    required String body,
    List<String>? lines,
    String? summaryText,
    required String payload,
    required bool silent,
    required int number,
  }) async {
    try {
      await _channel.invokeMethod('showNotification', {
        'tag': tag,
        'id': id,
        'title': title,
        'body': body,
        'lines': ?lines,
        'summaryText': ?summaryText,
        'payload': payload,
        'silent': silent,
        'number': number,
      });
      nativeAvailable = true;
      return true;
    } on MissingPluginException {
      nativeAvailable = false;
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _invokeCancel({required String tag, required int id}) async {
    try {
      await _channel.invokeMethod('cancelNotification', {
        'tag': tag,
        'id': id,
      });
    } catch (_) {}
  }
}
