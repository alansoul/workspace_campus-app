import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../models/chat_models.dart';

final chatServiceProvider = ChangeNotifierProvider<ChatService>((ref) {
  return ChatService(
    dio: ref.watch(apiClientProvider),
    storage: ref.watch(secureStorageProvider),
  );
});

class ChatService extends ChangeNotifier {
  final Dio dio;
  final SecureStorageService storage;

  io.Socket? _socket;
  bool _disposed = false;
  String? _cachedAccessToken;
  DateTime? _lastSocketAuthRefreshAt;
  Future<void>? _socketConnectInFlight;
  Timer? _draftTimer;
  final Map<String, Timer> _typingExpiryTimers = {};
  final Set<String> _markedReadIds = {};
  final _timetableUpdatedCtrl = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get timetableUpdatedStream =>
      _timetableUpdatedCtrl.stream;
  static final Random _secureRandom = Random.secure();

  List<ChatChannelModel> channels = const [];
  List<ChatChannelModel> directChats = const [];
  ChatChannelModel? currentChannel;
  List<ChatMessageModel> messages = const [];
  bool hasMoreMessages = false;
  bool isLoadingOlder = false;
  String? _nextCursor;

  List<OnlineMemberModel> onlineMembers = const [];
  final Map<String, List<TypingUserModel>> typingByChannel = {};
  final Map<String, String> draftsByChannel = {};
  List<SavedMessageRecordModel> savedItems = const [];
  bool isLoadingSaved = false;

  // Retained for backward compatibility with helper callers
  final Map<String, Map<String, int>> reactions = {};
  final Map<String, Set<String>> pinnedMessageIds = {};

  bool isConnected = false;
  bool isLoadingChannels = false;
  bool isLoadingMessages = false;
  bool isLoadingCircle = false;
  String? errorMessage;

  CircleMeModel? circleMe;
  List<CircleDeviceModel> devices = const [];
  List<BlockedUserModel> blockedUsers = const [];
  List<CircleSearchUserModel> directoryUsers = const [];
  List<CircleMessageSearchHitModel> circleSearchHits = const [];
  String? circleSearchError;
  List<CircleFileItemModel> circleFiles = const [];
  bool isLoadingFiles = false;
  List<CircleGmailEventModel> gmailEvents = const [];
  List<Map<String, dynamic>> unifiedChatEvents = const [];
  List<Map<String, dynamic>> unifiedCampusEvents = const [];
  bool isLoadingEvents = false;
  bool gmailConnected = false;
  String? gmailEmail;
  bool githubConnected = false;
  String? githubHandle;
  List<GithubRepoItemModel> githubRepos = const [];

  // Phase 3: Communities, Role Overrides, Moderation, Threads & Forums
  List<CommunitySummaryModel> communities = const [];
  CommunityDetailModel? selectedCommunity;
  List<CommunityInviteModel> communityInvites = const [];
  EffectiveChannelPermissionsModel? currentChannelPermissions;
  List<ChatThreadModel> channelThreads = const [];
  ChatThreadModel? activeThread;
  List<ChatMessageModel> threadMessages = const [];
  List<ForumPostModel> forumPosts = const [];
  bool isLoadingCommunities = false;
  bool isLoadingForum = false;
  bool isLoadingThreadMessages = false;
  DateTime? slowCooldownUntil;

  // Cross-device & Adaptive Multi-Call State
  List<ActiveLocalCallEntry> activeCalls = const [];
  String? focusedSessionId;
  bool isCallMinimized = false;
  List<ActiveCallSessionModel> availableRemoteCalls = const [];
  CallNetworkProfile defaultNetworkProfile = CallNetworkProfile.auto;
  IncomingCallInviteModel? incomingCall;

  ChatService({
    required this.dio,
    required this.storage,
    bool autoInit = true,
  }) {
    if (autoInit && !_isWidgetTestEnvironment()) {
      initialize();
    }
  }

  static bool _isWidgetTestEnvironment() {
    try {
      final bindingName = WidgetsBinding.instance.runtimeType.toString();
      return bindingName.contains('Test');
    } catch (_) {
      return true;
    }
  }

  bool get _isDetachedTestClient =>
      _isWidgetTestEnvironment() && dio.options.baseUrl.isEmpty;

