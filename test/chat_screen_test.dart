import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:campus_mobile/core/storage/secure_storage_service.dart';
import 'package:campus_mobile/features/auth/data/auth_repository.dart';
import 'package:campus_mobile/features/auth/data/models/user_model.dart';
import 'package:campus_mobile/features/chat/data/models/chat_models.dart';
import 'package:campus_mobile/features/chat/data/services/chat_service.dart';
import 'package:campus_mobile/features/chat/presentation/screens/campus_chat_screen.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/adaptive_video_call_sheet.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/calls_and_status_widgets.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/commerce_event_widgets.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/rich_media_sheets.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/whatsapp_emoji_picker.dart';

class _StubAuthRepository implements AuthRepository {
  @override
  Future<UserModel?> getProfile() async => UserModel(
    id: 'u-1',
    email: 'jason@campus.edu',
    username: 'jason',
    fullName: 'Jason',
    role: 'STUDENT',
    accountType: 'INSTITUTIONAL',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('formatReplyPayload and parseReplyPayload round-trip cleanly', () {
    final formatted = formatReplyPayload(
      'Jason',
      'Lab report is due tomorrow morning',
      'Got it, uploading right now!',
    );

    final parsed = parseReplyPayload(formatted);
    expect(parsed.reply, isNotNull);
    expect(parsed.reply!.senderName, 'Jason');
    expect(parsed.reply!.snippet, 'Lab report is due tomorrow morning');
    expect(parsed.body, 'Got it, uploading right now!');
  });

  test('parseReplyPayload leaves normal messages unchanged', () {
    final parsed = parseReplyPayload('Hello campus!');
    expect(parsed.reply, isNull);
    expect(parsed.body, 'Hello campus!');
  });

  test('buildAdaptiveRoomOptions configures Simulcast, Dynacast, and RED/DTX across network tiers', () {
    final high = buildAdaptiveRoomOptions(CallNetworkProfile.highHd);
    expect(high.adaptiveStream, isTrue);
    expect(high.dynacast, isTrue);
    expect(high.defaultVideoPublishOptions.simulcast, isTrue);
    expect(high.defaultVideoPublishOptions.videoEncoding?.maxBitrate, 2500000);
    expect(high.defaultAudioPublishOptions.red, isTrue);
    expect(high.defaultAudioPublishOptions.dtx, isTrue);

    final low = buildAdaptiveRoomOptions(CallNetworkProfile.lowBandwidth);
    expect(low.adaptiveStream, isTrue);
    expect(low.dynacast, isTrue);
    expect(low.defaultVideoPublishOptions.videoEncoding?.maxBitrate, 220000);
    expect(low.defaultVideoPublishOptions.videoEncoding?.maxFramerate, 15);
    expect(
      low.defaultAudioPublishOptions.encoding,
      lk.AudioEncoding.presetSpeech,
    );

    final audioOnly = buildAdaptiveRoomOptions(CallNetworkProfile.audioOnly);
    expect(audioOnly.defaultVideoPublishOptions.simulcast, isFalse);
  });

  testWidgets(
    'CampusChatScreen renders unified Discord/WhatsApp tabs, composer, typing, and slim deleted pill',
    (tester) async {
      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      service.channels = const [
        ChatChannelModel(
          id: 'ch-1',
          name: 'general',
          description: 'Main campus',
        ),
      ];
      service.currentChannel = service.channels.first;
      service.hasMoreMessages = true;
      service.typingByChannel['ch-1'] = const [
        TypingUserModel(userId: 'u-2', name: 'Aarav'),
      ];
      service.messages = [
        ChatMessageModel(
          id: 'm-1',
          channelId: 'ch-1',
          senderId: 'u-2',
          content: 'Shared OS notes',
          forwardedFromId: 'orig-1',
          createdAt: DateTime.now(),
          reactionsSummary: const [
            ReactionSummaryModel(emoji: '🔥', count: 3, reactedByMe: true),
          ],
          sender: const ChatSenderModel(
            id: 'u-2',
            fullName: 'Aarav',
            username: 'aarav',
            role: 'STUDENT',
          ),
        ),
        ChatMessageModel(
          id: 'm-2',
          channelId: 'ch-1',
          senderId: 'u-2',
          content: '',
          isDeleted: true,
          createdAt: DateTime.now(),
          sender: const ChatSenderModel(
            id: 'u-2',
            fullName: 'Aarav',
            username: 'aarav',
            role: 'STUDENT',
          ),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('# general'), findsOneWidget);
      expect(find.text('Channels (1)'), findsOneWidget);
      expect(find.text('Directs (0)'), findsOneWidget);
      expect(find.text('Online (0)'), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('Load older messages'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Forwarded'), findsOneWidget);
      expect(find.text('🔥 3'), findsOneWidget);
      expect(find.text('This message was deleted'), findsOneWidget);
      expect(find.text('Aarav is typing…'), findsOneWidget);
      expect(find.text('Message general...'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CampusChatScreen Desktop 3-pane Workbench supports Calls Hub, Saved, Cinema Stage & Multi-Call Dock at 1440x900',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      service.channels = const [
        ChatChannelModel(
          id: 'ch-1',
          name: 'general',
          description: 'Main campus',
        ),
      ];
      service.currentChannel = service.channels.first;
      service.circleMe = const CircleMeModel(
        userId: 'u-1',
        email: 'alice@iiitnr.edu.in',
        username: 'alice',
        fullName: 'Alice Sharma',
        presence: CirclePresenceModel(
          userId: 'u-1',
          status: 'FOCUS',
          customText: 'Deep Work',
        ),
        preferences: CirclePreferencesModel(),
      );
      service.devices = const [
        CircleDeviceModel(
          id: 'd-1',
          deviceKey: 'northstar-windows-client',
          platform: 'WINDOWS',
          deviceName: 'Northstar Windows Desktop',
        ),
      ];
      service.availableRemoteCalls = const [
        ActiveCallSessionModel(
          id: 'sess-remote-1',
          channelId: 'dm-1',
          roomName: 'campus-dm-1',
          mode: 'DIRECT_ONE_TO_ONE',
          isVideo: true,
          isDirect: true,
          channelName: 'Aarav',
          activeParticipantCount: 1,
        ),
      ];
      service.savedItems = [
        SavedMessageRecordModel(
          id: 'sav-1',
          channelId: 'ch-1',
          note: 'Lab viva reminder',
          savedAt: DateTime.now(),
          message: ChatMessageModel(
            id: 'm-saved',
            channelId: 'ch-1',
            senderId: 'u-2',
            content: 'Lab viva starts at 2 PM sharp',
            isSaved: true,
            createdAt: DateTime.now(),
            sender: const ChatSenderModel(
              id: 'u-2',
              fullName: 'Aarav',
              username: 'aarav',
              role: 'STUDENT',
            ),
          ),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('Northstar Circle'), findsOneWidget);
      expect(find.text('# general'), findsOneWidget);
      expect(find.text('Channels (1)'), findsOneWidget);
      expect(find.text('Online (0)'), findsOneWidget);
      expect(find.text('Deep Work'), findsOneWidget);
      expect(find.text('Transfer Here'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Calls Hub
      await tester.tap(find.text('Calls'));
      await tester.pump();
      expect(find.text('Cross-Device Voice & Video Hub'), findsOneWidget);
      expect(find.text('Join Alongside'), findsOneWidget);
      await tester.tap(find.text('240p Safe'));
      await tester.pump();
      expect(service.defaultNetworkProfile, CallNetworkProfile.lowBandwidth);

      // Switch to Saved Hub
      await tester.tap(find.text('Saved'));
      await tester.pump();
      expect(find.text('Saved Bookmarks'), findsOneWidget);
      expect(find.text('Lab viva starts at 2 PM sharp'), findsOneWidget);

      // Switch to Circle Me Profile & Privacy view
      await tester.tap(find.text('Circle Me'));
      await tester.pump();
      expect(find.text('Profile, Presence & Privacy'), findsOneWidget);
      expect(find.text('Opt-in AI Assist'), findsOneWidget);
      expect(find.text('Northstar Windows Desktop'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Open active 1-on-1 Cinema Stage call overlay & test Minimize to Floating Dock
      service.focusOrAddLocalCall(
        const ActiveLocalCallEntry(
          sessionId: 'sess-local-1',
          channelId: 'dm-1',
          roomName: 'campus-dm-1',
          title: 'Aarav Rao',
          mode: 'DIRECT_ONE_TO_ONE',
          isDirect: true,
          networkProfile: CallNetworkProfile.lowBandwidth,
        ),
      );
      await tester.pump();

      expect(find.text('Aarav Rao'), findsOneWidget);
      expect(find.text('1-on-1 Cinema · 240p Safe'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Minimize call'));
      await tester.pump();
      expect(service.isCallMinimized, isTrue);
      expect(find.byTooltip('Expand call'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CampusChatScreen Mobile bottom navigation & Calls/Saved views work cleanly at 390x844',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      service.channels = const [
        ChatChannelModel(
          id: 'ch-1',
          name: 'general',
          description: 'Main campus',
        ),
      ];
      service.currentChannel = service.channels.first;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('# general'), findsOneWidget);
      expect(find.text('Inbox'), findsOneWidget);
      expect(find.text('Calls'), findsOneWidget);
      expect(find.text('Discover'), findsOneWidget);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Calls'));
      await tester.pump();
      expect(find.text('Cross-Device Voice & Video Hub'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Profile'));
      await tester.pump();
      expect(find.text('Profile, Presence & Privacy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CampusChatScreen Phase 3 Spaces, Role Matrix, Invites QR, Forum & Thread Drawer on Desktop (1440x900) and Mobile (390x844)',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );

      const forumCh = ChatChannelModel(
        id: 'ch-forum',
        name: 'papers',
        type: 'FORUM',
        communityId: 'comm-1',
        categoryId: 'cat-1',
        slowModeSeconds: 15,
      );
      const lockedCh = ChatChannelModel(
        id: 'ch-locked',
        name: 'announcements',
        type: 'ANNOUNCEMENT',
        communityId: 'comm-1',
        categoryId: 'cat-1',
        isLocked: true,
      );

      service.channels = const [forumCh, lockedCh];
      service.currentChannel = forumCh;
      service.communities = const [
        CommunitySummaryModel(
          id: 'comm-1',
          name: 'AI Society',
          description: 'Campus ML builders',
          visibility: 'CAMPUS_ONLY',
          ownerId: 'u-1',
          isMember: true,
          memberCount: 12,
          channelCount: 2,
        ),
      ];
      service.selectedCommunity = const CommunityDetailModel(
        id: 'comm-1',
        name: 'AI Society',
        description: 'Campus ML builders',
        visibility: 'CAMPUS_ONLY',
        ownerId: 'u-1',
        isMember: true,
        myPermissions: EffectiveChannelPermissionsModel(
          isOwner: true,
          isAdmin: true,
          canView: true,
          canSend: true,
          canCreateThread: true,
          canSendInThread: true,
          canManageMessages: true,
          canManageChannels: true,
          canManageRoles: true,
          canModerateMembers: true,
          canModerateThreads: true,
        ),
        categories: [
          CommunityCategoryModel(
            id: 'cat-1',
            communityId: 'comm-1',
            name: 'General',
          ),
        ],
        roles: [
          CommunityRoleModel(
            id: 'role-everyone',
            communityId: 'comm-1',
            name: '@everyone',
            isDefault: true,
            permissions: ['VIEW_CHANNEL', 'SEND_MESSAGES'],
          ),
          CommunityRoleModel(
            id: 'role-mod',
            communityId: 'comm-1',
            name: 'Moderator',
            permissions: ['VIEW_CHANNEL', 'SEND_MESSAGES', 'MANAGE_MESSAGES'],
          ),
        ],
        channels: [forumCh, lockedCh],
        members: [
          CommunityMemberModel(
            id: 'm1',
            communityId: 'comm-1',
            userId: 'u-1',
            displayName: 'Jason',
          ),
          CommunityMemberModel(
            id: 'm2',
            communityId: 'comm-1',
            userId: 'u-2',
            displayName: 'Aarav',
          ),
        ],
      );
      service.communityInvites = const [
        CommunityInviteModel(
          id: 'inv-1',
          communityId: 'comm-1',
          code: 'NSAI2026',
          useCount: 1,
          maxUses: 25,
        ),
      ];
      service.forumPosts = [
        ForumPostModel(
          id: 'fp-1',
          channelId: 'ch-forum',
          authorId: 'u-2',
          authorName: 'Aarav',
          title: 'SIMD Vector Quantization Benchmark',
          content: 'Latency dropped 42% on ARM.',
          tags: const ['ml', 'systems'],
          isPinned: true,
          threadId: 'thr-1',
          createdAt: DateTime.now(),
        ),
      ];
      service.threadMessages = [
        ChatMessageModel(
          id: 'tm-1',
          channelId: 'ch-forum',
          threadId: 'thr-1',
          senderId: 'u-2',
          content: 'Sharing profiling CSV in a moment.',
          createdAt: DateTime.now(),
          sender: const ChatSenderModel(
            id: 'u-2',
            fullName: 'Aarav',
            username: 'aarav',
            role: 'STUDENT',
          ),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      // Forum body renders & Open Discussion mounts Desktop side ThreadDrawerPanel
      expect(find.text('Forum Topics'), findsOneWidget);
      expect(find.text('SIMD Vector Quantization Benchmark'), findsOneWidget);
      expect(find.text('Slow 15s'), findsOneWidget);

      await tester.tap(find.text('Open Discussion'));
      await tester.pump();
      expect(find.text('Sharing profiling CSV in a moment.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Locked announcement channel renders lock notice & disables composer
      await service.selectChannel(lockedCh);
      await tester.pump();
      expect(find.text('Channel is locked — moderators only.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Navigate to Desktop Spaces workbench (Roles & Overrides + Invites QR + Members)
      await tester.tap(find.text('Spaces'));
      await tester.pump();
      expect(find.text('Campus Spaces & Communities'), findsOneWidget);

      await tester.tap(find.text('Roles & Overrides'));
      await tester.pump();
      expect(find.text('Channel Override & Conflict Matrix'), findsOneWidget);
      expect(find.text('Save Override'), findsOneWidget);

      await tester.tap(find.text('Invites & QR'));
      await tester.pump();
      expect(find.text('NSAI2026'), findsOneWidget);

      await tester.tap(find.text('Members (2)'));
      await tester.pump();
      expect(find.text('Aarav'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Narrow mobile viewport (390x844) renders Spaces chip cleanly without overflow
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(find.text('Spaces (1)'), findsOneWidget);
      await tester.ensureVisible(find.text('Spaces (1)'));
      await tester.tap(find.text('Spaces (1)'));
      await tester.pump();
      expect(find.text('Campus Spaces & Communities'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'WhatsAppEmojiPicker searches, switches categories, and inserts emoji into composer',
    (tester) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      service.channels = const [ChatChannelModel(id: 'ch-1', name: 'general')];
      service.currentChannel = service.channels.first;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      await tester.tap(find.byTooltip('Emoji tray'));
      await tester.pump();

      final emojiSearchFinder = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Search emoji...',
      );
      expect(emojiSearchFinder, findsOneWidget);
      await tester.enterText(emojiSearchFinder, 'rocket');
      await tester.pump();

      await tester.tap(find.text('🚀'));
      await tester.pump();

      final textField = tester.widget<TextField>(find.byType(TextField).last);
      expect(textField.controller?.text, contains('🚀'));
    },
  );

  test('ChatService keeps multiple active calls in parallel and toggles hold cleanly on switch', () {
    final service = ChatService(
      dio: Dio(),
      storage: SecureStorageService(const FlutterSecureStorage()),
      autoInit: false,
    );

    const callA = ActiveLocalCallEntry(
      sessionId: 'sess-a',
      channelId: 'ch-a',
      roomName: 'campus-ch-a',
      title: 'Aarav Rao',
      isDirect: true,
    );
    const callB = ActiveLocalCallEntry(
      sessionId: 'sess-b',
      channelId: 'ch-b',
      roomName: 'campus-ch-b',
      title: '#ml-club',
      isDirect: false,
    );

    service.focusOrAddLocalCall(callA);
    service.focusOrAddLocalCall(callB);

    expect(service.activeCalls.length, 2);
    expect(service.focusedCall?.sessionId, 'sess-b');
    expect(
      service.activeCalls.firstWhere((c) => c.sessionId == 'sess-a').isOnHold,
      isTrue,
    );
    expect(
      service.activeCalls.firstWhere((c) => c.sessionId == 'sess-b').isOnHold,
      isFalse,
    );

    service.switchFocusedCall('sess-a');
    expect(service.focusedCall?.sessionId, 'sess-a');
    expect(
      service.activeCalls.firstWhere((c) => c.sessionId == 'sess-a').isOnHold,
      isFalse,
    );
    expect(
      service.activeCalls.firstWhere((c) => c.sessionId == 'sess-b').isOnHold,
      isTrue,
    );
  });

  test(
    'ChatService.resolveMediaUrl normalizes chat file endpoints across hosts',
    () {
      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );

      expect(
        service.resolveMediaUrl(
          'http://localhost:4000/api/chat/files/sample.jpg',
        ),
        endsWith('/api/chat/files/sample.jpg'),
      );
      expect(
        service.resolveMediaUrl('/chat/files/doc.pdf'),
        endsWith('/api/chat/files/doc.pdf'),
      );
      expect(
        service.resolveMediaUrl('https://cdn.example.com/pic.png'),
        'https://cdn.example.com/pic.png',
      );
    },
  );

  testWidgets(
    'CampusChatScreen Desktop shows Back to Dashboard button on rail and pops back cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      service.channels = const [ChatChannelModel(id: 'ch-1', name: 'general')];
      service.currentChannel = service.channels.first;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    const Text('Dashboard Screen Marker'),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const CampusChatScreen(),
                          ),
                        );
                      },
                      child: const Text('Open Circle'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Circle'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Back to Dashboard'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to Dashboard'));
      await tester.pumpAndSettle();

      expect(find.text('Dashboard Screen Marker'), findsOneWidget);
    },
  );

  testWidgets(
    'ChatService promotes stale OFFLINE to ONLINE when connected and updates Desktop Circle Me chip',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      service.isConnected = true;
      service.circleMe = const CircleMeModel(
        userId: 'u-1',
        email: 'rohan@iiitnr.edu.in',
        username: 'rohan',
        fullName: 'Rohan Singh Bhandari',
        presence: CirclePresenceModel(userId: 'u-1', status: 'OFFLINE'),
        preferences: CirclePreferencesModel(),
      );

      expect(service.effectivePresenceStatus, 'ONLINE');

      service.applySelfPresenceUpdate(
        status: 'DND',
        customText: 'Deep Coding',
        updateCustomText: true,
        activeSocketCount: 1,
      );
      expect(service.effectivePresenceStatus, 'DND');
      expect(service.circleMe?.presence.customText, 'Deep Coding');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('Deep Coding'), findsOneWidget);
      expect(find.text('Offline'), findsNothing);
    },
  );

  testWidgets(
    'Phase 1 Privacy & Desktop Spaces Sidebar keep peer emails hidden and Spaces separate from DMs',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final parsedOnline = OnlineMemberModel.fromJson({
        'userId': 'u-2',
        'name': 'Aarav Rao',
        'username': 'aarav',
        'status': 'ONLINE',
      });
      expect(parsedOnline.username, 'aarav');

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      service.directChats = const [
        ChatChannelModel(
          id: 'dm-1',
          name: 'dm-u1-u2',
          isDirect: true,
          friend: ChatSenderModel(
            id: 'u-2',
            fullName: 'Aarav Direct',
            username: 'aarav',
            role: 'STUDENT',
          ),
        ),
      ];
      service.onlineMembers = [parsedOnline];
      service.communities = const [
        CommunitySummaryModel(
          id: 'comm-1',
          name: 'AI Builders',
          ownerId: 'u-1',
          isMember: true,
          memberCount: 14,
          channelCount: 1,
        ),
      ];
      service.selectedCommunity = const CommunityDetailModel(
        id: 'comm-1',
        name: 'AI Builders',
        ownerId: 'u-1',
        isMember: true,
        channels: [
          ChatChannelModel(
            id: 'ch-welcome',
            name: 'welcome',
            type: 'ANNOUNCEMENT',
            communityId: 'comm-1',
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      // Navigate to Desktop Spaces
      await tester.tap(find.text('Spaces'));
      await tester.pump();

      expect(find.text('SPACE CHANNELS (1)'), findsOneWidget);
      expect(find.text('Directs'), findsNothing);
      expect(find.text('Aarav Direct'), findsNothing);

      // Open community channel from Spaces Sidebar -> stays in Spaces context, zero DM list
      await tester.tap(find.text('welcome').first);
      await tester.pump();

      expect(find.text('# welcome'), findsOneWidget);
      expect(find.text('SPACE CHANNELS (1)'), findsOneWidget);
      expect(find.text('Aarav Direct'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('ChatMessageModel.fromJson parses Phase 2 Poll, Location, Contact, Sticker, and GIF payloads', () {
    final pollMsg = ChatMessageModel.fromJson({
      'id': 'm-poll',
      'channelId': 'ch-1',
      'senderId': 'u-2',
      'senderName': 'Aarav Rao',
      'content': 'Sprint timing?',
      'messageType': 'POLL',
      'createdAt': '2026-12-03T10:00:00.000Z',
      'poll': {
        'id': 'poll-1',
        'channelId': 'ch-1',
        'messageId': 'm-poll',
        'createdById': 'u-2',
        'question': 'Sprint timing?',
        'allowMultiple': false,
        'isClosed': false,
        'totalVotes': 4,
        'options': [
          {
            'id': 'o1',
            'text': '10:00 AM',
            'position': 0,
            'voteCount': 3,
            'votedByMe': true,
          },
          {
            'id': 'o2',
            'text': '4:00 PM',
            'position': 1,
            'voteCount': 1,
            'votedByMe': false,
          },
        ],
      },
    });
    expect(pollMsg.messageType, 'POLL');
    expect(pollMsg.poll?.question, 'Sprint timing?');
    expect(pollMsg.poll?.options.first.votedByMe, isTrue);

    final locMsg = ChatMessageModel.fromJson({
      'id': 'm-loc',
      'channelId': 'ch-1',
      'senderId': 'u-2',
      'content': 'Library Wing',
      'messageType': 'LOCATION',
      'metadata': {'label': 'Library Wing', 'lat': 21.12, 'lng': 81.76},
    });
    expect(locMsg.messageType, 'LOCATION');
    expect(locMsg.metadata?['label'], 'Library Wing');
  });

  testWidgets(
    'Phase 2 Tabbed Emoji/GIF/Stickers Picker and Rich Message Cards render cleanly',
    (tester) async {
      String? pickedEmoji;
      StickerPickData? pickedSticker;
      bool createStickerOpened = false;

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );

      final pollMessage = ChatMessageModel.fromJson({
        'id': 'm-poll',
        'channelId': 'ch-1',
        'senderId': 'u-2',
        'senderName': 'Aarav Rao',
        'content': 'Demo slot?',
        'messageType': 'POLL',
        'createdAt': '2026-12-03T10:00:00.000Z',
        'poll': {
          'id': 'poll-1',
          'channelId': 'ch-1',
          'messageId': 'm-poll',
          'createdById': 'u-2',
          'question': 'Demo slot?',
          'allowMultiple': false,
          'isClosed': false,
          'totalVotes': 2,
          'options': [
            {
              'id': 'o1',
              'text': 'Morning',
              'position': 0,
              'voteCount': 1,
              'votedByMe': true,
            },
            {
              'id': 'o2',
              'text': 'Evening',
              'position': 1,
              'voteCount': 1,
              'votedByMe': false,
            },
          ],
        },
      });

      final contactMessage = ChatMessageModel.fromJson({
        'id': 'm-contact',
        'channelId': 'ch-1',
        'senderId': 'u-2',
        'senderName': 'Aarav Rao',
        'content': 'Priya Nair',
        'messageType': 'CONTACT',
        'metadata': {
          'userId': 'u-3',
          'fullName': 'Priya Nair',
          'username': 'priya',
        },
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  WhatsAppEmojiPicker(
                    showRichTabs: true,
                    onSelected: (e) => pickedEmoji = e,
                    onStickerSelected: (s) => pickedSticker = s,
                    onOpenCreateSticker: () => createStickerOpened = true,
                  ),
                  RichMessageCardWidget(
                    chat: service,
                    msg: pollMessage,
                    isMe: false,
                  ),
                  RichMessageCardWidget(
                    chat: service,
                    msg: contactMessage,
                    isMe: false,
                    onOpenDirectPeer: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Emoji'), findsOneWidget);
      expect(find.text('GIF'), findsOneWidget);
      expect(find.text('Stickers'), findsOneWidget);

      expect(find.text('Demo slot?'), findsOneWidget);
      expect(find.text('Morning'), findsOneWidget);
      expect(find.text('Priya Nair'), findsOneWidget);
      expect(find.text('@priya'), findsOneWidget);
      expect(find.text('Message Peer'), findsOneWidget);

      await tester.tap(find.text('Stickers'));
      await tester.pump();
      expect(find.text('Create sticker'), findsOneWidget);
      expect(find.text('Namaste!'), findsOneWidget);

      await tester.tap(find.text('Namaste!'));
      await tester.pump();
      expect(pickedSticker?.label, 'Namaste!');

      await tester.tap(find.text('Create sticker'));
      await tester.pump();
      expect(createStickerOpened, isTrue);

      await tester.tap(find.text('Emoji'));
      await tester.pump();
      expect(find.text('😀'), findsOneWidget);
      await tester.tap(find.text('😀'));
      await tester.pump();
      expect(pickedEmoji, '😀');
    },
  );

  testWidgets(
    'Phase 3 Community Spaces show unread badges, Voice/Stage lounge card, and sender role badges',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      const stageChannel = ChatChannelModel(
        id: 'ch-stage',
        name: 'townhall',
        type: 'STAGE',
        topic: 'Weekly Campus Demo Day',
        communityId: 'comm-1',
        unreadCount: 3,
        activeVoiceCount: 4,
      );
      service.communities = const [
        CommunitySummaryModel(
          id: 'comm-1',
          name: 'AI Builders',
          ownerId: 'u-owner',
          isMember: true,
          memberCount: 14,
          channelCount: 1,
          unreadCount: 3,
        ),
      ];
      service.selectedCommunity = const CommunityDetailModel(
        id: 'comm-1',
        name: 'AI Builders',
        ownerId: 'u-owner',
        isMember: true,
        unreadCount: 3,
        channels: [stageChannel],
        members: [
          CommunityMemberModel(
            id: 'mem-1',
            communityId: 'comm-1',
            userId: 'u-owner',
            displayName: 'Vikash Lead',
            primaryRole: RoleBadgeModel(
              id: 'owner',
              name: 'Owner',
              color: '#D97706',
              position: 999,
            ),
          ),
        ],
      );
      service.messages = [
        ChatMessageModel(
          id: 'm-1',
          channelId: 'ch-stage',
          senderId: 'u-owner',
          content: 'Stage is live!',
          createdAt: DateTime(2026, 12, 4, 10, 0),
          sender: const ChatSenderModel(
            id: 'u-owner',
            fullName: 'Vikash Lead',
            username: 'vikash',
            role: 'STUDENT',
          ),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Spaces'));
      await tester.pump();

      expect(find.text('AI Builders (3)'), findsOneWidget);
      expect(find.text('4 live'), findsOneWidget);
      expect(find.byTooltip('Mark space read'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('desk-space-ch-ch-stage')));
      await tester.pump();

      expect(find.byKey(const ValueKey('voice-stage-lounge-card')), findsOneWidget);
      expect(find.text('Live Stage Room'), findsOneWidget);
      expect(find.text('Join Stage'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Phase 4 & 5 Flutter Calls History/Links, Avatar DP Card, and 24h Status Updates render cleanly',
    (tester) async {
      final parsedLink = CallLinkModel.fromJson({
        'id': 'lk-1',
        'code': 'NS-DEMO42',
        'title': 'Sprint Sync',
        'isVideo': true,
        'joinPath': '/chat?callCode=NS-DEMO42',
      });
      expect(parsedLink.code, 'NS-DEMO42');

      final parsedFeed = CircleStatusFeedModel.fromJson({
        'myStatuses': [
          {
            'id': 'st-1',
            'userId': 'u-1',
            'authorName': 'Ananya',
            'mediaType': 'TEXT',
            'textContent': 'Phase 5 live!',
            'viewCount': 3,
          },
        ],
        'recent': [],
        'viewed': [],
        'muted': [],
      });
      expect(parsedFeed.myStatuses.first.viewCount, 3);

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  FlutterCallsHistoryAndLinksSection(chat: service),
                  FlutterAvatarDpCard(chat: service),
                  FlutterStatusUpdatesSection(chat: service),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Call Links & Scheduled Calls'), findsOneWidget);
      expect(find.text('Missed'), findsOneWidget);
      expect(find.text('Incoming'), findsOneWidget);
      expect(find.text('Outgoing'), findsOneWidget);
      expect(find.text('Display Picture (DP)'), findsOneWidget);
      expect(find.text('24h Status Updates'), findsOneWidget);
      expect(find.text('Add Status'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Phase 6 & 7 Flutter UPI Payment/Event cards, org filters, themes, and universal DP avatars render cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final parsedPayMsg = ChatMessageModel.fromJson({
        'id': 'msg-pay-1',
        'channelId': 'dm-1',
        'senderId': 'u-2',
        'senderName': 'Priya Nair',
        'senderAvatarUrl': null,
        'content': '₹499.00 UPI payment request',
        'messageType': 'PAYMENT_REQUEST',
        'createdAt': DateTime.now().toIso8601String(),
        'paymentRequest': {
          'id': 'pay-1',
          'channelId': 'dm-1',
          'messageId': 'msg-pay-1',
          'requesterId': 'u-2',
          'upiId': 'priya@okaxis',
          'payeeName': 'Priya Nair',
          'amountPaise': 49900,
          'amountRupees': '499.00',
          'note': 'Lab Kit Split',
          'escrowContractId': 'escrow-99',
          'status': 'PENDING',
          'upiUri': 'upi://pay?pa=priya%40okaxis&pn=Priya+Nair&am=499.00&cu=INR',
        },
      });
      expect(parsedPayMsg.paymentRequest?.amountRupees, '499.00');

      final parsedEventMsg = ChatMessageModel.fromJson({
        'id': 'msg-evt-1',
        'channelId': 'dm-1',
        'senderId': 'u-1',
        'senderName': 'Jason',
        'content': '📅 Event: Pitch Night',
        'messageType': 'EVENT',
        'createdAt': DateTime.now().toIso8601String(),
        'eventCard': {
          'id': 'evt-1',
          'channelId': 'dm-1',
          'messageId': 'msg-evt-1',
          'creatorId': 'u-1',
          'title': 'Hackathon Pitch Night',
          'location': 'Main Auditorium',
          'startsAt': '2026-12-10T18:00:00.000Z',
          'goingCount': 3,
          'maybeCount': 1,
          'declinedCount': 0,
          'myResponse': 'GOING',
        },
      });
      expect(parsedEventMsg.eventCard?.goingCount, 3);

      final service = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      const dm = ChatChannelModel(
        id: 'dm-1',
        name: 'dm:u1:u2',
        isDirect: true,
        unreadCount: 2,
        userState: ConversationUserStateModel(
          isPinned: true,
          isFavorite: true,
          chatTheme: 'emerald',
        ),
        friend: ChatSenderModel(
          id: 'u-2',
          fullName: 'Priya Nair',
          username: 'priya',
          role: 'STUDENT',
        ),
      );
      const archivedCh = ChatChannelModel(
        id: 'ch-arch',
        name: 'old-archive',
        userState: ConversationUserStateModel(isArchived: true),
      );
      service.channels = const [archivedCh];
      service.directChats = const [dm];
      service.currentChannel = dm;
      service.messages = [parsedPayMsg, parsedEventMsg];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
            chatServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      // Payment & Event cards + Universal DP widgets + Wallpaper button + Voice Note Mic + Scannable QR + UTR
      expect(find.text('₹499.00'), findsOneWidget);
      expect(find.text('Escrow Ref: escrow-99'), findsOneWidget);
      expect(find.text('Submit UTR'), findsOneWidget);
      expect(find.text('Scan QR'), findsOneWidget);
      expect(find.text('Hackathon Pitch Night'), findsOneWidget);
      expect(find.text('Going (3)'), findsOneWidget);
      expect(find.byType(CircleAvatarWidget), findsWidgets);
      expect(find.byTooltip('Chat wallpaper theme'), findsOneWidget);
      expect(find.byTooltip('Record voice note'), findsOneWidget);

      // Archived channel hidden by default, shown under Archived filter
      expect(find.text('old-archive'), findsNothing);
      await tester.tap(find.text('Archived'));
      await tester.pump();
      expect(find.text('old-archive'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
