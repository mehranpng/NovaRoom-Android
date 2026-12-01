int parseTimestampMs(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is num) {
    final v = value.toInt();
    return v > 0 && v < 1000000000000 ? v * 1000 : v;
  }
  if (value is String && value.isNotEmpty) {
    final asNum = num.tryParse(value);
    if (asNum != null) {
      final v = asNum.toInt();
      return v > 0 && v < 1000000000000 ? v * 1000 : v;
    }
    final dt = DateTime.tryParse(value);
    if (dt != null) return dt.millisecondsSinceEpoch;
  }
  return fallback;
}

class AppUser {
  final String chatId;
  final String username;
  final String name;
  final String bio;
  final String avatar;
  final bool online;
  final int? lastSeen;
  final String? lastSeenCategory;
  final String? lastSeenVisibility;
  final String? avatarVisibility;
  final String? bioVisibility;
  final bool hideOnlineStatus;
  final bool verified;
  final bool isChessChampion;
  final String? registrationDate;
  final String? adminLevel;
  final String? createdBy;
  final int? deletionScheduledFor;
  final bool isGroup;
  final bool blockedByMe;
  final bool blockedByOther;

  const AppUser({
    required this.chatId,
    required this.username,
    required this.name,
    this.bio = '',
    this.avatar = '',
    this.online = false,
    this.lastSeen,
    this.lastSeenCategory,
    this.lastSeenVisibility,
    this.avatarVisibility,
    this.bioVisibility,
    this.hideOnlineStatus = false,
    this.verified = false,
    this.isChessChampion = false,
    this.registrationDate,
    this.adminLevel,
    this.createdBy,
    this.deletionScheduledFor,
    this.isGroup = false,
    this.blockedByMe = false,
    this.blockedByOther = false,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      chatId: (json['chatId'] ?? json['userId'] ?? json['id'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      avatar: (json['avatar'] ?? '').toString(),
      online: json['online'] == true,
      lastSeen: json['lastSeen'] != null ? parseTimestampMs(json['lastSeen']) : null,
      lastSeenCategory: json['lastSeenCategory']?.toString(),
      lastSeenVisibility: json['lastSeenVisibility']?.toString(),
      avatarVisibility: json['avatarVisibility']?.toString(),
      bioVisibility: json['bioVisibility']?.toString(),
      hideOnlineStatus: json['hideOnlineStatus'] == true,
      verified: json['verified'] == true,
      isChessChampion: json['isChessChampion'] == true,
      registrationDate: json['registrationDate']?.toString(),
      adminLevel: json['adminLevel']?.toString(),
      createdBy: json['createdBy']?.toString(),
      deletionScheduledFor:
          json['deletionScheduledFor'] != null ? parseTimestampMs(json['deletionScheduledFor']) : null,
      isGroup: json['isGroup'] == true || (json['chatId'] ?? '').toString().startsWith('grp_'),
      blockedByMe: json['blockedByMe'] == true,
      blockedByOther: json['blockedByOther'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'chatId': chatId,
        'username': username,
        'name': name,
        'bio': bio,
        'avatar': avatar,
        'online': online,
        'lastSeen': lastSeen,
        'lastSeenCategory': lastSeenCategory,
        'lastSeenVisibility': lastSeenVisibility,
        'avatarVisibility': avatarVisibility,
        'bioVisibility': bioVisibility,
        'hideOnlineStatus': hideOnlineStatus,
        'verified': verified,
        'isChessChampion': isChessChampion,
        'registrationDate': registrationDate,
        'adminLevel': adminLevel,
        'createdBy': createdBy,
        'deletionScheduledFor': deletionScheduledFor,
        'isGroup': isGroup,
        'blockedByMe': blockedByMe,
        'blockedByOther': blockedByOther,
      };

  AppUser copyWith({
    String? chatId,
    String? username,
    String? name,
    String? bio,
    String? avatar,
    bool? online,
    int? lastSeen,
    bool clearLastSeen = false,
    String? lastSeenCategory,
    String? lastSeenVisibility,
    String? avatarVisibility,
    String? bioVisibility,
    bool? hideOnlineStatus,
    bool? verified,
    bool? isChessChampion,
    String? registrationDate,
    String? adminLevel,
    int? deletionScheduledFor,
    bool clearDeletionScheduledFor = false,
    bool? isGroup,
    bool? blockedByMe,
    bool? blockedByOther,
  }) {
    return AppUser(
      chatId: chatId ?? this.chatId,
      username: username ?? this.username,
      name: name ?? this.name,
      bio: bio ?? this.bio,
      avatar: avatar ?? this.avatar,
      online: online ?? this.online,
      lastSeen: clearLastSeen ? null : (lastSeen ?? this.lastSeen),
      lastSeenCategory: lastSeenCategory ?? this.lastSeenCategory,
      lastSeenVisibility: lastSeenVisibility ?? this.lastSeenVisibility,
      avatarVisibility: avatarVisibility ?? this.avatarVisibility,
      bioVisibility: bioVisibility ?? this.bioVisibility,
      hideOnlineStatus: hideOnlineStatus ?? this.hideOnlineStatus,
      verified: verified ?? this.verified,
      isChessChampion: isChessChampion ?? this.isChessChampion,
      registrationDate: registrationDate ?? this.registrationDate,
      adminLevel: adminLevel ?? this.adminLevel,
      createdBy: createdBy,
      deletionScheduledFor:
          clearDeletionScheduledFor ? null : (deletionScheduledFor ?? this.deletionScheduledFor),
      isGroup: isGroup ?? this.isGroup,
      blockedByMe: blockedByMe ?? this.blockedByMe,
      blockedByOther: blockedByOther ?? this.blockedByOther,
    );
  }
}

class FileMetadata {
  final String fileId;
  final String fileName;
  final int fileSize;
  final String mimeType;
  final String uploadedAt;
  final String? encryptedFileKey;
  final String? title;
  final String? artist;
  final String? audioCover;
  final String? coverArtUrl;
  final String? coverArtFileId;
  final String? previewUrl;
  final String? previewFileId;
  final int? width;
  final int? height;
  final double? duration;
  final String? localPath;

  const FileMetadata({
    required this.fileId,
    required this.fileName,
    required this.fileSize,
    required this.mimeType,
    this.uploadedAt = '',
    this.encryptedFileKey,
    this.title,
    this.artist,
    this.audioCover,
    this.coverArtUrl,
    this.coverArtFileId,
    this.previewUrl,
    this.previewFileId,
    this.width,
    this.height,
    this.duration,
    this.localPath,
  });

  bool get isImage => mimeType.startsWith('image/');
  bool get isVideo => mimeType.startsWith('video/');
  bool get isAudio => mimeType.startsWith('audio/');

  factory FileMetadata.fromJson(Map<String, dynamic> json) {
    final rawPreviewUrl = (json['previewUrl'] ?? json['thumbUrl'] ?? json['imagePreviewUrl'])
        ?.toString()
        .trim();
    final rawPreviewId = json['previewFileId']?.toString().trim();
    return FileMetadata(
      fileId: (json['fileId'] ?? '').toString(),
      fileName: (json['fileName'] ?? 'file').toString(),
      fileSize: (json['fileSize'] is num) ? (json['fileSize'] as num).toInt() : 0,
      mimeType: (json['mimeType'] ?? 'application/octet-stream').toString(),
      uploadedAt: (json['uploadedAt'] ?? '').toString(),
      encryptedFileKey: json['encryptedFileKey']?.toString(),
      title: json['title']?.toString(),
      artist: json['artist']?.toString(),
      audioCover: json['audioCover']?.toString(),
      coverArtUrl: json['coverArtUrl']?.toString(),
      coverArtFileId: json['coverArtFileId']?.toString(),
      previewUrl: (rawPreviewUrl != null && rawPreviewUrl.isNotEmpty) ? rawPreviewUrl : null,
      previewFileId: (rawPreviewId != null && rawPreviewId.isNotEmpty) ? rawPreviewId : null,
      width: (json['width'] is num) ? (json['width'] as num).toInt() : null,
      height: (json['height'] is num) ? (json['height'] as num).toInt() : null,
      duration: (json['duration'] is num) ? (json['duration'] as num).toDouble() : null,
      localPath: json['localPath']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'fileId': fileId,
      'fileName': fileName,
      'fileSize': fileSize,
      'mimeType': mimeType,
      'uploadedAt': uploadedAt,
    };
    if (encryptedFileKey != null) map['encryptedFileKey'] = encryptedFileKey;
    if (title != null) map['title'] = title;
    if (artist != null) map['artist'] = artist;
    if (audioCover != null) map['audioCover'] = audioCover;
    if (coverArtUrl != null) map['coverArtUrl'] = coverArtUrl;
    if (coverArtFileId != null) map['coverArtFileId'] = coverArtFileId;
    if (previewUrl != null) map['previewUrl'] = previewUrl;
    if (previewFileId != null) map['previewFileId'] = previewFileId;
    if (width != null) map['width'] = width;
    if (height != null) map['height'] = height;
    if (duration != null) map['duration'] = duration;
    return map;
  }

  FileMetadata copyWith({
    String? encryptedFileKey,
    String? localPath,
  }) {
    return FileMetadata(
      fileId: fileId,
      fileName: fileName,
      fileSize: fileSize,
      mimeType: mimeType,
      uploadedAt: uploadedAt,
      encryptedFileKey: encryptedFileKey ?? this.encryptedFileKey,
      title: title,
      artist: artist,
      audioCover: audioCover,
      coverArtUrl: coverArtUrl,
      coverArtFileId: coverArtFileId,
      previewUrl: previewUrl,
      previewFileId: previewFileId,
      width: width,
      height: height,
      duration: duration,
      localPath: localPath ?? this.localPath,
    );
  }
}

class MessageReply {
  final String id;
  final String senderId;
  final String? senderName;
  final String text;
  final bool isQuote;

  const MessageReply({
    required this.id,
    required this.senderId,
    this.senderName,
    required this.text,
    this.isQuote = false,
  });

  factory MessageReply.fromJson(Map<String, dynamic> json) {
    return MessageReply(
      id: (json['id'] ?? '').toString(),
      senderId: (json['senderId'] ?? '').toString(),
      senderName: json['senderName']?.toString(),
      text: (json['text'] ?? '').toString(),
      isQuote: json['isQuote'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderId': senderId,
        if (senderName != null) 'senderName': senderName,
        'text': text,
        'isQuote': isQuote,
      };

  MessageReply copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? text,
    bool? isQuote,
  }) {
    return MessageReply(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      text: text ?? this.text,
      isQuote: isQuote ?? this.isQuote,
    );
  }
}

class PendingForwardDraft {
  final String sourceChatId;
  final List<ChatMessage> messages;

  const PendingForwardDraft({
    required this.sourceChatId,
    required this.messages,
  });
}

class MessageReaction {
  final String emoji;
  final int count;
  final List<String> userIds;

  const MessageReaction({
    required this.emoji,
    this.count = 1,
    this.userIds = const [],
  });

  factory MessageReaction.fromJson(Map<String, dynamic> json) {
    final rawIds = json['userIds'];
    final ids = rawIds is List
        ? rawIds.map((e) => e.toString()).toList()
        : (json['userId'] != null ? [json['userId'].toString()] : <String>[]);
    return MessageReaction(
      emoji: (json['emoji'] ?? '').toString(),
      count: (json['count'] is num) ? (json['count'] as num).toInt() : ids.length,
      userIds: ids,
    );
  }
}

class ForwardedFrom {
  final String originalSenderId;
  final String? originalSenderName;
  final String? name;
  final String? username;

  const ForwardedFrom({
    required this.originalSenderId,
    this.originalSenderName,
    this.name,
    this.username,
  });

  String get displayName =>
      (name?.isNotEmpty == true ? name : null) ??
      (originalSenderName?.isNotEmpty == true ? originalSenderName : null) ??
      (username?.isNotEmpty == true ? '@$username' : null) ??
      'کاربر';

  factory ForwardedFrom.fromJson(Map<String, dynamic> json) {
    return ForwardedFrom(
      originalSenderId: (json['originalSenderId'] ?? '').toString(),
      originalSenderName: json['originalSenderName']?.toString(),
      name: json['name']?.toString(),
      username: json['username']?.toString(),
    );
  }
}

class ChessInvite {
  final String gameId;
  final String timeControl;
  final bool shared;
  final String? groupId;

  const ChessInvite({
    required this.gameId,
    required this.timeControl,
    this.shared = false,
    this.groupId,
  });

  factory ChessInvite.fromJson(Map<String, dynamic> json) {
    return ChessInvite(
      gameId: (json['gameId'] ?? '').toString(),
      timeControl: (json['timeControl'] ?? '10+0').toString(),
      shared: json['shared'] == true,
      groupId: json['groupId']?.toString(),
    );
  }
}

class TicTacToeData {
  final List<String> board;
  final String playerX;
  final String playerXName;
  final String? playerO;
  final String? playerOName;
  final String turn;
  final String status;
  final String? winner;
  final List<int>? winLine;
  final int moveCount;

  const TicTacToeData({
    required this.board,
    required this.playerX,
    required this.playerXName,
    this.playerO,
    this.playerOName,
    required this.turn,
    required this.status,
    this.winner,
    this.winLine,
    this.moveCount = 0,
  });

  factory TicTacToeData.fromJson(Map<String, dynamic> json) {
    final rawBoard = json['board'] is List
        ? (json['board'] as List).map((e) => e.toString()).toList()
        : List<String>.filled(9, '');
    final rawWin = json['winLine'] is List
        ? (json['winLine'] as List).map((e) => (e as num).toInt()).toList()
        : null;
    return TicTacToeData(
      board: rawBoard,
      playerX: (json['playerX'] ?? '').toString(),
      playerXName: (json['playerXName'] ?? '').toString(),
      playerO: json['playerO']?.toString(),
      playerOName: json['playerOName']?.toString(),
      turn: (json['turn'] ?? 'X').toString(),
      status: (json['status'] ?? 'playing').toString(),
      winner: json['winner']?.toString(),
      winLine: rawWin,
      moveCount: (json['moveCount'] is num)
          ? (json['moveCount'] as num).toInt()
          : rawBoard.where((e) => e.isNotEmpty).length,
    );
  }

  int get progressScore {
    final weight = status == 'finished' ? 1000000 : (status == 'playing' ? 10000 : 0);
    return weight + moveCount;
  }
}

class AISearchSource {
  final int index;
  final String title;
  final String url;
  final String domain;
  final String snippet;

  const AISearchSource({
    required this.index,
    required this.title,
    required this.url,
    required this.domain,
    required this.snippet,
  });

  factory AISearchSource.fromJson(Map<String, dynamic> json) {
    return AISearchSource(
      index: (json['index'] is num) ? (json['index'] as num).toInt() : 0,
      title: (json['title'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      domain: (json['domain'] ?? '').toString(),
      snippet: (json['snippet'] ?? '').toString(),
    );
  }
}

class AIAttachmentMeta {
  final String? tempFileId;
  final String fileName;
  final int fileSize;
  final String mimeType;
  final bool isImage;

  const AIAttachmentMeta({
    this.tempFileId,
    required this.fileName,
    required this.fileSize,
    required this.mimeType,
    required this.isImage,
  });

  factory AIAttachmentMeta.fromJson(Map<String, dynamic> json) {
    return AIAttachmentMeta(
      tempFileId: json['tempFileId']?.toString(),
      fileName: (json['fileName'] ?? 'file').toString(),
      fileSize: (json['fileSize'] is num) ? (json['fileSize'] as num).toInt() : 0,
      mimeType: (json['mimeType'] ?? 'application/octet-stream').toString(),
      isImage: json['isImage'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        if (tempFileId != null) 'tempFileId': tempFileId,
        'fileName': fileName,
        'fileSize': fileSize,
        'mimeType': mimeType,
        'isImage': isImage,
      };
}

class ChatMessage {
  final String id;
  final String? clientId;
  final String chatId;
  final String senderId;
  final String? senderName;
  final String text;
  final int timestamp;
  final bool seen;
  final int seenCount;
  final String? deliveryStatus;
  final MessageReply? replyTo;
  final bool edited;
  final List<MessageReaction> reactions;
  final ForwardedFrom? forwardedFrom;
  final FileMetadata? file;
  final String? reasoningContent;
  final bool reasoningEnabled;
  final bool isStreaming;
  final bool streamCompleted;
  final double? reasoningDurationSec;
  final String? aiModelKey;
  final String? aiModelName;
  final bool searchEnabled;
  final String? searchStatus;
  final List<AISearchSource> searchSources;
  final bool analyzingAttachment;
  final AIAttachmentMeta? aiAttachment;
  final ChessInvite? chessInvite;
  final TicTacToeData? ticTacToe;
  final String? uploadPhase;
  final int uploadProgress;
  final List<String> unreadMentionUserIds;
  final List<String> unreadReactionUserIds;
  final String? systemType;

  const ChatMessage({
    required this.id,
    this.clientId,
    required this.chatId,
    required this.senderId,
    this.senderName,
    required this.text,
    required this.timestamp,
    this.seen = false,
    this.seenCount = 0,
    this.deliveryStatus,
    this.replyTo,
    this.edited = false,
    this.reactions = const [],
    this.forwardedFrom,
    this.file,
    this.reasoningContent,
    this.reasoningEnabled = false,
    this.isStreaming = false,
    this.streamCompleted = false,
    this.reasoningDurationSec,
    this.aiModelKey,
    this.aiModelName,
    this.searchEnabled = false,
    this.searchStatus,
    this.searchSources = const [],
    this.analyzingAttachment = false,
    this.aiAttachment,
    this.chessInvite,
    this.ticTacToe,
    this.uploadPhase,
    this.uploadProgress = 0,
    this.unreadMentionUserIds = const [],
    this.unreadReactionUserIds = const [],
    this.systemType,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawReactions = json['reactions'];
    final reactions = rawReactions is List
        ? rawReactions.whereType<Map>().map((e) => MessageReaction.fromJson(Map<String, dynamic>.from(e))).toList()
        : <MessageReaction>[];
    final rawSources = json['searchSources'];
    final sources = rawSources is List
        ? rawSources.whereType<Map>().map((e) => AISearchSource.fromJson(Map<String, dynamic>.from(e))).toList()
        : <AISearchSource>[];
    return ChatMessage(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      clientId: json['clientId']?.toString(),
      chatId: (json['chatId'] ?? '').toString(),
      senderId: (json['senderId'] ?? '').toString(),
      senderName: json['senderName']?.toString(),
      text: (json['text'] ?? '').toString(),
      timestamp: parseTimestampMs(json['timestamp'], DateTime.now().millisecondsSinceEpoch),
      seen: json['seen'] == true,
      seenCount: (json['seenCount'] is num) ? (json['seenCount'] as num).toInt() : 0,
      deliveryStatus: json['deliveryStatus']?.toString(),
      replyTo: json['replyTo'] is Map ? MessageReply.fromJson(Map<String, dynamic>.from(json['replyTo'])) : null,
      edited: json['edited'] == true,
      reactions: reactions,
      forwardedFrom: json['forwardedFrom'] is Map
          ? ForwardedFrom.fromJson(Map<String, dynamic>.from(json['forwardedFrom']))
          : null,
      file: json['file'] is Map ? FileMetadata.fromJson(Map<String, dynamic>.from(json['file'])) : null,
      reasoningContent: json['reasoningContent']?.toString(),
      reasoningEnabled: json['reasoningEnabled'] == true,
      isStreaming: json['isStreaming'] == true,
      streamCompleted: json['streamCompleted'] == true,
      reasoningDurationSec:
          (json['reasoningDurationSec'] is num) ? (json['reasoningDurationSec'] as num).toDouble() : null,
      aiModelKey: json['aiModelKey']?.toString(),
      aiModelName: json['aiModelName']?.toString(),
      searchEnabled: json['searchEnabled'] == true,
      searchStatus: json['searchStatus']?.toString(),
      searchSources: sources,
      analyzingAttachment: json['analyzingAttachment'] == true,
      aiAttachment: json['aiAttachment'] is Map
          ? AIAttachmentMeta.fromJson(Map<String, dynamic>.from(json['aiAttachment']))
          : null,
      chessInvite: json['chessInvite'] is Map
          ? ChessInvite.fromJson(Map<String, dynamic>.from(json['chessInvite']))
          : null,
      ticTacToe: json['ticTacToe'] is Map
          ? TicTacToeData.fromJson(Map<String, dynamic>.from(json['ticTacToe']))
          : null,
      unreadMentionUserIds: json['unreadMentionUserIds'] is List
          ? (json['unreadMentionUserIds'] as List).map((e) => e.toString()).toList()
          : const [],
      unreadReactionUserIds: json['unreadReactionUserIds'] is List
          ? (json['unreadReactionUserIds'] as List).map((e) => e.toString()).toList()
          : const [],
      systemType: json['systemType']?.toString(),
    );
  }

  ChatMessage copyWith({
    String? id,
    String? text,
    bool? seen,
    int? seenCount,
    String? deliveryStatus,
    bool? edited,
    List<MessageReaction>? reactions,
    FileMetadata? file,
    String? reasoningContent,
    bool? isStreaming,
    bool? streamCompleted,
    String? searchStatus,
    List<AISearchSource>? searchSources,
    bool? analyzingAttachment,
    TicTacToeData? ticTacToe,
    String? uploadPhase,
    bool clearUpload = false,
    int? uploadProgress,
    List<String>? unreadMentionUserIds,
    List<String>? unreadReactionUserIds,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      clientId: clientId,
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      text: text ?? this.text,
      timestamp: timestamp,
      seen: seen ?? this.seen,
      seenCount: seenCount ?? this.seenCount,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      replyTo: replyTo,
      edited: edited ?? this.edited,
      reactions: reactions ?? this.reactions,
      forwardedFrom: forwardedFrom,
      file: file ?? this.file,
      reasoningContent: reasoningContent ?? this.reasoningContent,
      reasoningEnabled: reasoningEnabled,
      isStreaming: isStreaming ?? this.isStreaming,
      streamCompleted: streamCompleted ?? this.streamCompleted,
      reasoningDurationSec: reasoningDurationSec,
      aiModelKey: aiModelKey,
      aiModelName: aiModelName,
      searchEnabled: searchEnabled,
      searchStatus: searchStatus ?? this.searchStatus,
      searchSources: searchSources ?? this.searchSources,
      analyzingAttachment: analyzingAttachment ?? this.analyzingAttachment,
      aiAttachment: aiAttachment,
      chessInvite: chessInvite,
      ticTacToe: ticTacToe ?? this.ticTacToe,
      uploadPhase: clearUpload ? null : (uploadPhase ?? this.uploadPhase),
      uploadProgress: clearUpload ? 0 : (uploadProgress ?? this.uploadProgress),
      unreadMentionUserIds: unreadMentionUserIds ?? this.unreadMentionUserIds,
      unreadReactionUserIds: unreadReactionUserIds ?? this.unreadReactionUserIds,
      systemType: systemType,
    );
  }
}

class PinnedMessage {
  final String id;
  final String senderId;
  final String? senderName;
  final String text;
  final int timestamp;
  final FileMetadata? file;

  const PinnedMessage({
    required this.id,
    required this.senderId,
    this.senderName,
    required this.text,
    required this.timestamp,
    this.file,
  });

  factory PinnedMessage.fromJson(Map<String, dynamic> json) {
    return PinnedMessage(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      senderId: (json['senderId'] ?? '').toString(),
      senderName: json['senderName']?.toString(),
      text: (json['text'] ?? '').toString(),
      timestamp: parseTimestampMs(json['timestamp']),
      file: json['file'] is Map ? FileMetadata.fromJson(Map<String, dynamic>.from(json['file'])) : null,
    );
  }
}

class ChatThread {
  final String id;
  final AppUser otherUser;
  final List<String> participantIds;
  final String chatType;
  final bool membershipClosed;
  final ChatMessage? lastMessage;
  final PinnedMessage? pinnedMessage;
  final int unreadCount;
  final List<String> unreadMentionIds;
  final List<String> unreadReactionIds;
  final int updatedAt;
  final bool muted;

  const ChatThread({
    required this.id,
    required this.otherUser,
    this.participantIds = const [],
    this.chatType = 'direct',
    this.membershipClosed = false,
    this.lastMessage,
    this.pinnedMessage,
    this.unreadCount = 0,
    this.unreadMentionIds = const [],
    this.unreadReactionIds = const [],
    this.updatedAt = 0,
    this.muted = false,
  });

  bool get isGroup => chatType == 'group' || id.startsWith('grp_') || otherUser.isGroup;
  bool get isSavedMessages => id.startsWith('saved_messages_');
  bool get isOfficialChannel => id == 'official-channel';

  factory ChatThread.fromJson(Map<String, dynamic> json) {
    final otherRaw = json['otherUser'] is Map
        ? Map<String, dynamic>.from(json['otherUser'])
        : <String, dynamic>{};
    final id = (json['id'] ?? json['_id'] ?? '').toString();
    final lastMsgRaw = json['lastMessage'] is Map ? Map<String, dynamic>.from(json['lastMessage']) : null;
    if (lastMsgRaw != null && !lastMsgRaw.containsKey('chatId')) {
      lastMsgRaw['chatId'] = id;
    }
    return ChatThread(
      id: id,
      otherUser: AppUser.fromJson(otherRaw),
      participantIds: json['participantIds'] is List
          ? (json['participantIds'] as List).map((e) => e.toString()).toList()
          : const [],
      chatType: (json['chatType'] ?? (id.startsWith('grp_') ? 'group' : 'direct')).toString(),
      membershipClosed: json['membershipClosed'] == true,
      lastMessage: lastMsgRaw != null ? ChatMessage.fromJson(lastMsgRaw) : null,
      pinnedMessage: json['pinnedMessage'] is Map
          ? PinnedMessage.fromJson(Map<String, dynamic>.from(json['pinnedMessage']))
          : null,
      unreadCount: (json['unreadCount'] is num) ? (json['unreadCount'] as num).toInt() : 0,
      unreadMentionIds: json['unreadMentionIds'] is List
          ? (json['unreadMentionIds'] as List).map((e) => e.toString()).toList()
          : const [],
      unreadReactionIds: json['unreadReactionIds'] is List
          ? (json['unreadReactionIds'] as List).map((e) => e.toString()).toList()
          : const [],
      updatedAt: parseTimestampMs(json['updatedAt'], lastMsgRaw != null ? parseTimestampMs(lastMsgRaw['timestamp']) : 0),
      muted: json['muted'] == true,
    );
  }

  ChatThread copyWith({
    AppUser? otherUser,
    bool? membershipClosed,
    ChatMessage? lastMessage,
    bool clearLastMessage = false,
    PinnedMessage? pinnedMessage,
    bool clearPinnedMessage = false,
    int? unreadCount,
    List<String>? unreadMentionIds,
    List<String>? unreadReactionIds,
    int? updatedAt,
    bool? muted,
  }) {
    return ChatThread(
      id: id,
      otherUser: otherUser ?? this.otherUser,
      participantIds: participantIds,
      chatType: chatType,
      membershipClosed: membershipClosed ?? this.membershipClosed,
      lastMessage: clearLastMessage ? null : (lastMessage ?? this.lastMessage),
      pinnedMessage: clearPinnedMessage ? null : (pinnedMessage ?? this.pinnedMessage),
      unreadCount: unreadCount ?? this.unreadCount,
      unreadMentionIds: unreadMentionIds ?? this.unreadMentionIds,
      unreadReactionIds: unreadReactionIds ?? this.unreadReactionIds,
      updatedAt: updatedAt ?? this.updatedAt,
      muted: muted ?? this.muted,
    );
  }
}

class GroupPreview {
  final String chatId;
  final String name;
  final String avatar;
  final int totalMembers;
  final int onlineMembers;
  final bool alreadyMember;
  final bool membershipClosed;
  final bool isBanned;
  final String? inviteCode;
  final bool verified;

  const GroupPreview({
    required this.chatId,
    required this.name,
    required this.avatar,
    required this.totalMembers,
    this.onlineMembers = 0,
    this.alreadyMember = false,
    this.membershipClosed = false,
    this.isBanned = false,
    this.inviteCode,
    this.verified = false,
  });

  factory GroupPreview.fromJson(Map<String, dynamic> json) {
    return GroupPreview(
      chatId: (json['chatId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      avatar: (json['avatar'] ?? '').toString(),
      totalMembers: (json['totalMembers'] is num) ? (json['totalMembers'] as num).toInt() : 0,
      onlineMembers: (json['onlineMembers'] is num) ? (json['onlineMembers'] as num).toInt() : 0,
      alreadyMember: json['alreadyMember'] == true,
      membershipClosed: json['membershipClosed'] == true,
      isBanned: json['isBanned'] == true,
      inviteCode: json['inviteCode']?.toString(),
      verified: json['verified'] == true,
    );
  }
}

class AIChatSummary {
  final String id;
  final String title;
  final String? summary;
  final int updatedAt;

  const AIChatSummary({
    required this.id,
    required this.title,
    this.summary,
    required this.updatedAt,
  });

  factory AIChatSummary.fromJson(Map<String, dynamic> json) {
    return AIChatSummary(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'گفتگوی جدید').toString(),
      summary: json['summary']?.toString(),
      updatedAt: parseTimestampMs(json['updatedAt']),
    );
  }
}

class AIUsageQuota {
  final int used;
  final int remaining;
  final int limit;
  final double usedPercent;
  final double remainingPercent;
  final bool exhausted;

  const AIUsageQuota({
    this.used = 0,
    this.remaining = 0,
    this.limit = 0,
    this.usedPercent = 0,
    this.remainingPercent = 100,
    this.exhausted = false,
  });

  factory AIUsageQuota.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AIUsageQuota();
    return AIUsageQuota(
      used: (json['used'] is num) ? (json['used'] as num).toInt() : 0,
      remaining: (json['remaining'] is num) ? (json['remaining'] as num).toInt() : 0,
      limit: (json['limit'] is num) ? (json['limit'] as num).toInt() : 0,
      usedPercent: (json['usedPercent'] is num) ? (json['usedPercent'] as num).toDouble() : 0,
      remainingPercent: (json['remainingPercent'] is num) ? (json['remainingPercent'] as num).toDouble() : 100,
      exhausted: json['exhausted'] == true,
    );
  }
}

class AIUsageStatus {
  final String dateKey;
  final String resetTimezone;
  final bool aiEnabled;
  final String? aiDisabledMessage;
  final AIUsageQuota tokens;
  final AIUsageQuota files;
  final AIUsageQuota search;

  const AIUsageStatus({
    this.dateKey = '',
    this.resetTimezone = 'Asia/Tehran',
    this.aiEnabled = true,
    this.aiDisabledMessage,
    this.tokens = const AIUsageQuota(),
    this.files = const AIUsageQuota(),
    this.search = const AIUsageQuota(),
  });

  factory AIUsageStatus.fromJson(Map<String, dynamic> json) {
    return AIUsageStatus(
      dateKey: (json['dateKey'] ?? '').toString(),
      resetTimezone: (json['resetTimezone'] ?? 'Asia/Tehran').toString(),
      aiEnabled: json['aiEnabled'] != false,
      aiDisabledMessage: json['aiDisabledMessage']?.toString(),
      tokens: AIUsageQuota.fromJson(json['tokens'] is Map ? Map<String, dynamic>.from(json['tokens']) : null),
      files: AIUsageQuota.fromJson(json['files'] is Map ? Map<String, dynamic>.from(json['files']) : null),
      search: AIUsageQuota.fromJson(json['search'] is Map ? Map<String, dynamic>.from(json['search']) : null),
    );
  }
}

class AIMemoryItem {
  final String id;
  final String content;
  final int updatedAt;

  const AIMemoryItem({
    required this.id,
    required this.content,
    required this.updatedAt,
  });

  factory AIMemoryItem.fromJson(Map<String, dynamic> json) {
    return AIMemoryItem(
      id: (json['id'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      updatedAt: parseTimestampMs(json['updatedAt']),
    );
  }
}

class ChessChampionInfo {
  final String chatId;
  final String name;
  final String username;
  final String avatar;
  final int elo;
  final int wins;
  final int gamesPlayed;

  const ChessChampionInfo({
    required this.chatId,
    required this.name,
    required this.username,
    this.avatar = '',
    this.elo = 1200,
    this.wins = 0,
    this.gamesPlayed = 0,
  });

  factory ChessChampionInfo.fromJson(Map<String, dynamic> json) {
    return ChessChampionInfo(
      chatId: (json['chatId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      avatar: (json['avatar'] ?? '').toString(),
      elo: (json['elo'] is num) ? (json['elo'] as num).toInt() : 1200,
      wins: (json['wins'] is num) ? (json['wins'] as num).toInt() : 0,
      gamesPlayed: (json['gamesPlayed'] is num) ? (json['gamesPlayed'] as num).toInt() : 0,
    );
  }
}

class ChessPlayerInfo {
  final String chatId;
  final String name;
  final String avatar;
  final int? elo;
  final bool verified;
  final bool isGuest;

  const ChessPlayerInfo({
    required this.chatId,
    required this.name,
    this.avatar = '',
    this.elo,
    this.verified = false,
    this.isGuest = false,
  });

  factory ChessPlayerInfo.fromJson(Map<String, dynamic> json) {
    return ChessPlayerInfo(
      chatId: (json['chatId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      avatar: (json['avatar'] ?? '').toString(),
      elo: (json['elo'] is num) ? (json['elo'] as num).toInt() : null,
      verified: json['verified'] == true,
      isGuest: json['isGuest'] == true,
    );
  }
}

class ChessRatingChange {
  final int before;
  final int after;
  final int delta;

  const ChessRatingChange({
    required this.before,
    required this.after,
    required this.delta,
  });

  factory ChessRatingChange.fromJson(Map<String, dynamic> json) {
    return ChessRatingChange(
      before: (json['before'] is num) ? (json['before'] as num).toInt() : 1200,
      after: (json['after'] is num) ? (json['after'] as num).toInt() : 1200,
      delta: (json['delta'] is num) ? (json['delta'] as num).toInt() : 0,
    );
  }
}

class ChessGameView {
  final String id;
  final String status;
  final String creatorId;
  final String? invitedChatId;
  final String? invitedGroupId;
  final String? inviteToken;
  final bool matchmaking;
  final bool rated;
  final Map<String, ChessRatingChange>? ratingChanges;
  final String? whitePlayerId;
  final String? blackPlayerId;
  final Map<String, ChessPlayerInfo> playerInfo;
  final String timeControl;
  final int baseMs;
  final int incMs;
  final List<({String uci, String san})> moves;
  final String fen;
  final String turn;
  final int? whiteClockMs;
  final int? blackClockMs;
  final int lastMoveAt;
  final int? waitingDeadline;
  final int? firstMoveDeadline;
  final int? disconnectDeadline;
  final String? disconnectTarget;
  final int serverNow;
  final int ply;
  final ({String from, String to})? lastMove;
  final String? result;
  final String? reason;
  final String? drawOfferedBy;
  final int? drawOfferExpiresAt;
  final Map<String, int?> drawCooldownUntil;
  final bool inCheck;
  final bool whiteOnline;
  final bool blackOnline;
  final int? createdAt;
  final int? finishedAt;

  const ChessGameView({
    required this.id,
    required this.status,
    required this.creatorId,
    this.invitedChatId,
    this.invitedGroupId,
    this.inviteToken,
    this.matchmaking = false,
    this.rated = true,
    this.ratingChanges,
    this.whitePlayerId,
    this.blackPlayerId,
    this.playerInfo = const {},
    required this.timeControl,
    this.baseMs = 600000,
    this.incMs = 0,
    this.moves = const [],
    required this.fen,
    this.turn = 'white',
    this.whiteClockMs,
    this.blackClockMs,
    this.lastMoveAt = 0,
    this.waitingDeadline,
    this.firstMoveDeadline,
    this.disconnectDeadline,
    this.disconnectTarget,
    this.serverNow = 0,
    this.ply = 0,
    this.lastMove,
    this.result,
    this.reason,
    this.drawOfferedBy,
    this.drawOfferExpiresAt,
    this.drawCooldownUntil = const {},
    this.inCheck = false,
    this.whiteOnline = false,
    this.blackOnline = false,
    this.createdAt,
    this.finishedAt,
  });

  factory ChessGameView.fromJson(Map<String, dynamic> json) {
    final players = json['players'] is Map ? Map<String, dynamic>.from(json['players']) : <String, dynamic>{};
    final clocks = json['clocks'] is Map ? Map<String, dynamic>.from(json['clocks']) : null;
    final online = json['online'] is Map ? Map<String, dynamic>.from(json['online']) : <String, dynamic>{};
    final pInfoMap = <String, ChessPlayerInfo>{};
    if (json['playerInfo'] is Map) {
      (json['playerInfo'] as Map).forEach((k, v) {
        if (v is Map) {
          pInfoMap[k.toString()] = ChessPlayerInfo.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }
    Map<String, ChessRatingChange>? ratingMap;
    if (json['ratingChanges'] is Map) {
      ratingMap = {};
      (json['ratingChanges'] as Map).forEach((k, v) {
        if (v is Map) {
          ratingMap![k.toString()] = ChessRatingChange.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }
    final movesList = <({String uci, String san})>[];
    if (json['moves'] is List) {
      for (final m in json['moves'] as List) {
        if (m is Map) {
          movesList.add((uci: (m['uci'] ?? '').toString(), san: (m['san'] ?? '').toString()));
        }
      }
    }
    final drawCooldownMap = <String, int?>{};
    if (json['drawCooldownUntil'] is Map) {
      (json['drawCooldownUntil'] as Map).forEach((k, v) {
        drawCooldownMap[k.toString()] = (v is num) ? v.toInt() : null;
      });
    }
    final lm = json['lastMove'] is Map
        ? (
            from: (json['lastMove']['from'] ?? '').toString(),
            to: (json['lastMove']['to'] ?? '').toString(),
          )
        : null;
    return ChessGameView(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      status: (json['status'] ?? 'waiting').toString(),
      creatorId: (json['creatorId'] ?? '').toString(),
      invitedChatId: json['invitedChatId']?.toString(),
      invitedGroupId: json['invitedGroupId']?.toString(),
      inviteToken: json['inviteToken']?.toString(),
      matchmaking: json['matchmaking'] == true,
      rated: json['rated'] != false,
      ratingChanges: ratingMap,
      whitePlayerId: players['white']?.toString(),
      blackPlayerId: players['black']?.toString(),
      playerInfo: pInfoMap,
      timeControl: (json['timeControl'] ?? '10+0').toString(),
      baseMs: (json['baseMs'] is num) ? (json['baseMs'] as num).toInt() : 600000,
      incMs: (json['incMs'] is num) ? (json['incMs'] as num).toInt() : 0,
      moves: movesList,
      fen: (json['fen'] ?? 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1').toString(),
      turn: (json['turn'] ?? 'white').toString(),
      whiteClockMs: (clocks?['white'] is num) ? (clocks!['white'] as num).toInt() : null,
      blackClockMs: (clocks?['black'] is num) ? (clocks!['black'] as num).toInt() : null,
      lastMoveAt: (json['lastMoveAt'] is num) ? (json['lastMoveAt'] as num).toInt() : 0,
      waitingDeadline: (json['waitingDeadline'] is num) ? (json['waitingDeadline'] as num).toInt() : null,
      firstMoveDeadline: (json['firstMoveDeadline'] is num) ? (json['firstMoveDeadline'] as num).toInt() : null,
      disconnectDeadline:
          (json['disconnectDeadline'] is num) ? (json['disconnectDeadline'] as num).toInt() : null,
      disconnectTarget: json['disconnectTarget']?.toString(),
      serverNow: (json['serverNow'] is num) ? (json['serverNow'] as num).toInt() : DateTime.now().millisecondsSinceEpoch,
      ply: (json['ply'] is num) ? (json['ply'] as num).toInt() : 0,
      lastMove: lm,
      result: json['result']?.toString(),
      reason: json['reason']?.toString(),
      drawOfferedBy: json['drawOfferedBy']?.toString(),
      drawOfferExpiresAt:
          (json['drawOfferExpiresAt'] is num) ? (json['drawOfferExpiresAt'] as num).toInt() : null,
      drawCooldownUntil: drawCooldownMap,
      inCheck: json['inCheck'] == true,
      whiteOnline: online['white'] == true,
      blackOnline: online['black'] == true,
      createdAt: (json['createdAt'] is num) ? (json['createdAt'] as num).toInt() : null,
      finishedAt: (json['finishedAt'] is num) ? (json['finishedAt'] as num).toInt() : null,
    );
  }
}

class ChessLeaderboardStats {
  final int? rank;
  final int elo;
  final int wins;
  final int losses;
  final int draws;
  final int gamesPlayed;

  const ChessLeaderboardStats({
    this.rank,
    this.elo = 1200,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.gamesPlayed = 0,
  });

  factory ChessLeaderboardStats.fromJson(Map<String, dynamic> json) {
    return ChessLeaderboardStats(
      rank: (json['rank'] is num) ? (json['rank'] as num).toInt() : null,
      elo: (json['elo'] is num) ? (json['elo'] as num).toInt() : 1200,
      wins: (json['wins'] is num) ? (json['wins'] as num).toInt() : 0,
      losses: (json['losses'] is num) ? (json['losses'] as num).toInt() : 0,
      draws: (json['draws'] is num) ? (json['draws'] as num).toInt() : 0,
      gamesPlayed: (json['gamesPlayed'] is num) ? (json['gamesPlayed'] as num).toInt() : 0,
    );
  }
}

class ChessLeaderboardEntry {
  final int rank;
  final int elo;
  final int wins;
  final int losses;
  final int draws;
  final int gamesPlayed;
  final AppUser user;

  const ChessLeaderboardEntry({
    required this.rank,
    required this.elo,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.gamesPlayed,
    required this.user,
  });

  factory ChessLeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return ChessLeaderboardEntry(
      rank: (json['rank'] is num) ? (json['rank'] as num).toInt() : 0,
      elo: (json['elo'] is num) ? (json['elo'] as num).toInt() : 1200,
      wins: (json['wins'] is num) ? (json['wins'] as num).toInt() : 0,
      losses: (json['losses'] is num) ? (json['losses'] as num).toInt() : 0,
      draws: (json['draws'] is num) ? (json['draws'] as num).toInt() : 0,
      gamesPlayed: (json['gamesPlayed'] is num) ? (json['gamesPlayed'] as num).toInt() : 0,
      user: AppUser.fromJson(json['user'] is Map ? Map<String, dynamic>.from(json['user']) : {}),
    );
  }
}

class DeviceSession {
  final String tokenHash;
  final String deviceName;
  final String ipAddress;
  final bool current;
  final int lastUsedAt;
  final int createdAt;

  const DeviceSession({
    required this.tokenHash,
    required this.deviceName,
    required this.ipAddress,
    required this.current,
    required this.lastUsedAt,
    required this.createdAt,
  });

  factory DeviceSession.fromJson(Map<String, dynamic> json) {
    return DeviceSession(
      tokenHash: (json['tokenHash'] ?? '').toString(),
      deviceName: (json['deviceName'] ?? 'نامشخص').toString(),
      ipAddress: (json['ipAddress'] ?? '-').toString(),
      current: json['current'] == true,
      lastUsedAt: parseTimestampMs(json['lastUsedAt']),
      createdAt: parseTimestampMs(json['createdAt']),
    );
  }
}

class LoginEventItem {
  final String tokenHash;
  final String deviceName;
  final String ipAddress;
  final int createdAt;
  final bool isCurrentDevice;
  final bool unseenForCurrent;

  const LoginEventItem({
    required this.tokenHash,
    required this.deviceName,
    required this.ipAddress,
    required this.createdAt,
    required this.isCurrentDevice,
    required this.unseenForCurrent,
  });

  factory LoginEventItem.fromJson(Map<String, dynamic> json) {
    return LoginEventItem(
      tokenHash: (json['tokenHash'] ?? '').toString(),
      deviceName: (json['deviceName'] ?? 'نامشخص').toString(),
      ipAddress: (json['ipAddress'] ?? '-').toString(),
      createdAt: parseTimestampMs(json['createdAt']),
      isCurrentDevice: json['isCurrentDevice'] == true,
      unseenForCurrent: json['unseenForCurrent'] == true,
    );
  }
}

class AdminUserItem {
  final String chatId;
  final String name;
  final String username;
  final String avatar;
  final bool verified;
  final String? adminLevel;
  final bool online;
  final String? registrationDate;
  final int sessionsCount;
  final String? deletionStatus;

  const AdminUserItem({
    required this.chatId,
    required this.name,
    required this.username,
    this.avatar = '',
    this.verified = false,
    this.adminLevel,
    this.online = false,
    this.registrationDate,
    this.sessionsCount = 0,
    this.deletionStatus,
  });

  factory AdminUserItem.fromJson(Map<String, dynamic> json) {
    return AdminUserItem(
      chatId: (json['chatId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      avatar: (json['avatar'] ?? '').toString(),
      verified: json['verified'] == true,
      adminLevel: json['adminLevel']?.toString(),
      online: json['online'] == true,
      registrationDate: json['registrationDate']?.toString(),
      sessionsCount: (json['sessionsCount'] is num) ? (json['sessionsCount'] as num).toInt() : 0,
      deletionStatus: json['deletionStatus']?.toString(),
    );
  }

  AdminUserItem copyWith({
    bool? verified,
    String? adminLevel,
    bool clearAdminLevel = false,
    String? deletionStatus,
  }) {
    return AdminUserItem(
      chatId: chatId,
      name: name,
      username: username,
      avatar: avatar,
      verified: verified ?? this.verified,
      adminLevel: clearAdminLevel ? null : (adminLevel ?? this.adminLevel),
      online: online,
      registrationDate: registrationDate,
      sessionsCount: sessionsCount,
      deletionStatus: deletionStatus ?? this.deletionStatus,
    );
  }
}

class RegisterLinkItem {
  final String id;
  final String path;
  final String expiresAt;
  final String createdAt;
  final String createdBy;
  final String createdByUsername;
  final bool mine;

  const RegisterLinkItem({
    required this.id,
    required this.path,
    required this.expiresAt,
    required this.createdAt,
    required this.createdBy,
    required this.createdByUsername,
    required this.mine,
  });

  factory RegisterLinkItem.fromJson(Map<String, dynamic> json) {
    return RegisterLinkItem(
      id: (json['id'] ?? '').toString(),
      path: (json['path'] ?? '').toString(),
      expiresAt: (json['expiresAt'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      createdBy: (json['createdBy'] ?? '').toString(),
      createdByUsername: (json['createdByUsername'] ?? '').toString(),
      mine: json['mine'] == true,
    );
  }
}