  static String _generateClientMessageId() {
    final bytes = List<int>.generate(12, (_) => _secureRandom.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'cmsg-$hex';
  }

  ActiveLocalCallEntry? get focusedCall {
    if (activeCalls.isEmpty) return null;
    if (focusedSessionId != null) {
      final found = activeCalls
          .where((c) => c.sessionId == focusedSessionId)
          .firstOrNull;
      if (found != null) return found;
    }
    return activeCalls.first;
  }

  List<TypingUserModel> typingUsersForChannel(String? channelId) {
    if (channelId == null) return const [];
    return typingByChannel[channelId] ?? const [];
  }

  String draftForChannel(String? channelId) {
    if (channelId == null) return '';
    return draftsByChannel[channelId] ?? '';
  }

  bool get isChannelReadOnly {
    final ch = currentChannel;
    if (ch == null || ch.isDirect) return false;
    final perms = currentChannelPermissions ?? ch.effectivePermissions;
    if (perms != null && !perms.canSend) return true;
    if (ch.isLocked &&
        !(perms?.isOwner ?? false) &&
        !(perms?.isAdmin ?? false) &&
        !(perms?.canManageMessages ?? false) &&
        !(perms?.canModerateThreads ?? false)) {
      return true;
    }
    return false;
  }

  int get slowRemainingSeconds {
    final until = slowCooldownUntil;
    if (until == null) return 0;
    final diff = until.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  Map<String, String> get mediaAuthHeaders {
    final token = _cachedAccessToken?.trim();
    if (token == null || token.isEmpty) return const {};
    return {'Authorization': 'Bearer $token'};
  }

  String? resolveMediaUrl(String? rawUrl) {
    final raw = rawUrl?.trim();
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('data:') || raw.startsWith('blob:')) return raw;

    final fileMatch = RegExp(
      r'(?:^|https?://[^/]+)(/api)?(/chat/files/[^?#]+(?:\?[^#]*)?)',
      caseSensitive: false,
    ).firstMatch(raw);
    if (fileMatch != null) {
      return '${ApiEndpoints.socketUrl}/api${fileMatch.group(2)}';
    }

    if (raw.startsWith('/')) {
      return '${ApiEndpoints.socketUrl}$raw';
    }
    return raw;
  }

  String? resolveMediaUrlWithToken(String? rawUrl) {
    final resolved = resolveMediaUrl(rawUrl);
    if (resolved == null) return null;
    final token = _cachedAccessToken?.trim();
    if (token == null || token.isEmpty) return resolved;
    if (resolved.contains('/api/chat/files/')) {
      final sep = resolved.contains('?') ? '&' : '?';
      return '$resolved${sep}token=${Uri.encodeQueryComponent(token)}';
    }
    return resolved;
  }

  String get effectivePresenceStatus {
    final raw = circleMe?.presence.status.trim().toUpperCase();
    if (isConnected) {
      if (raw == null || raw.isEmpty || raw == 'OFFLINE') return 'ONLINE';
      return raw;
    }
    if (raw != null && raw.isNotEmpty) return raw;
    return 'OFFLINE';
  }

  void applySelfPresenceUpdate({
    required String status,
    String? customText,
    bool updateCustomText = false,
    String? customEmoji,
    int? activeSocketCount,
  }) {
    final existing = circleMe;
    if (existing == null) return;
    final normalized = status.trim().toUpperCase();
    circleMe = CircleMeModel(
      userId: existing.userId,
      email: existing.email,
      username: existing.username,
      fullName: existing.fullName,
      bio: existing.bio,
      presence: CirclePresenceModel(
        userId: existing.presence.userId.isNotEmpty
            ? existing.presence.userId
            : existing.userId,
        status: normalized.isNotEmpty ? normalized : existing.presence.status,
        customText: updateCustomText
            ? customText
            : existing.presence.customText,
        customEmoji: customEmoji ?? existing.presence.customEmoji,
        activeSocketCount:
            activeSocketCount ?? existing.presence.activeSocketCount,
        lastSeenAt: DateTime.now(),
      ),
      preferences: existing.preferences,
    );
    _safeNotify();
  }

  bool _isJwtExpiringSoon(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is! Map<String, dynamic>) return false;
      final exp = payload['exp'];
      if (exp is! num) return false;
      final expiry = DateTime.fromMillisecondsSinceEpoch(
        exp.toInt() * 1000,
        isUtc: true,
      );
      return DateTime.now().toUtc().isAfter(
        expiry.subtract(const Duration(minutes: 2)),
      );
    } catch (_) {
      return false;
    }
  }

  Future<String?> _resolveFreshSocketToken({bool forceRefresh = false}) async {
    String? stored = await storage.getAccessToken();
    if (stored != null && stored.isNotEmpty) {
      _cachedAccessToken = stored;
    }
    if (_isDetachedTestClient) {
      return stored;
    }

    final needsRefresh =
        forceRefresh ||
        stored == null ||
        stored.isEmpty ||
        _isJwtExpiringSoon(stored);
    if (needsRefresh) {
      try {
        final res = await dio.get<dynamic>(ApiEndpoints.wsToken);
        final data = res.data;
        if (data is Map && data['token'] is String) {
          final wsToken = (data['token'] as String).trim();
          final latestAccess = await storage.getAccessToken();
          if (latestAccess != null && latestAccess.isNotEmpty) {
            _cachedAccessToken = latestAccess;
          } else if (wsToken.isNotEmpty) {
            _cachedAccessToken = wsToken;
          }
          if (wsToken.isNotEmpty) return wsToken;
        }
      } catch (_) {
        stored = await storage.getAccessToken();
        if (stored != null && stored.isNotEmpty) {
          _cachedAccessToken = stored;
        }
      }
    }
    return stored;
  }

  Future<void> initialize() async {
    _cachedAccessToken ??= await storage.getAccessToken();
    await Future.wait([
      fetchRooms(),
      fetchCommunities(),
      registerCurrentDevice(),
      fetchCircleMe(),
      fetchActiveCalls(),
      _connectSocket(),
    ]);
  }

  Future<void> reconnectPresence() async {
    await _connectSocket(forceRefreshToken: true);
    await fetchCircleMe();
  }

  Future<void> _connectSocket({bool forceRefreshToken = false}) {
    if (_socketConnectInFlight != null) {
      return _socketConnectInFlight!;
    }
    final future = _connectSocketInternal(forceRefreshToken: forceRefreshToken);
    _socketConnectInFlight = future;
    future.whenComplete(() {
      if (identical(_socketConnectInFlight, future)) {
        _socketConnectInFlight = null;
      }
    });
    return future;
  }

  Future<void> _connectSocketInternal({bool forceRefreshToken = false}) async {
    final token = await _resolveFreshSocketToken(
      forceRefresh: forceRefreshToken,
    );
    if (_disposed || token == null || token.isEmpty) return;

    if (forceRefreshToken && _socket != null) {
      _socket?.dispose();
      _socket = null;
    } else if (_socket != null && _socket!.connected) {
      return;
    } else if (_socket != null && !forceRefreshToken) {
      return;
    }

    final socket = io.io(
      ApiEndpoints.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .enableReconnection()
          .setAuth({'token': token})
          .setExtraHeaders({'Authorization': 'Bearer $token'})
          .build(),
    );

    _socket = socket;

    socket.onConnect((_) {
      isConnected = true;
      socket.emitWithAck(
        'user:register',
        null,
        ack: (ackData) {
          if (ackData is Map && ackData['presence'] is Map<String, dynamic>) {
            final p = ackData['presence'] as Map<String, dynamic>;
            final st = p['status'] as String?;
            if (st != null) {
              applySelfPresenceUpdate(
                status: st,
                customText: p['customText'] as String?,
                updateCustomText: p.containsKey('customText'),
                customEmoji: p['customEmoji'] as String?,
                activeSocketCount: (p['activeSocketCount'] as num?)?.toInt(),
              );
            }
          }
        },
      );
      if (currentChannel != null) {
        socket.emit('joinChannel', currentChannel!.id);
      }
      if (activeThread != null) {
        socket.emit('joinThread', {
          'threadId': activeThread!.id,
          'channelId': activeThread!.channelId,
        });
      }
      if (circleMe == null || circleMe!.presence.status == 'OFFLINE') {
        unawaited(fetchCircleMe());
      }
      _safeNotify();
    });

    socket.onDisconnect((_) {
      isConnected = false;
      _safeNotify();
    });

    socket.onConnectError((_) {
      isConnected = false;
      _safeNotify();
      final now = DateTime.now();
      if (_lastSocketAuthRefreshAt != null &&
          now.difference(_lastSocketAuthRefreshAt!).inSeconds < 5) {
        return;
      }
      _lastSocketAuthRefreshAt = now;
      unawaited(_connectSocket(forceRefreshToken: true));
    });

    socket.on('circle:presence:self', (data) {
      if (data is! Map<String, dynamic>) return;
      final st = data['status'] as String?;
      if (st == null || st.isEmpty) return;
      if (circleMe == null) {
        unawaited(fetchCircleMe());
        return;
      }
      applySelfPresenceUpdate(
        status: st,
        customText: data['customText'] as String?,
        updateCustomText: data.containsKey('customText'),
        customEmoji: data['customEmoji'] as String?,
        activeSocketCount: (data['activeSocketCount'] as num?)?.toInt(),
      );
    });

    socket.on('presence:sync', (data) {
      if (data is List) {
        onlineMembers = data
            .whereType<Map<String, dynamic>>()
            .map(OnlineMemberModel.fromJson)
            .toList();
        if (circleMe != null &&
            circleMe!.userId.isNotEmpty &&
            circleMe!.presence.status != 'INVISIBLE') {
          final selfMatch = onlineMembers
              .where((m) => m.userId == circleMe!.userId)
              .firstOrNull;
          if (selfMatch != null) {
            applySelfPresenceUpdate(
              status: selfMatch.status,
              customText: selfMatch.customText,
              updateCustomText: selfMatch.customText != null,
              activeSocketCount: circleMe!.presence.activeSocketCount > 0
                  ? circleMe!.presence.activeSocketCount
                  : 1,
            );
            return;
          }
        }
        _safeNotify();
      }
    });

    socket.on('newMessage', (data) {
      if (data is! Map<String, dynamic>) return;
      final incoming = ChatMessageModel.fromJson(data);
      if (incoming.threadId != null) {
        if (activeThread != null &&
            incoming.threadId == activeThread!.id &&
            !threadMessages.any((m) => m.id == incoming.id)) {
          threadMessages = [...threadMessages, incoming];
          _safeNotify();
        }
        return;
      }
      if (currentChannel != null && incoming.channelId != currentChannel!.id) {
        return;
      }
      final existingIdx = messages.indexWhere(
        (m) =>
            m.id == incoming.id ||
            (incoming.clientMessageId != null &&
                m.clientMessageId == incoming.clientMessageId),
      );
      if (existingIdx != -1) {
        final next = [...messages];
        next[existingIdx] = incoming;
        messages = next;
      } else {
        messages = [...messages, incoming];
      }
      _safeNotify();
    });

    socket.on('message_edited', (data) {
      if (data is! Map<String, dynamic>) return;
      final updated = ChatMessageModel.fromJson(data);
      messages = messages.map((m) => m.id == updated.id ? updated : m).toList();
      _safeNotify();
    });

    socket.on('message_deleted', (data) {
      if (data is! Map<String, dynamic>) return;
      final messageId = data['messageId'] as String?;
      final mode = (data['mode'] as String?) ?? 'SOFT';
      if (messageId == null) return;
      if (mode == 'HARD') {
        messages = messages.where((m) => m.id != messageId).toList();
      } else {
        messages = messages
            .map(
              (m) => m.id == messageId
                  ? m.copyWith(
                      content: 'This message was deleted',
                      isDeleted: true,
                    )
                  : m,
            )
            .toList();
      }
      _safeNotify();
    });

    socket.on('circle:reaction:updated', (data) {
      if (data is! Map<String, dynamic>) return;
      final messageId = data['messageId'] as String?;
      final rawSummary = data['reactionsSummary'];
      if (messageId == null || rawSummary is! List) return;
      final summary = rawSummary
          .whereType<Map<String, dynamic>>()
          .map(ReactionSummaryModel.fromJson)
          .toList();
      messages = messages
          .map(
            (m) =>
                m.id == messageId ? m.copyWith(reactionsSummary: summary) : m,
          )
          .toList();
      _safeNotify();
    });

    socket.on('circle:pin:updated', (data) {
      if (data is! Map<String, dynamic>) return;
      final messageId = data['messageId'] as String?;
      final channelId = data['channelId'] as String?;
      final isPinnedFlag = data['isPinned'] as bool? ?? false;
      if (messageId == null) return;

      if (channelId != null) {
        final pinSet = Set<String>.from(
          pinnedMessageIds[channelId] ?? const {},
        );
        if (isPinnedFlag) {
          pinSet.add(messageId);
        } else {
          pinSet.remove(messageId);
        }
        pinnedMessageIds[channelId] = pinSet;
      }

      messages = messages
          .map(
            (m) => m.id == messageId ? m.copyWith(isPinned: isPinnedFlag) : m,
          )
          .toList();
      _safeNotify();
    });

    socket.on('circle:poll:updated', (data) {
      if (data is! Map<String, dynamic>) return;
      final messageId = data['messageId'] as String?;
      final pollId = data['id'] as String?;
      final updatedPoll = ChatPollModel.fromJson(data);
      messages = messages.map((m) {
        final matches =
            (messageId != null && m.id == messageId) ||
            (pollId != null && m.poll?.id == pollId);
        return matches ? m.copyWith(poll: updatedPoll) : m;
      }).toList();
      _safeNotify();
    });

    socket.on('circle:read:updated', (data) {
      if (data is! Map<String, dynamic>) return;
      final messageId = data['messageId'] as String?;
      if (messageId == null) return;
      messages = messages
          .map(
            (m) => m.id == messageId
                ? m.copyWith(readByCount: m.readByCount + 1)
                : m,
          )
          .toList();
      _safeNotify();
    });

    socket.on('circle:typing:update', (data) {
      if (data is! Map<String, dynamic>) return;
      final channelId = data['channelId'] as String?;
      final userId = data['userId'] as String?;
      final name = (data['name'] as String?) ?? 'Peer';
      final isTyping = data['isTyping'] as bool? ?? false;
      if (channelId == null || userId == null || userId == circleMe?.userId) {
        return;
      }
      final timerKey = '$channelId::$userId';
      _typingExpiryTimers.remove(timerKey)?.cancel();

      final currentList = List<TypingUserModel>.from(
        typingByChannel[channelId] ?? const [],
      );
      currentList.removeWhere((t) => t.userId == userId);
      if (isTyping) {
        currentList.add(TypingUserModel(userId: userId, name: name));
        _typingExpiryTimers[timerKey] = Timer(const Duration(seconds: 4), () {
          final updated = List<TypingUserModel>.from(
            typingByChannel[channelId] ?? const [],
          );
          updated.removeWhere((t) => t.userId == userId);
          typingByChannel[channelId] = updated;
          _safeNotify();
        });
      }
      typingByChannel[channelId] = currentList;
      _safeNotify();
    });

    socket.on('call:incoming', (data) {
      if (data is! Map<String, dynamic>) return;
      final invite = IncomingCallInviteModel.fromJson(data);
      if (invite.callerId == circleMe?.userId) return;
      incomingCall = invite;
      unawaited(fetchActiveCalls());
      _safeNotify();
    });

    socket.on('call:ended', (data) {
      incomingCall = null;
      if (data is Map<String, dynamic>) {
        final endedSession = data['sessionId'] as String?;
        final endedChannel = data['channelId'] as String?;
        activeCalls = activeCalls
            .where(
              (c) => c.sessionId != endedSession && c.channelId != endedChannel,
            )
            .toList();
        if (focusedSessionId != null &&
            !activeCalls.any((c) => c.sessionId == focusedSessionId)) {
          focusedSessionId = activeCalls.firstOrNull?.sessionId;
        }
      } else {
        activeCalls = const [];
        focusedSessionId = null;
      }
      unawaited(fetchActiveCalls());
      _safeNotify();
    });

    socket.on('circle:call:transferred', (data) {
      if (data is Map<String, dynamic>) {
        final sessionId = data['sessionId'] as String?;
        final fromKey = data['fromDeviceKey'] as String?;
        final targetKey = data['targetDeviceKey'] as String?;
        final myKey = currentDeviceKey();
        if (sessionId != null && fromKey == myKey && targetKey != myKey) {
          activeCalls = activeCalls
              .where((c) => c.sessionId != sessionId)
              .toList();
          if (focusedSessionId == sessionId) {
            focusedSessionId = activeCalls.firstOrNull?.sessionId;
          }
          _safeNotify();
        }
      }
      unawaited(fetchActiveCalls());
    });

    socket.on('circle:call:state', (_) {
      unawaited(fetchActiveCalls());
    });

    socket.on('circle:thread:created', (data) {
      if (data is! Map<String, dynamic>) return;
      final thr = ChatThreadModel.fromJson(data);
      if (currentChannel != null && thr.channelId == currentChannel!.id) {
        if (!channelThreads.any((t) => t.id == thr.id)) {
          channelThreads = [thr, ...channelThreads];
          _safeNotify();
        }
      }
    });

    socket.on('circle:forum:post:created', (data) {
      if (data is! Map<String, dynamic>) return;
      final post = ForumPostModel.fromJson(data);
      if (currentChannel != null && post.channelId == currentChannel!.id) {
        if (!forumPosts.any((p) => p.id == post.id)) {
          forumPosts = [post, ...forumPosts];
          _safeNotify();
        }
      }
    });

    socket.on('circle:payment:updated', (data) {
      if (data is! Map<String, dynamic>) return;
      final rawPayment = data['paymentRequest'];
      if (rawPayment is! Map<String, dynamic>) return;
      final updated = ChatPaymentRequestModel.fromJson(rawPayment);
      final msgId = data['messageId'] as String?;
      messages = messages
          .map(
            (m) => (m.id == msgId || m.paymentRequest?.id == updated.id)
                ? m.copyWith(paymentRequest: updated)
                : m,
          )
          .toList();
      _safeNotify();
    });

    socket.on('circle:event:updated', (data) {
      if (data is! Map<String, dynamic>) return;
      final rawEvent = data['eventCard'];
      if (rawEvent is! Map<String, dynamic>) return;
      final updated = ChatEventCardModel.fromJson(rawEvent);
      final msgId = data['messageId'] as String?;
      final actorId = data['actorUserId'] as String?;
      messages = messages.map((m) {
        if (m.id != msgId && m.eventCard?.id != updated.id) return m;
        final preservedResponse = actorId != null && actorId == circleMe?.userId
            ? updated.myResponse
            : m.eventCard?.myResponse;
        return m.copyWith(
          eventCard: ChatEventCardModel(
            id: updated.id,
            channelId: updated.channelId,
            messageId: updated.messageId,
            creatorId: updated.creatorId,
            title: updated.title,
            description: updated.description,
            location: updated.location,
            startsAt: updated.startsAt,
            goingCount: updated.goingCount,
            maybeCount: updated.maybeCount,
            declinedCount: updated.declinedCount,
            myResponse: preservedResponse,
          ),
        );
      }).toList();
      _safeNotify();
    });

    socket.on('timetable:updated', (data) {
      if (_disposed) return;
      if (data is Map<String, dynamic>) {
        _timetableUpdatedCtrl.add(Map<String, dynamic>.from(data));
      } else {
        _timetableUpdatedCtrl.add(const <String, dynamic>{});
      }
    });
  }

  Future<void> fetchRooms() async {
    isLoadingChannels = true;
    errorMessage = null;
    _safeNotify();

    try {
      bool loadedFromCircle = false;
      try {
        final convRes = await dio.get<dynamic>(
          ApiEndpoints.circleConversations,
        );
        final convData = convRes.data;
        if (convData is Map<String, dynamic>) {
          final chData = convData['channels'];
          final dmData = convData['directs'];
          if (chData is List) {
            channels = chData
                .whereType<Map<String, dynamic>>()
                .map((j) => ChatChannelModel.fromJson(j, forceDirect: false))
                .toList();
          }
          if (dmData is List) {
            directChats = dmData
                .whereType<Map<String, dynamic>>()
                .map((j) => ChatChannelModel.fromJson(j, forceDirect: true))
                .toList();
          }
          loadedFromCircle = true;
        }
      } catch (_) {}

      if (!loadedFromCircle) {
        final responses = await Future.wait([
          dio.get<dynamic>(ApiEndpoints.channels),
          dio.get<dynamic>(ApiEndpoints.directChats),
        ]);

        final chData = responses[0].data;
        final dmData = responses[1].data;

        if (chData is List) {
          channels = chData
              .whereType<Map<String, dynamic>>()
              .map((j) => ChatChannelModel.fromJson(j, forceDirect: false))
              .toList();
        }

        if (dmData is List) {
          directChats = dmData
              .whereType<Map<String, dynamic>>()
              .map((j) => ChatChannelModel.fromJson(j, forceDirect: true))
              .toList();
        }
      }

      if (currentChannel == null) {
        if (channels.isNotEmpty) {
          await selectChannel(channels.first);
        } else if (directChats.isNotEmpty) {
          await selectChannel(directChats.first);
        }
      }
    } catch (_) {
      errorMessage = 'Could not sync campus channels. Pull down to retry.';
    } finally {
      isLoadingChannels = false;
      _safeNotify();
    }
  }

  Future<void> selectChannel(ChatChannelModel channel) async {
    final prev = currentChannel;
    if (prev != null && prev.id != channel.id) {
      _socket?.emit('leaveChannel', prev.id);
    }

    currentChannel = channel.copyWith(unreadCount: 0);
    // Optimistically clear unread badge locally for instant cross-platform feedback
    channels = channels
        .map((c) => c.id == channel.id ? c.copyWith(unreadCount: 0) : c)
        .toList();
    directChats = directChats
        .map((c) => c.id == channel.id ? c.copyWith(unreadCount: 0) : c)
        .toList();
    isLoadingMessages = !_isDetachedTestClient;
    activeThread = null;
    currentChannelPermissions = channel.effectivePermissions;
    errorMessage = null;

    if (!_isDetachedTestClient) {
      messages = const [];
      hasMoreMessages = false;
      _nextCursor = null;
      threadMessages = const [];
      forumPosts = const [];
    }
    _safeNotify();

    _socket?.emit('joinChannel', channel.id);

    if (_isDetachedTestClient) {
      return;
    }

    if (channel.communityId != null) {
      unawaited(fetchEffectivePermissions(channel.id));
    }
    if (channel.type.toUpperCase() == 'FORUM') {
      unawaited(fetchForumPosts(channel.id));
    }

    try {
      final response = await dio.get<dynamic>(
        ApiEndpoints.circleConversationMessages(channel.id),
        queryParameters: {'limit': 40},
      );
      if (response.data is Map<String, dynamic>) {
        final payload = response.data as Map<String, dynamic>;
        final rawList = payload['messages'];
        if (rawList is List) {
          messages = rawList
              .whereType<Map<String, dynamic>>()
              .map(ChatMessageModel.fromJson)
              .toList();
        }
        hasMoreMessages = payload['hasMore'] as bool? ?? false;
        _nextCursor = payload['nextCursor'] as String?;
      }
    } catch (_) {
      try {
        final legacyRes = await dio.get<dynamic>(
          '${ApiEndpoints.channels}/${channel.id}/messages',
          queryParameters: {'limit': 60},
        );
        if (legacyRes.data is List) {
          messages = (legacyRes.data as List)
              .whereType<Map<String, dynamic>>()
              .map(ChatMessageModel.fromJson)
              .toList();
        }
      } catch (_) {
        errorMessage = 'Unable to load message history.';
      }
    } finally {
      isLoadingMessages = false;
      // Advance cross-device MongoDB/SQL read pointer to the newest loaded message
      if (messages.isNotEmpty && currentChannel?.id == channel.id) {
        markRead(messages.last.id);
      }
      _safeNotify();
    }

    // Load saved server draft if none locally cached yet
    try {
      final draftRes = await dio.get<dynamic>(
        ApiEndpoints.circleConversationDraft(channel.id),
      );
      if (draftRes.data is Map<String, dynamic>) {
        final content =
            (draftRes.data as Map<String, dynamic>)['content'] as String?;
        if (content != null &&
            content.isNotEmpty &&
            (draftsByChannel[channel.id] ?? '').isEmpty) {
          draftsByChannel[channel.id] = content;
          _safeNotify();
        }
      }
    } catch (_) {
      // Optional draft fetch
    }
  }

  Future<void> loadOlderMessages() async {
    final channel = currentChannel;
    final cursor = _nextCursor;
    if (channel == null ||
        cursor == null ||
        !hasMoreMessages ||
        isLoadingOlder) {
      return;
    }
    isLoadingOlder = true;
    _safeNotify();
    try {
      final response = await dio.get<dynamic>(
        ApiEndpoints.circleConversationMessages(channel.id),
        queryParameters: {'cursor': cursor, 'limit': 40},
      );
      if (response.data is Map<String, dynamic>) {
        final payload = response.data as Map<String, dynamic>;
        final older = (payload['messages'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ChatMessageModel.fromJson)
            .toList();
        final existingIds = messages.map((m) => m.id).toSet();
        final merged = [
          ...older.where((m) => !existingIds.contains(m.id)),
          ...messages,
        ];
        messages = merged;
        hasMoreMessages = payload['hasMore'] as bool? ?? false;
        _nextCursor = payload['nextCursor'] as String?;
      }
    } catch (_) {
      // Keep loaded messages intact on failure
    } finally {
      isLoadingOlder = false;
      _safeNotify();
    }
  }

  Future<void> sendMessage(
    String content, {
    String? replyToId,
    String? fileUrl,
    String? fileType,
    String? fileName,
    int? fileSize,
    String? messageType,
    Map<String, dynamic>? metadata,
  }) async {
    final trimmed = content.trim();
    final channel = currentChannel;
    final hasAttachment = fileUrl != null && fileUrl.trim().isNotEmpty;
    final hasRichMetadata = metadata != null && metadata.isNotEmpty;
    if ((trimmed.isEmpty && !hasAttachment && !hasRichMetadata) ||
        channel == null ||
        isChannelReadOnly) {
      return;
    }

    final clientMessageId = _generateClientMessageId();
    draftsByChannel[channel.id] = '';
    unawaited(_persistDraftNow(channel.id, '', null));
    emitTyping(false);

    if (channel.slowModeSeconds > 0 &&
        !(currentChannelPermissions?.isOwner ?? false) &&
        !(currentChannelPermissions?.isAdmin ?? false) &&
        !(currentChannelPermissions?.canManageMessages ?? false)) {
      slowCooldownUntil = DateTime.now().add(
        Duration(seconds: channel.slowModeSeconds),
      );
      _safeNotify();
    }

    final payload = <String, dynamic>{
      'channelId': channel.id,
      'content': trimmed,
      'clientMessageId': clientMessageId,
      'replyToId': ?replyToId,
      'fileUrl': ?fileUrl,
      'fileType': ?fileType,
      'fileName': ?fileName,
      'fileSize': ?fileSize,
      'messageType': ?messageType,
      'metadata': ?metadata,
    };

    if (_socket != null && _socket!.connected) {
      final ackCompleter = Completer<bool>();
      _socket!.emitWithAck(
        'circle:message:send',
        payload,
        ack: (dynamic ackRes) {
          if (!ackCompleter.isCompleted) {
            final ok = ackRes is! Map || ackRes['error'] == null;
            ackCompleter.complete(ok);
          }
        },
      );
      final socketDelivered = await Future.any<bool>([
        ackCompleter.future,
        Future<bool>.delayed(const Duration(milliseconds: 3500), () => false),
      ]);
      if (socketDelivered) {
        return;
      }
    }

    await _sendViaRestFallback(
      channel.id,
      content: trimmed,
      clientMessageId: clientMessageId,
      replyToId: replyToId,
      fileUrl: fileUrl,
      fileType: fileType,
      fileName: fileName,
      fileSize: fileSize,
      messageType: messageType,
      metadata: metadata,
    );
  }

  Future<Map<String, dynamic>?> uploadAttachmentBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    final res = await dio.post<dynamic>(ApiEndpoints.upload, data: formData);
    final data = res.data;
    if (data is Map<String, dynamic> && data['fileUrl'] != null) {
      return data;
    }
    return null;
  }

  Future<String?> uploadAndSendAttachment({
    required Uint8List bytes,
    required String fileName,
    String caption = '',
    String? replyToId,
    String? messageTypeOverride,
    Map<String, dynamic>? metadata,
  }) async {
    final channel = currentChannel;
    if (channel == null || isChannelReadOnly) {
      return 'Select a channel before sharing attachments.';
    }
    try {
      final data = await uploadAttachmentBytes(
        bytes: bytes,
        fileName: fileName,
      );
      if (data == null) {
        return 'Upload did not return a valid attachment URL.';
      }
      final serverFileType = data['fileType']?.toString();
      await sendMessage(
        caption,
        replyToId: replyToId,
        fileUrl: data['fileUrl'].toString(),
        fileType: messageTypeOverride ?? serverFileType,
        fileName: data['fileName']?.toString() ?? fileName,
        fileSize: data['fileSize'] is num
            ? (data['fileSize'] as num).toInt()
            : bytes.length,
        messageType: messageTypeOverride ?? serverFileType,
        metadata: metadata,
      );
      return null;
    } on DioException catch (e) {
      final data = e.response?.data;
      final serverMsg = data is Map<String, dynamic>
          ? data['message']?.toString()
          : null;
      return serverMsg ?? 'Could not upload attachment.';
    } catch (e) {
      return 'Could not upload attachment ($e).';
    }
  }

  Future<void> _sendViaRestFallback(
    String channelId, {
    required String content,
    required String clientMessageId,
    String? replyToId,
    String? fileUrl,
    String? fileType,
    String? fileName,
    int? fileSize,
    String? messageType,
    Map<String, dynamic>? metadata,
  }) async {
    final body = <String, dynamic>{
      'content': content,
      'clientMessageId': clientMessageId,
      'replyToId': ?replyToId,
      'fileUrl': ?fileUrl,
      'fileType': ?fileType,
      'fileName': ?fileName,
      'fileSize': ?fileSize,
      'messageType': ?messageType,
      'metadata': ?metadata,
    };
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleConversationMessages(channelId),
        data: body,
      );
      _appendSentRestMessage(res.data, clientMessageId);
      return;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        try {
          final legacyRes = await dio.post<dynamic>(
            '${ApiEndpoints.channels}/${Uri.encodeComponent(channelId)}/messages',
            data: body,
          );
          _appendSentRestMessage(legacyRes.data, clientMessageId);
          return;
        } on DioException catch (legacyErr) {
          final data = legacyErr.response?.data;
          final serverMsg = data is Map<String, dynamic>
              ? data['message']?.toString()
              : null;
          errorMessage =
              serverMsg ?? 'Failed to send message. Check connection.';
          _safeNotify();
          return;
        }
      }
      final data = e.response?.data;
      final serverMsg = data is Map<String, dynamic>
          ? data['message']?.toString()
          : null;
      errorMessage = serverMsg ?? 'Failed to send message. Check connection.';
      _safeNotify();
    } catch (_) {
      errorMessage = 'Failed to send message. Check connection.';
      _safeNotify();
    }
  }

  void _appendSentRestMessage(dynamic raw, String clientMessageId) {
    if (raw is Map<String, dynamic>) {
      final created = ChatMessageModel.fromJson(raw);
      if (!messages.any(
        (m) => m.id == created.id || m.clientMessageId == clientMessageId,
      )) {
        messages = [...messages, created];
        _safeNotify();
      }
    }
  }

  void editMessage(String messageId, String newContent) {
    final channel = currentChannel;
    final trimmed = newContent.trim();
    if (channel == null || trimmed.isEmpty) return;

    messages = messages
        .map(
          (m) => m.id == messageId
              ? m.copyWith(content: trimmed, isEdited: true)
              : m,
        )
        .toList();
    _safeNotify();

    if (_socket != null && _socket!.connected) {
      _socket!.emit('edit_message', {
        'messageId': messageId,
        'channelId': channel.id,
        'content': trimmed,
      });
    } else {
      unawaited(
        dio
            .patch<dynamic>(
              ApiEndpoints.circleMessageById(messageId),
              data: {'content': trimmed},
            )
            .catchError((_) => Response(requestOptions: RequestOptions())),
      );
    }
  }

  void deleteMessage(String messageId, {String mode = 'SOFT'}) {
    final channel = currentChannel;
    if (channel == null) return;

    messages = messages
        .map(
          (m) => m.id == messageId
              ? m.copyWith(
                  content: '🚫 This message was deleted',
                  isDeleted: true,
                )
              : m,
        )
        .toList();
    _safeNotify();

    if (_socket != null && _socket!.connected) {
      _socket!.emit('delete_message', {
        'messageId': messageId,
        'channelId': channel.id,
        'mode': mode,
      });
    } else {
      unawaited(
        dio
            .delete<dynamic>(ApiEndpoints.circleMessageById(messageId))
            .catchError((_) => Response(requestOptions: RequestOptions())),
      );
    }
  }

  void saveDraft(String channelId, String content, {String? replyToId}) {
    draftsByChannel[channelId] = content;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 450), () {
      unawaited(_persistDraftNow(channelId, content, replyToId));
    });
  }

  Future<void> _persistDraftNow(
    String channelId,
    String content,
    String? replyToId,
  ) async {
    if (_isDetachedTestClient) return;
    try {
      await dio.put<dynamic>(
        ApiEndpoints.circleConversationDraft(channelId),
        data: {'content': content, 'replyToId': ?replyToId},
      );
    } catch (_) {
      // Draft persistence best-effort when offline
    }
  }

  void emitTyping(bool isTyping) {
    final channel = currentChannel;
    if (channel == null || _socket == null || !_socket!.connected) return;
    _socket!.emit(isTyping ? 'circle:typing:start' : 'circle:typing:stop', {
      'channelId': channel.id,
    });
  }

  void markRead(String messageId) {
    final channel = currentChannel;
    if (channel == null || _markedReadIds.contains(messageId)) return;
    _markedReadIds.add(messageId);
    if (_socket != null && _socket!.connected) {
      _socket!.emit('circle:read:update', {
        'channelId': channel.id,
        'messageId': messageId,
      });
    } else if (!_isDetachedTestClient) {
      unawaited(
        dio
            .post<dynamic>(
              ApiEndpoints.circleConversationRead(channel.id),
              data: {'messageId': messageId},
            )
            .catchError(
              (_) =>
                  Response<dynamic>(requestOptions: RequestOptions(path: '')),
            ),
      );
    }
  }

  Future<String?> createChannel(String name, {String? description}) async {
    try {
      final response = await dio.post<dynamic>(
        ApiEndpoints.channels,
        data: {
          'name': name.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
        },
      );
      if (response.data is Map<String, dynamic>) {
        final created = ChatChannelModel.fromJson(
          response.data as Map<String, dynamic>,
          forceDirect: false,
        );
        channels = [...channels, created];
        await selectChannel(created);
        return null;
      }
      return 'Unexpected response creating channel.';
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not create channel.';
    } catch (_) {
      return 'Could not create channel.';
    }
  }

  Future<String?> startDirectChat(
    String identifier, {
    String? targetUserId,
    String? username,
    String? friendEmail,
  }) async {
    try {
      final cleanId = targetUserId?.trim();
      final cleanHandle = username?.trim().replaceFirst(RegExp(r'^@+'), '');
      final cleanEmail = friendEmail?.trim();
      final trimmed = identifier.trim();

      final payload = <String, dynamic>{};
      if (cleanId != null && cleanId.isNotEmpty) {
        payload['targetUserId'] = cleanId;
      } else if (cleanHandle != null && cleanHandle.isNotEmpty) {
        payload['username'] = cleanHandle;
      } else if (cleanEmail != null && cleanEmail.isNotEmpty) {
        payload['friendEmail'] = cleanEmail;
      } else if (trimmed.contains('@') &&
          trimmed.contains('.') &&
          !trimmed.startsWith('@')) {
        payload['friendEmail'] = trimmed;
      } else if (trimmed.isNotEmpty) {
        payload['username'] = trimmed.replaceFirst(RegExp(r'^@+'), '');
      } else {
        return 'Enter a @username or campus email.';
      }

      final response = await dio.post<dynamic>(
        ApiEndpoints.directChats,
        data: payload,
      );
      await fetchRooms();
      if (response.data is Map<String, dynamic>) {
        final channelId =
            (response.data as Map<String, dynamic>)['id'] as String?;
        if (channelId != null) {
          final match = directChats.where((c) => c.id == channelId).firstOrNull;
          if (match != null) {
            await selectChannel(match);
          }
        }
      }
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Peer not found on your campus.';
    } catch (_) {
      return 'Failed to start direct chat.';
    }
  }

  void toggleReaction(String messageId, String emoji) {
    // Immediate optimistic summary update
    messages = messages.map((msg) {
      if (msg.id != messageId) return msg;
      final list = List<ReactionSummaryModel>.from(msg.reactionsSummary);
      final idx = list.indexWhere((r) => r.emoji == emoji);
      if (idx != -1) {
        final curr = list[idx];
        final nextCount = curr.reactedByMe ? curr.count - 1 : curr.count + 1;
        if (nextCount <= 0) {
          list.removeAt(idx);
        } else {
          list[idx] = ReactionSummaryModel(
            emoji: emoji,
            count: nextCount,
            reactedByMe: !curr.reactedByMe,
          );
        }
      } else {
        list.add(
          ReactionSummaryModel(emoji: emoji, count: 1, reactedByMe: true),
        );
      }
      return msg.copyWith(reactionsSummary: list);
    }).toList();

    final map = Map<String, int>.from(reactions[messageId] ?? const {});
    map[emoji] = (map[emoji] ?? 0) + 1;
    reactions[messageId] = map;
    _safeNotify();

    unawaited(_persistReaction(messageId, emoji));
  }

  Future<void> _persistReaction(String messageId, String emoji) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleMessageReactions(messageId),
        data: {'emoji': emoji},
      );
      if (res.data is Map<String, dynamic>) {
        final rawSummary =
            (res.data as Map<String, dynamic>)['reactionsSummary'];
        if (rawSummary is List) {
          final summary = rawSummary
              .whereType<Map<String, dynamic>>()
              .map(ReactionSummaryModel.fromJson)
              .toList();
          messages = messages
              .map(
                (m) => m.id == messageId
                    ? m.copyWith(reactionsSummary: summary)
                    : m,
              )
              .toList();
          _safeNotify();
        }
      }
    } catch (_) {
      // Keep local state in test/offline runs
    }
  }

  void togglePin(String messageId) {
    final currentlyPinned = isPinned(messageId);
    final channelId = currentChannel?.id;
    if (channelId != null) {
      final currentSet = Set<String>.from(
        pinnedMessageIds[channelId] ?? const {},
      );
      if (currentlyPinned) {
        currentSet.remove(messageId);
      } else {
        currentSet.add(messageId);
      }
      pinnedMessageIds[channelId] = currentSet;
    }

    messages = messages
        .map(
          (m) => m.id == messageId ? m.copyWith(isPinned: !currentlyPinned) : m,
        )
        .toList();
    _safeNotify();

    if (_isDetachedTestClient) return;
    unawaited(
      (currentlyPinned
              ? dio.delete<dynamic>(ApiEndpoints.circleMessagePin(messageId))
              : dio.post<dynamic>(
                  ApiEndpoints.circleMessagePin(messageId),
                  data: {},
                ))
          .catchError(
            (_) => Response<dynamic>(requestOptions: RequestOptions(path: '')),
          ),
    );
  }

  bool isPinned(String messageId) {
    if (messages.any((m) => m.id == messageId && m.isPinned)) return true;
    final channelId = currentChannel?.id;
    if (channelId == null) return false;
    return pinnedMessageIds[channelId]?.contains(messageId) ?? false;
  }

  Future<String?> toggleSave(String messageId, {String? note}) async {
    final target = messages.where((m) => m.id == messageId).firstOrNull;
    final currentlySaved =
        target?.isSaved ?? savedItems.any((s) => s.message.id == messageId);

    messages = messages
        .map(
          (m) => m.id == messageId ? m.copyWith(isSaved: !currentlySaved) : m,
        )
        .toList();
    if (currentlySaved) {
      savedItems = savedItems.where((s) => s.message.id != messageId).toList();
    } else if (target != null) {
      savedItems = [
        SavedMessageRecordModel(
          id: 'local-$messageId',
          channelId: target.channelId,
          note: note,
          savedAt: DateTime.now(),
          message: target.copyWith(isSaved: true),
        ),
        ...savedItems,
      ];
    }
    _safeNotify();

    if (_isDetachedTestClient) return null;
    try {
      if (currentlySaved) {
        await dio.delete<dynamic>(ApiEndpoints.circleMessageSave(messageId));
      } else {
        await dio.post<dynamic>(
          ApiEndpoints.circleMessageSave(messageId),
          data: {
            if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          },
        );
      }
      return null;
    } catch (_) {
      return 'Could not sync bookmark.';
    }
  }

  Future<void> fetchSavedMessages() async {
    if (_isDetachedTestClient) return;
    isLoadingSaved = true;
    _safeNotify();
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.circleSaved);
      if (res.data is List) {
        savedItems = (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(SavedMessageRecordModel.fromJson)
            .toList();
      }
    } catch (_) {
      // Keep currently cached bookmarks when offline
    } finally {
      isLoadingSaved = false;
      _safeNotify();
    }
  }

  Future<String?> forwardMessage(
    String messageId,
    String targetChannelId,
  ) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleMessageForward(messageId),
        data: {'targetChannelId': targetChannelId},
      );
      if (res.data is Map<String, dynamic> &&
          currentChannel?.id == targetChannelId) {
        final forwarded = ChatMessageModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        if (!messages.any((m) => m.id == forwarded.id)) {
          messages = [...messages, forwarded];
          _safeNotify();
        }
      }
      return null;
    } catch (_) {
      return 'Unable to forward message.';
    }
  }

  static String currentPlatformCode() {
    if (kIsWeb) return 'WEB';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'ANDROID';
      case TargetPlatform.iOS:
        return 'IOS';
      case TargetPlatform.windows:
        return 'WINDOWS';
      case TargetPlatform.macOS:
        return 'MACOS';
      case TargetPlatform.linux:
        return 'LINUX';
      case TargetPlatform.fuchsia:
        return 'WEB';
    }
  }

  static String currentDeviceKey() =>
      'northstar-${currentPlatformCode().toLowerCase()}-client';

  static String currentDeviceName() {
    switch (currentPlatformCode()) {
      case 'ANDROID':
        return 'Northstar Android Mobile';
      case 'IOS':
        return 'Northstar iOS Mobile';
      case 'WINDOWS':
        return 'Northstar Windows Desktop';
      case 'MACOS':
        return 'Northstar macOS Desktop';
      case 'LINUX':
        return 'Northstar Linux Desktop';
      default:
        return 'Northstar Flutter Web';
    }
  }

  Future<void> fetchActiveCalls() async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.circleCallsActive);
      if (res.data is List) {
        availableRemoteCalls = (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(ActiveCallSessionModel.fromJson)
            .toList();
        _safeNotify();
      }
    } catch (_) {
      // Non-blocking if offline
    }
  }

  void setDefaultNetworkProfile(CallNetworkProfile profile) {
    defaultNetworkProfile = profile;
    _safeNotify();
  }

  void setCallMinimized(bool minimized) {
    isCallMinimized = minimized;
    _safeNotify();
  }

  void focusOrAddLocalCall(ActiveLocalCallEntry entry) {
    final held = activeCalls.map((c) => c.copyWith(isOnHold: true)).toList();
    final idx = held.indexWhere(
      (c) => c.sessionId == entry.sessionId || c.channelId == entry.channelId,
    );
    if (idx != -1) {
      held[idx] = entry.copyWith(isOnHold: false);
      activeCalls = held;
    } else {
      activeCalls = [...held, entry.copyWith(isOnHold: false)];
    }
    focusedSessionId = entry.sessionId;
    isCallMinimized = false;
    _safeNotify();
  }

  Future<String?> startOrJoinCall({
    required ChatChannelModel channel,
    bool isVideo = true,
    CallNetworkProfile? networkProfile,
  }) async {
    final existing = activeCalls
        .where((c) => c.channelId == channel.id)
        .firstOrNull;
    if (existing != null) {
      switchFocusedCall(existing.sessionId);
      return null;
    }

    final profile = networkProfile ?? defaultNetworkProfile;
    final mode = channel.isDirect ? 'DIRECT_ONE_TO_ONE' : 'GROUP_CALL';
    final title = channel.isDirect ? channel.displayTitle : '# ${channel.name}';

    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCallsStart,
        data: {
          'channelId': channel.id,
          if (channel.isDirect && channel.friend != null)
            'targetUserId': channel.friend!.id,
          'mode': mode,
          'isVideo': isVideo,
          'qualityMode': profile.apiValue,
          'deviceKey': currentDeviceKey(),
          'platform': currentPlatformCode(),
        },
      );

      final tokenRes = await dio.get<dynamic>(
        ApiEndpoints.circleCallToken(channel.id),
        queryParameters: {
          'deviceKey': currentDeviceKey(),
          'platform': currentPlatformCode(),
          'networkProfile': profile.apiValue,
        },
      );

      final payload = tokenRes.data is Map<String, dynamic>
          ? tokenRes.data as Map<String, dynamic>
          : <String, dynamic>{};
      final sessionMap = payload['session'] is Map<String, dynamic>
          ? payload['session'] as Map<String, dynamic>
          : <String, dynamic>{};

      final sessionId = (sessionMap['id'] as String?) ?? 'campus-${channel.id}';
      final roomName =
          (payload['roomName'] as String?) ??
          (sessionMap['roomName'] as String?) ??
          'campus-${channel.id}';
      final token = payload['token'] as String?;
      final serverUrl = payload['serverUrl'] as String?;
      final identity = payload['identity'] as String?;

      final entry = ActiveLocalCallEntry(
        sessionId: sessionId,
        channelId: channel.id,
        roomName: roomName,
        title: title,
        mode: (sessionMap['mode'] as String?) ?? mode,
        isVideo: isVideo,
        networkProfile: profile,
        isOnHold: false,
        isDirect: channel.isDirect,
        token: token,
        serverUrl: serverUrl,
        identity: identity,
      );

      focusOrAddLocalCall(entry);
      unawaited(fetchActiveCalls());
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return _startLegacyLiveKitCall(
          channel: channel,
          title: title,
          mode: mode,
          isVideo: isVideo,
          profile: profile,
        );
      }
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not connect call right now.';
    } catch (_) {
      return 'Could not connect call right now.';
    }
  }

  Future<String?> _startLegacyLiveKitCall({
    required ChatChannelModel channel,
    required String title,
    required String mode,
    required bool isVideo,
    required CallNetworkProfile profile,
  }) async {
    try {
      final roomName = 'campus-${channel.id}';
      final meId = circleMe?.userId;
      final meName = circleMe?.fullName;
      final res = await dio.get<dynamic>(
        ApiEndpoints.liveKitToken,
        queryParameters: {
          'room': roomName,
          if (meId != null && meId.isNotEmpty)
            'userId': '$meId::${currentDeviceKey()}',
          'deviceKey': currentDeviceKey(),
          'username': meName ?? 'Campus Peer',
        },
      );
      final data = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : <String, dynamic>{};
      final token = data['token'] as String?;
      if (token == null || token.isEmpty) {
        return 'Unable to obtain call token.';
      }
      const fallbackUrl = String.fromEnvironment(
        'LIVEKIT_URL',
        defaultValue: 'wss://northstar-workspace-1d4bpd9g.livekit.cloud',
      );
      focusOrAddLocalCall(
        ActiveLocalCallEntry(
          sessionId: roomName,
          channelId: channel.id,
          roomName: roomName,
          title: title,
          mode: mode,
          isVideo: isVideo,
          networkProfile: profile,
          isOnHold: false,
          isDirect: channel.isDirect,
          token: token,
          serverUrl: (data['serverUrl'] as String?) ?? fallbackUrl,
          identity: meId,
        ),
      );
      _socket?.emit('call:offer', {
        'channelId': channel.id,
        if (channel.isDirect && channel.friend != null)
          'targetUserId': channel.friend!.id,
        'callerName': meName ?? 'Campus Peer',
        'callerId': (meId != null && meId.isNotEmpty) ? meId : 'anonymous',
        'roomName': roomName,
        'isVideo': isVideo,
      });
      return null;
    } catch (_) {
      return 'Could not connect call right now.';
    }
  }

  Future<String?> joinRemoteSession(ActiveCallSessionModel session) async {
    final matchingChannel = [
      ...channels,
      ...directChats,
    ].where((c) => c.id == session.channelId).firstOrNull;
    final channel =
        matchingChannel ??
        ChatChannelModel(
          id: session.channelId,
          name: session.channelName,
          isDirect: session.isDirect,
        );
    return startOrJoinCall(
      channel: channel,
      isVideo: session.isVideo,
      networkProfile: defaultNetworkProfile,
    );
  }

  Future<String?> transferCallHere(ActiveCallSessionModel session) async {
    try {
      final myKey = currentDeviceKey();
      final otherDevice = session.joinedDevices
          .where((d) => d.deviceKey != myKey)
          .firstOrNull;

      final res = await dio.post<dynamic>(
        ApiEndpoints.circleCallTransfer(session.id),
        data: {
          if (otherDevice != null) 'fromDeviceKey': otherDevice.deviceKey,
          'targetDeviceKey': myKey,
          'platform': currentPlatformCode(),
        },
      );
      final payload = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : <String, dynamic>{};

      final entry = ActiveLocalCallEntry(
        sessionId: session.id,
        channelId: session.channelId,
        roomName: session.roomName,
        title: session.isDirect ? 'Direct Call' : '# ${session.channelName}',
        mode: session.mode,
        isVideo: session.isVideo,
        networkProfile: defaultNetworkProfile,
        isOnHold: false,
        isDirect: session.isDirect,
        token: payload['token'] as String?,
        serverUrl: payload['serverUrl'] as String?,
        identity: payload['identity'] as String?,
      );
      focusOrAddLocalCall(entry);
      unawaited(fetchActiveCalls());
      return null;
    } catch (_) {
      return 'Unable to transfer call to this device.';
    }
  }

  void switchFocusedCall(String sessionId) {
    activeCalls = activeCalls.map((c) {
      final nextHold = c.sessionId != sessionId;
      if (c.isOnHold != nextHold) {
        unawaited(_patchCallParticipant(c.sessionId, {'isOnHold': nextHold}));
      }
      return c.copyWith(isOnHold: nextHold);
    }).toList();
    focusedSessionId = sessionId;
    isCallMinimized = false;
    _safeNotify();
  }

  void toggleHoldCall(String sessionId) {
    activeCalls = activeCalls.map((c) {
      if (c.sessionId != sessionId) return c;
      final nextHold = !c.isOnHold;
      unawaited(_patchCallParticipant(sessionId, {'isOnHold': nextHold}));
      return c.copyWith(isOnHold: nextHold);
    }).toList();
    _safeNotify();
  }

  void setCallNetworkProfile(String sessionId, CallNetworkProfile profile) {
    activeCalls = activeCalls
        .map(
          (c) => c.sessionId == sessionId
              ? c.copyWith(networkProfile: profile)
              : c,
        )
        .toList();
    unawaited(
      _patchCallParticipant(sessionId, {'networkProfile': profile.apiValue}),
    );
    _safeNotify();
  }

  Future<void> _patchCallParticipant(
    String sessionId,
    Map<String, dynamic> patch,
  ) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.circleCallParticipant(sessionId),
        data: {'deviceKey': currentDeviceKey(), ...patch},
      );
    } catch (_) {
      // Non-fatal state sync
    }
  }

  Future<void> leaveCall(String sessionId, {bool endForAll = false}) async {
    activeCalls = activeCalls.where((c) => c.sessionId != sessionId).toList();
    if (focusedSessionId == sessionId) {
      focusedSessionId = activeCalls.firstOrNull?.sessionId;
    }
    _safeNotify();

    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCallLeave(sessionId),
        data: {'deviceKey': currentDeviceKey(), 'endForAll': endForAll},
      );
      await fetchActiveCalls();
    } catch (_) {
      // Best-effort cleanup
    }
  }

  Future<void> acceptIncomingCall() async {
    final invite = incomingCall;
    incomingCall = null;
    _safeNotify();
    if (invite == null) return;
    final matching = [
      ...channels,
      ...directChats,
    ].where((c) => c.id == invite.channelId).firstOrNull;
    final channel =
        matching ??
        ChatChannelModel(
          id: invite.channelId,
          name: invite.callerName,
          isDirect: invite.mode == 'DIRECT_ONE_TO_ONE',
        );
    await startOrJoinCall(channel: channel, isVideo: invite.isVideo);
  }

  void rejectIncomingCall() {
    final invite = incomingCall;
    incomingCall = null;
    if (invite != null) {
      _socket?.emit('call:reject', {'channelId': invite.channelId});
    }
    _safeNotify();
  }

  Future<void> fetchCircleMe() async {
    isLoadingCircle = true;
    _safeNotify();
    try {
      final results = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.circleMe),
        dio.get<dynamic>(ApiEndpoints.circleDevices),
        dio.get<dynamic>(ApiEndpoints.circleBlocks),
      ]);
      final meData = results[0].data;
      if (meData is Map<String, dynamic>) {
        circleMe = CircleMeModel.fromJson(meData);
      }
      final devData = results[1].data;
      if (devData is List) {
        devices = devData
            .whereType<Map<String, dynamic>>()
            .map(CircleDeviceModel.fromJson)
            .toList();
      }
      final blkData = results[2].data;
      if (blkData is List) {
        blockedUsers = blkData
            .whereType<Map<String, dynamic>>()
            .map(BlockedUserModel.fromJson)
            .toList();
      }
    } catch (_) {
      // Keep non-fatal fallback if session is unauthenticated or offline
    } finally {
      isLoadingCircle = false;
      _safeNotify();
    }
  }

  Future<void> registerCurrentDevice() async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleDevices,
        data: {
          'deviceKey': currentDeviceKey(),
          'platform': currentPlatformCode(),
          'deviceName': currentDeviceName(),
        },
      );
    } catch (_) {
      // Non-blocking device registration
    }
  }

  Future<String?> updateCircleProfile({
    String? fullName,
    String? bio,
    String? avatarUrl,
    String? status,
    String? customText,
  }) async {
    try {
      final res = await dio.patch<dynamic>(
        ApiEndpoints.circleProfile,
        data: {
          if (fullName != null && fullName.trim().isNotEmpty)
            'fullName': fullName.trim(),
          if (bio != null) 'bio': bio.trim(),
          if (avatarUrl != null) 'avatarUrl': avatarUrl.trim(),
          'status': ?status,
          if (customText != null) 'customText': customText.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        circleMe = CircleMeModel.fromJson(res.data as Map<String, dynamic>);
      }
      if (status != null || customText != null) {
        if (!isConnected && status != 'OFFLINE') {
          unawaited(_connectSocket(forceRefreshToken: true));
        }
        _socket?.emit('circle:presence:update', {
          'status': ?status,
          if (customText != null) 'customText': customText.trim(),
        });
      }
      _safeNotify();
      return null;
    } catch (_) {
      return 'Could not update Circle profile right now.';
    }
  }

  Future<String?> updateCirclePreferences(Map<String, dynamic> patch) async {
    try {
      final res = await dio.patch<dynamic>(
        ApiEndpoints.circlePreferences,
        data: patch,
      );
      if (res.data is Map<String, dynamic> && circleMe != null) {
        circleMe = CircleMeModel(
          userId: circleMe!.userId,
          email: circleMe!.email,
          username: circleMe!.username,
          fullName: circleMe!.fullName,
          bio: circleMe!.bio,
          presence: circleMe!.presence,
          preferences: CirclePreferencesModel.fromJson(
            res.data as Map<String, dynamic>,
          ),
        );
      }
      _safeNotify();
      return null;
    } catch (_) {
      return 'Could not save privacy settings.';
    }
  }

  Future<String?> revokeDevice(String deviceId) async {
    try {
      await dio.delete<dynamic>(ApiEndpoints.circleDeviceById(deviceId));
      devices = devices.where((d) => d.id != deviceId).toList();
      _safeNotify();
      return null;
    } catch (_) {
      return 'Failed to revoke device.';
    }
  }

  Future<String?> blockUser(String targetUserId) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleBlockUser(targetUserId),
        data: {},
      );
      await fetchCircleMe();
      return null;
    } catch (_) {
      return 'Failed to block user.';
    }
  }

  Future<String?> unblockUser(String targetUserId) async {
    try {
      await dio.delete<dynamic>(ApiEndpoints.circleBlockUser(targetUserId));
      blockedUsers = blockedUsers
          .where((b) => b.blockedId != targetUserId)
          .toList();
      _safeNotify();
      return null;
    } catch (_) {
      return 'Failed to unblock user.';
    }
  }

  Future<void> searchUsers([String query = '']) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleSearchUsers,
        queryParameters: {
          if (query.trim().isNotEmpty) 'q': query.trim(),
          'limit': 24,
        },
      );
      final data = res.data;
      if (data is List) {
        directoryUsers = data
            .whereType<Map<String, dynamic>>()
            .map(CircleSearchUserModel.fromJson)
            .toList();
      }
    } catch (_) {
      directoryUsers = const [];
    }
    _safeNotify();
  }

  Future<List<Map<String, dynamic>>> searchLocations(
    String query, {
    int limit = 8,
  }) async {
    try {
      final q = query.trim();
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleLocationsSearch,
        queryParameters: {if (q.isNotEmpty) 'q': q, 'limit': limit},
      );
      final data = res.data;
      if (data is Map<String, dynamic> && data['results'] is List) {
        return (data['results'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
      // Fallback handled cleanly in caller sheet
    }
    return const [];
  }

  Future<Map<String, dynamic>?> reverseLocation(double lat, double lng) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleLocationsReverse,
        queryParameters: {'lat': lat, 'lng': lng},
      );
      if (res.data is Map) {
        return Map<String, dynamic>.from(res.data as Map);
      }
    } catch (_) {}
    return null;
  }

  Future<({int sentCount, String? error})> sendLocationShare({
    required String label,
    String address = '',
    required double lat,
    required double lng,
    bool isLive = false,
    int? accuracyMeters,
    String? source,
    bool includeCurrentChannel = true,
    List<String> recipientUserIds = const [],
    String? replyToId,
  }) async {
    final activeChannelId = includeCurrentChannel ? currentChannel?.id : null;
    if ((activeChannelId == null || activeChannelId.isEmpty) &&
        recipientUserIds.isEmpty) {
      return (
        sentCount: 0,
        error: 'Select the current chat or at least one person.',
      );
    }

    if (activeChannelId != null &&
        activeChannelId.isNotEmpty &&
        recipientUserIds.isEmpty) {
      await sendMessage(
        label,
        replyToId: replyToId,
        messageType: 'LOCATION',
        metadata: {
          'kind': 'LOCATION',
          'label': label,
          'address': address,
          'lat': lat,
          'lng': lng,
          'isLive': isLive,
          'accuracyMeters': ?accuracyMeters,
          'source': ?source,
        },
      );
      return (sentCount: 1, error: null);
    }

    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleLocationsSend,
        data: {
          'label': label,
          'address': address,
          'lat': lat,
          'lng': lng,
          'isLive': isLive,
          'accuracyMeters': ?accuracyMeters,
          'source': ?source,
          if (activeChannelId != null && activeChannelId.isNotEmpty)
            'channelId': activeChannelId,
          if (recipientUserIds.isNotEmpty) 'recipientUserIds': recipientUserIds,
          if (replyToId != null && replyToId.isNotEmpty) 'replyToId': replyToId,
        },
      );
      final data = res.data;
      final count = (data is Map && data['sentCount'] is num)
          ? (data['sentCount'] as num).toInt()
          : (recipientUserIds.length +
                (activeChannelId != null && activeChannelId.isNotEmpty
                    ? 1
                    : 0));
      await fetchRooms();
      return (sentCount: count, error: null);
    } catch (e) {
      return (sentCount: 0, error: 'Could not send location: $e');
    }
  }

  Future<void> searchCircleMessages(String query, {String? channelId}) async {
    circleSearchError = null;
    if (query.trim().isEmpty) {
      circleSearchHits = const [];
      _safeNotify();
      return;
    }
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleSearchMessages,
        queryParameters: {
          'q': query.trim(),
          'channelId': ?channelId,
          'limit': 25,
        },
      );
      final data = res.data;
      if (data is Map<String, dynamic> && data['results'] is List) {
        circleSearchHits = (data['results'] as List)
            .whereType<Map<String, dynamic>>()
            .map(CircleMessageSearchHitModel.fromJson)
            .toList();
      } else {
        circleSearchHits = const [];
      }
    } catch (e) {
      circleSearchHits = const [];
      circleSearchError = 'Search request failed. Check connection and try again.';
    }
    _safeNotify();
  }

  Future<Map<String, dynamic>?> detectIpLocation() async {
    if (_isDetachedTestClient) return null;
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.circleLocationsMe);
      if (res.data is Map<String, dynamic> && res.data['detected'] == true) {
        final loc = res.data['location'];
        if (loc is Map<String, dynamic>) return loc;
      }
    } catch (_) {}
    return null;
  }

  Future<bool> updateStatus(
    String statusId, {
    String? textContent,
    String? bgColor,
    String? privacy,
  }) async {
    if (_isDetachedTestClient) return false;
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.circleStatusById(statusId),
        data: {
          'textContent': ?textContent,
          'bgColor': ?bgColor,
          'privacy': ?privacy,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> fetchCircleFiles({String? channelId, String? fileType}) async {
    if (_isDetachedTestClient) return;
    isLoadingFiles = true;
    _safeNotify();
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleFiles,
        queryParameters: {
          if (channelId != null && channelId.isNotEmpty) 'channelId': channelId,
          if (fileType != null && fileType.isNotEmpty && fileType != 'ALL')
            'fileType': fileType,
          'limit': 80,
        },
      );
      if (res.data is Map<String, dynamic> && res.data['files'] is List) {
        circleFiles = (res.data['files'] as List)
            .whereType<Map<String, dynamic>>()
            .map(CircleFileItemModel.fromJson)
            .toList();
      } else {
        circleFiles = const [];
      }
    } catch (_) {
      circleFiles = const [];
    } finally {
      isLoadingFiles = false;
      _safeNotify();
    }
  }

  Future<void> fetchCircleEventsUnified() async {
    if (_isDetachedTestClient) return;
    isLoadingEvents = true;
    _safeNotify();
    try {
      final results = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.circleEvents),
        dio
            .get<dynamic>(ApiEndpoints.gmailStatus)
            .catchError((_) => Response(requestOptions: RequestOptions(), data: {'connected': false})),
        dio
            .get<dynamic>(ApiEndpoints.mcpConnectors)
            .catchError((_) => Response(requestOptions: RequestOptions(), data: {'connectors': []})),
      ]);

      final evData = results[0].data;
      if (evData is Map<String, dynamic>) {
        unifiedChatEvents = (evData['chatEvents'] is List)
            ? (evData['chatEvents'] as List).whereType<Map<String, dynamic>>().toList()
            : const [];
        unifiedCampusEvents = (evData['campusEvents'] is List)
            ? (evData['campusEvents'] as List).whereType<Map<String, dynamic>>().toList()
            : const [];
        gmailEvents = (evData['gmailEvents'] is List)
            ? (evData['gmailEvents'] as List)
                .whereType<Map<String, dynamic>>()
                .map(CircleGmailEventModel.fromJson)
                .toList()
            : const [];
      }

      final gmData = results[1].data;
      if (gmData is Map<String, dynamic>) {
        gmailConnected = gmData['connected'] == true;
        gmailEmail = gmData['email']?.toString();
      }

      final mcpData = results[2].data;
      if (mcpData is Map<String, dynamic> && mcpData['connectors'] is List) {
        for (final c in (mcpData['connectors'] as List).whereType<Map<String, dynamic>>()) {
          if (c['id'] == 'github') {
            githubConnected = c['connected'] == true;
            githubHandle = c['accountLabel']?.toString();
          }
        }
      }
      if (githubConnected) {
        await fetchGithubRepos();
      }
    } catch (_) {
      // Preserve last loaded events
    } finally {
      isLoadingEvents = false;
      _safeNotify();
    }
  }

  Future<String?> getGmailConnectUrl({String returnTo = 'mobile'}) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.gmailConnectUrl,
        queryParameters: {'returnTo': returnTo},
      );
      if (res.data is Map<String, dynamic>) {
        return res.data['url']?.toString();
      }
    } catch (_) {}
    return null;
  }

  Future<String> runGmailEventSync() async {
    try {
      final res = await dio.post<dynamic>(ApiEndpoints.emailSyncRun, data: {});
      if (res.data is Map<String, dynamic>) {
        if (res.data['error'] == 'AUTH_REQUIRED') {
          return 'AUTH_REQUIRED';
        }
        await fetchCircleEventsUnified();
        final cnt = res.data['syncedEventsCount'] ?? gmailEvents.length;
        return 'Synced Gmail: $cnt event(s) updated.';
      }
    } catch (e) {
      return 'Gmail sync failed: $e';
    }
    return 'Gmail sync completed.';
  }

  Future<void> disconnectGmail() async {
    try {
      await dio.delete<dynamic>(ApiEndpoints.gmailDisconnect);
      gmailConnected = false;
      gmailEmail = null;
      _safeNotify();
    } catch (_) {}
  }

  Future<String?> connectGithubToken(String token) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.mcpGithubToken,
        data: {'token': token.trim()},
      );
      if (res.data is Map<String, dynamic> && res.data['connected'] == true) {
        githubConnected = true;
        final acc = res.data['account'];
        if (acc is Map<String, dynamic>) {
          githubHandle = acc['login']?.toString();
        }
        await fetchGithubRepos();
        _safeNotify();
        return null;
      }
      return 'Could not verify GitHub token.';
    } on DioException catch (e) {
      final msg = e.response?.data is Map ? e.response?.data['message'] : null;
      return msg?.toString() ?? 'GitHub token verification failed.';
    } catch (e) {
      return 'GitHub connection error: $e';
    }
  }

  Future<void> fetchGithubRepos() async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.mcpGithubRepos,
        queryParameters: {'limit': 12},
      );
      if (res.data is Map<String, dynamic> && res.data['repos'] is List) {
        githubRepos = (res.data['repos'] as List)
            .whereType<Map<String, dynamic>>()
            .map(GithubRepoItemModel.fromJson)
            .toList();
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<void> disconnectGithub() async {
    try {
      await dio.delete<dynamic>(ApiEndpoints.mcpGithub);
      githubConnected = false;
      githubHandle = null;
      githubRepos = const [];
      _safeNotify();
    } catch (_) {}
  }

  Future<void> updateCommunityRole({
    required String communityId,
    required String roleId,
    String? name,
    String? color,
    required List<String> permissions,
  }) async {
    if (_isDetachedTestClient) return;
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.circleCommunityRoleById(communityId, roleId),
        data: {
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
          if (color != null && color.trim().isNotEmpty) 'color': color.trim(),
          'permissions': permissions,
        },
      );
      await selectCommunity(communityId);
    } catch (_) {}
  }

  Future<void> assignCommunityMemberRoles({
    required String communityId,
    required String userId,
    required List<String> roleIds,
  }) async {
    if (_isDetachedTestClient) return;
    try {
      await dio.put<dynamic>(
        ApiEndpoints.circleCommunityMemberRoles(communityId, userId),
        data: {'roleIds': roleIds},
      );
      await selectCommunity(communityId);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Phase 3: Communities, Roles, Overrides, Invites, Moderation, Threads & Forums
  // ---------------------------------------------------------------------------

  Future<void> fetchCommunities() async {
    if (_isDetachedTestClient) return;
    isLoadingCommunities = true;
    _safeNotify();
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.circleCommunities);
      if (res.data is List) {
        communities = (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(CommunitySummaryModel.fromJson)
            .toList();
        if (selectedCommunity == null && communities.isNotEmpty) {
          await selectCommunity(communities.first.id);
        }
      }
    } catch (_) {
      communities = const [];
    } finally {
      isLoadingCommunities = false;
      _safeNotify();
    }
  }

  Future<void> selectCommunity(String communityId) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleCommunityById(communityId),
      );
      if (res.data is Map<String, dynamic>) {
        selectedCommunity = CommunityDetailModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        final perms = selectedCommunity?.myPermissions;
        final canInvites =
            selectedCommunity?.ownerId == circleMe?.userId ||
            (perms?.isAdmin ?? false) ||
            (perms?.permissions.contains('MANAGE_INVITES') ?? false);
        if (canInvites) {
          await fetchInvites(communityId);
        } else {
          communityInvites = const [];
        }
      }
    } catch (_) {
      // Keep previous selection on error
    }
    _safeNotify();
  }

  Future<String?> createCommunity({
    required String name,
    String? description,
    String visibility = 'CAMPUS_ONLY',
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleCommunities,
        data: {
          'name': name.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          'visibility': visibility,
        },
      );
      if (res.data is Map<String, dynamic>) {
        selectedCommunity = CommunityDetailModel.fromJson(
          res.data as Map<String, dynamic>,
        );
      }
      await fetchCommunities();
      return null;
    } catch (_) {
      return 'Unable to create community right now.';
    }
  }

  Future<String?> joinCommunity(String communityId) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleCommunityJoin(communityId),
        data: {},
      );
      if (res.data is Map<String, dynamic>) {
        selectedCommunity = CommunityDetailModel.fromJson(
          res.data as Map<String, dynamic>,
        );
      }
      await fetchCommunities();
      return null;
    } catch (_) {
      return 'Could not join this community.';
    }
  }

  Future<String?> joinByInviteCode(String code) async {
    if (code.trim().isEmpty) return 'Invite code is required.';
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleCommunityInviteJoin(code),
        data: {},
      );
      if (res.data is Map<String, dynamic>) {
        selectedCommunity = CommunityDetailModel.fromJson(
          res.data as Map<String, dynamic>,
        );
      }
      await fetchCommunities();
      return null;
    } catch (_) {
      return 'Invite code is invalid, expired, or reached max uses.';
    }
  }

  Future<String?> leaveCommunity(String communityId) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityLeave(communityId),
        data: {},
      );
      selectedCommunity = null;
      await fetchCommunities();
      return null;
    } catch (_) {
      return 'Community owners cannot leave without transferring ownership.';
    }
  }

  Future<String?> createCategory(String communityId, String name) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityCategories(communityId),
        data: {'name': name.trim()},
      );
      await selectCommunity(communityId);
      return null;
    } catch (_) {
      return 'Could not create category.';
    }
  }

  Future<String?> createCommunityChannel({
    required String communityId,
    required String name,
    String? topic,
    String type = 'TEXT',
    String? categoryId,
    bool isPrivate = false,
    int slowModeSeconds = 0,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityChannels(communityId),
        data: {
          'name': name.trim(),
          if (topic != null && topic.trim().isNotEmpty) 'topic': topic.trim(),
          'type': type,
          if (categoryId != null && categoryId.isNotEmpty)
            'categoryId': categoryId,
          'isPrivate': isPrivate,
          'slowModeSeconds': slowModeSeconds,
        },
      );
      await selectCommunity(communityId);
      return null;
    } catch (_) {
      return 'Could not create typed channel.';
    }
  }

  Future<String?> updateChannelSettings({
    required String channelId,
    String? communityId,
    int? slowModeSeconds,
    bool? isLocked,
    bool? isPrivate,
  }) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.circleChannelSettings(channelId),
        data: {
          'slowModeSeconds': ?slowModeSeconds,
          'isLocked': ?isLocked,
          'isPrivate': ?isPrivate,
        },
      );
      if (communityId != null) {
        await selectCommunity(communityId);
      }
      return null;
    } catch (_) {
      return 'Could not update channel settings.';
    }
  }

  Future<String?> createCommunityRole({
    required String communityId,
    required String name,
    String color = '#4F46E5',
    List<String> permissions = const ['VIEW_CHANNEL', 'SEND_MESSAGES'],
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityRoles(communityId),
        data: {'name': name.trim(), 'color': color, 'permissions': permissions},
      );
      await selectCommunity(communityId);
      return null;
    } catch (_) {
      return 'Failed to create role.';
    }
  }

  Future<String?> upsertChannelOverride({
    required String communityId,
    required String channelId,
    required String roleId,
    required List<String> allow,
    required List<String> deny,
  }) async {
    try {
      await dio.put<dynamic>(
        ApiEndpoints.circleChannelOverride(channelId, roleId),
        data: {'allow': allow, 'deny': deny},
      );
      await selectCommunity(communityId);
      await fetchEffectivePermissions(channelId);
      return null;
    } catch (_) {
      return 'Failed to save channel permission override.';
    }
  }

  Future<EffectiveChannelPermissionsModel?> fetchEffectivePermissions(
    String channelId,
  ) async {
    if (_isDetachedTestClient) return currentChannelPermissions;
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleChannelEffectivePermissions(channelId),
      );
      if (res.data is Map<String, dynamic>) {
        final model = EffectiveChannelPermissionsModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        if (currentChannel?.id == channelId) {
          currentChannelPermissions = model;
          _safeNotify();
        }
        return model;
      }
    } catch (_) {
      // Optional effective permissions fetch
    }
    return null;
  }

  Future<void> fetchInvites(String communityId) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleCommunityInvites(communityId),
      );
      if (res.data is List) {
        communityInvites = (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(CommunityInviteModel.fromJson)
            .toList();
      }
    } catch (_) {
      communityInvites = const [];
    }
    _safeNotify();
  }

  Future<String?> createInvite(
    String communityId, {
    int maxUses = 25,
    int expiresInHours = 48,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityInvites(communityId),
        data: {'maxUses': maxUses, 'expiresInHours': expiresInHours},
      );
      await fetchInvites(communityId);
      return null;
    } catch (_) {
      return 'Could not generate invite.';
    }
  }

  Future<String?> revokeInvite(String communityId, String inviteId) async {
    try {
      await dio.delete<dynamic>(
        ApiEndpoints.circleCommunityInviteById(communityId, inviteId),
      );
      communityInvites = communityInvites
          .where((i) => i.id != inviteId)
          .toList();
      _safeNotify();
      return null;
    } catch (_) {
      return 'Could not revoke invite.';
    }
  }

  Future<String?> kickMember(String communityId, String targetUserId) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityKick(communityId),
        data: {'targetUserId': targetUserId},
      );
      await selectCommunity(communityId);
      return null;
    } catch (_) {
      return 'Failed to kick member.';
    }
  }

  Future<String?> banMember(String communityId, String targetUserId) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityBan(communityId),
        data: {'targetUserId': targetUserId},
      );
      await selectCommunity(communityId);
      return null;
    } catch (_) {
      return 'Failed to ban member.';
    }
  }

  Future<String?> muteMember(
    String communityId,
    String targetUserId,
    int durationMinutes,
  ) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityMute(communityId),
        data: {
          'targetUserId': targetUserId,
          'durationMinutes': durationMinutes,
        },
      );
      await selectCommunity(communityId);
      return null;
    } catch (_) {
      return 'Failed to mute member.';
    }
  }

  Future<void> fetchChannelThreads(String channelId) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleChannelThreads(channelId),
      );
      if (res.data is List) {
        channelThreads = (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(ChatThreadModel.fromJson)
            .toList();
        _safeNotify();
      }
    } catch (_) {
      channelThreads = const [];
    }
  }

  Future<ChatThreadModel?> createOrOpenThread({
    required String channelId,
    required String title,
    String? parentMessageId,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleChannelThreads(channelId),
        data: {'title': title.trim(), 'parentMessageId': ?parentMessageId},
      );
      if (res.data is Map<String, dynamic>) {
        final thread = ChatThreadModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        await openThread(thread);
        return thread;
      }
    } catch (_) {
      // Fallback
    }
    return null;
  }

  Future<void> openThread(ChatThreadModel thread) async {
    if (activeThread != null && activeThread!.id != thread.id) {
      _socket?.emit('leaveThread', activeThread!.id);
    }
    activeThread = thread;
    isLoadingThreadMessages = !_isDetachedTestClient;
    if (!_isDetachedTestClient) {
      threadMessages = const [];
    }
    _safeNotify();
    _socket?.emit('joinThread', thread.id);

    if (_isDetachedTestClient) return;
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleThreadMessages(thread.id),
      );
      if (res.data is Map<String, dynamic>) {
        final map = res.data as Map<String, dynamic>;
        if (map['thread'] is Map<String, dynamic>) {
          activeThread = ChatThreadModel.fromJson(
            map['thread'] as Map<String, dynamic>,
          );
        }
        if (map['messages'] is List) {
          threadMessages = (map['messages'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ChatMessageModel.fromJson)
              .toList();
        }
      }
    } catch (_) {
      threadMessages = const [];
    } finally {
      isLoadingThreadMessages = false;
      _safeNotify();
    }
  }

  void closeThread() {
    if (activeThread != null) {
      _socket?.emit('leaveThread', activeThread!.id);
    }
    activeThread = null;
    threadMessages = const [];
    _safeNotify();
  }

  Future<String?> sendThreadMessage(String threadId, String content) async {
    if (content.trim().isEmpty) return null;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleThreadMessages(threadId),
        data: {
          'content': content.trim(),
          'clientMessageId': _generateClientMessageId(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        final created = ChatMessageModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        if (!threadMessages.any((m) => m.id == created.id)) {
          threadMessages = [...threadMessages, created];
          _safeNotify();
        }
      }
      return null;
    } catch (_) {
      return 'Unable to send reply in thread.';
    }
  }

  Future<void> toggleThreadLock(ChatThreadModel thread) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.patch<dynamic>(
        ApiEndpoints.circleThreadById(thread.id),
        data: {'isLocked': !thread.isLocked},
      );
      if (res.data is Map<String, dynamic>) {
        activeThread = ChatThreadModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        _safeNotify();
      }
    } catch (_) {
      // Ignore on permission mismatch
    }
  }

  Future<void> fetchForumPosts(String channelId) async {
    if (_isDetachedTestClient) return;
    isLoadingForum = true;
    _safeNotify();
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleChannelForumPosts(channelId),
      );
      if (res.data is List) {
        forumPosts = (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(ForumPostModel.fromJson)
            .toList();
      }
    } catch (_) {
      forumPosts = const [];
    } finally {
      isLoadingForum = false;
      _safeNotify();
    }
  }

  Future<String?> createForumPost({
    required String channelId,
    required String title,
    required String content,
    List<String> tags = const [],
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleChannelForumPosts(channelId),
        data: {'title': title.trim(), 'content': content.trim(), 'tags': tags},
      );
      if (res.data is Map<String, dynamic>) {
        final created = ForumPostModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        forumPosts = [created, ...forumPosts.where((p) => p.id != created.id)];
        _safeNotify();
      }
      return null;
    } catch (_) {
      return 'Unable to create forum post.';
    }
  }

  Future<void> toggleForumPostFlags(
    ForumPostModel post, {
    bool? isPinned,
    bool? isLocked,
  }) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.circleForumPostById(post.id),
        data: {'isPinned': ?isPinned, 'isLocked': ?isLocked},
      );
      await fetchForumPosts(post.channelId);
    } catch (_) {
      // Ignore on permission mismatch
    }
  }

  // Phase 2: Rich Media (GIFs, Stickers, Interactive Polls)
  Future<List<CircleGifModel>> searchGifs({String query = ''}) async {
    if (_isDetachedTestClient) return const [];
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleMediaGifs,
        queryParameters: query.trim().isNotEmpty ? {'q': query.trim()} : null,
      );
      if (res.data is List) {
        return (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(CircleGifModel.fromJson)
            .toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<CircleStickersResponseModel> listStickers() async {
    if (_isDetachedTestClient) return const CircleStickersResponseModel();
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.circleMediaStickers);
      if (res.data is Map<String, dynamic>) {
        return CircleStickersResponseModel.fromJson(
          res.data as Map<String, dynamic>,
        );
      }
      return const CircleStickersResponseModel();
    } catch (_) {
      return const CircleStickersResponseModel();
    }
  }

  Future<CustomStickerModel?> createSticker({
    required String label,
    String? emoji,
    required String imageUrl,
  }) async {
    if (_isDetachedTestClient) return null;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleMediaStickers,
        data: {
          'label': label.trim(),
          if (emoji != null && emoji.trim().isNotEmpty) 'emoji': emoji.trim(),
          'imageUrl': imageUrl,
        },
      );
      if (res.data is Map<String, dynamic>) {
        return CustomStickerModel.fromJson(res.data as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> deleteSticker(String stickerId) async {
    if (_isDetachedTestClient) return false;
    try {
      await dio.delete<dynamic>(ApiEndpoints.circleMediaStickerById(stickerId));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> createPoll({
    required String channelId,
    required String question,
    required List<String> options,
    bool allowMultiple = false,
  }) async {
    if (_isDetachedTestClient) return null;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleChannelPolls(channelId),
        data: {
          'question': question.trim(),
          'options': options
              .map((o) => o.trim())
              .where((o) => o.isNotEmpty)
              .toList(),
          'allowMultiple': allowMultiple,
        },
      );
      if (res.data is Map<String, dynamic>) {
        final created = ChatMessageModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        if (currentChannel?.id == channelId &&
            !messages.any((m) => m.id == created.id)) {
          messages = [...messages, created];
          _safeNotify();
        }
      }
      return null;
    } on DioException catch (e) {
      final data = e.response?.data;
      final serverMsg = data is Map<String, dynamic>
          ? data['message']?.toString()
          : null;
      return serverMsg ?? 'Failed to create poll.';
    } catch (_) {
      return 'Failed to create poll.';
    }
  }

  Future<ChatPollModel?> votePoll({
    required String messageId,
    required String pollId,
    required String optionId,
  }) async {
    if (_isDetachedTestClient) return null;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circlePollVote(pollId),
        data: {'optionId': optionId},
      );
      if (res.data is Map<String, dynamic>) {
        final updated = ChatPollModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        messages = messages.map((m) {
          return (m.id == messageId || m.poll?.id == pollId)
              ? m.copyWith(poll: updated)
              : m;
        }).toList();
        _safeNotify();
        return updated;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<ChatPollModel?> closePoll({
    required String messageId,
    required String pollId,
  }) async {
    if (_isDetachedTestClient) return null;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circlePollClose(pollId),
        data: {},
      );
      if (res.data is Map<String, dynamic>) {
        final updated = ChatPollModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        messages = messages.map((m) {
          return (m.id == messageId || m.poll?.id == pollId)
              ? m.copyWith(poll: updated)
              : m;
        }).toList();
        _safeNotify();
        return updated;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  RoleBadgeModel? roleBadgeForUser(String userId) {
    final detail = selectedCommunity;
    if (detail == null || currentChannel?.communityId != detail.id) {
      return null;
    }
    for (final m in detail.members) {
      if (m.userId == userId) {
        return m.primaryRole;
      }
    }
    return null;
  }

  Future<void> markCommunityRead(String communityId) async {
    communities = communities
        .map(
          (c) => c.id == communityId
              ? CommunitySummaryModel(
                  id: c.id,
                  name: c.name,
                  slug: c.slug,
                  description: c.description,
                  visibility: c.visibility,
                  ownerId: c.ownerId,
                  isMember: c.isMember,
                  memberCount: c.memberCount,
                  channelCount: c.channelCount,
                  unreadCount: 0,
                )
              : c,
        )
        .toList();
    if (selectedCommunity?.id == communityId) {
      final curr = selectedCommunity!;
      selectedCommunity = CommunityDetailModel(
        id: curr.id,
        name: curr.name,
        description: curr.description,
        visibility: curr.visibility,
        ownerId: curr.ownerId,
        isMember: curr.isMember,
        unreadCount: 0,
        myPermissions: curr.myPermissions,
        categories: curr.categories,
        roles: curr.roles,
        channels: curr.channels
            .map((ch) => ch.copyWith(unreadCount: 0))
            .toList(),
        members: curr.members,
      );
    }
    _safeNotify();

    if (_isDetachedTestClient) return;
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleCommunityRead(communityId),
        data: {},
      );
    } catch (_) {
      // Best-effort offline tolerance
    }
  }

  // Phase 4 & 5: Call History, Call Links & 24h Status Updates
  Future<List<CallHistoryItemModel>> listCallHistory({
    String filter = 'all',
  }) async {
    if (_isDetachedTestClient) return const [];
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.circleCallsHistory,
        queryParameters: {'filter': filter},
      );
      if (res.data is List) {
        return (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(CallHistoryItemModel.fromJson)
            .toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<List<CallLinkModel>> listCallLinks() async {
    if (_isDetachedTestClient) return const [];
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.circleCallsLinks);
      if (res.data is List) {
        return (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(CallLinkModel.fromJson)
            .toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<CallLinkModel?> createCallLink({
    required String title,
    bool isVideo = true,
    String? channelId,
    DateTime? scheduledFor,
  }) async {
    if (_isDetachedTestClient) return null;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleCallsLinks,
        data: {
          'title': title.trim(),
          'isVideo': isVideo,
          if (channelId != null && channelId.isNotEmpty) 'channelId': channelId,
          if (scheduledFor != null)
            'scheduledFor': scheduledFor.toUtc().toIso8601String(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        return CallLinkModel.fromJson(res.data as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> revokeCallLink(String linkId) async {
    if (_isDetachedTestClient) return false;
    try {
      await dio.delete<dynamic>(ApiEndpoints.circleCallsLinkById(linkId));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<CircleStatusFeedModel> getStatusFeed() async {
    if (_isDetachedTestClient) return const CircleStatusFeedModel();
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.circleStatusFeed);
      if (res.data is Map<String, dynamic>) {
        return CircleStatusFeedModel.fromJson(res.data as Map<String, dynamic>);
      }
      return const CircleStatusFeedModel();
    } catch (_) {
      return const CircleStatusFeedModel();
    }
  }

  Future<bool> createStatus({
    String mediaType = 'TEXT',
    String? textContent,
    String? mediaUrl,
    String bgColor = '#008069',
    String privacy = 'EVERYONE',
  }) async {
    if (_isDetachedTestClient) return false;
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleStatus,
        data: {
          'mediaType': mediaType,
          if (textContent != null && textContent.trim().isNotEmpty)
            'textContent': textContent.trim(),
          if (mediaUrl != null && mediaUrl.trim().isNotEmpty)
            'mediaUrl': mediaUrl.trim(),
          'bgColor': bgColor,
          'privacy': privacy,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> markStatusViewed(String statusId) async {
    if (_isDetachedTestClient) return;
    try {
      await dio.post<dynamic>(
        ApiEndpoints.circleStatusView(statusId),
        data: {},
      );
    } catch (_) {}
  }

  Future<void> deleteStatus(String statusId) async {
    if (_isDetachedTestClient) return;
    try {
      await dio.delete<dynamic>(ApiEndpoints.circleStatusById(statusId));
    } catch (_) {}
  }

  Future<void> toggleMuteStatusAuthor(
    String userId, {
    required bool mute,
  }) async {
    if (_isDetachedTestClient) return;
    try {
      if (mute) {
        await dio.post<dynamic>(
          ApiEndpoints.circleStatusMute(userId),
          data: {},
        );
      } else {
        await dio.delete<dynamic>(ApiEndpoints.circleStatusMute(userId));
      }
    } catch (_) {}
  }

  // Phases 6 & 7: UPI Payments, Events & Conversation Organization
  Future<void> createPaymentRequest({
    required String upiId,
    required String payeeName,
    required int amountPaise,
    String? note,
    String? escrowContractId,
  }) async {
    final ch = currentChannel;
    if (ch == null || _isDetachedTestClient) return;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleChannelPayments(ch.id),
        data: {
          'upiId': upiId,
          'payeeName': payeeName,
          'amountPaise': amountPaise,
          if (note != null && note.isNotEmpty) 'note': note,
          if (escrowContractId != null && escrowContractId.isNotEmpty)
            'escrowContractId': escrowContractId,
        },
      );
      if (res.data is Map<String, dynamic>) {
        final created = ChatMessageModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        if (!messages.any((m) => m.id == created.id)) {
          messages = [...messages, created];
          _safeNotify();
        }
      }
    } catch (_) {}
  }

  Future<void> submitPaymentUtr(String paymentId, String utrNumber) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circlePaymentSubmitUtr(paymentId),
        data: {'utrNumber': utrNumber.trim()},
      );
      if (res.data is Map<String, dynamic>) {
        final updated = ChatPaymentRequestModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        messages = messages
            .map(
              (m) => m.paymentRequest?.id == paymentId
                  ? m.copyWith(paymentRequest: updated)
                  : m,
            )
            .toList();
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<void> rejectPaymentUtr(String paymentId) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circlePaymentRejectUtr(paymentId),
        data: {},
      );
      if (res.data is Map<String, dynamic>) {
        final updated = ChatPaymentRequestModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        messages = messages
            .map(
              (m) => m.paymentRequest?.id == paymentId
                  ? m.copyWith(paymentRequest: updated)
                  : m,
            )
            .toList();
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<void> markPaymentPaid(String paymentId) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circlePaymentMarkPaid(paymentId),
        data: {},
      );
      if (res.data is Map<String, dynamic>) {
        final updated = ChatPaymentRequestModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        messages = messages
            .map(
              (m) => m.paymentRequest?.id == paymentId
                  ? m.copyWith(paymentRequest: updated)
                  : m,
            )
            .toList();
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<void> cancelPaymentRequest(String paymentId) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circlePaymentCancel(paymentId),
        data: {},
      );
      if (res.data is Map<String, dynamic>) {
        final updated = ChatPaymentRequestModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        messages = messages
            .map(
              (m) => m.paymentRequest?.id == paymentId
                  ? m.copyWith(paymentRequest: updated)
                  : m,
            )
            .toList();
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<void> createChatEvent({
    required String title,
    required DateTime startsAt,
    String? location,
    String? description,
  }) async {
    final ch = currentChannel;
    if (ch == null || _isDetachedTestClient) return;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleChannelEvents(ch.id),
        data: {
          'title': title,
          'startsAt': startsAt.toUtc().toIso8601String(),
          if (location != null && location.isNotEmpty) 'location': location,
          if (description != null && description.isNotEmpty)
            'description': description,
        },
      );
      if (res.data is Map<String, dynamic>) {
        final created = ChatMessageModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        if (!messages.any((m) => m.id == created.id)) {
          messages = [...messages, created];
          _safeNotify();
        }
      }
    } catch (_) {}
  }

  Future<void> rsvpChatEvent(String eventId, String response) async {
    if (_isDetachedTestClient) return;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.circleEventRsvp(eventId),
        data: {'response': response},
      );
      if (res.data is Map<String, dynamic>) {
        final updated = ChatEventCardModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        messages = messages
            .map(
              (m) => m.eventCard?.id == eventId
                  ? m.copyWith(eventCard: updated)
                  : m,
            )
            .toList();
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<void> updateConversationState(
    String channelId, {
    bool? isPinned,
    bool? isFavorite,
    bool? isArchived,
    bool? isMuted,
    String? chatTheme,
  }) async {
    ChatChannelModel patchChannel(ChatChannelModel ch) {
      if (ch.id != channelId) return ch;
      return ch.copyWith(
        userState: ch.userState.copyWith(
          isPinned: isPinned,
          isFavorite: isFavorite,
          isArchived: isArchived,
          isMuted: isMuted,
          chatTheme: chatTheme,
        ),
      );
    }

    channels = channels.map(patchChannel).toList()
      ..sort(
        (a, b) =>
            (b.userState.isPinned ? 1 : 0) - (a.userState.isPinned ? 1 : 0),
      );
    directChats = directChats.map(patchChannel).toList()
      ..sort(
        (a, b) =>
            (b.userState.isPinned ? 1 : 0) - (a.userState.isPinned ? 1 : 0),
      );
    if (currentChannel != null) {
      currentChannel = patchChannel(currentChannel!);
    }
    _safeNotify();

    if (_isDetachedTestClient) return;
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.circleConversationState(channelId),
        data: {
          'isPinned': ?isPinned,
          'isFavorite': ?isFavorite,
          'isArchived': ?isArchived,
          'isMuted': ?isMuted,
          'chatTheme': ?chatTheme,
        },
      );
    } catch (_) {}
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _draftTimer?.cancel();
    for (final timer in _typingExpiryTimers.values) {
      timer.cancel();
    }
    _typingExpiryTimers.clear();
    _timetableUpdatedCtrl.close();
    _socket?.dispose();
    _socket = null;
    super.dispose();
  }
}
