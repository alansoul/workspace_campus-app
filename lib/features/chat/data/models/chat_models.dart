class ChatSenderModel {
  final String id;
  final String fullName;
  final String email;
  final String role;

  const ChatSenderModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
  });

  factory ChatSenderModel.fromJson(Map<String, dynamic> json) {
    final email = (json['email'] as String?) ?? '';
    final fallback = email.contains('@') ? email.split('@').first : 'Peer';
    return ChatSenderModel(
      id: (json['id'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ??
          (json['name'] as String?) ??
          fallback,
      email: email,
      role: (json['role'] as String?) ?? 'STUDENT',
    );
  }
}

class ChatChannelModel {
  final String id;
  final String name;
  final String? description;
  final bool isDirect;
  final ChatSenderModel? friend;

  const ChatChannelModel({
    required this.id,
    required this.name,
    this.description,
    this.isDirect = false,
    this.friend,
  });

  String get displayTitle {
    if (isDirect && friend != null) {
      return friend!.fullName;
    }
    return name;
  }

  factory ChatChannelModel.fromJson(
    Map<String, dynamic> json, {
    bool? forceDirect,
  }) {
    final friendJson = json['friend'];
    final friend = friendJson is Map<String, dynamic>
        ? ChatSenderModel.fromJson(friendJson)
        : null;
    final isDirect = forceDirect ?? (json['isDirect'] as bool? ?? friend != null);
    return ChatChannelModel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? friend?.fullName ?? 'general',
      description: json['description'] as String?,
      isDirect: isDirect,
      friend: friend,
    );
  }
}

class ChatMessageModel {
  final String id;
  final String channelId;
  final String senderId;
  final String content;
  final String? fileUrl;
  final String? fileType;
  final String? fileName;
  final DateTime createdAt;
  final bool isEdited;
  final bool isDeleted;
  final ChatSenderModel sender;

  const ChatMessageModel({
    required this.id,
    required this.channelId,
    required this.senderId,
    required this.content,
    this.fileUrl,
    this.fileType,
    this.fileName,
    required this.createdAt,
    this.isEdited = false,
    this.isDeleted = false,
    required this.sender,
  });

  ChatMessageModel copyWith({
    String? content,
    bool? isEdited,
    bool? isDeleted,
  }) {
    return ChatMessageModel(
      id: id,
      channelId: channelId,
      senderId: senderId,
      content: content ?? this.content,
      fileUrl: fileUrl,
      fileType: fileType,
      fileName: fileName,
      createdAt: createdAt,
      isEdited: isEdited ?? this.isEdited,
      isDeleted: isDeleted ?? this.isDeleted,
      sender: sender,
    );
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final senderMap = json['sender'] is Map<String, dynamic>
        ? json['sender'] as Map<String, dynamic>
        : <String, dynamic>{};
    final rawCreated = json['createdAt']?.toString();
    final parsedDate =
        rawCreated != null ? DateTime.tryParse(rawCreated)?.toLocal() : null;

    return ChatMessageModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      senderId: (json['senderId'] as String?) ?? (senderMap['id'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      fileUrl: json['fileUrl'] as String?,
      fileType: json['fileType'] as String?,
      fileName: json['fileName'] as String?,
      createdAt: parsedDate ?? DateTime.now(),
      isEdited: json['isEdited'] as bool? ?? false,
      isDeleted: json['isDeleted'] as bool? ?? false,
      sender: ChatSenderModel.fromJson(senderMap),
    );
  }
}

class OnlineMemberModel {
  final String userId;
  final String name;
  final String email;
  final String status;
  final String? customText;

  const OnlineMemberModel({
    required this.userId,
    required this.name,
    required this.email,
    this.status = 'ONLINE',
    this.customText,
  });

  factory OnlineMemberModel.fromJson(Map<String, dynamic> json) {
    final email = (json['email'] as String?) ?? '';
    return OnlineMemberModel(
      userId: (json['userId'] as String?) ?? '',
      name: (json['name'] as String?) ??
          (email.contains('@') ? email.split('@').first : 'Member'),
      email: email,
      status: (json['status'] as String?) ?? 'ONLINE',
      customText: json['customText'] as String?,
    );
  }
}

class ChatReplyQuote {
  final String senderName;
  final String snippet;

  const ChatReplyQuote({
    required this.senderName,
    required this.snippet,
  });
}

class ParsedChatMessageContent {
  final ChatReplyQuote? reply;
  final String body;

