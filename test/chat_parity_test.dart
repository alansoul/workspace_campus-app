import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_mobile/core/storage/secure_storage_service.dart';
import 'package:campus_mobile/features/auth/data/auth_repository.dart';
import 'package:campus_mobile/features/auth/data/models/user_model.dart';
import 'package:campus_mobile/features/chat/data/models/chat_models.dart';
import 'package:campus_mobile/features/chat/data/services/chat_service.dart';
import 'package:campus_mobile/features/chat/presentation/screens/campus_chat_screen.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/calls_and_status_widgets.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/campus_map_viewer_screen.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/northstar_circle_panels.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/rich_media_sheets.dart';

class _TestAuthRepository implements AuthRepository {
  @override
  Future<UserModel?> getProfile() async => UserModel(
        id: 'u-1',
        email: 'rohan@iiitnr.edu.in',
        username: 'rohan',
        fullName: 'Rohan Bhandari',
        role: 'STUDENT',
        accountType: 'INSTITUTIONAL',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ChatService _makeChatService() {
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
    email: 'rohan@iiitnr.edu.in',
    username: 'rohan',
    fullName: 'Rohan Bhandari',
    presence: CirclePresenceModel(
      userId: 'u-1',
      status: 'ONLINE',
      customText: 'Building Northstar',
    ),
    preferences: CirclePreferencesModel(),
  );
  return service;
}

void main() {
  testWidgets(
    'showAttachmentTraySheet renders all tray actions without clipping on 390px mobile width',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final chat = _makeChatService();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showAttachmentTraySheet(
                    context: context,
                    chat: chat,
                    setUploading: (_) {},
                  ),
                  child: const Text('Open Tray'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Tray'));
      await tester.pumpAndSettle();

      expect(find.text('Share to Northstar Circle'), findsOneWidget);
      expect(find.text('Document'), findsOneWidget);
      expect(find.text('Location'), findsOneWidget);
      expect(find.text('Contact'), findsOneWidget);
      expect(find.text('Poll'), findsOneWidget);
      expect(find.text('Payment'), findsOneWidget);
      expect(find.text('Event'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Document attachment sheet exposes native device picker and URL fallback',
    (tester) async {
      final chat = _makeChatService();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showAttachmentTraySheet(
                  context: context,
                  chat: chat,
                  setUploading: (_) {},
                ),
                child: const Text('Tray'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tray'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Document'));
      await tester.pumpAndSettle();

      expect(
        find.text('Select File from Device (PDF, Docs, Media)'),
        findsOneWidget,
      );
      expect(find.text('Document name'), findsOneWidget);
      expect(find.text('Document URL (Drive / PDF)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CampusMapViewerScreen displays Back button, place details, and Google Maps action',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => openCampusMapViewer(
                  context,
                  label: 'Dhamtari Clock Tower',
                  address: 'Dhamtari, Chhattisgarh',
                  lat: 20.7072,
                  lng: 81.5494,
                ),
                child: const Text('Open Map'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Map'));
      await tester.pumpAndSettle();

      expect(find.text('Dhamtari Clock Tower'), findsWidgets);
      expect(find.byTooltip('Back to chat'), findsOneWidget);
      expect(find.text('Google Maps'), findsOneWidget);

      await tester.tap(find.byTooltip('Back to chat'));
      await tester.pumpAndSettle();

      expect(find.text('Open Map'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FlutterStatusUpdatesSection renders My Status edit/remove controls and opens edit dialog',
    (tester) async {
      final chat = _makeChatService();
      final feed = CircleStatusFeedModel(
        myStatuses: [
          CircleStatusItemModel(
            id: 'st-1',
            userId: 'u-1',
            authorName: 'Rohan Bhandari',
            textContent: 'Working on Campus Circle parity!',
            createdAt: DateTime(2026, 12, 8, 12, 0),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlutterStatusUpdatesSection(chat: chat, initialFeed: feed),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('My Status'), findsOneWidget);
      expect(find.text('Working on Campus Circle parity!'), findsOneWidget);
      expect(find.byTooltip('Edit status'), findsOneWidget);
      expect(find.byTooltip('Remove status'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit status'));
      await tester.pumpAndSettle();

      expect(find.text('Edit 24h Status'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CircleSearchPanel, CircleFilesPanel, CircleEventsAndMcpPanel & CircleAlertsPanel render cleanly',
    (tester) async {
      final chat = _makeChatService();
      chat.circleSearchHits = const [
        CircleMessageSearchHitModel(
          id: 'hit-1',
          channelId: 'ch-1',
          channelName: 'general',
          isDirect: false,
          senderName: 'Alan Soul',
          content: 'Shared lab handout PDF',
        ),
      ];
      chat.circleSearchError = 'Search index warming up';
      chat.circleFiles = [
        CircleFileItemModel(
          id: 'f-1',
          messageId: 'm-99',
          channelId: 'ch-1',
          channelName: '#general',
          fileUrl: '/api/chat/files/notes.pdf',
          fileName: 'notes.pdf',
          fileType: 'PDF',
          senderName: 'Rohan Bhandari',
          createdAt: DateTime(2026, 12, 8, 15, 0),
        ),
      ];
      chat.gmailEvents = [
        CircleGmailEventModel(
          id: 'ev-1',
          externalId: 'gm-1',
          title: 'Campus Hackathon Kickoff',
          venue: 'Main Auditorium',
          startsAt: DateTime(2026, 12, 10, 10, 0),
        ),
      ];
      chat.githubRepos = const [
        GithubRepoItemModel(
          id: 1,
          name: 'northstar-os',
          fullName: 'northstar/northstar-os',
          url: 'https://github.com/northstar/northstar-os',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CircleSearchPanel(
              chat: chat,
              onOpenChannelId: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Search index warming up'), findsOneWidget);
      expect(find.text('Shared lab handout PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CircleEventsAndMcpPanel(
              chat: chat,
              onOpenChannelId: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Events, Gmail Sync & GitHub MCP'), findsOneWidget);
      expect(find.text('Connect Real Gmail'), findsOneWidget);
      expect(find.text('GitHub MCP Connector'), findsOneWidget);
      expect(find.text('Campus Hackathon Kickoff'), findsOneWidget);
      expect(find.text('northstar/northstar-os'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(child: CircleFilesPanel(chat: chat)),
                Expanded(child: CircleAlertsPanel(chat: chat)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Shared Files & Media'), findsOneWidget);
      expect(find.text('notes.pdf'), findsOneWidget);
      expect(find.text('Notifications & Quiet Hours'), findsOneWidget);
      expect(
        find.text('Hide message preview in notifications'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CampusChatScreen shows clickable message actions button (Edit / Save bookmark) on own messages',
    (tester) async {
      final chat = _makeChatService();
      chat.messages = [
        ChatMessageModel(
          id: 'm-own',
          channelId: 'ch-1',
          senderId: 'u-1',
          content: 'Original message from Rohan',
          createdAt: DateTime.now(),
          sender: const ChatSenderModel(
            id: 'u-1',
            fullName: 'Rohan Bhandari',
            username: 'rohan',
            role: 'STUDENT',
          ),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_TestAuthRepository()),
            chatServiceProvider.overrideWith((ref) => chat),
          ],
          child: const MaterialApp(home: CampusChatScreen()),
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Save bookmark'), findsOneWidget);
      expect(find.text('Edit message'), findsOneWidget);
      expect(find.text('Delete message'), findsOneWidget);

      await tester.ensureVisible(find.text('Edit message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit message'));
      await tester.pumpAndSettle();

      expect(find.text('Editing message'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
