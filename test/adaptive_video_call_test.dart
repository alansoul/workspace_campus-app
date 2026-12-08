import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_mobile/core/storage/secure_storage_service.dart';
import 'package:campus_mobile/features/chat/data/models/chat_models.dart';
import 'package:campus_mobile/features/chat/data/services/chat_service.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/adaptive_video_call_sheet.dart';

void main() {
  testWidgets(
    'AdaptiveCallOverlay renders participant count roster, Stage/Grid toggle & Participants sheet cleanly on 390x844 mobile',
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
      service.availableRemoteCalls = const [
        ActiveCallSessionModel(
          id: 'sess-multi-1',
          channelId: 'dm-1',
          roomName: 'campus-dm-1',
          mode: 'DIRECT_ONE_TO_ONE',
          isDirect: true,
          activeParticipantCount: 3,
          joinedDevices: [
            CallParticipantSummaryModel(deviceKey: 'web-1', platform: 'WEB'),
            CallParticipantSummaryModel(
              deviceKey: 'win-2',
              platform: 'WINDOWS',
            ),
          ],
        ),
      ];
      service.focusOrAddLocalCall(
        const ActiveLocalCallEntry(
          sessionId: 'sess-multi-1',
          channelId: 'dm-1',
          roomName: 'campus-dm-1',
          title: 'Alan Soul',
          mode: 'DIRECT_ONE_TO_ONE',
          isDirect: true,
          networkProfile: CallNetworkProfile.auto,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Stack(children: [AdaptiveCallOverlay(chat: service)]),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Alan Soul'), findsOneWidget);
      expect(find.text('1-on-1 Cinema · Auto'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.byTooltip('Session participants (3)'), findsOneWidget);
      expect(find.byTooltip('Grid view'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Toggle Grid -> Stage view
      await tester.tap(find.byTooltip('Grid view'));
      await tester.pump();
      expect(find.byTooltip('Stage view'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Open Session Participants sheet
      await tester.tap(find.byTooltip('Session participants (3)'));
      await tester.pumpAndSettle();
      expect(find.text('In This Session (3)'), findsOneWidget);
      expect(find.text('Connected devices: WEB, WINDOWS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
