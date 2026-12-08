import 'package:campus_mobile/core/utils/external_url_helper.dart';
import 'package:campus_mobile/features/chat/data/models/chat_models.dart';
import 'package:campus_mobile/features/chat/data/services/rtc_provider_adapter.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/adaptive_video_call_sheet.dart';
import 'package:campus_mobile/features/freelance/presentation/widgets/northstar_modal_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'external URL safety guards placeholder Drive links and unsafe schemes',
    () {
      expect(
        isPlaceholderExternalUrl(
          'https://drive.google.com/example-service-delivery',
        ),
        isTrue,
      );
      expect(
        isValidSafeHttpUrl('https://drive.google.com/example-service-delivery'),
        isFalse,
      );
      expect(isValidSafeHttpUrl('javascript:alert(1)'), isFalse);
      expect(isValidSafeHttpUrl('https://github.com/northstar/app'), isTrue);
      expect(
        isValidSafeHttpUrl('https://drive.google.com/file/d/abc123/view'),
        isTrue,
      );
    },
  );

  test('LiveKit adaptive room options enforce echo cancellation, noise suppression, AGC & Opus RED/DTX', () {
    for (final profile in CallNetworkProfile.values) {
      final opts = buildAdaptiveRoomOptions(profile);
      expect(opts.adaptiveStream, isTrue);
      expect(opts.dynacast, isTrue);
      expect(opts.defaultAudioCaptureOptions.echoCancellation, isTrue);
      expect(opts.defaultAudioCaptureOptions.noiseSuppression, isTrue);
      expect(opts.defaultAudioCaptureOptions.autoGainControl, isTrue);
      expect(opts.defaultAudioPublishOptions.dtx, isTrue);
      expect(opts.defaultAudioPublishOptions.red, isTrue);
    }

    final lkAdapter = createRtcProviderAdapter(RtcProviderKind.livekit);
    final agoraAdapter = createRtcProviderAdapter(RtcProviderKind.agora);
    expect(lkAdapter.supportsDynacast, isTrue);
    expect(agoraAdapter.kind, RtcProviderKind.agora);
  });

  testWidgets(
    'NorthstarModalCard renders cleanly on both mobile and desktop viewports',
    (tester) async {
      for (final size in [const Size(390, 844), const Size(1280, 800)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => NorthstarModalCard(
                  title: 'Create Custom Offer',
                  subtitle: 'Direct fixed-price client quote',
                  icon: Icons.local_offer_outlined,
                  body: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        decoration: northstarFieldDecoration(
                          context,
                          labelText: 'Offer title',
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(onPressed: () {}, child: const Text('Cancel')),
                    FilledButton(
                      onPressed: () {},
                      child: const Text('Send Offer'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(find.text('Create Custom Offer'), findsOneWidget);
        expect(find.text('Send Offer'), findsOneWidget);
      }
      await tester.binding.setSurfaceSize(null);
    },
  );
}
