// ============================================================================
// chat_models.dart
// Purpose: Plain-Dart data models, JSON parsers, and reply-formatting helpers
//   for the Circle chat feature (channels, DMs, messages, polls, payments,
//   events, stickers/GIFs, calls, statuses, presence, privacy, and communities).
// Role in app: Data layer under `lib/features/chat/data/models/`, consumed by
//   chat API/socket services, state providers, and shared mobile/desktop UI.
// ============================================================================

import 'dart:convert';

// ----------------------------------------------------------------------------
// Core Conversation, Channel & Sender Models
// ----------------------------------------------------------------------------

/// Represents the sender of a chat message or the peer in a direct message.
class ChatSenderModel {
  final String id;
  final String fullName;
  final String? username;
  final String? avatarUrl;
  final String role;

  /// Creates a `ChatSenderModel` with required identity and role fields.
  const ChatSenderModel({
    required this.id,
    required this.fullName,
    this.username,
    this.avatarUrl,
    required this.role,
  });

  /// Parses a sender object from JSON, falling back to `@username` or `'Peer'`
  /// when display names are omitted.
  factory ChatSenderModel.fromJson(Map<String, dynamic> json) {
    // Prefer fullName, then name, then @username, and finally a generic label.
    final username = json['username'] as String?;
    final fallback = (username != null && username.isNotEmpty)
        ? '@$username'
        : 'Peer';
    return ChatSenderModel(
      id: (json['id'] as String?) ?? '',
      fullName:
          (json['fullName'] as String?) ??
          (json['name'] as String?) ??
          fallback,
      username: username,
      avatarUrl: json['avatarUrl'] as String?,
      // Default to the standard student role if the payload omits it.
      role: (json['role'] as String?) ?? 'STUDENT',
    );
  }
}

/// Per-user preferences and folder flags for a specific channel or DM thread.
class ConversationUserStateModel {
  final bool isPinned;
  final bool isFavorite;
  final bool isArchived;
  final bool isMuted;
  final String chatTheme;

  /// Creates a `ConversationUserStateModel` with default unpinned, active settings.
  const ConversationUserStateModel({
    this.isPinned = false,
    this.isFavorite = false,
    this.isArchived = false,
    this.isMuted = false,
    this.chatTheme = 'default',
  });

  /// Returns a copy with updated pin, favorite, archive, mute, or theme values.
  ConversationUserStateModel copyWith({
    bool? isPinned,
    bool? isFavorite,
    bool? isArchived,
    bool? isMuted,
    String? chatTheme,
  }) {
    return ConversationUserStateModel(
      isPinned: isPinned ?? this.isPinned,
      isFavorite: isFavorite ?? this.isFavorite,
      isArchived: isArchived ?? this.isArchived,
      isMuted: isMuted ?? this.isMuted,
      chatTheme: chatTheme ?? this.chatTheme,
    );
  }

  /// Parses per-user conversation flags from JSON, defaulting to unflagged `'default'` theme.
  factory ConversationUserStateModel.fromJson(Map<String, dynamic> json) {
    return ConversationUserStateModel(
      isPinned: json['isPinned'] as bool? ?? false,
      isFavorite: json['isFavorite'] as bool? ?? false,
      isArchived: json['isArchived'] as bool? ?? false,
      isMuted: json['isMuted'] as bool? ?? false,
      chatTheme: (json['chatTheme'] as String?) ?? 'default',
    );
  }
}

/// Represents either a community channel (e.g., `TEXT`) or a 1:1 `DIRECT` chat.
class ChatChannelModel {
  final String id;
  final String name;
  final String? description;
  final String? topic;
  final String type;
  final bool isDirect;
  final bool isPrivate;
  final bool isLocked;
  final int slowModeSeconds;
  final String? communityId;
  final String? categoryId;
  final EffectiveChannelPermissionsModel? effectivePermissions;
  final List<ChannelRoleOverrideModel> roleOverrides;
  final int unreadCount;
  final int activeVoiceCount;
  final ConversationUserStateModel userState;
  final ChatSenderModel? friend;

  /// Creates a `ChatChannelModel` with optional permission, voice, and DM peer details.
  const ChatChannelModel({
    required this.id,
    required this.name,
    this.description,
    this.topic,
    this.type = 'TEXT',
    this.isDirect = false,
    this.isPrivate = false,
    this.isLocked = false,
    this.slowModeSeconds = 0,
    this.communityId,
    this.categoryId,
    this.effectivePermissions,
    this.roleOverrides = const [],
    this.unreadCount = 0,
    this.activeVoiceCount = 0,
    this.userState = const ConversationUserStateModel(),
    this.friend,
  });

  /// Returns a copy with refreshed unread/voice counters or per-user conversation state.
  ChatChannelModel copyWith({
    int? unreadCount,
    int? activeVoiceCount,
    ConversationUserStateModel? userState,
  }) {
    return ChatChannelModel(
      id: id,
      name: name,
      description: description,
      topic: topic,
      type: type,
      isDirect: isDirect,
      isPrivate: isPrivate,
      isLocked: isLocked,
      slowModeSeconds: slowModeSeconds,
      communityId: communityId,
      categoryId: categoryId,
      effectivePermissions: effectivePermissions,
      roleOverrides: roleOverrides,
      unreadCount: unreadCount ?? this.unreadCount,
      activeVoiceCount: activeVoiceCount ?? this.activeVoiceCount,
      userState: userState ?? this.userState,
      friend: friend,
    );
  }

  /// User-facing conversation title: the peer's full name for DMs, or `name` for channels.
  String get displayTitle {
    // Direct messages show the other person's name instead of an internal room slug.
    if (isDirect && friend != null) {
      return friend!.fullName;
    }
    return name;
  }

  /// Parses a channel or DM payload from JSON.
  ///
  /// Pass `forceDirect` when the caller already knows the context (for example,
  /// `false` for community channels) to avoid misclassifying the channel.
  factory ChatChannelModel.fromJson(
    Map<String, dynamic> json, {
    bool? forceDirect,
  }) {
    // Parse optional 1:1 peer metadata first because its presence implies a DM.
    final friendJson = json['friend'];
    final friend = friendJson is Map<String, dynamic>
        ? ChatSenderModel.fromJson(friendJson)
        : null;
    final isDirect =
        forceDirect ?? (json['isDirect'] as bool? ?? friend != null);
    final rawPerms = json['effectivePermissions'];
    final rawOverrides = json['roleOverrides'];
    return ChatChannelModel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? friend?.fullName ?? 'general',
      description: json['description'] as String?,
      topic: json['topic'] as String?,
      type: (json['type'] as String?) ?? (isDirect ? 'DIRECT' : 'TEXT'),
      isDirect: isDirect,
      isPrivate: json['isPrivate'] as bool? ?? false,
      isLocked: json['isLocked'] as bool? ?? false,
      slowModeSeconds: (json['slowModeSeconds'] as num?)?.toInt() ?? 0,
      communityId: json['communityId'] as String?,
      categoryId: json['categoryId'] as String?,
      // Only parse nested permissions and overrides when the server included them.
      effectivePermissions: rawPerms is Map<String, dynamic>
          ? EffectiveChannelPermissionsModel.fromJson(rawPerms)
          : null,
      roleOverrides: rawOverrides is List
          ? rawOverrides
                // Drop non-map entries defensively so malformed items do not crash parsing.
                .whereType<Map<String, dynamic>>()
                .map(ChannelRoleOverrideModel.fromJson)
                .toList()
          : const [],
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      activeVoiceCount: (json['activeVoiceCount'] as num?)?.toInt() ?? 0,
      userState: json['userState'] is Map<String, dynamic>
          ? ConversationUserStateModel.fromJson(
              json['userState'] as Map<String, dynamic>,
            )
          : const ConversationUserStateModel(),
      friend: friend,
    );
  }
}

// ----------------------------------------------------------------------------
// Reactions, Replies, Polls, GIFs, Stickers, Payments & Events
// ----------------------------------------------------------------------------

/// Aggregated emoji reaction chip rendered beneath a chat message.
class ReactionSummaryModel {
  final String emoji;
  final int count;
  final bool reactedByMe;

  /// Creates a `ReactionSummaryModel` for a single emoji count.
  const ReactionSummaryModel({
    required this.emoji,
    required this.count,
    this.reactedByMe = false,
  });

  /// Parses a reaction summary from JSON, defaulting to `'👍'` with count `1`.
  factory ReactionSummaryModel.fromJson(Map<String, dynamic> json) {
    return ReactionSummaryModel(
      emoji: (json['emoji'] as String?) ?? '👍',
      count: (json['count'] as num?)?.toInt() ?? 1,
      reactedByMe: json['reactedByMe'] as bool? ?? false,
    );
  }
}

/// Server-hydrated preview of the parent message referenced by a reply.
class HydratedReplyToModel {
  final String id;
  final String senderName;
  final String content;
  final String? fileName;
  final bool isDeleted;

  /// Creates a `HydratedReplyToModel` snapshot for an inline reply preview bar.
  const HydratedReplyToModel({
    required this.id,
    required this.senderName,
    required this.content,
    this.fileName,
    this.isDeleted = false,
  });

  /// Parses a hydrated reply snippet from JSON, defaulting sender name to `'Peer'`.
  factory HydratedReplyToModel.fromJson(Map<String, dynamic> json) {
    return HydratedReplyToModel(
      id: (json['id'] as String?) ?? '',
      senderName: (json['senderName'] as String?) ?? 'Peer',
      content: (json['content'] as String?) ?? '',
      fileName: json['fileName'] as String?,
      isDeleted: json['isDeleted'] as bool? ?? false,
    );
  }
}

