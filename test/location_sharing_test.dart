import 'package:campus_mobile/core/storage/secure_storage_service.dart';
import 'package:campus_mobile/core/utils/device_location_helper.dart';
import 'package:campus_mobile/features/chat/data/models/chat_models.dart';
import 'package:campus_mobile/features/chat/data/services/chat_service.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/rich_media_sheets.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'parses raw coordinates and Google/OSM URLs safely across platforms',
    () {
      final direct = parseCoordinatesOrMapUrl('28.6139, 77.2090');
      expect(direct, isNotNull);
      expect(direct!.lat, closeTo(28.6139, 0.0001));
      expect(direct.lng, closeTo(77.2090, 0.0001));

      final gmapsQ = parseCoordinatesOrMapUrl(
        'https://www.google.com/maps?q=19.0760,72.8777',
      );
      expect(gmapsQ, isNotNull);
      expect(gmapsQ!.lat, closeTo(19.0760, 0.0001));

      final gmapsAt = parseCoordinatesOrMapUrl(
        'https://www.google.com/maps/place/Test/@12.9716,77.5946,15z',
      );
      expect(gmapsAt, isNotNull);
      expect(gmapsAt!.lng, closeTo(77.5946, 0.0001));

      final osm = parseCoordinatesOrMapUrl(
        'https://www.openstreetmap.org/#map=16/51.5074/-0.1278',
      );
      expect(osm, isNotNull);
      expect(osm!.lng, closeTo(-0.1278, 0.0001));

      expect(parseCoordinatesOrMapUrl('95.0, 200.0'), isNull);
      expect(isValidLatLng(21.1285, 81.7662), isTrue);
      expect(isValidLatLng(-91.0, 0.0), isFalse);

      expect(
        buildSafeGoogleMapsUri(21.1285, 81.7662).toString(),
        'https://www.google.com/maps?q=21.128500%2C81.766200',
      );
    },
  );

  testWidgets(
    'RichMessageCardWidget renders LIVE badge and Copy/Share actions on LOCATION card',
    (tester) async {
      final chat = ChatService(
        dio: Dio(),
        storage: SecureStorageService(const FlutterSecureStorage()),
        autoInit: false,
      );
      final msg = ChatMessageModel(
        id: 'm1',
        channelId: 'c1',
        senderId: 'u2',
        content: 'My Current Location',
        createdAt: DateTime(2026, 12, 8, 12, 0),
        messageType: 'LOCATION',
        sender: const ChatSenderModel(
          id: 'u2',
          fullName: 'Priya',
          role: 'STUDENT',
        ),
        metadata: const {
          'kind': 'LOCATION',
          'label': 'My Current Location',
          'address': 'Connaught Place, New Delhi',
          'lat': 28.6315,
          'lng': 77.2167,
          'isLive': true,
          'accuracyMeters': 14,
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RichMessageCardWidget(chat: chat, msg: msg, isMe: false),
          ),
        ),
      );

      expect(find.text('My Current Location'), findsOneWidget);
      expect(find.text('LIVE ±14m'), findsOneWidget);
      expect(find.text('Maps'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
    },
  );
}
