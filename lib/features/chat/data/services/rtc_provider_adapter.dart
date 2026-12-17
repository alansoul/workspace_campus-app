// ============================================================================
// rtc_provider_adapter.dart
// Purpose: Defines provider-agnostic RTC (voice/video) configuration models,
//          call diagnostics snapshots, and adapters for LiveKit and Agora.
// Role in app: Used by the chat calling layer to read normalized media
//              capabilities (audio capture flags, simulcast, dynacast) and
//              report call diagnostics across mobile and desktop clients.
// ============================================================================

/// Supported real-time communication (RTC) media backends for calls.
enum RtcProviderKind {
  /// Primary WebRTC SFU backend used for standard campus voice and video calls.
  livekit,

  /// Fallback RTC backend used when LiveKit is unavailable or configured off.
  agora,
}

/// Audio preprocessing flags applied when capturing local microphone input.
class RtcAudioCaptureConfig {
  /// Creates an audio capture configuration with all voice enhancements on by default.
  const RtcAudioCaptureConfig({
    this.echoCancellation = true,
    this.noiseSuppression = true,
    this.autoGainControl = true,
  });

  /// Whether acoustic echo cancellation is enabled for speaker/mic playback.
  final bool echoCancellation;

  /// Whether background noise suppression filters ambient audio.
  final bool noiseSuppression;

  /// Whether automatic gain control normalizes microphone volume levels.
  final bool autoGainControl;
}

/// Connection parameters required when falling back to the Agora RTC SDK.
class AgoraFallbackConfig {
  /// Creates an Agora channel configuration, defaulting to dual-stream video.
  const AgoraFallbackConfig({
    required this.channelName,
    this.appId,
    this.token,
    this.enableDualStream = true,
  });

  /// Agora project App ID provided by the backend when Agora fallback is active.
  final String? appId;

  /// Target Agora room/channel identifier matching the chat call session.
  final String channelName;

  /// Short-lived RTC authentication token issued for this user and channel.
  final String? token;

  /// Whether Agora should publish both high and low video streams for adaptive bitrate.
  final bool enableDualStream;
}

/// Immutable snapshot of active call quality, codec, and connection metrics.
class RtcCallDiagnosticsSnapshot {
  /// Creates a diagnostics snapshot for rendering call-health indicators in the UI.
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

  /// Active RTC provider handling media transport for this call.
  final RtcProviderKind provider;

  /// Human-readable quality profile label (for example, HD, Balanced, or Data Saver).
  final String qualityLabel;

  /// Current transport connection state string shown in diagnostics panels.
  final String connectionState;

  /// Active video codec name (for example, VP8, VP9, or H264).
  final String videoCodecLabel;

  /// Summary label describing active audio DSP filters.
  final String audioProcessingLabel;

  /// Maximum outbound video bitrate cap in kilobits per second.
  final int maxVideoBitrateKbps;

  /// Target video frame rate configured for the active network profile.
  final int targetFps;

  /// Whether the media transport is currently attempting to reconnect.
  final bool isReconnecting;

  /// Total number of participants currently observed in the call room.
  final int participantCount;
}

/// Common capability interface abstracting differences between RTC providers.
abstract class RtcProviderAdapter {
  /// Which RTC backend this adapter represents.
  RtcProviderKind get kind;

  /// Default microphone DSP settings recommended for this provider.
  RtcAudioCaptureConfig get audioCaptureConfig;

  /// Whether the provider can publish multiple video quality layers simultaneously.
  bool get supportsSimulcast;

  /// Whether the provider dynamically pauses unsubscribed video tracks (LiveKit dynacast).
  bool get supportsDynacast;
}

/// `RtcProviderAdapter` implementation for the primary LiveKit media server.
class LiveKitRtcProviderAdapter implements RtcProviderAdapter {
  /// Creates a const LiveKit capability adapter.
  const LiveKitRtcProviderAdapter();

  /// Identifies this adapter as `RtcProviderKind.livekit`.
  @override
  RtcProviderKind get kind => RtcProviderKind.livekit;

  /// Returns default echo cancellation, noise suppression, and AGC settings.
  @override
  RtcAudioCaptureConfig get audioCaptureConfig => const RtcAudioCaptureConfig();

  /// LiveKit supports multi-layer simulcast publishing.
  @override
  bool get supportsSimulcast => true;

  /// LiveKit supports server-driven dynacast layer pausing.
  @override
  bool get supportsDynacast => true;
}

/// `RtcProviderAdapter` implementation for the Agora fallback media backend.
class AgoraRtcProviderConfigAdapter implements RtcProviderAdapter {
  /// Creates a const Agora fallback capability adapter.
  const AgoraRtcProviderConfigAdapter();

  /// Identifies this adapter as `RtcProviderKind.agora`.
  @override
  RtcProviderKind get kind => RtcProviderKind.agora;

  /// Returns default echo cancellation, noise suppression, and AGC settings.
  @override
  RtcAudioCaptureConfig get audioCaptureConfig => const RtcAudioCaptureConfig();

  /// Agora dual-stream mode fulfills simulcast-style quality switching.
  @override
  bool get supportsSimulcast => true;

  /// Agora does not expose LiveKit-style dynacast track subscription pausing.
  @override
  bool get supportsDynacast => false;
}

/// Returns the capability adapter matching `kind`, defaulting to LiveKit.
RtcProviderAdapter createRtcProviderAdapter([
  RtcProviderKind kind = RtcProviderKind.livekit,
]) {
  // Select the Agora config adapter only when explicitly requested; default to LiveKit.
  return kind == RtcProviderKind.agora
      ? const AgoraRtcProviderConfigAdapter()
      : const LiveKitRtcProviderAdapter();
}
