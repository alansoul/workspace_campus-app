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

  testWidgets('CampusChatScreen renders unified Discord/WhatsApp tabs and composer', (
    tester,
  ) async {
    final service = ChatService(
      dio: Dio(),
      storage: SecureStorageService(const FlutterSecureStorage()),
      autoInit: false,
    );
    service.channels = const [
      ChatChannelModel(id: 'ch-1', name: 'general', description: 'Main campus'),
    ];
    service.currentChannel = service.channels.first;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
          chatServiceProvider.overrideWith((ref) => service),
        ],
        child: const MaterialApp(
          home: CampusChatScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('# general'), findsOneWidget);
    expect(find.text('Channels (1)'), findsOneWidget);
    expect(find.text('Directs (0)'), findsOneWidget);
    expect(find.text('Online (0)'), findsOneWidget);
    expect(find.text('Message general...'), findsOneWidget);
  });
}