  const ParsedChatMessageContent({
    this.reply,
    required this.body,
  });
}

const _replyPrefix = '↩ Reply to ';

/// Encodes a WhatsApp-style quoted reply into persistent plain text.
String formatReplyPayload(
  String senderName,
  String quotedContent,
  String replyBody,
) {
  final parsedQuoted = parseReplyPayload(quotedContent);
  final cleanSender =
      senderName.replaceAll(RegExp(r'[\r\n:]+'), ' ').trim().isEmpty
          ? 'Peer'
          : senderName.replaceAll(RegExp(r'[\r\n:]+'), ' ').trim();
  final cleanSnippet = parsedQuoted.body
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final truncated = cleanSnippet.length > 90
      ? '${cleanSnippet.substring(0, 87)}...'
      : (cleanSnippet.isEmpty ? 'Attachment' : cleanSnippet);
  return '$_replyPrefix$cleanSender: "$truncated"\n${replyBody.trim()}';
}

/// Extracts quoted reply metadata when a message starts with [_replyPrefix].
ParsedChatMessageContent parseReplyPayload(String content) {
  final trimmed = content.trimLeft();
  if (!trimmed.startsWith(_replyPrefix)) {
    return ParsedChatMessageContent(body: content);
  }

  final newlineIdx = trimmed.indexOf('\n');
  if (newlineIdx == -1) {
    return ParsedChatMessageContent(body: content);
  }

  final header = trimmed.substring(_replyPrefix.length, newlineIdx);
  final rest = trimmed.substring(newlineIdx + 1);
  final colonIdx = header.indexOf(': "');
  if (colonIdx <= 0 || !header.endsWith('"')) {
    return ParsedChatMessageContent(body: content);
  }

  return ParsedChatMessageContent(
    reply: ChatReplyQuote(
      senderName: header.substring(0, colonIdx).trim(),
      snippet: header.substring(colonIdx + 3, header.length - 1),
    ),
    body: rest,
  );
}

class CirclePresenceModel {
  final String userId;
  final String status;
  final String? customText;
  final String? customEmoji;
  final int activeSocketCount;
  final DateTime? lastSeenAt;

  const CirclePresenceModel({
    required this.userId,
    this.status = 'ONLINE',
    this.customText,
    this.customEmoji,
    this.activeSocketCount = 0,
    this.lastSeenAt,
  });