/// Single selectable choice inside an in-chat `ChatPollModel`.
class ChatPollOptionModel {
  final String id;
  final String text;
  final int position;
  final int voteCount;
  final bool votedByMe;

  /// Creates a `ChatPollOptionModel` with its display order and vote tally.
  const ChatPollOptionModel({
    required this.id,
    required this.text,
    required this.position,
    required this.voteCount,
    required this.votedByMe,
  });

  /// Parses a poll option from JSON, safely coercing numeric counts to integers.
  factory ChatPollOptionModel.fromJson(Map<String, dynamic> json) {
    return ChatPollOptionModel(
      id: (json['id'] as String?) ?? '',
      text: (json['text'] as String?) ?? '',
      position: (json['position'] as num?)?.toInt() ?? 0,
      voteCount: (json['voteCount'] as num?)?.toInt() ?? 0,
      votedByMe: json['votedByMe'] as bool? ?? false,
    );
  }
}

/// Interactive poll embedded within a chat message.
class ChatPollModel {
  final String id;
  final String channelId;
  final String messageId;
  final String createdById;
  final String question;
  final bool allowMultiple;
  final bool isClosed;
  final int totalVotes;
  final List<ChatPollOptionModel> options;

  /// Creates a `ChatPollModel` with question, voting rules, and options list.
  const ChatPollModel({
    required this.id,
    required this.channelId,
    required this.messageId,
    required this.createdById,
    required this.question,
    this.allowMultiple = false,
    this.isClosed = false,
    this.totalVotes = 0,
    this.options = const [],
  });

  /// Parses a poll card from JSON, ignoring malformed entries in `options`.
  factory ChatPollModel.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    return ChatPollModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      messageId: (json['messageId'] as String?) ?? '',
      createdById: (json['createdById'] as String?) ?? '',
      question: (json['question'] as String?) ?? '',
      allowMultiple: json['allowMultiple'] as bool? ?? false,
      isClosed: json['isClosed'] as bool? ?? false,
      totalVotes: (json['totalVotes'] as num?)?.toInt() ?? 0,
      options: rawOptions is List
          ? rawOptions
                .whereType<Map<String, dynamic>>()
                .map(ChatPollOptionModel.fromJson)
                .toList()
          : const [],
    );
  }
}

/// Animated GIF item surfaced by the chat GIF search/picker.
class CircleGifModel {
  final String id;
  final String title;
  final String url;
  final String previewUrl;
  final int width;
  final int height;
  final List<String> tags;

  /// Creates a `CircleGifModel` with full and preview URLs plus dimensions.
  const CircleGifModel({
    required this.id,
    required this.title,
    required this.url,
    required this.previewUrl,
    this.width = 240,
    this.height = 180,
    this.tags = const [],
  });

  /// Parses a GIF result from JSON, falling back `previewUrl` to `url` if absent.
  factory CircleGifModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    return CircleGifModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'GIF',
      url: (json['url'] as String?) ?? '',
      previewUrl:
          (json['previewUrl'] as String?) ?? (json['url'] as String?) ?? '',
      width: (json['width'] as num?)?.toInt() ?? 240,
      height: (json['height'] as num?)?.toInt() ?? 180,
      tags: rawTags is List
          ? rawTags.map((e) => e.toString()).toList()
          : const [],
    );
  }
}

/// Built-in emoji sticker belonging to a campus sticker pack.
class BuiltinStickerModel {
  final String id;
  final String packId;
  final String packName;
  final String label;
  final String emoji;
  final String bgColor;
  final String accentColor;

  /// Creates a `BuiltinStickerModel` with theme colors for sticker rendering.
  const BuiltinStickerModel({
    required this.id,
    required this.packId,
    required this.packName,
    required this.label,
    required this.emoji,
    this.bgColor = '#ECF9F1',
    this.accentColor = '#008069',
  });

  /// Parses a built-in sticker definition from JSON with default green palette.
  factory BuiltinStickerModel.fromJson(Map<String, dynamic> json) {
    return BuiltinStickerModel(
      id: (json['id'] as String?) ?? '',
      packId: (json['packId'] as String?) ?? 'campus',
      packName: (json['packName'] as String?) ?? 'Campus Vibes',
      label: (json['label'] as String?) ?? '',
      emoji: (json['emoji'] as String?) ?? '✨',
      bgColor: (json['bgColor'] as String?) ?? '#ECF9F1',
      accentColor: (json['accentColor'] as String?) ?? '#008069',
    );
  }
}

/// User-uploaded custom image sticker saved in a personal sticker pack.
class CustomStickerModel {
  final String id;
  final String ownerId;
  final String packName;
  final String label;
  final String? emoji;
  final String imageUrl;
  final DateTime createdAt;

  /// Creates a `CustomStickerModel` referencing the uploaded sticker image URL.
  const CustomStickerModel({
    required this.id,
    required this.ownerId,
    required this.packName,
    required this.label,
    this.emoji,
    required this.imageUrl,
    required this.createdAt,
  });

