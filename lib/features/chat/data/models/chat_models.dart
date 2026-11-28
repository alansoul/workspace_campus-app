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

  const OnlineMemberModel({
    required this.userId,
    required this.name,
    required this.email,
  });

  factory OnlineMemberModel.fromJson(Map<String, dynamic> json) {
    final email = (json['email'] as String?) ?? '';
    return OnlineMemberModel(
      userId: (json['userId'] as String?) ?? '',
      name: (json['name'] as String?) ??
          (email.contains('@') ? email.split('@').first : 'Member'),
      email: email,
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
