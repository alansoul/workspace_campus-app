enum RtcProviderKind { livekit, agora }

class RtcAudioCaptureConfig {
  const RtcAudioCaptureConfig({
    this.echoCancellation = true,
    this.noiseSuppression = true,
    this.autoGainControl = true,
  });

  final bool echoCancellation;
  final bool noiseSuppression;
  final bool autoGainControl;
}

class AgoraFallbackConfig {
  const AgoraFallbackConfig({
    required this.channelName,
    this.appId,
    this.token,
    this.enableDualStream = true,
  });

  final String? appId;
  final String channelName;
  final String? token;
  final bool enableDualStream;
}

class RtcCallDiagnosticsSnapshot {
  const RtcCallDiagnosticsSnapshot({
    required this.provider,
    required this.qualityLabel,
    required this.connectionState,
    required this.videoCodecLabel,
    required this.audioProcessingLabel,
    this.maxVideoBitrateKbps = 1200,
    this.targetFps = 24,
    this.isReconnecting = false,
    this.participantCount = 1,
  });

  final RtcProviderKind provider;
  final String qualityLabel;
  final String connectionState;
  final String videoCodecLabel;
  final String audioProcessingLabel;
  final int maxVideoBitrateKbps;
  final int targetFps;
  final bool isReconnecting;
  final int participantCount;
}

abstract class RtcProviderAdapter {
  RtcProviderKind get kind;
  RtcAudioCaptureConfig get audioCaptureConfig;
  bool get supportsSimulcast;
  bool get supportsDynacast;
}

class LiveKitRtcProviderAdapter implements RtcProviderAdapter {
  const LiveKitRtcProviderAdapter();

  @override
  RtcProviderKind get kind => RtcProviderKind.livekit;

  @override
  RtcAudioCaptureConfig get audioCaptureConfig => const RtcAudioCaptureConfig();

  @override
  bool get supportsSimulcast => true;

  @override
  bool get supportsDynacast => true;
}

class AgoraRtcProviderConfigAdapter implements RtcProviderAdapter {
  const AgoraRtcProviderConfigAdapter();

  @override
  RtcProviderKind get kind => RtcProviderKind.agora;

  @override
  RtcAudioCaptureConfig get audioCaptureConfig => const RtcAudioCaptureConfig();

  @override
  bool get supportsSimulcast => true;

  @override
  bool get supportsDynacast => false;
}

RtcProviderAdapter createRtcProviderAdapter([
  RtcProviderKind kind = RtcProviderKind.livekit,
]) {
  return kind == RtcProviderKind.agora
      ? const AgoraRtcProviderConfigAdapter()
      : const LiveKitRtcProviderAdapter();
}
