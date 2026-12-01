import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/e2ee_service.dart';
import '../services/file_service.dart';
import '../services/notification_service.dart';
import '../services/ws_service.dart';
import '../theme/app_theme.dart';

class AppState extends ChangeNotifier {
  final ApiService api = ApiService();
  final E2eeService e2ee = E2eeService();
  final NotificationService notifications = NotificationService();
  late final FileService files;
  late final WsService ws;

  final AudioPlayer audioPlayer = AudioPlayer();
  FileMetadata? playingAudioFile;
  String? playingAudioChatId;
  bool audioIsPlaying = false;
  bool audioLoading = false;
  bool audioLoop = false;
  double audioSpeed = 1.0;
  double audioVolume = 1.0;
  Duration audioPosition = Duration.zero;
  Duration audioDuration = Duration.zero;

  bool initialized = false;
  bool isAuthChecking = true;
  bool isAuthenticated = false;
  bool wsConnected = false;
  bool chatsLoading = false;
  bool chatsUpdating = false;

  AppUser? currentUser;
  String? activeChatId;
  int selectedTabIndex = 0;

  AppThemeMode themeMode = AppThemeMode.system;
  String accentId = 'blue';
  AccentIntensity accentIntensity = AccentIntensity.high;
  bool ultraDarkMode = true;
  bool blurEffect = true;
  bool visualEffects = true;
  String wallpaperId = 'tg-astronaut-cats';
  double wallpaperIntensity = 50.0;
  double wallpaperScale = 60.0;
  String wallpaperTintId = 'theme';
  bool wallpaperBlur = false;
  double messageFontSize = 16.0;
  double messageBubbleRadius = 18.0;
  bool chatListThreeLines = false;
  bool sendByEnter = false;

  bool notifyMessages = true;
  bool notifyChess = true;
  bool notifyChessOnline = true;
  bool notifySound = true;
  bool notifySmart = true;
  Map<String, String> chatNotifyModes = {};

  bool autoDownloadImages = true;
  bool autoDownloadVideos = false;
  bool autoDownloadAudio = false;
  bool autoDownloadFiles = false;

  List<ChatThread> chats = [];
  final Map<String, ChatThread> pendingDirectThreads = {};
  List<String> pinnedChatIds = [];
  List<String> blockedChatIds = [];
  final Map<String, List<ChatMessage>> messagesByChat = {};
  final Map<String, bool> loadingInitialByChat = {};
  final Map<String, bool> hasOlderByChat = {};
  final Map<String, bool> loadingOlderByChat = {};
  final Map<String, bool> hasNewerByChat = {};
  final Map<String, bool> loadingNewerByChat = {};
  final Map<String, String> firstUnreadIdByChat = {};
  final Map<String, List<AppUser>> groupMembersByChat = {};
  final Map<String, ({int total, int online, bool membershipClosed})> chatStatsByChat = {};
  final Map<String, PendingForwardDraft> pendingForwardByChat = {};
  final Map<String, Set<String>> typingUsersByChat = {};
  final Map<String, Set<String>> uploadingUsersByChat = {};
  final Map<String, String> chatDrafts = {};
  final Map<String, MessageReply?> chatReplyDrafts = {};
  final Map<String, Timer> _typingClearTimers = {};
  final Map<String, Timer> _uploadClearTimers = {};
  final Map<String, bool> _cancelledUploads = {};
  final Set<String> _loadingMessagesInFlight = {};
  String? _playingTempFilePath;
  bool _audioCompleted = false;

  List<AIChatSummary> aiChats = [];
  String? activeAiChatId;
  bool aiTemporaryMode = false;
  final Map<String, List<ChatMessage>> aiMessagesByChat = {};
  String aiSelectedModel = 'nova-flash';
  AIUsageStatus aiFlashUsage = const AIUsageStatus();
  AIUsageStatus aiProUsage = const AIUsageStatus();
  List<AIMemoryItem> aiMemories = [];
  String? streamingAiChatId;
  bool _aiCancelled = false;

  ChessChampionInfo? chessChampion;
  String? activeChessGameId;
  bool chessAiMode = false;
  int chessEventVersion = 0;
  String? lastExpiredChessSearchId;

  List<LoginEventItem> loginEvents = [];
  bool hasUnseenLoginLogs = false;
  bool? recoveryConfirmed;

  DateTime? _pausedAt;
  bool _wsWasDisconnected = false;
  bool _appInForeground = true;
  String? pendingNotificationChatId;

  void Function(String gameId, String opponentName)? onChessMatchFoundAlert;

  AppState() {
    files = FileService(api: api, e2ee: e2ee);
    ws = WsService(api: api, e2ee: e2ee);
    _bindE2eeFetchers();
    _bindWsCallbacks();
    _bindAudioListeners();
    _bindNotificationTap();
  }

  void _bindNotificationTap() {
    notifications.onNotificationTap = (payload) {
      if (payload.startsWith('chat:')) {
        final chatId = payload.substring(5).trim();
        if (chatId.isNotEmpty) {
          pendingNotificationChatId = chatId;
          notifyListeners();
        }
      } else if (payload.startsWith('chess:')) {
        final gameId = payload.substring(6).trim();
        if (gameId.isNotEmpty && gameId != 'online-search') {
          activeChessGameId = gameId;
          unawaited(notifications.cancelChessNotification(gameId));
        } else if (gameId == 'online-search') {
          unawaited(notifications.cancelChessOnlineNotification());
        }
        chessEventVersion += 1;
        setSelectedTab(1);
      }
    };
  }

  String? consumePendingNotificationChatId() {
    final cid = pendingNotificationChatId;
    pendingNotificationChatId = null;
    return cid;
  }

  Color get accentColor {
    final brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final dark = themeMode == AppThemeMode.dark ||
        (themeMode == AppThemeMode.system && brightness == Brightness.dark);
    return AppPalette.resolveAccent(
      accentId: accentId,
      isDark: dark,
      intensity: accentIntensity,
    );
  }

  Color accentColorFor(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppPalette.resolveAccent(
      accentId: accentId,
      isDark: dark,
      intensity: accentIntensity,
    );
  }

  void _bindE2eeFetchers() {
    e2ee.peerPublicKeyFetcher = (peerChatId, token) async {
      final res = await api.get('/e2ee/users/${Uri.encodeComponent(peerChatId)}/public-key');
      if (res is Map && res['publicKey'] != null) {
        return res['publicKey'].toString();
      }
      return null;
    };
    e2ee.groupKeysFetcher = (chatId, token) async {
      final res = await api.get('/e2ee/groups/${Uri.encodeComponent(chatId)}/keys');
      return res is Map ? Map<String, dynamic>.from(res) : null;
    };
    e2ee.groupKeysUpdater = (chatId, token, encryptedKeys, senderPub, keyVersion) async {
      await api.put('/e2ee/groups/${Uri.encodeComponent(chatId)}/keys', body: {
        'encryptedKeys': encryptedKeys,
        'senderPublicKey': senderPub,
        'keyVersion': keyVersion,
      });
    };
  }

  void _bindAudioListeners() {
    audioPlayer.onPlayerStateChanged.listen((state) {
      audioIsPlaying = state == PlayerState.playing;
      notifyListeners();
    });
    audioPlayer.onPositionChanged.listen((pos) {
      audioPosition = pos;
      notifyListeners();
    });
    audioPlayer.onDurationChanged.listen((dur) {
      audioDuration = dur;
      notifyListeners();
    });
    audioPlayer.onPlayerComplete.listen((_) {
      audioIsPlaying = false;
      _audioCompleted = true;
      audioPosition = Duration.zero;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    for (final t in _typingClearTimers.values) {
      t.cancel();
    }
    _typingClearTimers.clear();
    for (final t in _uploadClearTimers.values) {
      t.cancel();
    }
    _uploadClearTimers.clear();
    unawaited(audioPlayer.dispose());
    super.dispose();
  }

  void handleAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _appInForeground = false;
      _pausedAt ??= DateTime.now();
      ws.sendActiveChat(null);
      return;
    }
    if (state == AppLifecycleState.resumed) {
      _appInForeground = true;
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (!isAuthenticated) return;
      unawaited(notifications.refreshPermissionStatus());
      if (activeChatId != null && selectedTabIndex == 0) {
        ws.sendActiveChat(activeChatId);
      }
      if (ws.isConnected) {
        ws.verifyConnection();
        if (pausedAt != null && DateTime.now().difference(pausedAt) > const Duration(seconds: 30)) {
          unawaited(loadChats(silent: true));
          unawaited(loadPins());
          unawaited(loadLoginEvents());
        }
      } else {
        _wsWasDisconnected = true;
        ws.connect();
      }
    }
  }

