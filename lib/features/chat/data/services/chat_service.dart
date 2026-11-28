import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../models/chat_models.dart';

final chatServiceProvider = ChangeNotifierProvider<ChatService>((ref) {
  final service = ChatService(
    dio: ref.watch(apiClientProvider),
    storage: ref.watch(secureStorageProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

class ChatService extends ChangeNotifier {
  final Dio dio;
  final SecureStorageService storage;

  io.Socket? _socket;
  bool _disposed = false;

  List<ChatChannelModel> channels = const [];
  List<ChatChannelModel> directChats = const [];
  ChatChannelModel? currentChannel;
  List<ChatMessageModel> messages = const [];
  List<OnlineMemberModel> onlineMembers = const [];
  final Map<String, Map<String, int>> reactions = {};
  final Map<String, Set<String>> pinnedMessageIds = {};

  bool isConnected = false;
  bool isLoadingChannels = false;
  bool isLoadingMessages = false;
  String? errorMessage;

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

  Future<void> initialize() async {
    await Future.wait([
      fetchRooms(),
      _connectSocket(),
    ]);
  }

  Future<void> _connectSocket() async {
    final token = await storage.getAccessToken();
    if (_disposed || token == null || token.isEmpty) return;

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
      if (currentChannel != null) {
        socket.emit('joinChannel', currentChannel!.id);
      }
      _safeNotify();
    });

    socket.onDisconnect((_) {
      isConnected = false;
      _safeNotify();
    });

    socket.on('presence:sync', (data) {
      if (data is List) {
        onlineMembers = data
            .whereType<Map<String, dynamic>>()
            .map(OnlineMemberModel.fromJson)
            .toList();
        _safeNotify();
      }
    });

    socket.on('newMessage', (data) {
      if (data is! Map<String, dynamic>) return;
      final incoming = ChatMessageModel.fromJson(data);
      if (currentChannel != null && incoming.channelId != currentChannel!.id) {
        return;
      }
      if (!messages.any((m) => m.id == incoming.id)) {
        messages = [...messages, incoming];
        _safeNotify();
      }
    });

    socket.on('message_edited', (data) {
      if (data is! Map<String, dynamic>) return;
      final updated = ChatMessageModel.fromJson(data);
      messages = messages
          .map((m) => m.id == updated.id ? updated : m)
          .toList();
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
            .map((m) => m.id == messageId
                ? m.copyWith(
                    content: 'Message removed',
                    isDeleted: true,
                  )
                : m)
            .toList();
      }
      _safeNotify();
    });
  }

  Future<void> fetchRooms() async {
    isLoadingChannels = true;
    errorMessage = null;
    _safeNotify();

    try {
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

      if (currentChannel == null) {
        if (channels.isNotEmpty) {
          await selectChannel(channels.first);
        } else if (directChats.isNotEmpty) {
          await selectChannel(directChats.first);
        }
      }
    } catch (e) {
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

    currentChannel = channel;
    isLoadingMessages = true;
    messages = const [];
    _safeNotify();

    _socket?.emit('joinChannel', channel.id);

    try {
      final response = await dio.get<dynamic>(
        '${ApiEndpoints.channels}/${channel.id}/messages',
        queryParameters: {'limit': 80},
      );
      if (response.data is List) {
        messages = (response.data as List)
            .whereType<Map<String, dynamic>>()
            .map(ChatMessageModel.fromJson)
            .toList();
      }
    } catch (_) {
      errorMessage = 'Unable to load message history.';
    } finally {
      isLoadingMessages = false;
      _safeNotify();
    }
  }

  Future<void> sendMessage(String content) async {
    final trimmed = content.trim();
    final channel = currentChannel;
    if (trimmed.isEmpty || channel == null) return;

    _socket?.emit('sendMessage', {
      'channelId': channel.id,
      'content': trimmed,
    });
  }

  void editMessage(String messageId, String newContent) {
    final channel = currentChannel;
    final trimmed = newContent.trim();
    if (channel == null || trimmed.isEmpty) return;

    _socket?.emit('edit_message', {
      'messageId': messageId,
      'channelId': channel.id,
      'content': trimmed,
    });
  }

  void deleteMessage(String messageId, {String mode = 'SOFT'}) {
    final channel = currentChannel;
    if (channel == null) return;

    _socket?.emit('delete_message', {
      'messageId': messageId,
      'channelId': channel.id,
      'mode': mode,
    });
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

  Future<String?> startDirectChat(String friendEmail) async {
    try {
      final response = await dio.post<dynamic>(
        ApiEndpoints.directChats,
        data: {'friendEmail': friendEmail.trim()},
      );
      await fetchRooms();
      if (response.data is Map<String, dynamic>) {
        final channelId = (response.data as Map<String, dynamic>)['id'] as String?;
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
    final map = Map<String, int>.from(reactions[messageId] ?? const {});
    map[emoji] = (map[emoji] ?? 0) + 1;
    reactions[messageId] = map;
    _safeNotify();
  }

  void togglePin(String messageId) {
    final channelId = currentChannel?.id;
    if (channelId == null) return;
    final currentSet = Set<String>.from(pinnedMessageIds[channelId] ?? const {});
    if (currentSet.contains(messageId)) {
      currentSet.remove(messageId);
    } else {
      currentSet.add(messageId);
    }
    pinnedMessageIds[channelId] = currentSet;
    _safeNotify();
  }

  bool isPinned(String messageId) {
    final channelId = currentChannel?.id;
    if (channelId == null) return false;
    return pinnedMessageIds[channelId]?.contains(messageId) ?? false;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _socket?.dispose();
    _socket = null;
    super.dispose();
  }
}
