import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:campus_mobile/features/copilot/data/models/mochi_settings.dart';
import 'package:campus_mobile/features/copilot/presentation/widgets/mochi_avatar_widget.dart';

void main() {
  test('MochiConfig serializes, clamps, and infers prompt moods cleanly', () {
    final restored = MochiConfig.fromJson({
      'presetName': 'Midnight Velvet',
      'baseColor': 0xFF131638,
      'tipColor': 0xFF67E8F9,
      'furLength': 99.0,
      'environment': 'highrise',
    });

    expect(restored.presetName, 'Midnight Velvet');
    expect(MochiConfig.toHex(restored.baseColor), '#131638');
    expect(restored.furLength, 0.56);
    expect(restored.environment, 'highrise');

    expect(inferMochiMoodFromText('How does this work?'), MochiMood.confused);
    expect(inferMochiMoodFromText('Check exam', 'Warning: missed lab'), MochiMood.alert);
    expect(inferMochiMoodFromText('Hello!', 'Great, ready!'), MochiMood.happy);
  });

  testWidgets('MochiAvatarWidget renders native painter safely in tests', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: MochiAvatarWidget(size: 160, mood: MochiMood.happy),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(MochiAvatarWidget), findsOneWidget);
  });
}