  /// Parses a custom sticker from JSON, converting `createdAt` to local time.
  factory CustomStickerModel.fromJson(Map<String, dynamic> json) {
    // Fall back to current time if createdAt is missing or fails ISO-8601 parsing.
    final rawCreated = json['createdAt']?.toString();
    return CustomStickerModel(
      id: (json['id'] as String?) ?? '',
      ownerId: (json['ownerId'] as String?) ?? '',
      packName: (json['packName'] as String?) ?? 'My Stickers',
      label: (json['label'] as String?) ?? 'Sticker',
      emoji: json['emoji'] as String?,
      imageUrl: (json['imageUrl'] as String?) ?? '',
      createdAt: rawCreated != null
          ? (DateTime.tryParse(rawCreated)?.toLocal() ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Named collection of `BuiltinStickerModel` items.
class BuiltinStickerPackModel {
  final String id;
  final String name;
  final List<BuiltinStickerModel> stickers;

  /// Creates a `BuiltinStickerPackModel` grouping built-in stickers by pack.
  const BuiltinStickerPackModel({
    required this.id,
    required this.name,
    required this.stickers,
  });

  /// Parses a built-in sticker pack and its `stickers` array from JSON.
  factory BuiltinStickerPackModel.fromJson(Map<String, dynamic> json) {
    final raw = json['stickers'];
    return BuiltinStickerPackModel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Campus Vibes',
      stickers: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(BuiltinStickerModel.fromJson)
                .toList()
          : const [],
    );
  }
}

/// Combined stickers API response containing built-in packs and custom stickers.
class CircleStickersResponseModel {
  final List<BuiltinStickerPackModel> builtinPacks;
  final List<CustomStickerModel> customStickers;

  /// Creates a `CircleStickersResponseModel` with optional empty defaults.
  const CircleStickersResponseModel({
    this.builtinPacks = const [],
    this.customStickers = const [],
  });

  /// Parses both `builtinPacks` and `customStickers` lists from JSON.
  factory CircleStickersResponseModel.fromJson(Map<String, dynamic> json) {
    final rawPacks = json['builtinPacks'];
    final rawCustom = json['customStickers'];
    return CircleStickersResponseModel(
      builtinPacks: rawPacks is List
          ? rawPacks
                .whereType<Map<String, dynamic>>()
                .map(BuiltinStickerPackModel.fromJson)
                .toList()
          : const [],
      customStickers: rawCustom is List
          ? rawCustom
                .whereType<Map<String, dynamic>>()
                .map(CustomStickerModel.fromJson)
                .toList()
          : const [],
    );
  }
}

/// In-chat UPI or escrow payment request card attached to a message.
class ChatPaymentRequestModel {
  final String id;
  final String channelId;
  final String messageId;
  final String requesterId;
  final String upiId;
  final String payeeName;
  final int amountPaise;
  final String amountRupees;
  final String currency;
  final String? note;
  final String? escrowContractId;
  final String status;
  final String? utrNumber;
  final String? verifiedMethod;
  final String? gatewayOrderId;
  final String upiUri;

  /// Creates a `ChatPaymentRequestModel` storing amount in paise and formatted rupees.
  const ChatPaymentRequestModel({
    required this.id,
    required this.channelId,
    required this.messageId,
    required this.requesterId,
    required this.upiId,
    required this.payeeName,
    required this.amountPaise,
    required this.amountRupees,
    this.currency = 'INR',
    this.note,
    this.escrowContractId,
    this.status = 'PENDING',
    this.utrNumber,
    this.verifiedMethod,
    this.gatewayOrderId,
    required this.upiUri,
  });

  /// Parses a payment request from JSON, deriving `amountRupees` from `amountPaise`
  /// when no preformatted rupee string is provided.
  factory ChatPaymentRequestModel.fromJson(Map<String, dynamic> json) {
    // Store integer paise to avoid floating-point drift, then format rupee display string.
    final paise = (json['amountPaise'] as num?)?.toInt() ?? 0;
    return ChatPaymentRequestModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      messageId: (json['messageId'] as String?) ?? '',
      requesterId: (json['requesterId'] as String?) ?? '',
      upiId: (json['upiId'] as String?) ?? '',
      payeeName: (json['payeeName'] as String?) ?? 'Peer',
      amountPaise: paise,
      amountRupees:
          (json['amountRupees'] as String?) ?? (paise / 100).toStringAsFixed(2),
      currency: (json['currency'] as String?) ?? 'INR',
      note: json['note'] as String?,
      escrowContractId: json['escrowContractId'] as String?,
      status: (json['status'] as String?) ?? 'PENDING',
      utrNumber: json['utrNumber'] as String?,
      verifiedMethod: json['verifiedMethod'] as String?,
      gatewayOrderId: json['gatewayOrderId'] as String?,
      upiUri: (json['upiUri'] as String?) ?? '',
    );
  }
}

/// Interactive RSVP event card embedded inside a chat message.
class ChatEventCardModel {
  final String id;
  final String channelId;
  final String messageId;
  final String creatorId;
  final String title;
  final String? description;
  final String? location;
  final DateTime startsAt;
  final int goingCount;
  final int maybeCount;
  final int declinedCount;
  final String? myResponse;

  /// Creates a `ChatEventCardModel` with schedule, location, and RSVP counts.
  const ChatEventCardModel({
    required this.id,
    required this.channelId,
    required this.messageId,
    required this.creatorId,
    required this.title,
    this.description,
    this.location,
    required this.startsAt,
    this.goingCount = 0,
    this.maybeCount = 0,
    this.declinedCount = 0,
    this.myResponse,
  });

  /// Parses an event card from JSON, converting `startsAt` to local `DateTime`.
  factory ChatEventCardModel.fromJson(Map<String, dynamic> json) {
    // Convert UTC timestamp from API to local device time, falling back to now.
    final rawStarts = json['startsAt']?.toString();
    return ChatEventCardModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      messageId: (json['messageId'] as String?) ?? '',
      creatorId: (json['creatorId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Campus Event',
      description: json['description'] as String?,
      location: json['location'] as String?,
      startsAt:
          (rawStarts != null ? DateTime.tryParse(rawStarts)?.toLocal() : null) ??
          DateTime.now(),
      goingCount: (json['goingCount'] as num?)?.toInt() ?? 0,
      maybeCount: (json['maybeCount'] as num?)?.toInt() ?? 0,
      declinedCount: (json['declinedCount'] as num?)?.toInt() ?? 0,
      myResponse: json['myResponse'] as String?,
    );
  }
}

/// Core message model supporting text, files, replies, polls, payments, and events.
class ChatMessageModel {
  final String id;
  final String channelId;
  final String senderId;
  final String content;
  final String messageType;
  final Map<String, dynamic>? metadata;
  final ChatPollModel? poll;
  final ChatPaymentRequestModel? paymentRequest;
  final ChatEventCardModel? eventCard;
  final String? clientMessageId;
  final String? replyToId;
  final HydratedReplyToModel? replyTo;
  final String? threadId;
  final String? forwardedFromId;
  final String? fileUrl;
  final String? fileType;
  final String? fileName;
  final DateTime createdAt;
  final bool isEdited;
  final bool isDeleted;
  final bool isPinned;
  final bool isSaved;
  final int readByCount;
  final List<ReactionSummaryModel> reactionsSummary;
  final ChatSenderModel sender;

  /// Creates a `ChatMessageModel` with content, attachment, reaction, and sender metadata.
  const ChatMessageModel({
    required this.id,
    required this.channelId,
    required this.senderId,
    required this.content,
    this.messageType = 'TEXT',
    this.metadata,
    this.poll,
    this.paymentRequest,
    this.eventCard,
    this.clientMessageId,
    this.replyToId,
    this.replyTo,
    this.threadId,
    this.forwardedFromId,
    this.fileUrl,
    this.fileType,
    this.fileName,
    required this.createdAt,
    this.isEdited = false,
    this.isDeleted = false,
    this.isPinned = false,
    this.isSaved = false,
    this.readByCount = 0,
    this.reactionsSummary = const [],
    required this.sender,
  });

  /// Returns a copy with updated message content, rich cards, flags, or reactions
  /// while keeping immutable routing and attachment fields unchanged.
  ChatMessageModel copyWith({
    String? content,
    String? messageType,
    Map<String, dynamic>? metadata,
    ChatPollModel? poll,
    ChatPaymentRequestModel? paymentRequest,
    ChatEventCardModel? eventCard,
    bool? isEdited,
    bool? isDeleted,
    bool? isPinned,
    bool? isSaved,
    int? readByCount,
    List<ReactionSummaryModel>? reactionsSummary,
  }) {
    return ChatMessageModel(
      id: id,
      channelId: channelId,
      senderId: senderId,
      content: content ?? this.content,
      messageType: messageType ?? this.messageType,
      metadata: metadata ?? this.metadata,
      poll: poll ?? this.poll,
      paymentRequest: paymentRequest ?? this.paymentRequest,
      eventCard: eventCard ?? this.eventCard,
      clientMessageId: clientMessageId,
      replyToId: replyToId,
      replyTo: replyTo,
      threadId: threadId,
      forwardedFromId: forwardedFromId,
      fileUrl: fileUrl,
      fileType: fileType,
      fileName: fileName,
      createdAt: createdAt,
      isEdited: isEdited ?? this.isEdited,
      isDeleted: isDeleted ?? this.isDeleted,
      isPinned: isPinned ?? this.isPinned,
      isSaved: isSaved ?? this.isSaved,
      readByCount: readByCount ?? this.readByCount,
      reactionsSummary: reactionsSummary ?? this.reactionsSummary,
      sender: sender,
    );
  }

  /// Parses a message from REST or real-time socket JSON payloads.
  ///
  /// Handles both nested `sender` objects and flat `senderId`/`senderName`
  /// fields emitted by lightweight endpoints or socket events.
  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    // Normalize sender info: prefer nested `sender` map, backfilling avatarUrl if needed.
    final rawSender = json['sender'];
    final senderMap = rawSender is Map<String, dynamic>
        ? <String, dynamic>{
            ...rawSender,
            if (rawSender['avatarUrl'] == null && json['senderAvatarUrl'] != null)
              'avatarUrl': json['senderAvatarUrl'],
          }
        : <String, dynamic>{
            'id': json['senderId'] ?? '',
            'fullName': json['senderName'] ?? 'Peer',
            if (json['senderAvatarUrl'] != null)
              'avatarUrl': json['senderAvatarUrl'],
          };
    // Parse ISO timestamp into local device time, falling back to now on failure.
    final rawCreated = json['createdAt']?.toString();
    final parsedDate = rawCreated != null
        ? DateTime.tryParse(rawCreated)?.toLocal()
        : null;
    final replyJson = json['replyTo'];
    final rawReactions = json['reactionsSummary'];
    final rawMeta = json['metadata'];
    final rawPoll = json['poll'];
    final rawPayment = json['paymentRequest'];
    final rawEvent = json['eventCard'];

    return ChatMessageModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      // Fall back to normalized senderMap['id'] if top-level senderId is omitted.
      senderId:
          (json['senderId'] as String?) ?? (senderMap['id'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      messageType: (json['messageType'] as String?) ?? 'TEXT',
      metadata: rawMeta is Map<String, dynamic> ? rawMeta : null,
      // Parse optional interactive cards embedded in specialized message types.
      poll: rawPoll is Map<String, dynamic>
          ? ChatPollModel.fromJson(rawPoll)
          : null,
      paymentRequest: rawPayment is Map<String, dynamic>
          ? ChatPaymentRequestModel.fromJson(rawPayment)
          : null,
      eventCard: rawEvent is Map<String, dynamic>
          ? ChatEventCardModel.fromJson(rawEvent)
          : null,
      // Used to reconcile optimistic local messages with server-confirmed echoes.
      clientMessageId: json['clientMessageId'] as String?,
      replyToId: json['replyToId'] as String?,
      replyTo: replyJson is Map<String, dynamic>
          ? HydratedReplyToModel.fromJson(replyJson)
          : null,
      threadId: json['threadId'] as String?,
      forwardedFromId: json['forwardedFromId'] as String?,
      fileUrl: json['fileUrl'] as String?,
      fileType: json['fileType'] as String?,
      fileName: json['fileName'] as String?,
      createdAt: parsedDate ?? DateTime.now(),
      isEdited: json['isEdited'] as bool? ?? false,
      isDeleted: json['isDeleted'] as bool? ?? false,
      isPinned: json['isPinned'] as bool? ?? false,
      isSaved: json['isSaved'] as bool? ?? false,
      readByCount: (json['readByCount'] as num?)?.toInt() ?? 0,
      reactionsSummary: rawReactions is List
          ? rawReactions
                // Ignore malformed entries so one bad reaction does not break the message.
                .whereType<Map<String, dynamic>>()
                .map(ReactionSummaryModel.fromJson)
                .toList()
          : const [],
      sender: ChatSenderModel.fromJson(senderMap),
    );
  }
}

/// Bookmarked message record linking a `ChatMessageModel` with an optional user note.
class SavedMessageRecordModel {
  final String id;
  final String channelId;
  final String? note;
  final DateTime savedAt;
  final ChatMessageModel message;

  /// Creates a `SavedMessageRecordModel` for a user's saved-messages list.
  const SavedMessageRecordModel({
    required this.id,
    required this.channelId,
    this.note,
    required this.savedAt,
    required this.message,
  });

  /// Parses a saved message wrapper from JSON, defaulting missing `message` to empty map.
  factory SavedMessageRecordModel.fromJson(Map<String, dynamic> json) {
    final msgMap = json['message'] is Map<String, dynamic>
        ? json['message'] as Map<String, dynamic>
        : <String, dynamic>{};
    final rawDate = json['savedAt']?.toString();
    return SavedMessageRecordModel(
      id: (json['id'] as String?) ?? '',
      // Fall back to the nested message's channelId if omitted on the bookmark record.
      channelId:
          (json['channelId'] as String?) ??
          (msgMap['channelId'] as String?) ??
          '',
      note: json['note'] as String?,
      savedAt: rawDate != null
          ? (DateTime.tryParse(rawDate)?.toLocal() ?? DateTime.now())
          : DateTime.now(),
      message: ChatMessageModel.fromJson(msgMap),
    );
  }
}

/// Ephemeral indicator for a peer currently typing in a channel.
class TypingUserModel {
  final String userId;
  final String name;

  /// Creates a `TypingUserModel` from a user ID and display name.
  const TypingUserModel({required this.userId, required this.name});
}

// ----------------------------------------------------------------------------
// Voice & Video Calling Models
// ----------------------------------------------------------------------------

/// Bandwidth/quality presets available for Circle voice and video calls
/// (`auto`, `highHd`, `balanced`, `lowBandwidth`, `audioOnly`).
enum CallNetworkProfile { auto, highHd, balanced, lowBandwidth, audioOnly }

/// Helper getters and API mapping for `CallNetworkProfile`.
extension CallNetworkProfileX on CallNetworkProfile {
  /// Converts this profile to the uppercase enum string expected by the backend API.
  String get apiValue {
    switch (this) {
      case CallNetworkProfile.highHd:
        return 'HIGH_HD';
      case CallNetworkProfile.balanced:
        return 'BALANCED';
      case CallNetworkProfile.lowBandwidth:
        return 'LOW_BANDWIDTH';
      case CallNetworkProfile.audioOnly:
        return 'AUDIO_ONLY';
      case CallNetworkProfile.auto:
        return 'AUTO';
    }
  }

  /// Full descriptive label shown in call quality selector sheets.
  String get label {
    switch (this) {
      case CallNetworkProfile.highHd:
        return 'High HD (1080p / 30fps)';
      case CallNetworkProfile.balanced:
        return 'Balanced (720p / 24fps)';
      case CallNetworkProfile.lowBandwidth:
        return 'Low Bandwidth Safe (240p / 15fps)';
      case CallNetworkProfile.audioOnly:
        return 'Audio Priority (Data Saver)';
      case CallNetworkProfile.auto:
        return 'Auto Adaptive (Recommended)';
    }
  }

  /// Compact badge text shown inside active call HUD controls.
  String get shortLabel {
    switch (this) {
      case CallNetworkProfile.highHd:
        return '1080p HD';
      case CallNetworkProfile.balanced:
        return '720p';
      case CallNetworkProfile.lowBandwidth:
        return '240p Safe';
      case CallNetworkProfile.audioOnly:
        return 'Audio Only';
      case CallNetworkProfile.auto:
        return 'Auto';
    }
  }

  /// Parses a backend string (case-insensitive) into a `CallNetworkProfile`,
  /// falling back to `CallNetworkProfile.auto` for unrecognized values.
  static CallNetworkProfile fromApi(String? raw) {
    switch ((raw ?? '').toUpperCase()) {
      case 'HIGH_HD':
        return CallNetworkProfile.highHd;
      case 'BALANCED':
        return CallNetworkProfile.balanced;
      case 'LOW_BANDWIDTH':
        return CallNetworkProfile.lowBandwidth;
      case 'AUDIO_ONLY':
        return CallNetworkProfile.audioOnly;
      default:
        return CallNetworkProfile.auto;
    }
  }
}

/// Summary of a single device endpoint currently connected to an active call.
class CallParticipantSummaryModel {
  final String deviceKey;
  final String platform;
  final String networkProfile;
  final bool isOnHold;

  /// Creates a `CallParticipantSummaryModel` describing a participant's device state.
  const CallParticipantSummaryModel({
    required this.deviceKey,
    required this.platform,
    this.networkProfile = 'AUTO',
    this.isOnHold = false,
  });

  /// Parses a call participant device entry from JSON with safe web/auto defaults.
  factory CallParticipantSummaryModel.fromJson(Map<String, dynamic> json) {
    return CallParticipantSummaryModel(
      deviceKey: (json['deviceKey'] as String?) ?? 'primary',
      platform: (json['platform'] as String?) ?? 'WEB',
      networkProfile: (json['networkProfile'] as String?) ?? 'AUTO',
      isOnHold: json['isOnHold'] as bool? ?? false,
    );
  }
}

/// Server-side metadata for an ongoing voice or video call in a channel.
class ActiveCallSessionModel {
  final String id;
  final String channelId;
  final String roomName;
  final String mode;
  final String status;
  final bool isVideo;
  final String qualityMode;
  final String channelName;
  final bool isDirect;
  final int activeParticipantCount;
  final List<CallParticipantSummaryModel> joinedDevices;

  /// Creates an `ActiveCallSessionModel` tracking room status and joined devices.
  const ActiveCallSessionModel({
    required this.id,
    required this.channelId,
    required this.roomName,
    this.mode = 'GROUP_CALL',
    this.status = 'ACTIVE',
    this.isVideo = true,
    this.qualityMode = 'AUTO',
    this.channelName = 'room',
    this.isDirect = false,
    this.activeParticipantCount = 1,
    this.joinedDevices = const [],
  });

  /// Parses an active call session from JSON, ignoring malformed `joinedDevices` items.
  factory ActiveCallSessionModel.fromJson(Map<String, dynamic> json) {
    // Extract connected device list defensively in case the payload omits it.
    final rawDevices = json['joinedDevices'];
    return ActiveCallSessionModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      roomName: (json['roomName'] as String?) ?? 'campus-room',
      mode: (json['mode'] as String?) ?? 'GROUP_CALL',
      status: (json['status'] as String?) ?? 'ACTIVE',
      isVideo: json['isVideo'] as bool? ?? true,
      qualityMode: (json['qualityMode'] as String?) ?? 'AUTO',
      channelName: (json['channelName'] as String?) ?? 'room',
      isDirect: json['isDirect'] as bool? ?? false,
      activeParticipantCount:
          (json['activeParticipantCount'] as num?)?.toInt() ?? 1,
      joinedDevices: rawDevices is List
          ? rawDevices
                .whereType<Map<String, dynamic>>()
                .map(CallParticipantSummaryModel.fromJson)
                .toList()
          : const [],
    );
  }
}

/// Client-side state for a call the current user has joined or placed on hold.
class ActiveLocalCallEntry {
  final String sessionId;
  final String channelId;
  final String roomName;
  final String title;
  final String mode;
  final bool isVideo;
  final CallNetworkProfile networkProfile;
  final bool isOnHold;
  final bool isDirect;
  final String? token;
  final String? serverUrl;
  final String? identity;

  /// Creates an `ActiveLocalCallEntry` holding local call state and optional RTC credentials.
  const ActiveLocalCallEntry({
    required this.sessionId,
    required this.channelId,
    required this.roomName,
    required this.title,
    this.mode = 'GROUP_CALL',
    this.isVideo = true,
    this.networkProfile = CallNetworkProfile.auto,
    this.isOnHold = false,
    this.isDirect = false,
    this.token,
    this.serverUrl,
    this.identity,
  });

  /// Returns a copy with updated session, media, quality, hold, or RTC connection fields.
  ActiveLocalCallEntry copyWith({
    String? sessionId,
    String? roomName,
    bool? isVideo,
    CallNetworkProfile? networkProfile,
    bool? isOnHold,
    String? token,
    String? serverUrl,
    String? identity,
  }) {
    return ActiveLocalCallEntry(
      sessionId: sessionId ?? this.sessionId,
      channelId: channelId,
      roomName: roomName ?? this.roomName,
      title: title,
      mode: mode,
      isVideo: isVideo ?? this.isVideo,
      networkProfile: networkProfile ?? this.networkProfile,
      isOnHold: isOnHold ?? this.isOnHold,
      isDirect: isDirect,
      token: token ?? this.token,
      serverUrl: serverUrl ?? this.serverUrl,
      identity: identity ?? this.identity,
    );
  }
}

/// Real-time incoming call ring payload sent to notify a callee.
class IncomingCallInviteModel {
  final String channelId;
  final String? sessionId;
  final String roomName;
  final String callerId;
  final String callerName;
  final bool isVideo;
  final String mode;

  /// Creates an `IncomingCallInviteModel` for rendering an incoming call prompt.
  const IncomingCallInviteModel({
    required this.channelId,
    this.sessionId,
    required this.roomName,
    required this.callerId,
    required this.callerName,
    this.isVideo = true,
    this.mode = 'GROUP_CALL',
  });

  /// Parses an incoming call invite from socket or push JSON payload.
  factory IncomingCallInviteModel.fromJson(Map<String, dynamic> json) {
    return IncomingCallInviteModel(
      channelId: (json['channelId'] as String?) ?? '',
      sessionId: json['sessionId'] as String?,
      roomName: (json['roomName'] as String?) ?? 'campus-room',
      callerId: (json['callerId'] as String?) ?? '',
      callerName: (json['callerName'] as String?) ?? 'Campus Peer',
      isVideo: json['isVideo'] as bool? ?? true,
      mode: (json['mode'] as String?) ?? 'GROUP_CALL',
    );
  }
}

/// Presence entry for an online user displayed in channel or DM member lists.
class OnlineMemberModel {
  final String userId;
  final String name;
  final String? username;
  final String status;
  final String? customText;

  /// Creates an `OnlineMemberModel` with status and optional custom status text.
  const OnlineMemberModel({
    required this.userId,
    required this.name,
    this.username,
    this.status = 'ONLINE',
    this.customText,
  });

  /// Parses an online member from JSON, falling back to `@username` or `'Member'`.
  factory OnlineMemberModel.fromJson(Map<String, dynamic> json) {
    // Use @username before generic 'Member' if explicit display name is missing.
    final username = json['username'] as String?;
    return OnlineMemberModel(
      userId: (json['userId'] as String?) ?? '',
      name:
          (json['name'] as String?) ??
          ((username != null && username.isNotEmpty) ? '@$username' : 'Member'),
      username: username,
      status: (json['status'] as String?) ?? 'ONLINE',
      customText: json['customText'] as String?,
    );
  }
}

// ----------------------------------------------------------------------------
// Plain-Text Reply Quote Serialization Helpers
// ----------------------------------------------------------------------------

/// Extracted sender and snippet parsed from a plain-text quoted reply header.
class ChatReplyQuote {
  final String senderName;
  final String snippet;

  /// Creates a `ChatReplyQuote` with the quoted author's name and preview snippet.
  const ChatReplyQuote({required this.senderName, required this.snippet});
}

/// Result of splitting a message into an optional `ChatReplyQuote` and main `body`.
class ParsedChatMessageContent {
  final ChatReplyQuote? reply;
  final String body;

  /// Creates a `ParsedChatMessageContent` containing the parsed reply and body text.
  const ParsedChatMessageContent({this.reply, required this.body});
}

// Prefix sentinel identifying messages that begin with a serialized reply quote.
const _replyPrefix = '↩ Reply to ';

/// Encodes a WhatsApp-style quoted reply into persistent plain text.
String formatReplyPayload(
  String senderName,
  String quotedContent,
  String replyBody,
) {
  // Unwrap any existing quote header so replying to a reply does not nest headers.
  final parsedQuoted = parseReplyPayload(quotedContent);
  // Strip line breaks and colons from senderName so the header delimiter stays unambiguous.
  final cleanSender =
      senderName.replaceAll(RegExp(r'[\r\n:]+'), ' ').trim().isEmpty
      ? 'Peer'
      : senderName.replaceAll(RegExp(r'[\r\n:]+'), ' ').trim();
  // Collapse whitespace and cap snippet length at 90 characters (or 'Attachment' if empty).
  final cleanSnippet = parsedQuoted.body.replaceAll(RegExp(r'\s+'), ' ').trim();
  final truncated = cleanSnippet.length > 90
      ? '${cleanSnippet.substring(0, 87)}...'
      : (cleanSnippet.isEmpty ? 'Attachment' : cleanSnippet);
  return '$_replyPrefix$cleanSender: "$truncated"\n${replyBody.trim()}';
}

/// Extracts quoted reply metadata when a message starts with [_replyPrefix].
ParsedChatMessageContent parseReplyPayload(String content) {
  // Return raw content as-is if it does not begin with the reply prefix.
  final trimmed = content.trimLeft();
  if (!trimmed.startsWith(_replyPrefix)) {
    return ParsedChatMessageContent(body: content);
  }

  // A valid encoded reply must have a header line followed by a newline and body.
  final newlineIdx = trimmed.indexOf('\n');
  if (newlineIdx == -1) {
    return ParsedChatMessageContent(body: content);
  }

  final header = trimmed.substring(_replyPrefix.length, newlineIdx);
  final rest = trimmed.substring(newlineIdx + 1);
  // Require the `: "..."` delimiter format; otherwise treat as normal message text.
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

// ----------------------------------------------------------------------------
// Presence, Preferences, Linked Devices & Safety Models
// ----------------------------------------------------------------------------

/// Real-time availability status and custom status badge for a Circle user.
class CirclePresenceModel {
  final String userId;
  final String status;
  final String? customText;
  final String? customEmoji;
  final int activeSocketCount;
  final DateTime? lastSeenAt;

  /// Creates a `CirclePresenceModel` with defaults suitable for an active session.
  const CirclePresenceModel({
    required this.userId,
    this.status = 'ONLINE',
    this.customText,
    this.customEmoji,
    this.activeSocketCount = 0,
    this.lastSeenAt,
  });

  /// Parses a presence record from JSON, converting `lastSeenAt` to local time.
  factory CirclePresenceModel.fromJson(Map<String, dynamic> json) {
    // Keep lastSeenAt null when absent (e.g., hidden by privacy settings or currently online).
    final rawSeen = json['lastSeenAt']?.toString();
    return CirclePresenceModel(
      userId: (json['userId'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'ONLINE',
      customText: json['customText'] as String?,
      customEmoji: json['customEmoji'] as String?,
      activeSocketCount: (json['activeSocketCount'] as num?)?.toInt() ?? 0,
      lastSeenAt: rawSeen != null
          ? DateTime.tryParse(rawSeen)?.toLocal()
          : null,
    );
  }
}

/// User privacy, AI-assist, voice-transcription, and quiet-hours settings.
class CirclePreferencesModel {
  final String lastSeenVisibility;
  final String onlineStatusVisibility;
  final bool readReceiptsEnabled;
  final bool typingIndicatorsEnabled;
  final bool allowDmFromNonCampus;
  final bool aiAssistEnabled;
  final bool voiceTranscriptionEnabled;
  final bool privateNotificationPreview;
  final String? quietHoursStart;
  final String? quietHoursEnd;

  /// Creates a `CirclePreferencesModel` with permissive privacy defaults.
  const CirclePreferencesModel({
    this.lastSeenVisibility = 'EVERYONE',
    this.onlineStatusVisibility = 'EVERYONE',
    this.readReceiptsEnabled = true,
    this.typingIndicatorsEnabled = true,
    this.allowDmFromNonCampus = true,
    this.aiAssistEnabled = false,
    this.voiceTranscriptionEnabled = false,
    this.privateNotificationPreview = false,
    this.quietHoursStart,
    this.quietHoursEnd,
  });

  /// Parses user chat preferences from JSON, coercing quiet-hour values safely.
  factory CirclePreferencesModel.fromJson(Map<String, dynamic> json) {
    return CirclePreferencesModel(
      lastSeenVisibility: (json['lastSeenVisibility'] as String?) ?? 'EVERYONE',
      onlineStatusVisibility:
          (json['onlineStatusVisibility'] as String?) ?? 'EVERYONE',
      readReceiptsEnabled: json['readReceiptsEnabled'] as bool? ?? true,
      typingIndicatorsEnabled: json['typingIndicatorsEnabled'] as bool? ?? true,
      allowDmFromNonCampus: json['allowDmFromNonCampus'] as bool? ?? true,
      aiAssistEnabled: json['aiAssistEnabled'] as bool? ?? false,
      voiceTranscriptionEnabled:
          json['voiceTranscriptionEnabled'] as bool? ?? false,
      privateNotificationPreview:
          json['privateNotificationPreview'] as bool? ?? false,
      // Use toString() so either formatted strings or numeric HHMM values parse cleanly.
      quietHoursStart: json['quietHoursStart']?.toString(),
      quietHoursEnd: json['quietHoursEnd']?.toString(),
    );
  }
}

/// Linked client device session registered under the current user's Circle account.
class CircleDeviceModel {
  final String id;
  final String deviceKey;
  final String platform;
  final String deviceName;
  final bool isRevoked;
  final DateTime? lastActiveAt;

  /// Creates a `CircleDeviceModel` representing a desktop, web, or mobile session.
  const CircleDeviceModel({
    required this.id,
    required this.deviceKey,
    required this.platform,
    required this.deviceName,
    this.isRevoked = false,
    this.lastActiveAt,
  });

  /// Parses a linked device session from JSON, converting `lastActiveAt` to local time.
  factory CircleDeviceModel.fromJson(Map<String, dynamic> json) {
    final rawActive = json['lastActiveAt']?.toString();
    return CircleDeviceModel(
      id: (json['id'] as String?) ?? '',
      deviceKey: (json['deviceKey'] as String?) ?? '',
      platform: (json['platform'] as String?) ?? 'WEB',
      deviceName: (json['deviceName'] as String?) ?? 'Device',
      isRevoked: json['isRevoked'] as bool? ?? false,
      lastActiveAt: rawActive != null
          ? DateTime.tryParse(rawActive)?.toLocal()
          : null,
    );
  }
}

/// Entry in the current user's blocklist, optionally enriched with user profile details.
class BlockedUserModel {
  final String id;
  final String blockedId;
  final String? fullName;
  final String? username;
  final String? reason;

  /// Creates a `BlockedUserModel` linking a block record ID to `blockedId`.
  const BlockedUserModel({
    required this.id,
    required this.blockedId,
    this.fullName,
    this.username,
    this.reason,
  });

  /// Parses a block record from JSON, reading display fields from nested `blockedUser`.
  factory BlockedUserModel.fromJson(Map<String, dynamic> json) {
    // Profile fields live inside a nested `blockedUser` object when joined by the API.
    final user = json['blockedUser'] is Map<String, dynamic>
        ? json['blockedUser'] as Map<String, dynamic>
        : null;
    return BlockedUserModel(
      id: (json['id'] as String?) ?? '',
      blockedId: (json['blockedId'] as String?) ?? '',
      fullName: user?['fullName'] as String?,
      username: user?['username'] as String?,
      reason: json['reason'] as String?,
    );
  }
}

/// Combined profile, presence, and preference bundle for the signed-in Circle user.
class CircleMeModel {
  final String userId;
  final String email;
  final String username;
  final String fullName;
  final String? bio;
  final String? avatarUrl;
  final CirclePresenceModel presence;
  final CirclePreferencesModel preferences;

  /// Creates a `CircleMeModel` aggregating identity, presence, and preferences.
  const CircleMeModel({
    required this.userId,
    required this.email,
    required this.username,
    required this.fullName,
    this.bio,
    this.avatarUrl,
    required this.presence,
    required this.preferences,
  });

  /// Parses the `/me` bootstrap payload, defaulting missing sub-objects to empty maps.
  factory CircleMeModel.fromJson(Map<String, dynamic> json) {
    // Guard each nested section so partial payloads fall back to model defaults.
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
      avatarUrl: userMap['avatarUrl'] as String?,
      presence: CirclePresenceModel.fromJson(presenceMap),
      preferences: CirclePreferencesModel.fromJson(prefsMap),
    );
  }
}

// ----------------------------------------------------------------------------
// Call History, Call Links & Status Stories Models
// ----------------------------------------------------------------------------

/// Past voice or video call record shown in the Calls history tab.
class CallHistoryItemModel {
  final String id;
  final String channelId;
  final String roomName;
  final String title;
  final bool isDirect;
  final bool isVideo;
  final String direction;
  final bool missed;
  final int durationSec;
  final String? peerUserId;
  final DateTime startedAt;

  /// Creates a `CallHistoryItemModel` with direction, missed flag, and duration.
  const CallHistoryItemModel({
    required this.id,
    required this.channelId,
    required this.roomName,
    required this.title,
    this.isDirect = true,
    this.isVideo = true,
    this.direction = 'OUTGOING',
    this.missed = false,
    this.durationSec = 0,
    this.peerUserId,
    required this.startedAt,
  });

  /// Parses a call history entry from JSON, defaulting `startedAt` to local `DateTime.now()`.
  factory CallHistoryItemModel.fromJson(Map<String, dynamic> json) {
    final rawStart = json['startedAt']?.toString();
    return CallHistoryItemModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      roomName: (json['roomName'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Circle Call',
      isDirect: json['isDirect'] as bool? ?? true,
      isVideo: json['isVideo'] as bool? ?? true,
      direction: (json['direction'] as String?) ?? 'OUTGOING',
      missed: json['missed'] as bool? ?? false,
      durationSec: (json['durationSec'] as num?)?.toInt() ?? 0,
      peerUserId: json['peerUserId'] as String?,
      startedAt: rawStart != null
          ? (DateTime.tryParse(rawStart)?.toLocal() ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Shareable invite link for an instant or scheduled Circle call room.
class CallLinkModel {
  final String id;
  final String code;
  final String? channelId;
  final String title;
  final bool isVideo;
  final DateTime? scheduledFor;
  final String joinPath;

  /// Creates a `CallLinkModel` with its short code and join URL path.
  const CallLinkModel({
    required this.id,
    required this.code,
    this.channelId,
    required this.title,
    this.isVideo = true,
    this.scheduledFor,
    required this.joinPath,
  });

  /// Parses a call link from JSON, converting optional `scheduledFor` to local time.
  factory CallLinkModel.fromJson(Map<String, dynamic> json) {
    final rawSched = json['scheduledFor']?.toString();
    return CallLinkModel(
      id: (json['id'] as String?) ?? '',
      code: (json['code'] as String?) ?? '',
      channelId: json['channelId'] as String?,
      title: (json['title'] as String?) ?? 'Circle Call',
      isVideo: json['isVideo'] as bool? ?? true,
      scheduledFor: rawSched != null ? DateTime.tryParse(rawSched)?.toLocal() : null,
      joinPath: (json['joinPath'] as String?) ?? '',
    );
  }
}

/// Single ephemeral text or media status update posted by a campus peer.
class CircleStatusItemModel {
  final String id;
  final String userId;
  final String authorName;
  final String authorUsername;
  final String mediaType;
  final String? textContent;
  final String? mediaUrl;
  final String bgColor;
  final String privacy;
  final bool viewedByMe;
  final int viewCount;
  final DateTime createdAt;

  /// Creates a `CircleStatusItemModel` with content, styling, privacy, and view state.
  const CircleStatusItemModel({
    required this.id,
    required this.userId,
    required this.authorName,
    this.authorUsername = '',
    this.mediaType = 'TEXT',
    this.textContent,
    this.mediaUrl,
    this.bgColor = '#008069',
    this.privacy = 'EVERYONE',
    this.viewedByMe = false,
    this.viewCount = 0,
    required this.createdAt,
  });

  /// Parses a status update item from JSON with green background and public defaults.
  factory CircleStatusItemModel.fromJson(Map<String, dynamic> json) {
    final rawCreated = json['createdAt']?.toString();
    return CircleStatusItemModel(
      id: (json['id'] as String?) ?? '',
      userId: (json['userId'] as String?) ?? '',
      authorName: (json['authorName'] as String?) ?? 'Campus Peer',
      authorUsername: (json['authorUsername'] as String?) ?? '',
      mediaType: (json['mediaType'] as String?) ?? 'TEXT',
      textContent: json['textContent'] as String?,
      mediaUrl: json['mediaUrl'] as String?,
      bgColor: (json['bgColor'] as String?) ?? '#008069',
      privacy: (json['privacy'] as String?) ?? 'EVERYONE',
      viewedByMe: json['viewedByMe'] as bool? ?? false,
      viewCount: (json['viewCount'] as num?)?.toInt() ?? 0,
      createdAt: rawCreated != null
          ? (DateTime.tryParse(rawCreated)?.toLocal() ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Status items grouped by a single author along with unviewed and mute state.
class CircleStatusAuthorGroupModel {
  final String userId;
  final String authorName;
  final String authorUsername;
  final int unviewedCount;
  final bool isMuted;
  final List<CircleStatusItemModel> items;

  /// Creates a `CircleStatusAuthorGroupModel` for an author's status ring/row.
  const CircleStatusAuthorGroupModel({
    required this.userId,
    required this.authorName,
    this.authorUsername = '',
    this.unviewedCount = 0,
    this.isMuted = false,
    this.items = const [],
  });

  /// Parses an author status group from JSON, filtering out malformed items.
  factory CircleStatusAuthorGroupModel.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    return CircleStatusAuthorGroupModel(
      userId: (json['userId'] as String?) ?? '',
      authorName: (json['authorName'] as String?) ?? 'Campus Peer',
      authorUsername: (json['authorUsername'] as String?) ?? '',
      unviewedCount: (json['unviewedCount'] as num?)?.toInt() ?? 0,
      isMuted: json['isMuted'] as bool? ?? false,
      items: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(CircleStatusItemModel.fromJson)
                .toList()
          : const [],
    );
  }
}

/// Full Circle status feed partitioned into own, recent, viewed, and muted buckets.
class CircleStatusFeedModel {
  final List<CircleStatusItemModel> myStatuses;
  final List<CircleStatusAuthorGroupModel> recent;
  final List<CircleStatusAuthorGroupModel> viewed;
  final List<CircleStatusAuthorGroupModel> muted;

  /// Creates a `CircleStatusFeedModel` with optional empty status lists.
  const CircleStatusFeedModel({
    this.myStatuses = const [],
    this.recent = const [],
    this.viewed = const [],
    this.muted = const [],
  });

  /// Parses the grouped status feed from JSON into recent, viewed, and muted sections.
  factory CircleStatusFeedModel.fromJson(Map<String, dynamic> json) {
    // Shared helper to parse each author-group bucket safely from dynamic JSON.
    List<CircleStatusAuthorGroupModel> parseGroups(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(CircleStatusAuthorGroupModel.fromJson)
          .toList();
    }

    final rawMine = json['myStatuses'];
    return CircleStatusFeedModel(
      myStatuses: rawMine is List
          ? rawMine
                .whereType<Map<String, dynamic>>()
                .map(CircleStatusItemModel.fromJson)
                .toList()
          : const [],
      recent: parseGroups(json['recent']),
      viewed: parseGroups(json['viewed']),
      muted: parseGroups(json['muted']),
    );
  }
}

// ----------------------------------------------------------------------------
// Search, Shared Files & External Integration Models
// ----------------------------------------------------------------------------

/// Peer search result returned when looking up users to start a DM or invite.
class CircleSearchUserModel {
  final String id;
  final String fullName;
  final String username;
  final String? bio;
  final String presenceStatus;

  /// Creates a `CircleSearchUserModel` with profile and current presence status.
  const CircleSearchUserModel({
    required this.id,
    required this.fullName,
    required this.username,
    this.bio,
    this.presenceStatus = 'OFFLINE',
  });

  /// Parses a user search hit from JSON, defaulting presence to `'OFFLINE'`.
  factory CircleSearchUserModel.fromJson(Map<String, dynamic> json) {
    return CircleSearchUserModel(
      id: (json['id'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? 'Campus Peer',
      username: (json['username'] as String?) ?? '',
      bio: json['bio'] as String?,
      presenceStatus: (json['presenceStatus'] as String?) ?? 'OFFLINE',
    );
  }
}

/// Full-text message search match identifying the source channel and snippet.
class CircleMessageSearchHitModel {
  final String id;
  final String channelId;
  final String channelName;
  final bool isDirect;
  final String senderName;
  final String content;

  /// Creates a `CircleMessageSearchHitModel` for jumping directly to a matched message.
  const CircleMessageSearchHitModel({
    required this.id,
    required this.channelId,
    required this.channelName,
    this.isDirect = false,
    required this.senderName,
    required this.content,
  });

  /// Parses a message search hit from JSON, inferring DM context from `channel`.
  factory CircleMessageSearchHitModel.fromJson(Map<String, dynamic> json) {
    final ch = json['channel'] is Map<String, dynamic>
        ? json['channel'] as Map<String, dynamic>
        : null;
    // Treat either explicit isDirect flag or a `dm:` channel name prefix as a direct message.
    final direct = ch?['isDirect'] == true || ((ch?['name'] as String?) ?? '').startsWith('dm:');
    return CircleMessageSearchHitModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      channelName: (ch?['name'] as String?) ?? 'channel',
      isDirect: direct,
      senderName: (json['senderName'] as String?) ?? 'Peer',
      content: (json['content'] as String?) ?? '',
    );
  }
}

/// Shared attachment metadata listed in channel or global file browsers.
class CircleFileItemModel {
  final String id;
  final String messageId;
  final String channelId;
  final String channelName;
  final String fileUrl;
  final String fileName;
  final String fileType;
  final int? fileSize;
  final String senderName;
  final DateTime createdAt;

  /// Creates a `CircleFileItemModel` linking a file URL back to its parent message.
  const CircleFileItemModel({
    required this.id,
    required this.messageId,
    required this.channelId,
    required this.channelName,
    required this.fileUrl,
    required this.fileName,
    required this.fileType,
    this.fileSize,
    required this.senderName,
    required this.createdAt,
  });

  /// Parses a shared file item from JSON, falling back `messageId` to `id` if omitted.
  factory CircleFileItemModel.fromJson(Map<String, dynamic> json) {
    return CircleFileItemModel(
      id: (json['id'] as String?) ?? '',
      // Some endpoints return only `id` when the file record maps 1:1 to the message.
      messageId: (json['messageId'] as String?) ?? (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      channelName: (json['channelName'] as String?) ?? '#channel',
      fileUrl: (json['fileUrl'] as String?) ?? '',
      fileName: (json['fileName'] as String?) ?? 'Attachment',
      fileType: (json['fileType'] as String?) ?? 'DOCUMENT',
      fileSize: (json['fileSize'] as num?)?.toInt(),
      senderName: (json['senderName'] as String?) ?? 'Peer',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}

/// Event card imported from an external Gmail integration feed.
class CircleGmailEventModel {
  final String id;
  final String externalId;
  final String title;
  final String description;
  final String? venue;
  final String? organizer;
  final String? sourceUrl;
  final DateTime startsAt;

  /// Creates a `CircleGmailEventModel` with schedule, venue, and source link details.
  const CircleGmailEventModel({
    required this.id,
    required this.externalId,
    required this.title,
    this.description = '',
    this.venue,
    this.organizer,
    this.sourceUrl,
    required this.startsAt,
  });

  /// Parses an imported Gmail event from JSON, defaulting `startsAt` to `DateTime.now()`.
  factory CircleGmailEventModel.fromJson(Map<String, dynamic> json) {
    return CircleGmailEventModel(
      id: (json['id'] as String?) ?? '',
      externalId: (json['externalId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Event',
      description: (json['description'] as String?) ?? '',
      venue: json['venue'] as String?,
      organizer: json['organizer'] as String?,
      sourceUrl: json['sourceUrl'] as String?,
      startsAt: DateTime.tryParse((json['startsAt'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}

/// GitHub repository summary used when browsing or sharing repos in chat.
class GithubRepoItemModel {
  final int id;
  final String name;
  final String fullName;
  final bool isPrivate;
  final String url;
  final String description;
  final String? language;
  final int stars;

  /// Creates a `GithubRepoItemModel` with visibility, language, and star count.
  const GithubRepoItemModel({
    required this.id,
    required this.name,
    required this.fullName,
    this.isPrivate = false,
    required this.url,
    this.description = '',
    this.language,
    this.stars = 0,
  });

  /// Parses a GitHub repository item from JSON with safe numeric/boolean fallbacks.
  factory GithubRepoItemModel.fromJson(Map<String, dynamic> json) {
    return GithubRepoItemModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? '',
      isPrivate: json['isPrivate'] == true,
      url: (json['url'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      language: json['language'] as String?,
      stars: (json['stars'] as num?)?.toInt() ?? 0,
    );
  }
}

// ----------------------------------------------------------------------------
// Communities, Roles, Permissions, Threads & Forums Models
// ----------------------------------------------------------------------------

/// Normalizes a JSON list field (`raw`) or serialized JSON array string
/// (`fallbackJson`) into a list of non-empty strings.
List<String> _parseStringList(dynamic raw, [String? fallbackJson]) {
  // Fast path: backend returned an already-decoded JSON array.
  if (raw is List) {
    return raw.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
  }
  // Fallback path: some columns/payloads store permissions or tags as a JSON string.
  if (fallbackJson != null && fallbackJson.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(fallbackJson);
      if (decoded is List) {
        return decoded
            .map((e) => e.toString())
            .where((s) => s.isNotEmpty)
            .toList();
      }
    } catch (_) {
      // Ignore malformed JSON strings so model parsing never throws on bad legacy rows.
      return const [];
    }
  }
  return const [];
}

/// Resolved RBAC capabilities for the current user inside a community or channel.
class EffectiveChannelPermissionsModel {
  final bool isOwner;
  final bool isAdmin;
  final bool isBanned;
  final List<String> permissions;
  final List<String> appliedOverrideRoleIds;
  final bool canView;
  final bool canSend;
  final bool canCreateThread;
  final bool canSendInThread;
  final bool canManageMessages;
  final bool canManageChannels;
  final bool canManageRoles;
  final bool canModerateMembers;
  final bool canModerateThreads;

  /// Creates an `EffectiveChannelPermissionsModel` with standard member participation
  /// allowed (`true`) and moderation flags off (`false`) by default.
  const EffectiveChannelPermissionsModel({
    this.isOwner = false,
    this.isAdmin = false,
    this.isBanned = false,
    this.permissions = const [],
    this.appliedOverrideRoleIds = const [],
    this.canView = true,
    this.canSend = true,
    this.canCreateThread = true,
    this.canSendInThread = true,
    this.canManageMessages = false,
    this.canManageChannels = false,
    this.canManageRoles = false,
    this.canModerateMembers = false,
    this.canModerateThreads = false,
  });

  /// Parses resolved channel permission flags and role-override IDs from JSON.
  factory EffectiveChannelPermissionsModel.fromJson(Map<String, dynamic> json) {
    return EffectiveChannelPermissionsModel(
      isOwner: json['isOwner'] as bool? ?? false,
      isAdmin: json['isAdmin'] as bool? ?? false,
      isBanned: json['isBanned'] as bool? ?? false,
      permissions: _parseStringList(json['permissions']),
      appliedOverrideRoleIds: _parseStringList(json['appliedOverrideRoleIds']),
      // Standard participation capabilities default to true unless explicitly denied.
      canView: json['canView'] as bool? ?? true,
      canSend: json['canSend'] as bool? ?? true,
      canCreateThread: json['canCreateThread'] as bool? ?? true,
      canSendInThread: json['canSendInThread'] as bool? ?? true,
      // Elevated moderation capabilities always default to false.
      canManageMessages: json['canManageMessages'] as bool? ?? false,
      canManageChannels: json['canManageChannels'] as bool? ?? false,
      canManageRoles: json['canManageRoles'] as bool? ?? false,
      canModerateMembers: json['canModerateMembers'] as bool? ?? false,
      canModerateThreads: json['canModerateThreads'] as bool? ?? false,
    );
  }
}

/// Role definition within a community, carrying display color, rank, and permissions.
class CommunityRoleModel {
  final String id;
  final String communityId;
  final String name;
  final String color;
  final int position;
  final bool isDefault;
  final List<String> permissions;

  /// Creates a `CommunityRoleModel` with indigo badge color and empty permissions by default.
  const CommunityRoleModel({
    required this.id,
    required this.communityId,
    required this.name,
    this.color = '#4F46E5',
    this.position = 0,
    this.isDefault = false,
    this.permissions = const [],
  });

  /// Parses a community role from JSON, reading either `permissions` or `permissionsJson`.
  factory CommunityRoleModel.fromJson(Map<String, dynamic> json) {
    return CommunityRoleModel(
      id: (json['id'] as String?) ?? '',
      communityId: (json['communityId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '@everyone',
      color: (json['color'] as String?) ?? '#4F46E5',
      position: (json['position'] as num?)?.toInt() ?? 0,
      isDefault: json['isDefault'] as bool? ?? false,
      permissions: _parseStringList(
        json['permissions'],
        json['permissionsJson'] as String?,
      ),
    );
  }
}

/// Channel grouping category used to organize channels in a community sidebar.
class CommunityCategoryModel {
  final String id;
  final String communityId;
  final String name;
  final int position;

  /// Creates a `CommunityCategoryModel` with its display `name` and sort `position`.
  const CommunityCategoryModel({
    required this.id,
    required this.communityId,
    required this.name,
    this.position = 0,
  });

  /// Parses a community channel category from JSON, defaulting `name` to `'General'`.
  factory CommunityCategoryModel.fromJson(Map<String, dynamic> json) {
    return CommunityCategoryModel(
      id: (json['id'] as String?) ?? '',
      communityId: (json['communityId'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'General',
      position: (json['position'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Per-channel permission override granting (`allow`) or revoking (`deny`) actions for a role.
class ChannelRoleOverrideModel {
  final String channelId;
  final String roleId;
  final List<String> allow;
  final List<String> deny;

  /// Creates a `ChannelRoleOverrideModel` binding `allow`/`deny` lists to `roleId`.
  const ChannelRoleOverrideModel({
    required this.channelId,
    required this.roleId,
    this.allow = const [],
    this.deny = const [],
  });

  /// Parses a channel role override from JSON, supporting serialized `*Json` fallbacks.
  factory ChannelRoleOverrideModel.fromJson(Map<String, dynamic> json) {
    return ChannelRoleOverrideModel(
      channelId: (json['channelId'] as String?) ?? '',
      roleId: (json['roleId'] as String?) ?? '',
      allow: _parseStringList(json['allow'], json['allowJson'] as String?),
      deny: _parseStringList(json['deny'], json['denyJson'] as String?),
    );
  }
}

/// Compact badge describing a member's highest-priority community role.
class RoleBadgeModel {
  final String id;
  final String name;
  final String color;
  final int position;

  /// Creates a `RoleBadgeModel` with role color and hierarchy position.
  const RoleBadgeModel({
    required this.id,
    required this.name,
    this.color = '#059669',
    this.position = 0,
  });

  /// Parses a lightweight role badge from JSON with default emerald color.
  factory RoleBadgeModel.fromJson(Map<String, dynamic> json) {
    return RoleBadgeModel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      color: (json['color'] as String?) ?? '#059669',
      position: (json['position'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Member record inside a community, including assigned roles and mute expiration.
class CommunityMemberModel {
  final String id;
  final String communityId;
  final String userId;
  final String displayName;
  final String? mutedUntil;
  final List<String> roleIds;
  final RoleBadgeModel? primaryRole;

  /// Creates a `CommunityMemberModel` with display name, role IDs, and optional mute info.
  const CommunityMemberModel({
    required this.id,
    required this.communityId,
    required this.userId,
    this.displayName = 'Campus Peer',
    this.mutedUntil,
    this.roleIds = const [],
    this.primaryRole,
  });

  /// Parses a community member from JSON, cascading `displayName` -> `nickname` -> `userId`.
  factory CommunityMemberModel.fromJson(Map<String, dynamic> json) {
    final rawPrimary = json['primaryRole'];
    return CommunityMemberModel(
      id: (json['id'] as String?) ?? '',
      communityId: (json['communityId'] as String?) ?? '',
      userId: (json['userId'] as String?) ?? '',
      // Prefer server displayName, then community nickname, then raw userId, then generic fallback.
      displayName:
          (json['displayName'] as String?) ??
          (json['nickname'] as String?) ??
          (json['userId'] as String?) ??
          'Campus Peer',
      mutedUntil: json['mutedUntil']?.toString(),
      roleIds: _parseStringList(json['roleIds']),
      primaryRole: rawPrimary is Map<String, dynamic>
          ? RoleBadgeModel.fromJson(rawPrimary)
          : null,
    );
  }
}

/// Lightweight summary card for a community displayed in discovery and switcher lists.
class CommunitySummaryModel {
  final String id;
  final String name;
  final String slug;
  final String? description;
  final String visibility;
  final String ownerId;
  final bool isMember;
  final int memberCount;
  final int channelCount;
  final int unreadCount;

  /// Creates a `CommunitySummaryModel` with membership, member count, and unread totals.
  const CommunitySummaryModel({
    required this.id,
    required this.name,
    this.slug = '',
    this.description,
    this.visibility = 'CAMPUS_ONLY',
    required this.ownerId,
    this.isMember = false,
    this.memberCount = 0,
    this.channelCount = 0,
    this.unreadCount = 0,
  });

  /// Parses a community list summary from JSON, defaulting visibility to `'CAMPUS_ONLY'`.
  factory CommunitySummaryModel.fromJson(Map<String, dynamic> json) {
    return CommunitySummaryModel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Campus Space',
      slug: (json['slug'] as String?) ?? '',
      description: json['description'] as String?,
      visibility: (json['visibility'] as String?) ?? 'CAMPUS_ONLY',
      ownerId: (json['ownerId'] as String?) ?? '',
      isMember: json['isMember'] as bool? ?? false,
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
      channelCount: (json['channelCount'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Full community workspace payload containing categories, roles, channels, and members.
class CommunityDetailModel {
  final String id;
  final String name;
  final String? description;
  final String visibility;
  final String ownerId;
  final bool isMember;
  final int unreadCount;
  final EffectiveChannelPermissionsModel? myPermissions;
  final List<CommunityCategoryModel> categories;
  final List<CommunityRoleModel> roles;
  final List<ChatChannelModel> channels;
  final List<CommunityMemberModel> members;

  /// Creates a `CommunityDetailModel` representing a loaded community space.
  const CommunityDetailModel({
    required this.id,
    required this.name,
    this.description,
    this.visibility = 'CAMPUS_ONLY',
    required this.ownerId,
    this.isMember = false,
    this.unreadCount = 0,
    this.myPermissions,
    this.categories = const [],
    this.roles = const [],
    this.channels = const [],
    this.members = const [],
  });

  /// Parses a full community payload from JSON, safely filtering each nested list.
  factory CommunityDetailModel.fromJson(Map<String, dynamic> json) {
    // Extract nested collections before filtering so malformed entries do not crash the view.
    final myPerms = json['myPermissions'];
    final rawCats = json['categories'];
    final rawRoles = json['roles'];
    final rawChannels = json['channels'];
    final rawMembers = json['members'];
    return CommunityDetailModel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Campus Space',
      description: json['description'] as String?,
      visibility: (json['visibility'] as String?) ?? 'CAMPUS_ONLY',
      ownerId: (json['ownerId'] as String?) ?? '',
      isMember: json['isMember'] as bool? ?? false,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      myPermissions: myPerms is Map<String, dynamic>
          ? EffectiveChannelPermissionsModel.fromJson(myPerms)
          : null,
      categories: rawCats is List
          ? rawCats
                .whereType<Map<String, dynamic>>()
                .map(CommunityCategoryModel.fromJson)
                .toList()
          : const [],
      roles: rawRoles is List
          ? rawRoles
                .whereType<Map<String, dynamic>>()
                .map(CommunityRoleModel.fromJson)
                .toList()
          : const [],
      channels: rawChannels is List
          ? rawChannels
                .whereType<Map<String, dynamic>>()
                // Force isDirect=false because channels inside a community are always space channels.
                .map((j) => ChatChannelModel.fromJson(j, forceDirect: false))
                .toList()
          : const [],
      members: rawMembers is List
          ? rawMembers
                .whereType<Map<String, dynamic>>()
                .map(CommunityMemberModel.fromJson)
                .toList()
          : const [],
    );
  }
}

/// Shareable invite code and usage limits for joining a community.
class CommunityInviteModel {
  final String id;
  final String communityId;
  final String code;
  final int useCount;
  final int? maxUses;
  final String? expiresAt;
  final bool isRevoked;

  /// Creates a `CommunityInviteModel` with usage counter, cap, and revocation state.
  const CommunityInviteModel({
    required this.id,
    required this.communityId,
    required this.code,
    this.useCount = 0,
    this.maxUses,
    this.expiresAt,
    this.isRevoked = false,
  });

  /// Parses a community invite link record from JSON.
  factory CommunityInviteModel.fromJson(Map<String, dynamic> json) {
    return CommunityInviteModel(
      id: (json['id'] as String?) ?? '',
      communityId: (json['communityId'] as String?) ?? '',
      code: (json['code'] as String?) ?? '',
      useCount: (json['useCount'] as num?)?.toInt() ?? 0,
      maxUses: (json['maxUses'] as num?)?.toInt(),
      expiresAt: json['expiresAt']?.toString(),
      isRevoked: json['isRevoked'] as bool? ?? false,
    );
  }
}

/// Sub-conversation thread branched off a channel or parent message.
class ChatThreadModel {
  final String id;
  final String channelId;
  final String? parentMessageId;
  final String title;
  final String createdById;
  final bool isArchived;
  final bool isLocked;
  final int messageCount;

  /// Creates a `ChatThreadModel` with archive/lock status and reply count.
  const ChatThreadModel({
    required this.id,
    required this.channelId,
    this.parentMessageId,
    required this.title,
    this.createdById = '',
    this.isArchived = false,
    this.isLocked = false,
    this.messageCount = 0,
  });

  /// Parses a discussion thread from JSON, defaulting `title` to `'Discussion thread'`.
  factory ChatThreadModel.fromJson(Map<String, dynamic> json) {
    return ChatThreadModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      parentMessageId: json['parentMessageId'] as String?,
      title: (json['title'] as String?) ?? 'Discussion thread',
      createdById: (json['createdById'] as String?) ?? '',
      isArchived: json['isArchived'] as bool? ?? false,
      isLocked: json['isLocked'] as bool? ?? false,
      messageCount: (json['messageCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Structured forum post inside a forum-style community channel.
class ForumPostModel {
  final String id;
  final String channelId;
  final String authorId;
  final String authorName;
  final String title;
  final String content;
  final List<String> tags;
  final bool isPinned;
  final bool isLocked;
  final String? threadId;
  final int replyCount;
  final DateTime createdAt;

  /// Creates a `ForumPostModel` with title, body, tags, pin/lock flags, and reply count.
  const ForumPostModel({
    required this.id,
    required this.channelId,
    required this.authorId,
    required this.authorName,
    required this.title,
    required this.content,
    this.tags = const [],
    this.isPinned = false,
    this.isLocked = false,
    this.threadId,
    this.replyCount = 0,
    required this.createdAt,
  });

  /// Parses a forum post from JSON, normalizing tags and converting `createdAt` to local time.
  factory ForumPostModel.fromJson(Map<String, dynamic> json) {
    final rawCreated = json['createdAt']?.toString();
    return ForumPostModel(
      id: (json['id'] as String?) ?? '',
      channelId: (json['channelId'] as String?) ?? '',
      authorId: (json['authorId'] as String?) ?? '',
      authorName: (json['authorName'] as String?) ?? 'Campus Peer',
      title: (json['title'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      // Support both decoded `tags` list and legacy serialized `tagsJson` string.
      tags: _parseStringList(json['tags'], json['tagsJson'] as String?),
      isPinned: json['isPinned'] as bool? ?? false,
      isLocked: json['isLocked'] as bool? ?? false,
      threadId: json['threadId'] as String?,
      replyCount: (json['replyCount'] as num?)?.toInt() ?? 0,
      createdAt:
          (rawCreated != null
              ? DateTime.tryParse(rawCreated)?.toLocal()
              : null) ??
          DateTime.now(),
    );
  }
}