  void _bindWsCallbacks() {
    ws.onConnectionChange = (connected) {
      final wasConnected = wsConnected;
      wsConnected = connected;
      if (!connected && wasConnected) {
        _wsWasDisconnected = true;
      } else if (connected && _wsWasDisconnected) {
        _wsWasDisconnected = false;
        if (isAuthenticated) {
          unawaited(loadChats());
          unawaited(loadPins());
          unawaited(loadLoginEvents());
          if (activeChatId != null && selectedTabIndex == 0) {
            final active = activeChatId!;
            if (hasNewerByChat[active] == true) {
              unawaited(loadNewerMessages(active));
            } else {
              unawaited(loadChatMessages(active));
            }
          }
        }
      }
      notifyListeners();
    };

    ws.onNewMessage = (chatId, rawMap) {
      final msg = ChatMessage.fromJson(rawMap);
      final list = List<ChatMessage>.from(messagesByChat[chatId] ?? const []);

      final clientId = msg.clientId;
      if (clientId != null && clientId.isNotEmpty) {
        list.removeWhere((m) => m.id == clientId || m.clientId == clientId);
      }
      if (hasNewerByChat[chatId] != true) {
        if (!list.any((m) => m.id == msg.id)) {
          list.add(msg);
        }
        list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        messagesByChat[chatId] = list;
      }

      final idx = chats.indexWhere((c) => c.id == chatId);
      final myId = currentUser?.chatId ?? '';
      final isMe = msg.senderId == myId;
      final isViewing = _appInForeground && activeChatId == chatId && selectedTabIndex == 0;

      if (idx != -1) {
        final old = chats[idx];
        final nextUnread = (isMe || isViewing) ? 0 : old.unreadCount + 1;
        final nextMentions = List<String>.from(old.unreadMentionIds);
        if (!isMe &&
            !old.isOfficialChannel &&
            !old.isSavedMessages &&
            myId.isNotEmpty &&
            msg.unreadMentionUserIds.contains(myId) &&
            !nextMentions.contains(msg.id)) {
          nextMentions.add(msg.id);
        }
        chats[idx] = old.copyWith(
          lastMessage: msg,
          unreadCount: nextUnread,
          unreadMentionIds: nextMentions,
          updatedAt: msg.timestamp,
        );
        _sortChats();
      } else {
        unawaited(loadChats());
      }

      if (msg.systemType == 'member_joined' ||
          msg.systemType == 'member_left' ||
          msg.systemType == 'member_removed') {
        unawaited(loadGroupMembers(chatId));
        unawaited(loadChatStats(chatId));
      }

      if (!isMe && isViewing) {
        ws.sendSeen(chatId, msg.id);
      } else if (!isMe && notifyMessages && isAuthenticated) {
        final mode = getChatNotifyMode(chatId);
        final myId = currentUser?.chatId ?? '';
        final myUsername = currentUser?.username ?? '';
        final shouldNotify = mode == 'all' ||
            (mode == 'mentions' &&
                NotificationService.isUserMentioned(
                  msg,
                  myUserId: myId,
                  myUsername: myUsername,
                ));
        if (shouldNotify) {
          final thread = idx != -1 ? chats[idx] : null;
          unawaited(
            notifications.showChatNotification(
              chat: thread,
              chatId: chatId,
              message: msg,
              myUserId: myId,
              myUsername: myUsername,
              playSound: notifySound,
            ),
          );
        }
      }
      notifyListeners();
    };

    ws.onMessageEdited = (chatId, rawMap) {
      final updated = ChatMessage.fromJson(rawMap);
      final list = messagesByChat[chatId];
      if (list != null) {
        final idx = list.indexWhere((m) => m.id == updated.id);
        if (idx != -1) {
          list[idx] = updated;
        }
      }
      final cIdx = chats.indexWhere((c) => c.id == chatId);
      if (cIdx != -1) {
        final oldChat = chats[cIdx];
        final updatedLast = oldChat.lastMessage?.id == updated.id ? updated : oldChat.lastMessage;
        final updatedPin = oldChat.pinnedMessage?.id == updated.id
            ? PinnedMessage(
                id: updated.id,
                senderId: updated.senderId,
                senderName: updated.senderName ?? oldChat.pinnedMessage?.senderName,
                text: updated.text,
                timestamp: updated.timestamp,
                file: updated.file ?? oldChat.pinnedMessage?.file,
              )
            : oldChat.pinnedMessage;
        chats[cIdx] = oldChat.copyWith(
          lastMessage: updatedLast,
          pinnedMessage: updatedPin,
        );
      }
      unawaited(
        notifications.onMessageEditedInChat(
          chat: cIdx != -1 ? chats[cIdx] : null,
          chatId: chatId,
          updated: updated,
          myUserId: currentUser?.chatId ?? '',
          myUsername: currentUser?.username ?? '',
        ),
      );
      notifyListeners();
    };

    ws.onMessageDeleted = (chatId, messageId, lastMsgMap, messageIds) {
      final idsToRemove = <String>{
        if (messageId.isNotEmpty) messageId,
        ...?messageIds,
      };
      final list = messagesByChat[chatId];
      if (list != null) {
        list.removeWhere((m) => idsToRemove.contains(m.id));
      }
      final cIdx = chats.indexWhere((c) => c.id == chatId);
      if (cIdx != -1) {
        final oldChat = chats[cIdx];
        final nextLast = lastMsgMap != null ? ChatMessage.fromJson(lastMsgMap) : null;
        final deletedLast = oldChat.lastMessage != null && idsToRemove.contains(oldChat.lastMessage!.id);
        final deletedPin = oldChat.pinnedMessage != null && idsToRemove.contains(oldChat.pinnedMessage!.id);
        final nextMentions = oldChat.unreadMentionIds.where((id) => !idsToRemove.contains(id)).toList();
        final nextReactions = oldChat.unreadReactionIds.where((id) => !idsToRemove.contains(id)).toList();
        chats[cIdx] = oldChat.copyWith(
          lastMessage: nextLast ?? (deletedLast ? null : oldChat.lastMessage),
          clearLastMessage: nextLast == null && deletedLast,
          clearPinnedMessage: deletedPin,
          unreadMentionIds: nextMentions,
          unreadReactionIds: nextReactions,
        );
      }
      unawaited(notifications.onMessagesDeletedInChat(chatId, idsToRemove));
      notifyListeners();
    };

    ws.onUserStatusChange = (userId, online, lastSeen) {
      var changed = false;
      for (var i = 0; i < chats.length; i++) {
        if (chats[i].otherUser.chatId == userId) {
          chats[i] = chats[i].copyWith(
            otherUser: chats[i].otherUser.copyWith(
              online: online,
              lastSeen: lastSeen ?? chats[i].otherUser.lastSeen,
            ),
          );
          changed = true;
        }
      }
      groupMembersByChat.forEach((cid, members) {
        var memberChanged = false;
        for (var i = 0; i < members.length; i++) {
          if (members[i].chatId == userId) {
            members[i] = members[i].copyWith(
              online: online,
              lastSeen: lastSeen ?? members[i].lastSeen,
            );
            memberChanged = true;
            changed = true;
          }
        }
        if (memberChanged && chatStatsByChat.containsKey(cid)) {
          final onlineCount = members.where((m) => m.online).length.clamp(1, members.length);
          final prev = chatStatsByChat[cid]!;
          chatStatsByChat[cid] = (
            total: prev.total > 0 ? prev.total : members.length,
            online: onlineCount,
            membershipClosed: prev.membershipClosed,
          );
        }
      });
      if (changed) notifyListeners();
    };

    ws.onMessagesSeen = (chatId, byUserId, maxMessageId) {
      final myId = currentUser?.chatId;
      if (byUserId != null && myId != null && byUserId == myId) {
        final cIdx = chats.indexWhere((c) => c.id == chatId);
        if (cIdx != -1) {
          chats[cIdx] = chats[cIdx].copyWith(
            unreadCount: 0,
          );
        }
        unawaited(notifications.cancelChatNotification(chatId));
        notifyListeners();
        return;
      }
      final list = messagesByChat[chatId];
      if (list != null) {
        var maxIdx = list.length - 1;
        if (maxMessageId != null && maxMessageId.isNotEmpty) {
          final found = list.indexWhere((m) => m.id == maxMessageId);
          if (found != -1) {
            maxIdx = found;
          }
        }
        for (var i = 0; i <= maxIdx && i < list.length; i++) {
          if (list[i].senderId == myId && list[i].deliveryStatus != 'sending' && !list[i].seen) {
            list[i] = list[i].copyWith(seen: true);
          }
        }
      }
      final cIdx = chats.indexWhere((c) => c.id == chatId);
      if (cIdx != -1 && chats[cIdx].lastMessage != null) {
        final lm = chats[cIdx].lastMessage!;
        if (lm.senderId == myId && lm.deliveryStatus != 'sending') {
          chats[cIdx] = chats[cIdx].copyWith(
            lastMessage: lm.copyWith(seen: true),
          );
        }
      }
      notifyListeners();
    };

    ws.onReactionUpdated = (chatId, messageId, rawReactions, unreadReactionUserIds) {
      final reactions = rawReactions
          .whereType<Map>()
          .map((e) => MessageReaction.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final list = messagesByChat[chatId];
      if (list != null) {
        final idx = list.indexWhere((m) => m.id == messageId);
        if (idx != -1) {
          list[idx] = list[idx].copyWith(
            reactions: reactions,
            unreadReactionUserIds: unreadReactionUserIds ?? list[idx].unreadReactionUserIds,
          );
        }
      }
      final myId = currentUser?.chatId ?? '';
      final cIdx = chats.indexWhere((c) => c.id == chatId);
      if (cIdx != -1 && myId.isNotEmpty && unreadReactionUserIds != null) {
        final old = chats[cIdx];
        if (!old.isOfficialChannel && !old.isSavedMessages) {
          final nextIds = List<String>.from(old.unreadReactionIds);
          if (unreadReactionUserIds.contains(myId)) {
            if (!nextIds.contains(messageId)) nextIds.add(messageId);
          } else {
            nextIds.remove(messageId);
          }
          chats[cIdx] = old.copyWith(unreadReactionIds: nextIds);
        }
      }
      notifyListeners();
    };

    ws.onTypingStatus = (chatId, userId, isTyping) {
      if (userId == currentUser?.chatId) return;
      final set = typingUsersByChat.putIfAbsent(chatId, () => <String>{});
      final timerKey = '$chatId|$userId';
      _typingClearTimers[timerKey]?.cancel();
      if (isTyping) {
        set.add(userId);
        _typingClearTimers[timerKey] = Timer(const Duration(seconds: 6), () {
          typingUsersByChat[chatId]?.remove(userId);
          notifyListeners();
        });
      } else {
        set.remove(userId);
      }
      notifyListeners();
    };

    ws.onUploadStatus = (chatId, userId, isUploading) {
      if (userId == currentUser?.chatId) return;
      final set = uploadingUsersByChat.putIfAbsent(chatId, () => <String>{});
      final timerKey = '$chatId|$userId';
      _uploadClearTimers[timerKey]?.cancel();
      if (isUploading) {
        set.add(userId);
        _uploadClearTimers[timerKey] = Timer(const Duration(seconds: 15), () {
          uploadingUsersByChat[chatId]?.remove(userId);
          notifyListeners();
        });
      } else {
        set.remove(userId);
      }
      notifyListeners();
    };

    ws.onMessagePinned = (chatId, pinnedMap) {
      final pinned = PinnedMessage.fromJson(pinnedMap);
      final idx = chats.indexWhere((c) => c.id == chatId);
      if (idx != -1) {
        chats[idx] = chats[idx].copyWith(pinnedMessage: pinned);
        notifyListeners();
      }
    };

    ws.onMessageUnpinned = (chatId) {
      final idx = chats.indexWhere((c) => c.id == chatId);
      if (idx != -1) {
        chats[idx] = chats[idx].copyWith(clearPinnedMessage: true);
        notifyListeners();
      }
    };

    ws.onGroupBanned = (chatId) {
      chats.removeWhere((c) => c.id == chatId);
      if (activeChatId == chatId) {
        activeChatId = null;
      }
      unawaited(notifications.cancelChatNotification(chatId));
      notifyListeners();
    };

    ws.onGroupE2eeUpdated = (chatId) {
      unawaited(loadChats());
      if (activeChatId == chatId) {
        unawaited(loadChatMessages(chatId));
      }
    };

    ws.onChessChampionUpdated = (champMap) {
      chessChampion = champMap != null ? ChessChampionInfo.fromJson(champMap) : null;
      notifyListeners();
    };

    ws.onChessMatchFound = (gameId, opponentName) {
      final wasViewingChess = _appInForeground && selectedTabIndex == 1;
      activeChessGameId = gameId;
      selectedTabIndex = 1;
      chessEventVersion += 1;
      unawaited(notifications.cancelChessOnlineNotification());
      if (!wasViewingChess && notifyChess) {
        unawaited(
          notifications.showChessNotification(
            event: 'matchmaking_matched',
            gameId: gameId,
            senderName: opponentName,
            playSound: notifySound,
          ),
        );
      }
      onChessMatchFoundAlert?.call(gameId, opponentName);
      notifyListeners();
    };

    ws.onChessJoined = (gameId, opponentName) {
      chessEventVersion += 1;
      if (!(_appInForeground && selectedTabIndex == 1 && activeChessGameId == gameId) && notifyChess) {
        unawaited(
          notifications.showChessNotification(
            event: 'joined',
            gameId: gameId,
            senderName: opponentName,
            playSound: notifySound,
          ),
        );
      }
      notifyListeners();
    };

    ws.onChessOnlineSearching = (gameId, senderName, creatorId) {
      if (!notifyChessOnline) return;
      if (_appInForeground && selectedTabIndex == 1) return;
      if (creatorId.isNotEmpty && creatorId == currentUser?.chatId) return;
      unawaited(
        notifications.showChessNotification(
          event: 'matchmaking_searching',
          gameId: gameId,
          senderName: senderName,
          playSound: notifySound,
        ),
      );
    };

    ws.onChessTimerWarning = (gameId, reason, remainingSeconds) {
      if (!notifyChess) return;
      if (_appInForeground && selectedTabIndex == 1 && activeChessGameId == gameId) return;
      unawaited(
        notifications.showChessNotification(
          event: 'timer_warning',
          gameId: gameId,
          reason: reason,
          remainingSeconds: remainingSeconds,
          playSound: notifySound,
        ),
      );
    };

    ws.onChessSearchExpired = (gameId) {
      lastExpiredChessSearchId = gameId;
      chessEventVersion += 1;
      unawaited(notifications.cancelChessOnlineNotification());
      notifyListeners();
    };

    ws.onTicTacToeUpdated = (chatId, messageId, rawGame) {
      final nextGame = TicTacToeData.fromJson(rawGame);
      final list = messagesByChat[chatId];
      if (list != null) {
        final idx = list.indexWhere((m) => m.id == messageId);
        if (idx != -1) {
          final existing = list[idx].ticTacToe;
          if (existing == null || nextGame.progressScore >= existing.progressScore) {
            list[idx] = list[idx].copyWith(ticTacToe: nextGame);
            notifyListeners();
          }
        }
      }
    };

    ws.onBlockStatusChanged = () {
      unawaited(loadBlockedUsers());
      unawaited(loadChats());
    };

    ws.onPrivacyUpdated = (_) {
      unawaited(refreshProfile());
      unawaited(loadChats());
    };

    ws.onNotifySettingsChanged = () {
      unawaited(loadNotificationSettings());
    };

    ws.onAccountDeletion = (scheduledFor) {
      if (currentUser != null) {
        currentUser = currentUser!.copyWith(
          deletionScheduledFor: scheduledFor,
          clearDeletionScheduledFor: scheduledFor == null,
        );
        notifyListeners();
      }
    };
  }

  Future<void> init() async {
    await api.init();
    await _loadLocalPreferences();
    await notifications.init();

    final token = api.token;
    if (token != null && token.isNotEmpty) {
      await restoreSession();
    } else {
      isAuthenticated = false;
    }

    isAuthChecking = false;
    initialized = true;
    notifyListeners();
  }

  Future<void> _loadLocalPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final t = prefs.getString('novaroom_theme_mode') ?? 'system';
    themeMode = t == 'dark'
        ? AppThemeMode.dark
        : (t == 'light' ? AppThemeMode.light : AppThemeMode.system);
    accentId = prefs.getString('novaroom_accent_id') ?? 'blue';
    final ai = prefs.getString('novaroom_accent_intensity') ?? 'high';
    accentIntensity = ai == 'low'
        ? AccentIntensity.low
        : (ai == 'medium' ? AccentIntensity.medium : AccentIntensity.high);
    ultraDarkMode = prefs.getBool('novaroom_ultra_dark') ?? true;
    blurEffect = true;
    visualEffects = true;
    final rawWallpaper = prefs.getString('novaroom_wallpaper_id') ?? 'tg-astronaut-cats';
    wallpaperId = AppPalette.wallpaperById(rawWallpaper).id;
    wallpaperIntensity = (prefs.getDouble('novaroom_wallpaper_intensity') ?? 50.0).clamp(0.0, 100.0);
    wallpaperScale = (prefs.getDouble('novaroom_wallpaper_scale') ?? 60.0).clamp(50.0, 200.0);
    wallpaperTintId = AppPalette.wallpaperTintById(prefs.getString('novaroom_wallpaper_tint') ?? 'theme').id;
    wallpaperBlur = prefs.getBool('novaroom_wallpaper_blur') ?? false;
    final rawDrafts = prefs.getString('novaroom_chat_drafts_v1');
    if (rawDrafts != null && rawDrafts.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawDrafts);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            final cid = k.toString();
            if (v is Map) {
              final text = v['text']?.toString() ?? '';
              if (text.isNotEmpty) chatDrafts[cid] = text;
              if (v['replyTo'] is Map) {
                chatReplyDrafts[cid] = MessageReply.fromJson(Map<String, dynamic>.from(v['replyTo'] as Map));
              }
            } else if (v is String && v.isNotEmpty) {
              chatDrafts[cid] = v;
            }
          });
        }
      } catch (_) {}
    }
    messageFontSize = (prefs.getDouble('novaroom_message_font_size') ?? 16.0).clamp(12.0, 22.0);
    messageBubbleRadius = (prefs.getDouble('novaroom_bubble_radius') ?? 18.0).clamp(6.0, 22.0);
    chatListThreeLines = prefs.getBool('novaroom_chat_list_three_lines') ?? false;
    sendByEnter = prefs.getBool('novaroom_send_by_enter') ?? false;
    autoDownloadImages = prefs.getBool('novaroom_autodownload_images') ?? true;
    autoDownloadVideos = prefs.getBool('novaroom_autodownload_videos') ?? false;
    autoDownloadAudio = prefs.getBool('novaroom_autodownload_audio') ?? false;
    autoDownloadFiles = prefs.getBool('novaroom_autodownload_files') ?? false;
    recoveryConfirmed = prefs.containsKey('novaroom_recovery_confirmed')
        ? prefs.getBool('novaroom_recovery_confirmed')
        : null;
  }

  Future<void> setRecoveryConfirmed(bool value) async {
    recoveryConfirmed = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('novaroom_recovery_confirmed', value);
  }

  Future<void> loadRecoveryStatus() async {
    try {
      final res = await api.get('/e2ee/me');
      if (res is Map) {
        await setRecoveryConfirmed(res['recoveryConfirmed'] == true);
      }
    } catch (_) {}
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('novaroom_theme_mode', mode.name);
    notifyListeners();
  }

  Future<void> setAccentId(String id) async {
    accentId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('novaroom_accent_id', id);
    notifyListeners();
  }

  Future<void> setAccentIntensity(AccentIntensity intensity) async {
    accentIntensity = intensity;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('novaroom_accent_intensity', intensity.name);
    notifyListeners();
  }

  Future<void> setUltraDarkMode(bool enabled) async {
    ultraDarkMode = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('novaroom_ultra_dark', enabled);
    notifyListeners();
  }

  Future<void> setBlurEffect(bool enabled) async {
    blurEffect = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('novaroom_blur_effect', enabled);
    notifyListeners();
  }

  Future<void> setVisualEffects(bool enabled) async {
    visualEffects = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('novaroom_visual_effects', enabled);
    notifyListeners();
  }

  Future<void> setWallpaperId(String id) async {
    wallpaperId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('novaroom_wallpaper_id', id);
    notifyListeners();
  }

  Future<void> setWallpaperIntensity(double value) async {
    wallpaperIntensity = value.clamp(0.0, 100.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('novaroom_wallpaper_intensity', wallpaperIntensity);
    notifyListeners();
  }

  Future<void> setWallpaperScale(double value) async {
    wallpaperScale = value.clamp(50.0, 200.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('novaroom_wallpaper_scale', wallpaperScale);
    notifyListeners();
  }

  Future<void> setMessageFontSize(double size) async {
    messageFontSize = size.clamp(12.0, 22.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('novaroom_message_font_size', messageFontSize);
    notifyListeners();
  }

  Future<void> setMessageBubbleRadius(double radius) async {
    messageBubbleRadius = radius.clamp(6.0, 22.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('novaroom_bubble_radius', messageBubbleRadius);
    notifyListeners();
  }

  Future<void> setWallpaperTintId(String id) async {
    wallpaperTintId = AppPalette.wallpaperTintById(id).id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('novaroom_wallpaper_tint', wallpaperTintId);
    notifyListeners();
  }

  Future<void> setWallpaperBlur(bool enabled) async {
    wallpaperBlur = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('novaroom_wallpaper_blur', enabled);
    notifyListeners();
  }

  Future<void> setChatListThreeLines(bool enabled) async {
    chatListThreeLines = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('novaroom_chat_list_three_lines', enabled);
    notifyListeners();
  }

  Future<void> setSendByEnter(bool enabled) async {
    sendByEnter = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('novaroom_send_by_enter', enabled);
    notifyListeners();
  }

  Future<void> applyThemePreset({
    required AppThemeMode mode,
    required bool ultraDark,
    required String accent,
    String? tint,
  }) async {
    themeMode = mode;
    ultraDarkMode = ultraDark;
    accentId = accent;
    if (tint != null) {
      wallpaperTintId = AppPalette.wallpaperTintById(tint).id;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('novaroom_theme_mode', mode.name);
    await prefs.setBool('novaroom_ultra_dark', ultraDark);
    await prefs.setString('novaroom_accent_id', accent);
    if (tint != null) {
      await prefs.setString('novaroom_wallpaper_tint', wallpaperTintId);
    }
    notifyListeners();
  }

  Future<void> resetAppearanceDefaults() async {
    themeMode = AppThemeMode.system;
    accentId = 'blue';
    accentIntensity = AccentIntensity.high;
    ultraDarkMode = true;
    blurEffect = true;
    visualEffects = true;
    wallpaperId = 'tg-astronaut-cats';
    wallpaperIntensity = 50.0;
    wallpaperScale = 60.0;
    wallpaperTintId = 'theme';
    wallpaperBlur = false;
    messageFontSize = 16.0;
    messageBubbleRadius = 18.0;
    chatListThreeLines = false;
    sendByEnter = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('novaroom_theme_mode', themeMode.name);
    await prefs.setString('novaroom_accent_id', accentId);
    await prefs.setString('novaroom_accent_intensity', accentIntensity.name);
    await prefs.setBool('novaroom_ultra_dark', ultraDarkMode);
    await prefs.setBool('novaroom_blur_effect', blurEffect);
    await prefs.setBool('novaroom_visual_effects', visualEffects);
    await prefs.setString('novaroom_wallpaper_id', wallpaperId);
    await prefs.setDouble('novaroom_wallpaper_intensity', wallpaperIntensity);
    await prefs.setDouble('novaroom_wallpaper_scale', wallpaperScale);
    await prefs.setString('novaroom_wallpaper_tint', wallpaperTintId);
    await prefs.setBool('novaroom_wallpaper_blur', wallpaperBlur);
    await prefs.setDouble('novaroom_message_font_size', messageFontSize);
    await prefs.setDouble('novaroom_bubble_radius', messageBubbleRadius);
    await prefs.setBool('novaroom_chat_list_three_lines', chatListThreeLines);
    await prefs.setBool('novaroom_send_by_enter', sendByEnter);
    notifyListeners();
  }

  Future<void> setAutoDownload(String kind, bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    switch (kind) {
      case 'image':
        autoDownloadImages = enabled;
        await prefs.setBool('novaroom_autodownload_images', enabled);
        break;
      case 'video':
        autoDownloadVideos = enabled;
        await prefs.setBool('novaroom_autodownload_videos', enabled);
        break;
      case 'audio':
        autoDownloadAudio = enabled;
        await prefs.setBool('novaroom_autodownload_audio', enabled);
        break;
      case 'file':
        autoDownloadFiles = enabled;
        await prefs.setBool('novaroom_autodownload_files', enabled);
        break;
    }
    notifyListeners();
  }

  Future<void> resetAutoDownload() async {
    autoDownloadImages = true;
    autoDownloadVideos = false;
    autoDownloadAudio = false;
    autoDownloadFiles = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('novaroom_autodownload_images', true);
    await prefs.setBool('novaroom_autodownload_videos', false);
    await prefs.setBool('novaroom_autodownload_audio', false);
    await prefs.setBool('novaroom_autodownload_files', false);
    notifyListeners();
  }

  Future<void> setServerBaseUrl(String url) async {
    await api.setBaseUrl(url);
    notifyListeners();
  }

  void refreshUi() {
    notifyListeners();
  }

  Future<void> restoreSession() async {
    try {
      final me = await api.get('/profile/me');
      if (me is! Map) throw Exception('Invalid profile');
      final userMap = Map<String, dynamic>.from(me);
      final chatId = (userMap['chatId'] ?? '').toString();
      await e2ee.loadLocalE2EEIdentity(chatId);

      final bioCipher = (userMap['bio'] ?? '').toString();
      if (bioCipher.isNotEmpty) {
        userMap['bio'] = await e2ee.decryptBioClientSide(bioCipher, api.token ?? '', chatId);
      }

      currentUser = AppUser.fromJson(userMap);
      isAuthenticated = true;
      isAuthChecking = false;
      initialized = true;
      chatsLoading = chats.isEmpty;
      ws.connect();
      notifyListeners();

      unawaited(
        Future.wait([
          loadChats(),
          loadPins(),
          loadBlockedUsers(),
          loadNotificationSettings(),
          loadLoginEvents(),
          loadChessChampion(),
          loadAiData(),
          loadRecoveryStatus(),
        ]),
      );
    } catch (_) {
      isAuthenticated = false;
      currentUser = null;
      await api.setToken(null);
      ws.disconnect();
    }
  }

  Future<void> refreshProfile() async {
    try {
      final me = await api.get('/profile/me');
      if (me is Map) {
        final userMap = Map<String, dynamic>.from(me);
        final chatId = (userMap['chatId'] ?? '').toString();
        final bioCipher = (userMap['bio'] ?? '').toString();
        if (bioCipher.isNotEmpty) {
          userMap['bio'] = await e2ee.decryptBioClientSide(bioCipher, api.token ?? '', chatId);
        }
        currentUser = AppUser.fromJson(userMap);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<String?> login(String identifier, String password) async {
    try {
      final gen = await e2ee.generateUserE2EEBundle(password);
      final data = await api.post(
        '/auth/login',
        includeAuth: false,
        body: {
          'identifier': identifier.trim(),
          'password': password,
          'deviceName': api.detectDeviceName(),
          'e2ee': gen.bundle.toJson(),
        },
      );

      final token = (data['token'] ?? '').toString();
      final userMap = Map<String, dynamic>.from(data['user'] as Map);
      final userChatId = (userMap['chatId'] ?? '').toString();
      final storedBundle = userMap['e2ee'] is Map ? Map<String, dynamic>.from(userMap['e2ee']) : null;

      if (storedBundle != null &&
          storedBundle['publicKey'] != null &&
          storedBundle['publicKey'].toString() != gen.bundle.publicKey) {
        final unlocked = await e2ee.unlockE2EEBundleWithPassword(userChatId, password, storedBundle);
        if (!unlocked) {
          return 'رمز عبور با کلیدهای رمزنگاری این حساب هم‌خوانی ندارد';
        }
      } else {
        await e2ee.saveLocalE2EEIdentity(userChatId, gen.bundle.publicKey, gen.privateKeyPkcs8Base64);
      }

      await api.setToken(token);
      final bioCipher = (userMap['bio'] ?? '').toString();
      if (bioCipher.isNotEmpty) {
        userMap['bio'] = await e2ee.decryptBioClientSide(bioCipher, token, userChatId);
      }

      currentUser = AppUser.fromJson(userMap);
      isAuthenticated = true;
      selectedTabIndex = 0;
      ws.connect();
      notifyListeners();

      unawaited(Future.wait([
        loadChats(),
        loadPins(),
        loadBlockedUsers(),
        loadNotificationSettings(),
        loadLoginEvents(),
        loadChessChampion(),
        loadAiData(),
        loadRecoveryStatus(),
        notifications.promptPermissionOnLaunch(),
      ]));

      return null;
    } on ApiException catch (e) {
      final msg = e.message;
      if (msg.contains('Account is being deleted')) {
        return 'این حساب در حال حذف است و امکان ورود وجود ندارد';
      }
      if (e.statusCode == 401 || msg.contains('Invalid credentials') || msg.contains('incorrect')) {
        return 'نام کاربری یا رمز عبور نامعتبر است';
      }
      if (e.statusCode == 404) return 'کاربری با این مشخصات یافت نشد';
      return msg;
    } catch (_) {
      return 'خطا در ارتباط با سرور. آدرس سرور و اینترنت را بررسی کنید';
    }
  }

  Future<String?> registerWithLink({
    required String registerToken,
    required String name,
    required String username,
    required String password,
  }) async {
    try {
      final gen = await e2ee.generateUserE2EEBundle(password);
      final data = await api.post(
        '/auth/register',
        includeAuth: false,
        body: {
          'token': registerToken,
          'name': name.trim(),
          'username': username.trim(),
          'password': password,
          'deviceName': api.detectDeviceName(),
          'e2ee': gen.bundle.toJson(),
        },
      );
      final token = (data['token'] ?? '').toString();
      final userMap = Map<String, dynamic>.from(data['user'] as Map);
      final userChatId = (userMap['chatId'] ?? '').toString();
      await e2ee.saveLocalE2EEIdentity(userChatId, gen.bundle.publicKey, gen.privateKeyPkcs8Base64);
      await api.setToken(token);
      currentUser = AppUser.fromJson(userMap);
      isAuthenticated = true;
      selectedTabIndex = 0;
      ws.connect();
      notifyListeners();
      unawaited(loadChats());
      unawaited(loadAiData());
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'خطا در ثبت‌نام. لطفاً دوباره تلاش کنید';
    }
  }

  Future<void> logout() async {
    try {
      if ((api.token ?? '').isNotEmpty) {
        await api.post('/auth/logout');
      }
    } catch (_) {}
    final uid = currentUser?.chatId;
    ws.disconnect();
    unawaited(notifications.cancelAll());
    await audioPlayer.stop();
    playingAudioFile = null;
    playingAudioChatId = null;
    await e2ee.clearLocalE2EEIdentity(uid);
    await api.setToken(null);
    currentUser = null;
    isAuthenticated = false;
    activeChatId = null;
    chats = [];
    pinnedChatIds = [];
    blockedChatIds = [];
    messagesByChat.clear();
    aiChats = [];
    aiMessagesByChat.clear();
    activeAiChatId = null;
    activeChessGameId = null;
    chessAiMode = false;
    recoveryConfirmed = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('novaroom_recovery_confirmed');
    notifyListeners();
  }

  void setSelectedTab(int idx) {
    selectedTabIndex = idx;
    if (idx == 1) {
      unawaited(notifications.cancelChessOnlineNotification());
      if (activeChessGameId != null) {
        unawaited(notifications.cancelChessNotification(activeChessGameId!));
      }
    }
    if (idx != 0 || !_appInForeground) {
      ws.sendActiveChat(null);
    } else if (activeChatId != null) {
      ws.sendActiveChat(activeChatId);
    }
    notifyListeners();
  }

  void openChessGame(String gameId) {
    activeChessGameId = gameId;
    selectedTabIndex = 1;
    chessEventVersion += 1;
    unawaited(notifications.cancelChessNotification(gameId));
    notifyListeners();
  }

  static const int maxPinnedChats = 5;

  void _sortChats() {
    chats.sort((a, b) {
      final aPinned = pinnedChatIds.contains(a.id);
      final bPinned = pinnedChatIds.contains(b.id);
      if (aPinned != bPinned) return aPinned ? -1 : 1;
      final aTs = a.lastMessage?.timestamp ?? a.updatedAt;
      final bTs = b.lastMessage?.timestamp ?? b.updatedAt;
      return bTs.compareTo(aTs);
    });
  }

  Future<void> loadChats({bool silent = false}) async {
    if (!silent && !chatsUpdating) {
      chatsUpdating = true;
      if (chats.isEmpty && !chatsLoading) {
        chatsLoading = true;
      }
      notifyListeners();
    }
    try {
      final res = await api.get('/chats');
      if (res is! List) return;
      final token = api.token ?? '';
      final parsed = <ChatThread>[];
      for (final raw in res) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final cid = (map['id'] ?? map['_id'] ?? '').toString();
        if (map['otherUser'] is Map) {
          final ou = Map<String, dynamic>.from(map['otherUser']);
          final peerChatId = (ou['chatId'] ?? '').toString();
          final pubKey = ou['publicKey']?.toString();
          if (peerChatId.isNotEmpty && pubKey != null && pubKey.isNotEmpty) {
            e2ee.registerPeerPublicKey(peerChatId, pubKey);
          }
          if (ou['bio'] is String && (ou['bio'] as String).isNotEmpty && peerChatId.isNotEmpty) {
            ou['bio'] = await e2ee.decryptBioClientSide(ou['bio'] as String, token, peerChatId);
          }
          map['otherUser'] = ou;
        }
        if (map['lastMessage'] is Map) {
          map['lastMessage'] = await e2ee.decryptMessageMap(
            Map<String, dynamic>.from(map['lastMessage']),
            token,
            cid,
          );
        }
        if (map['pinnedMessage'] is Map) {
          map['pinnedMessage'] = await e2ee.decryptMessageMap(
            Map<String, dynamic>.from(map['pinnedMessage']),
            token,
            cid,
          );
        }
        parsed.add(ChatThread.fromJson(map));
      }
      chats = parsed;
      pendingDirectThreads.removeWhere(
        (cid, _) => chats.any((c) => c.id == cid),
      );
      _sortChats();
      notifyListeners();
    } catch (_) {
    } finally {
      if (chatsLoading || chatsUpdating) {
        chatsLoading = false;
        chatsUpdating = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadPins() async {
    try {
      final res = await api.get('/profile/me/pins');
      if (res is Map) {
        final rawList = res['pinnedChatIds'] ?? res['pins'];
        if (rawList is List) {
          pinnedChatIds = rawList
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .take(maxPinnedChats)
              .toList();
          _sortChats();
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<bool> togglePinChat(String chatId) async {
    final isPinned = pinnedChatIds.contains(chatId);
    if (!isPinned && pinnedChatIds.length >= maxPinnedChats) {
      return false;
    }
    final previousPins = List<String>.from(pinnedChatIds);
    if (isPinned) {
      pinnedChatIds.remove(chatId);
    } else {
      pinnedChatIds.insert(0, chatId);
    }
    _sortChats();
    notifyListeners();
    try {
      final res = isPinned
          ? await api.delete('/profile/me/pins/${Uri.encodeComponent(chatId)}')
          : await api.post('/profile/me/pins/${Uri.encodeComponent(chatId)}');
      if (res is Map) {
        final rawList = res['pinnedChatIds'] ?? res['pins'];
        if (rawList is List) {
          pinnedChatIds = rawList
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .take(maxPinnedChats)
              .toList();
          _sortChats();
          notifyListeners();
        }
      }
      return true;
    } on ApiException catch (_) {
      pinnedChatIds
        ..clear()
        ..addAll(previousPins);
      _sortChats();
      notifyListeners();
      unawaited(loadPins());
      return true;
    } catch (_) {
      pinnedChatIds
        ..clear()
        ..addAll(previousPins);
      _sortChats();
      notifyListeners();
      unawaited(loadPins());
      return true;
    }
  }

  Future<void> toggleMuteChat(String chatId) async {
    final current = getChatNotifyMode(chatId);
    await setChatNotifyMode(chatId, current == 'muted' ? 'all' : 'muted');
  }

  String getChatNotifyMode(String chatId) => chatNotifyModes[chatId] ?? 'all';

  Future<void> setChatNotifyMode(String chatId, String mode) async {
    if (chatId.isEmpty) return;
    final previous = Map<String, String>.from(chatNotifyModes);
    if (mode == 'all') {
      chatNotifyModes.remove(chatId);
    } else {
      chatNotifyModes[chatId] = mode;
    }
    notifyListeners();
    try {
      final res = await api.put('/profile/me/notifications/chats/${Uri.encodeComponent(chatId)}', body: {
        'mode': mode,
      });
      if (res is Map && res['chatModes'] is Map) {
        final parsed = <String, String>{};
        (res['chatModes'] as Map).forEach((k, v) {
          final m = v?.toString() ?? '';
          if (m == 'muted' || m == 'mentions') {
            parsed[k.toString()] = m;
          }
        });
        chatNotifyModes = parsed;
        notifyListeners();
      }
    } catch (_) {
      chatNotifyModes = previous;
      notifyListeners();
    }
  }

  Future<void> deleteChat(String chatId) async {
    try {
      await api.delete('/chats/${Uri.encodeComponent(chatId)}');
      chats.removeWhere((c) => c.id == chatId);
      messagesByChat.remove(chatId);
      if (activeChatId == chatId) activeChatId = null;
      unawaited(notifications.cancelChatNotification(chatId));
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> leaveGroup(String chatId) async {
    try {
      await api.post('/groups/${Uri.encodeComponent(chatId)}/leave');
      chats.removeWhere((c) => c.id == chatId);
      messagesByChat.remove(chatId);
      if (activeChatId == chatId) activeChatId = null;
      unawaited(notifications.cancelChatNotification(chatId));
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadBlockedUsers() async {
    try {
      final res = await api.get('/profile/me/blocks');
      if (res is Map) {
        final rawList = res['blockedChatIds'] ?? res['blocks'];
        if (rawList is List) {
          blockedChatIds = rawList.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  bool isUserBlocked(String chatId) => blockedChatIds.contains(chatId);

  Future<void> toggleBlockUser(AppUser user) async {
    final targetId = user.chatId;
    if (targetId.isEmpty) return;
    final blocked = blockedChatIds.contains(targetId);
    try {
      if (blocked) {
        await api.delete('/profile/me/blocks/${Uri.encodeComponent(targetId)}');
        blockedChatIds.remove(targetId);
      } else {
        await api.post('/profile/me/blocks/${Uri.encodeComponent(targetId)}');
        blockedChatIds.add(targetId);
      }
      await loadChats();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persistDrafts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = <String, dynamic>{};
      final allKeys = <String>{...chatDrafts.keys, ...chatReplyDrafts.keys};
      for (final cid in allKeys) {
        final t = chatDrafts[cid] ?? '';
        final r = chatReplyDrafts[cid];
        if (t.isNotEmpty || r != null) {
          map[cid] = {
            if (t.isNotEmpty) 'text': t,
            if (r != null) 'replyTo': r.toJson(),
          };
        }
      }
      await prefs.setString('novaroom_chat_drafts_v1', jsonEncode(map));
    } catch (_) {}
  }

  void setChatDraft(String chatId, String text) {
    if (text.isEmpty) {
      chatDrafts.remove(chatId);
    } else {
      chatDrafts[chatId] = text;
    }
    unawaited(_persistDrafts());
  }

  void setChatReplyDraft(String chatId, MessageReply? reply) {
    if (reply == null) {
      chatReplyDrafts.remove(chatId);
    } else {
      chatReplyDrafts[chatId] = reply;
    }
    unawaited(_persistDrafts());
  }

  Future<void> openChat(String chatId) async {
    activeChatId = chatId;
    selectedTabIndex = 0;
    ws.sendActiveChat(chatId);
    unawaited(notifications.cancelChatNotification(chatId));
    final idx = chats.indexWhere((c) => c.id == chatId);
    if (idx != -1) {
      chats[idx] = chats[idx].copyWith(
        unreadCount: 0,
      );
    }
    notifyListeners();
    await loadChatMessages(chatId);
  }

  void closeActiveChat() {
    activeChatId = null;
    ws.sendActiveChat(null);
    notifyListeners();
  }

  Future<void> loadGroupMembers(String chatId) async {
    if (chatId.isEmpty || chatId == 'official-channel' || chatId.startsWith('saved_messages_')) {
      return;
    }
    try {
      final res = await api.get('/chats/${Uri.encodeComponent(chatId)}/members');
      if (res is Map && res['members'] is List) {
        final members = (res['members'] as List)
            .whereType<Map>()
            .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        groupMembersByChat[chatId] = members;
        final onlineCount = members.where((m) => m.online).length.clamp(1, members.length);
        final prev = chatStatsByChat[chatId];
        chatStatsByChat[chatId] = (
          total: prev?.total ?? members.length,
          online: onlineCount,
          membershipClosed: prev?.membershipClosed ?? false,
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> loadChatStats(String chatId) async {
    if (chatId.isEmpty || chatId.startsWith('saved_messages_') || chatId == 'pending') {
      return;
    }
    try {
      final endpoint = chatId == 'official-channel'
          ? '/chats/official-channel/stats'
          : '/chats/${Uri.encodeComponent(chatId)}/stats';
      final res = await api.get(endpoint);
      if (res is Map) {
        final total = (res['totalMembers'] ?? res['total'] ?? res['memberCount'] ?? 0) is num
            ? ((res['totalMembers'] ?? res['total'] ?? res['memberCount'] ?? 0) as num).toInt()
            : 0;
        final onlineRaw = (res['onlineMembers'] ?? res['online'] ?? 1) is num
            ? ((res['onlineMembers'] ?? res['online'] ?? 1) as num).toInt()
            : 1;
        final online = total > 0 ? onlineRaw.clamp(1, total) : onlineRaw;
        final closed = res['membershipClosed'] == true;
        chatStatsByChat[chatId] = (
          total: total,
          online: online,
          membershipClosed: closed,
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> ackMention(String chatId, String messageId) async {
    final idx = chats.indexWhere((c) => c.id == chatId);
    if (idx != -1) {
      final next = List<String>.from(chats[idx].unreadMentionIds)..remove(messageId);
      chats[idx] = chats[idx].copyWith(unreadMentionIds: next);
      notifyListeners();
    }
    try {
      await api.post('/chats/${Uri.encodeComponent(chatId)}/messages/${Uri.encodeComponent(messageId)}/ack-mention');
    } catch (_) {}
  }

  Future<void> ackReaction(String chatId, String messageId) async {
    final idx = chats.indexWhere((c) => c.id == chatId);
    if (idx != -1) {
      final next = List<String>.from(chats[idx].unreadReactionIds)..remove(messageId);
      chats[idx] = chats[idx].copyWith(unreadReactionIds: next);
      notifyListeners();
    }
    try {
      await api.post('/chats/${Uri.encodeComponent(chatId)}/messages/${Uri.encodeComponent(messageId)}/ack-reaction');
    } catch (_) {}
  }

  Future<void> loadChatMessages(String chatId) async {
    if (chatId.isEmpty || chatId == 'pending' || _loadingMessagesInFlight.contains(chatId)) {
      return;
    }
    _loadingMessagesInFlight.add(chatId);
    final hadCached = (messagesByChat[chatId] ?? const []).isNotEmpty;
    if (!hadCached) {
      loadingInitialByChat[chatId] = true;
      notifyListeners();
    }
    try {
      final res = await api.get(
        '/chats/${Uri.encodeComponent(chatId)}/messages?limit=50&direction=latest&include_meta=true',
      );
      List<dynamic> rawList;
      bool hasMoreOlder = false;
      String? firstUnread;
      if (res is Map) {
        rawList = (res['messages'] is List) ? res['messages'] as List : const [];
        hasMoreOlder = res['hasOlder'] == true || res['hasMore'] == true;
        final fu = res['firstUnreadId']?.toString();
        if (fu != null && fu.isNotEmpty) firstUnread = fu;
      } else if (res is List) {
        rawList = res;
        hasMoreOlder = rawList.length >= 50;
      } else {
        rawList = const [];
      }

      final token = api.token ?? '';
      final parsed = <ChatMessage>[];
      for (final item in rawList) {
        if (item is! Map) continue;
        final dec = await e2ee.decryptMessageMap(Map<String, dynamic>.from(item), token, chatId);
        parsed.add(ChatMessage.fromJson(dec));
      }
      final existing = messagesByChat[chatId] ?? const [];
      final optimistic = existing.where((m) =>
          m.deliveryStatus == 'sending' ||
          m.deliveryStatus == 'failed' ||
          m.uploadPhase != null);
      final parsedIds = parsed.map((e) => e.id).toSet();
      final parsedClientIds = parsed.map((e) => e.clientId).whereType<String>().toSet();
      final merged = [
        ...parsed,
        ...optimistic.where((m) =>
            !parsedIds.contains(m.id) &&
            (m.clientId == null || !parsedClientIds.contains(m.clientId))),
      ];
      merged.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      messagesByChat[chatId] = merged;
      hasOlderByChat[chatId] = hasMoreOlder;
      hasNewerByChat[chatId] = false;
      if (firstUnread != null) {
        firstUnreadIdByChat[chatId] = firstUnread;
      }
    } catch (_) {
    } finally {
      _loadingMessagesInFlight.remove(chatId);
      loadingInitialByChat[chatId] = false;
      notifyListeners();
    }
  }

  Future<void> loadOlderMessages(String chatId) async {
    if (loadingOlderByChat[chatId] == true || hasOlderByChat[chatId] == false) return;
    final current = messagesByChat[chatId] ?? const [];
    if (current.isEmpty) return;
    final oldest = current.first;
    loadingOlderByChat[chatId] = true;
    notifyListeners();
    try {
      final res = await api.get(
        '/chats/${Uri.encodeComponent(chatId)}/messages?limit=50&direction=older&cursor_ts=${oldest.timestamp}&cursor_id=${Uri.encodeComponent(oldest.id)}&include_meta=true',
      );
      List<dynamic> rawList;
      bool hasMoreOlder = false;
      if (res is Map) {
        rawList = (res['messages'] is List) ? res['messages'] as List : const [];
        hasMoreOlder = res['hasOlder'] == true || res['hasMore'] == true;
      } else if (res is List) {
        rawList = res;
        hasMoreOlder = rawList.length >= 50;
      } else {
        rawList = const [];
      }
      final token = api.token ?? '';
      final older = <ChatMessage>[];
      for (final item in rawList) {
        if (item is! Map) continue;
        final dec = await e2ee.decryptMessageMap(Map<String, dynamic>.from(item), token, chatId);
        older.add(ChatMessage.fromJson(dec));
      }
      final existingIds = current.map((e) => e.id).toSet();
      final merged = [...older.where((m) => !existingIds.contains(m.id)), ...current];
      merged.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      messagesByChat[chatId] = merged;
      hasOlderByChat[chatId] = hasMoreOlder && older.isNotEmpty;
    } catch (_) {
    } finally {
      loadingOlderByChat[chatId] = false;
      notifyListeners();
    }
  }

  Future<void> loadNewerMessages(String chatId) async {
    if (loadingNewerByChat[chatId] == true || hasNewerByChat[chatId] == false) return;
    final current = messagesByChat[chatId] ?? const [];
    if (current.isEmpty) return;
    final newest = current.lastWhere(
      (m) => m.deliveryStatus != 'sending',
      orElse: () => current.last,
    );
    loadingNewerByChat[chatId] = true;
    notifyListeners();
    try {
      final res = await api.get(
        '/chats/${Uri.encodeComponent(chatId)}/messages?limit=50&direction=newer&cursor_ts=${newest.timestamp}&cursor_id=${Uri.encodeComponent(newest.id)}&include_meta=true',
      );
      List<dynamic> rawList;
      bool hasMoreNewer = false;
      if (res is Map) {
        rawList = (res['messages'] is List) ? res['messages'] as List : const [];
        hasMoreNewer = res['hasNewer'] == true;
      } else if (res is List) {
        rawList = res;
      } else {
        rawList = const [];
      }
      final token = api.token ?? '';
      final newer = <ChatMessage>[];
      for (final item in rawList) {
        if (item is! Map) continue;
        final dec = await e2ee.decryptMessageMap(Map<String, dynamic>.from(item), token, chatId);
        newer.add(ChatMessage.fromJson(dec));
      }
      final existingIds = current.map((e) => e.id).toSet();
      final merged = [...current, ...newer.where((m) => !existingIds.contains(m.id))];
      merged.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      messagesByChat[chatId] = merged;
      hasNewerByChat[chatId] = hasMoreNewer && newer.isNotEmpty;
    } catch (_) {
    } finally {
      loadingNewerByChat[chatId] = false;
      notifyListeners();
    }
  }

  Future<bool> loadMessagesAround(String chatId, String messageId) async {
    if (chatId.isEmpty || messageId.isEmpty) return false;
    try {
      final res = await api.get(
        '/chats/${Uri.encodeComponent(chatId)}/messages?around_id=${Uri.encodeComponent(messageId)}&limit=50&include_meta=true',
      );
      List<dynamic> rawList;
      bool hasMoreOlder = false;
      bool hasMoreNewer = false;
      if (res is Map) {
        rawList = (res['messages'] is List) ? res['messages'] as List : const [];
        hasMoreOlder = res['hasOlder'] == true;
        hasMoreNewer = res['hasNewer'] == true;
      } else if (res is List) {
        rawList = res;
      } else {
        rawList = const [];
      }
      final token = api.token ?? '';
      final parsed = <ChatMessage>[];
      for (final item in rawList) {
        if (item is! Map) continue;
        final dec = await e2ee.decryptMessageMap(Map<String, dynamic>.from(item), token, chatId);
        parsed.add(ChatMessage.fromJson(dec));
      }
      parsed.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      if (!hasMoreNewer) {
        final existing = messagesByChat[chatId] ?? const [];
        final optimistic = existing.where((m) => m.deliveryStatus == 'sending' || m.uploadPhase != null);
        final ids = parsed.map((e) => e.id).toSet();
        parsed.addAll(optimistic.where((m) => !ids.contains(m.id)));
        parsed.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      }
      messagesByChat[chatId] = parsed;
      hasOlderByChat[chatId] = hasMoreOlder;
      hasNewerByChat[chatId] = hasMoreNewer;
      notifyListeners();
      return parsed.any((m) => m.id == messageId);
    } catch (_) {
      return false;
    }
  }

  Future<void> sendChatMessage({
    required String chatId,
    required String text,
    MessageReply? replyTo,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || currentUser == null) return;
    final clientId = 'tmp_${const Uuid().v4()}';
    final now = DateTime.now().millisecondsSinceEpoch;
    final optimistic = ChatMessage(
      id: clientId,
      clientId: clientId,
      chatId: chatId,
      senderId: currentUser!.chatId,
      senderName: currentUser!.name,
      text: trimmed,
      timestamp: now,
      deliveryStatus: 'sending',
      replyTo: replyTo,
    );
    final list = List<ChatMessage>.from(messagesByChat[chatId] ?? const [])..add(optimistic);
    messagesByChat[chatId] = list;
    notifyListeners();

    await ws.sendMessage(
      chatId: chatId,
      text: trimmed,
      replyToId: replyTo?.id,
      replyQuoteText: replyTo?.isQuote == true ? replyTo!.text : null,
      replyIsQuote: replyTo?.isQuote == true,
      clientId: clientId,
    );
  }

  Future<String?> sendChatFileMessage({
    required String chatId,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String caption = '',
    MessageReply? replyTo,
    double? duration,
  }) async {
    if (currentUser == null) return 'کاربر وارد نشده است';
    if (bytes.length > 20 * 1024 * 1024) {
      return 'حداکثر حجم مجاز فایل ۲۰ مگابایت است';
    }

    final clientId = 'tmp_${const Uuid().v4()}';
    _cancelledUploads.remove(clientId);
    final now = DateTime.now().millisecondsSinceEpoch;
    final optimistic = ChatMessage(
      id: clientId,
      clientId: clientId,
      chatId: chatId,
      senderId: currentUser!.chatId,
      senderName: currentUser!.name,
      text: caption.trim(),
      timestamp: now,
      deliveryStatus: 'sending',
      replyTo: replyTo,
      file: FileMetadata(
        fileId: clientId,
        fileName: fileName,
        fileSize: bytes.length,
        mimeType: mimeType,
        duration: duration,
      ),
      uploadPhase: mimeType.startsWith('audio/') ? 'uploading' : 'encrypting',
      uploadProgress: 0,
    );
    messagesByChat[chatId] = [...(messagesByChat[chatId] ?? const []), optimistic];
    ws.sendUploadStatus(chatId, true);
    notifyListeners();

    try {
      final uploaded = await files.uploadChatFile(
        plainBytes: bytes,
        fileName: fileName,
        mimeType: mimeType,
        chatId: chatId,
        duration: duration,
        onPhase: (phase, progress) {
          if (_cancelledUploads[clientId] == true) return;
          final list = messagesByChat[chatId];
          if (list == null) return;
          final idx = list.indexWhere((m) => m.id == clientId);
          if (idx != -1) {
            list[idx] = list[idx].copyWith(uploadPhase: phase, uploadProgress: progress);
            notifyListeners();
          }
        },
      );

      if (_cancelledUploads.remove(clientId) == true) {
        unawaited(files.deleteUploadedFileQuietly(uploaded.fileId));
        return null;
      }

      final list = messagesByChat[chatId];
      if (list != null) {
        final idx = list.indexWhere((m) => m.id == clientId);
        if (idx != -1) {
          list[idx] = list[idx].copyWith(file: uploaded, clearUpload: true);
          notifyListeners();
        }
      }

      await ws.sendMessage(
        chatId: chatId,
        text: caption.trim(),
        replyToId: replyTo?.id,
        replyQuoteText: replyTo?.isQuote == true ? replyTo!.text : null,
        replyIsQuote: replyTo?.isQuote == true,
        file: uploaded.toJson(),
        clientId: clientId,
      );
      return null;
    } catch (_) {
      final wasCancelled = _cancelledUploads.remove(clientId) == true;
      messagesByChat[chatId]?.removeWhere((m) => m.id == clientId);
      notifyListeners();
      return wasCancelled ? null : 'خطا در آپلود فایل';
    } finally {
      ws.sendUploadStatus(chatId, false);
    }
  }

  void cancelFileUpload(String chatId, String clientId) {
    _cancelledUploads[clientId] = true;
    messagesByChat[chatId]?.removeWhere((m) => m.id == clientId);
    ws.sendUploadStatus(chatId, false);
    notifyListeners();
  }

  Future<void> editChatMessage(String chatId, String messageId, String newText) async {
    final trimmed = newText.trim();
    if (trimmed.isEmpty) return;
    await ws.editMessage(chatId: chatId, messageId: messageId, text: trimmed);
  }

  Future<void> batchDeleteMessages(String chatId, List<String> messageIds) async {
    if (messageIds.isEmpty) return;
    try {
      await api.post('/chats/${Uri.encodeComponent(chatId)}/messages/batch-delete', body: {
        'messageIds': messageIds,
      });
      final idSet = messageIds.toSet();
      final list = messagesByChat[chatId];
      if (list != null) {
        list.removeWhere((m) => idSet.contains(m.id));
      }
      final cIdx = chats.indexWhere((c) => c.id == chatId);
      if (cIdx != -1) {
        final old = chats[cIdx];
        final deletedLast = old.lastMessage != null && idSet.contains(old.lastMessage!.id);
        final deletedPin = old.pinnedMessage != null && idSet.contains(old.pinnedMessage!.id);
        final nextLast = deletedLast && list != null && list.isNotEmpty ? list.last : old.lastMessage;
        chats[cIdx] = old.copyWith(
          lastMessage: nextLast,
          clearLastMessage: deletedLast && (list == null || list.isEmpty),
          clearPinnedMessage: deletedPin,
        );
      }
      notifyListeners();
    } catch (_) {
      for (final id in messageIds) {
        ws.deleteMessage(chatId, id);
      }
    }
  }

  Future<void> pinChatMessage(String chatId, String messageId) async {
    try {
      await api.post('/chats/${Uri.encodeComponent(chatId)}/pin/${Uri.encodeComponent(messageId)}');
    } catch (_) {}
  }

  Future<void> unpinChatMessage(String chatId) async {
    try {
      await api.delete('/chats/${Uri.encodeComponent(chatId)}/pin');
    } catch (_) {}
  }

  Future<void> toggleReaction(String chatId, String messageId, String emoji) async {
    final myId = currentUser?.chatId;
    if (myId == null || myId.isEmpty) return;
    final list = messagesByChat[chatId];
    if (list == null) return;
    final msgIdx = list.indexWhere((m) => m.id == messageId);
    if (msgIdx == -1) return;

    final prevMsg = list[msgIdx];
    final alreadyMine = prevMsg.reactions.any((r) => r.emoji == emoji && r.userIds.contains(myId));
    final updatedReactions = <MessageReaction>[];
    for (final r in prevMsg.reactions) {
      final ids = List<String>.from(r.userIds)..remove(myId);
      final removedCount = r.userIds.contains(myId) ? (r.count - 1) : r.count;
      if (removedCount > 0) {
        updatedReactions.add(MessageReaction(emoji: r.emoji, count: removedCount, userIds: ids));
      }
    }
    if (!alreadyMine) {
      final existingIdx = updatedReactions.indexWhere((r) => r.emoji == emoji);
      if (existingIdx != -1) {
        final existing = updatedReactions[existingIdx];
        updatedReactions[existingIdx] = MessageReaction(
          emoji: emoji,
          count: existing.count + 1,
          userIds: [...existing.userIds, myId],
        );
      } else {
        updatedReactions.add(MessageReaction(emoji: emoji, count: 1, userIds: [myId]));
      }
    }
    updatedReactions.sort((a, b) => b.count.compareTo(a.count));
    list[msgIdx] = prevMsg.copyWith(reactions: updatedReactions);
    notifyListeners();

    try {
      if (alreadyMine) {
        await api.delete('/chats/${Uri.encodeComponent(chatId)}/messages/${Uri.encodeComponent(messageId)}/react');
      } else {
        await api.post('/chats/${Uri.encodeComponent(chatId)}/messages/${Uri.encodeComponent(messageId)}/react', body: {
          'emoji': emoji,
        });
      }
    } catch (_) {
      final rollbackIdx = list.indexWhere((m) => m.id == messageId);
      if (rollbackIdx != -1) {
        list[rollbackIdx] = prevMsg;
        notifyListeners();
      }
    }
  }

  Future<void> forwardMessages({
    required String sourceChatId,
    required List<ChatMessage> sourceMessages,
    required String targetChatId,
  }) async {
    if (sourceMessages.isEmpty) return;
    final token = api.token ?? '';
    final items = <Map<String, dynamic>>[];
    for (final msg in sourceMessages) {
      final encText = msg.text.isNotEmpty
          ? await e2ee.encryptChatTextClientSide(msg.text, token, targetChatId)
          : '';
      final encReasoning = (msg.reasoningContent ?? '').isNotEmpty
          ? await e2ee.encryptChatTextClientSide(msg.reasoningContent!, token, targetChatId)
          : null;
      final encReply = (msg.replyTo != null && msg.replyTo!.text.isNotEmpty)
          ? await e2ee.encryptChatTextClientSide(msg.replyTo!.text, token, targetChatId)
          : null;
      String? encFileKey;
      if (msg.file?.encryptedFileKey != null && msg.file!.encryptedFileKey!.isNotEmpty) {
        final rawKey = await e2ee.decryptClientText(msg.file!.encryptedFileKey!, token, 'chat:$sourceChatId');
        if (rawKey.isNotEmpty && !rawKey.startsWith('enc:')) {
          encFileKey = await e2ee.encryptChatTextClientSide(rawKey, token, targetChatId);
        }
      }
      items.add({
        'messageId': msg.id,
        'encryptedText': encText,
        'encryptedReasoningContent': ?encReasoning,
        'encryptedReplyText': ?encReply,
        if (msg.replyTo?.isQuote == true) 'replyIsQuote': true,
        'encryptedFileKey': ?encFileKey,
      });
    }
    try {
      await api.post('/messages/forward', body: {
        'sourceChatId': sourceChatId,
        'targetChatId': targetChatId,
        'items': items,
      });
    } catch (_) {}
  }

  Future<String?> openDirectChatWithUser(AppUser user) async {
    final targetId = user.chatId.trim();
    if (targetId.isEmpty) return null;
    for (final c in chats) {
      if (!c.isGroup && c.otherUser.chatId == targetId && c.id.isNotEmpty) {
        unawaited(openChat(c.id));
        return c.id;
      }
    }
    try {
      final res = await api.post('/chats', body: {'targetChatId': targetId});
      final cid = (res is Map ? (res['chatId'] ?? res['id'] ?? '') : '')
          .toString()
          .trim();
      if (cid.isEmpty) return null;
      if (chats.every((c) => c.id != cid)) {
        pendingDirectThreads[cid] = ChatThread(
          id: cid,
          otherUser: user,
          participantIds: [
            if (currentUser != null) currentUser!.chatId,
            targetId,
          ],
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        );
        notifyListeners();
      }
      try {
        await loadChats();
      } catch (_) {}
      unawaited(openChat(cid));
      return cid;
    } on ApiException catch (_) {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> createGroup(String name, {bool rethrowError = false}) async {
    try {
      final res = await api.post('/groups', body: {'name': name.trim()});
      final cid = (res['chatId'] ?? '').toString();
      await loadChats();
      if (cid.isNotEmpty) {
        await openChat(cid);
      }
      return cid;
    } on ApiException catch (_) {
      if (rethrowError) rethrow;
      return null;
    }
  }

  Future<String?> joinGroup(String inviteCode) async {
    final res = await api.post('/groups/join', body: {'inviteCode': inviteCode});
    final cid = (res['chatId'] ?? '').toString();
    await loadChats();
    if (cid.isNotEmpty) {
      await openChat(cid);
    }
    return cid;
  }

  Future<void> updateProfile({
    String? name,
    String? username,
    String? bio,
    String? avatar,
  }) async {
    final token = api.token ?? '';
    final payload = <String, dynamic>{};
    if (name != null) payload['name'] = name.trim();
    if (username != null) payload['username'] = username.trim();
    if (bio != null && currentUser != null) {
      payload['bio'] = bio.trim().isNotEmpty
          ? await e2ee.encryptBioClientSide(bio.trim(), token, currentUser!.chatId)
          : '';
    }
    if (avatar != null) payload['avatar'] = avatar;

    await api.patch('/profile/me', body: payload);
    if (currentUser != null) {
      currentUser = currentUser!.copyWith(
        name: name?.trim() ?? currentUser!.name,
        username: username?.trim() ?? currentUser!.username,
        bio: bio?.trim() ?? currentUser!.bio,
        avatar: avatar ?? currentUser!.avatar,
      );
      notifyListeners();
    }
  }

  Future<void> loadNotificationSettings() async {
    try {
      final res = await api.get('/profile/me/notifications');
      if (res is Map) {
        notifyMessages = res['enabled'] != false;
        notifyChess = res['chess'] != false;
        notifyChessOnline = res['chessOnline'] != false;
        notifySound = res['sound'] != false;
        notifySmart = true;
        final rawModes = res['chatModes'];
        if (rawModes is Map) {
          final parsed = <String, String>{};
          rawModes.forEach((k, v) {
            final m = v?.toString() ?? '';
            if (m == 'muted' || m == 'mentions') {
              parsed[k.toString()] = m;
            }
          });
          chatNotifyModes = parsed;
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> updateNotificationSettings({
    bool? enabled,
    bool? chess,
    bool? chessOnline,
    bool? sound,
    bool? smart,
  }) async {
    if (enabled != null) notifyMessages = enabled;
    if (chess != null) notifyChess = chess;
    if (chessOnline != null) notifyChessOnline = chessOnline;
    if (sound != null) notifySound = sound;
    notifySmart = true;
    notifyListeners();
    try {
      await api.put('/profile/me/notifications', body: {
        'enabled': notifyMessages,
        'chess': notifyChess,
        'chessOnline': notifyChessOnline,
        'sound': notifySound,
        'smart': true,
      });
    } catch (_) {}
  }

  Future<void> resetNotificationSettings() async {
    await updateNotificationSettings(
      enabled: true,
      chess: true,
      chessOnline: true,
      sound: true,
      smart: true,
    );
  }

  Future<void> loadLoginEvents() async {
    try {
      final res = await api.get('/auth/login-events');
      if (res is Map && res['events'] is List) {
        loginEvents = (res['events'] as List)
            .whereType<Map>()
            .map((e) => LoginEventItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        final unseenCount = res['unseenCount'] is num ? (res['unseenCount'] as num).toInt() : 0;
        hasUnseenLoginLogs = unseenCount > 0 || loginEvents.any((e) => e.unseenForCurrent);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> markLoginEventsSeen() async {
    try {
      await api.post('/auth/login-events/mark-seen');
      hasUnseenLoginLogs = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadChessChampion() async {
    try {
      final res = await api.get('/chess/champion');
      if (res is Map && res['champion'] is Map) {
        chessChampion = ChessChampionInfo.fromJson(Map<String, dynamic>.from(res['champion']));
      } else {
        chessChampion = null;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadAiData() async {
    try {
      final results = await Future.wait([
        api.get('/ai/chats'),
        api.get('/ai/usage-status'),
        api.get('/ai/pro-usage-status'),
        api.get('/ai/memories'),
      ]);
      if (results[0] is Map && results[0]['chats'] is List) {
        aiChats = (results[0]['chats'] as List)
            .whereType<Map>()
            .map((e) => AIChatSummary.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (results[1] is Map) {
        aiFlashUsage = AIUsageStatus.fromJson(Map<String, dynamic>.from(results[1]));
      }
      if (results[2] is Map) {
        aiProUsage = AIUsageStatus.fromJson(Map<String, dynamic>.from(results[2]));
      }
      if (results[3] is Map && results[3]['memories'] is List) {
        aiMemories = (results[3]['memories'] as List)
            .whereType<Map>()
            .map((e) => AIMemoryItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (activeAiChatId == null && aiChats.isNotEmpty) {
        activeAiChatId = aiChats.first.id;
        await loadAiMessages(activeAiChatId!);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadAiMessages(String aiChatId) async {
    if (aiChatId.startsWith('temp_')) return;
    try {
      final res = await api.get('/ai/messages?aiChatId=${Uri.encodeQueryComponent(aiChatId)}');
      if (res is Map && res['messages'] is List) {
        final list = (res['messages'] as List)
            .whereType<Map>()
            .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        aiMessagesByChat[aiChatId] = list;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<String?> createAiChat({bool temporary = false}) async {
    if (temporary) {
      final tempId = 'temp_${const Uuid().v4()}';
      aiTemporaryMode = true;
      activeAiChatId = tempId;
      aiMessagesByChat[tempId] = [];
      notifyListeners();
      return tempId;
    }
    try {
      final res = await api.post('/ai/chats', body: {'title': 'گفتگوی جدید'});
      if (res is Map && res['chat'] is Map) {
        final summary = AIChatSummary.fromJson(Map<String, dynamic>.from(res['chat']));
        aiTemporaryMode = false;
        aiChats.insert(0, summary);
        activeAiChatId = summary.id;
        aiMessagesByChat[summary.id] = [];
        notifyListeners();
        return summary.id;
      }
    } catch (_) {}
    return null;
  }

  Future<void> selectAiChat(String chatId) async {
    aiTemporaryMode = chatId.startsWith('temp_');
    activeAiChatId = chatId;
    notifyListeners();
    if (!aiTemporaryMode && (aiMessagesByChat[chatId] ?? const []).isEmpty) {
      await loadAiMessages(chatId);
    }
  }

  Future<void> renameAiChat(String chatId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    try {
      await api.patch('/ai/chats/${Uri.encodeComponent(chatId)}', body: {'title': trimmed});
      final idx = aiChats.indexWhere((c) => c.id == chatId);
      if (idx != -1) {
        aiChats[idx] = AIChatSummary(
          id: aiChats[idx].id,
          title: trimmed,
          summary: aiChats[idx].summary,
          updatedAt: aiChats[idx].updatedAt,
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> deleteAiChat(String chatId) async {
    try {
      if (!chatId.startsWith('temp_')) {
        await api.delete('/ai/chats/${Uri.encodeComponent(chatId)}');
      }
      aiChats.removeWhere((c) => c.id == chatId);
      aiMessagesByChat.remove(chatId);
      if (activeAiChatId == chatId) {
        activeAiChatId = aiChats.isNotEmpty ? aiChats.first.id : null;
        if (activeAiChatId != null) {
          await loadAiMessages(activeAiChatId!);
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> deleteAiMessage(String aiChatId, String messageId) async {
    try {
      await api.delete('/ai/messages/${Uri.encodeComponent(messageId)}');
      aiMessagesByChat[aiChatId]?.removeWhere((m) => m.id == messageId);
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> addAiMemory(String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return false;
    try {
      final res = await api.post('/ai/memories', body: {'content': trimmed});
      if (res is Map && res['memory'] is Map) {
        aiMemories.insert(0, AIMemoryItem.fromJson(Map<String, dynamic>.from(res['memory'])));
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> deleteAiMemory(String memoryId) async {
    try {
      await api.delete('/ai/memories/${Uri.encodeComponent(memoryId)}');
      aiMemories.removeWhere((m) => m.id == memoryId);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> sendAiMessage({
    required String text,
    bool useReasoner = false,
    bool useWebSearch = false,
    AIAttachmentMeta? attachment,
  }) async {
    if (currentUser == null) return;
    var targetChatId = activeAiChatId;
    if (targetChatId == null) {
      targetChatId = await createAiChat(temporary: aiTemporaryMode);
      if (targetChatId == null) return;
    }

    final clientId = 'ai_tmp_${const Uuid().v4()}';
    final now = DateTime.now().millisecondsSinceEpoch;
    final userMsg = ChatMessage(
      id: clientId,
      clientId: clientId,
      chatId: targetChatId,
      senderId: currentUser!.chatId,
      text: text.trim(),
      timestamp: now,
      aiAttachment: attachment,
    );

    aiMessagesByChat[targetChatId] = [...(aiMessagesByChat[targetChatId] ?? const []), userMsg];
    streamingAiChatId = targetChatId;
    _aiCancelled = false;
    notifyListeners();

    try {
      await api.streamSsePost(
        '/ai/stream',
        body: {
          'text': text.trim(),
          'aiChatId': targetChatId,
          'clientId': clientId,
          'useReasoner': useReasoner,
          'modelKey': aiSelectedModel,
          'useWebSearch': useWebSearch,
          if (attachment != null) 'attachment': attachment.toJson(),
        },
        isCancelled: () => _aiCancelled,
        onEvent: (data) {
          final type = (data['type'] ?? '').toString();
          final list = List<ChatMessage>.from(aiMessagesByChat[targetChatId] ?? const []);
          if (type == 'ai_user_message_saved' && data['message'] is Map) {
            final saved = ChatMessage.fromJson(Map<String, dynamic>.from(data['message']));
            final idx = list.indexWhere((m) => m.id == clientId || m.clientId == clientId);
            if (idx != -1) {
              list[idx] = saved;
            }
            if (data['title'] != null) {
              final cIdx = aiChats.indexWhere((c) => c.id == targetChatId);
              if (cIdx != -1) {
                aiChats[cIdx] = AIChatSummary(
                  id: aiChats[cIdx].id,
                  title: data['title'].toString(),
                  summary: aiChats[cIdx].summary,
                  updatedAt: DateTime.now().millisecondsSinceEpoch,
                );
              }
            }
          } else if (type == 'ai_response_start' && data['message'] is Map) {
            final started = ChatMessage.fromJson(Map<String, dynamic>.from(data['message']));
            list.add(started.copyWith(isStreaming: true));
          } else if (type == 'ai_response_chunk') {
            final msgId = (data['messageId'] ?? '').toString();
            final idx = list.indexWhere((m) => m.id == msgId);
            if (idx != -1) {
              list[idx] = list[idx].copyWith(
                text: data['text']?.toString() ?? list[idx].text,
                reasoningContent: data['reasoningContent']?.toString() ?? list[idx].reasoningContent,
                isStreaming: true,
              );
            }
          } else if (type == 'ai_search_status') {
            final msgId = (data['messageId'] ?? '').toString();
            final idx = list.indexWhere((m) => m.id == msgId);
            if (idx != -1) {
              list[idx] = list[idx].copyWith(searchStatus: data['status']?.toString());
            }
          } else if (type == 'ai_search_results' && data['sources'] is List) {
            final msgId = (data['messageId'] ?? '').toString();
            final idx = list.indexWhere((m) => m.id == msgId);
            if (idx != -1) {
              final sources = (data['sources'] as List)
                  .whereType<Map>()
                  .map((e) => AISearchSource.fromJson(Map<String, dynamic>.from(e)))
                  .toList();
              list[idx] = list[idx].copyWith(searchSources: sources, searchStatus: 'completed');
            }
          } else if (type == 'ai_response_done') {
            final msgId = (data['messageId'] ?? '').toString();
            final idx = list.indexWhere((m) => m.id == msgId);
            if (idx != -1) {
              list[idx] = list[idx].copyWith(
                text: data['text']?.toString() ?? list[idx].text,
                reasoningContent: data['reasoningContent']?.toString() ?? list[idx].reasoningContent,
                isStreaming: false,
                streamCompleted: true,
              );
            }
          } else if (type == 'ai_response' && data['message'] is Map) {
            list.add(ChatMessage.fromJson(Map<String, dynamic>.from(data['message'])));
          } else if (type == 'ai_memories_updated') {
            unawaited(loadAiData());
          }
          aiMessagesByChat[targetChatId!] = list;
          notifyListeners();
        },
      );
    } on ApiException catch (_) {
    } catch (_) {
    } finally {
      streamingAiChatId = null;
      unawaited(loadAiData());
      notifyListeners();
    }
  }

  Future<void> stopAiGeneration() async {
    _aiCancelled = true;
    streamingAiChatId = null;
    notifyListeners();
    try {
      await api.post('/ai/stop');
    } catch (_) {}
  }

  Future<void> playAudioFile(String chatId, FileMetadata file) async {
    if (playingAudioFile?.fileId == file.fileId) {
      if (audioIsPlaying) {
        await audioPlayer.pause();
      } else if (_audioCompleted && _playingTempFilePath != null) {
        _audioCompleted = false;
        await audioPlayer.play(DeviceFileSource(_playingTempFilePath!));
      } else {
        await audioPlayer.resume();
      }
      return;
    }

    audioLoading = true;
    _audioCompleted = false;
    playingAudioFile = file;
    playingAudioChatId = chatId;
    audioPosition = Duration.zero;
    audioDuration = Duration(seconds: (file.duration ?? 0).round());
    notifyListeners();

    try {
      final bytes = await files.fetchAndDecryptChatFile(chatId: chatId, file: file);
      if (bytes == null || bytes.isEmpty) {
        playingAudioFile = null;
        _playingTempFilePath = null;
        audioLoading = false;
        notifyListeners();
        return;
      }
      final tempFile = await files.ensureLocalTempFile(file.fileName, bytes);
      _playingTempFilePath = tempFile.path;
      await audioPlayer.stop();
      await audioPlayer.setReleaseMode(audioLoop ? ReleaseMode.loop : ReleaseMode.release);
      await audioPlayer.setPlaybackRate(audioSpeed);
      await audioPlayer.setVolume(audioVolume);
      await audioPlayer.play(DeviceFileSource(tempFile.path));
    } catch (_) {
      playingAudioFile = null;
      _playingTempFilePath = null;
    } finally {
      audioLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleAudioPlayPause() async {
    if (playingAudioFile == null) return;
    if (audioIsPlaying) {
      await audioPlayer.pause();
    } else if (_audioCompleted && _playingTempFilePath != null) {
      _audioCompleted = false;
      await audioPlayer.play(DeviceFileSource(_playingTempFilePath!));
    } else {
      await audioPlayer.resume();
    }
  }

  Future<void> setAudioSpeed(double speed) async {
    audioSpeed = speed;
    try {
      await audioPlayer.setPlaybackRate(speed);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setAudioLoop(bool loop) async {
    audioLoop = loop;
    try {
      await audioPlayer.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.release);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setAudioVolume(double volume) async {
    audioVolume = volume.clamp(0.0, 1.0);
    try {
      await audioPlayer.setVolume(audioVolume);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> stopAudio() async {
    await audioPlayer.stop();
    playingAudioFile = null;
    playingAudioChatId = null;
    audioIsPlaying = false;
    audioPosition = Duration.zero;
    notifyListeners();
  }

  Future<void> seekAudio(Duration position) async {
    await audioPlayer.seek(position);
  }
}