  factory CirclePresenceModel.fromJson(Map<String, dynamic> json) {
    final rawSeen = json['lastSeenAt']?.toString();
    return CirclePresenceModel(
      userId: (json['userId'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'ONLINE',
      customText: json['customText'] as String?,
      customEmoji: json['customEmoji'] as String?,
      activeSocketCount: (json['activeSocketCount'] as num?)?.toInt() ?? 0,
      lastSeenAt: rawSeen != null ? DateTime.tryParse(rawSeen)?.toLocal() : null,
    );
  }
}

class CirclePreferencesModel {
  final String lastSeenVisibility;
  final String onlineStatusVisibility;
  final bool readReceiptsEnabled;
  final bool typingIndicatorsEnabled;
  final bool allowDmFromNonCampus;
  final bool aiAssistEnabled;
  final bool voiceTranscriptionEnabled;
  final bool privateNotificationPreview;

  const CirclePreferencesModel({
    this.lastSeenVisibility = 'EVERYONE',
    this.onlineStatusVisibility = 'EVERYONE',
    this.readReceiptsEnabled = true,
    this.typingIndicatorsEnabled = true,
    this.allowDmFromNonCampus = true,
    this.aiAssistEnabled = false,
    this.voiceTranscriptionEnabled = false,
    this.privateNotificationPreview = false,
  });

  factory CirclePreferencesModel.fromJson(Map<String, dynamic> json) {
    return CirclePreferencesModel(
      lastSeenVisibility: (json['lastSeenVisibility'] as String?) ?? 'EVERYONE',
      onlineStatusVisibility: (json['onlineStatusVisibility'] as String?) ?? 'EVERYONE',
      readReceiptsEnabled: json['readReceiptsEnabled'] as bool? ?? true,
      typingIndicatorsEnabled: json['typingIndicatorsEnabled'] as bool? ?? true,
      allowDmFromNonCampus: json['allowDmFromNonCampus'] as bool? ?? true,
      aiAssistEnabled: json['aiAssistEnabled'] as bool? ?? false,
      voiceTranscriptionEnabled: json['voiceTranscriptionEnabled'] as bool? ?? false,
      privateNotificationPreview: json['privateNotificationPreview'] as bool? ?? false,
    );
  }
}

class CircleDeviceModel {
  final String id;
  final String deviceKey;
  final String platform;
  final String deviceName;
  final bool isRevoked;
  final DateTime? lastActiveAt;

  const CircleDeviceModel({
    required this.id,
    required this.deviceKey,
    required this.platform,
    required this.deviceName,
    this.isRevoked = false,
    this.lastActiveAt,
  });

  factory CircleDeviceModel.fromJson(Map<String, dynamic> json) {
    final rawActive = json['lastActiveAt']?.toString();
    return CircleDeviceModel(
      id: (json['id'] as String?) ?? '',
      deviceKey: (json['deviceKey'] as String?) ?? '',
      platform: (json['platform'] as String?) ?? 'WEB',
      deviceName: (json['deviceName'] as String?) ?? 'Device',
      isRevoked: json['isRevoked'] as bool? ?? false,
      lastActiveAt: rawActive != null ? DateTime.tryParse(rawActive)?.toLocal() : null,
    );
  }
}

class BlockedUserModel {
  final String id;
  final String blockedId;
  final String? fullName;
  final String? email;
  final String? reason;

  const BlockedUserModel({
    required this.id,
    required this.blockedId,
    this.fullName,
    this.email,
    this.reason,
  });

  factory BlockedUserModel.fromJson(Map<String, dynamic> json) {
    final user = json['blockedUser'] is Map<String, dynamic>
        ? json['blockedUser'] as Map<String, dynamic>
        : null;
    return BlockedUserModel(
      id: (json['id'] as String?) ?? '',
      blockedId: (json['blockedId'] as String?) ?? '',
      fullName: user?['fullName'] as String?,
      email: user?['email'] as String?,
      reason: json['reason'] as String?,
    );
  }
}

class CircleMeModel {
  final String userId;
  final String email;
  final String username;
  final String fullName;
  final String? bio;
  final CirclePresenceModel presence;
  final CirclePreferencesModel preferences;

  const CircleMeModel({
    required this.userId,
    required this.email,
    required this.username,
    required this.fullName,
    this.bio,
    required this.presence,
    required this.preferences,
  });

  factory CircleMeModel.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : <String, dynamic>{};
    final presenceMap = json['presence'] is Map<String, dynamic>
        ? json['presence'] as Map<String, dynamic>
        : <String, dynamic>{};
    final prefsMap = json['preferences'] is Map<String, dynamic>
        ? json['preferences'] as Map<String, dynamic>
        : <String, dynamic>{};
    return CircleMeModel(
      userId: (userMap['id'] as String?) ?? '',
      email: (userMap['email'] as String?) ?? '',
      username: (userMap['username'] as String?) ?? '',
      fullName: (userMap['fullName'] as String?) ?? 'Campus Peer',
      bio: userMap['bio'] as String?,
      presence: CirclePresenceModel.fromJson(presenceMap),
      preferences: CirclePreferencesModel.fromJson(prefsMap),
    );
  }
}

class CircleSearchUserModel {
  final String id;
  final String fullName;
  final String username;
  final String email;
  final String? bio;
  final String presenceStatus;

  const CircleSearchUserModel({
    required this.id,
    required this.fullName,
    required this.username,
    required this.email,
    this.bio,
    this.presenceStatus = 'OFFLINE',
  });

  factory CircleSearchUserModel.fromJson(Map<String, dynamic> json) {
    return CircleSearchUserModel(
      id: (json['id'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? 'Campus Peer',
      username: (json['username'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      bio: json['bio'] as String?,
      presenceStatus: (json['presenceStatus'] as String?) ?? 'OFFLINE',
    );
  }
}

class CircleMessageSearchHitModel {
  final String id;
  final String channelId;
  final String channelName;
  final String senderName;
  final String content;

  const CircleMessageSearchHitModel({
    required this.id,
    required this.channelId,
    required this.channelName,
    required this.senderName,
    required this.content,
  });

  factory CircleMessageSearchHitModel.fromJson(Map<String, dynamic> json) {
    final ch = json['channel'] is Map<String, dynamic>
        ? json['channel'] as Map<String, dynamic>
        : null;
    return CircleMessageSearchHitModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      channelName: (ch?['name'] as String?) ?? 'channel',
      senderName: (json['senderName'] as String?) ?? 'Peer',
      content: (json['content'] as String?) ?? '',
    );
  }
}
