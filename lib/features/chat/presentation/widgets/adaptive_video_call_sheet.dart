import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';
import '../../data/services/rtc_provider_adapter.dart';

const _defaultAudioCapture = lk.AudioCaptureOptions(
  echoCancellation: true,
  noiseSuppression: true,
  autoGainControl: true,
);

lk.RoomOptions buildAdaptiveRoomOptions(CallNetworkProfile profile) {
  switch (profile) {
    case CallNetworkProfile.highHd:
      return const lk.RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultAudioCaptureOptions: _defaultAudioCapture,
        defaultCameraCaptureOptions: lk.CameraCaptureOptions(
          params: lk.VideoParametersPresets.h1080_169,
          maxFrameRate: 30,
        ),
        defaultVideoPublishOptions: lk.VideoPublishOptions(
          simulcast: true,
          degradationPreference: lk.DegradationPreference.maintainResolution,
          videoEncoding: lk.VideoEncoding(
            maxBitrate: 2500000,
            maxFramerate: 30,
          ),
        ),
        defaultAudioPublishOptions: lk.AudioPublishOptions(
          dtx: true,
          red: true,
          encoding: lk.AudioEncoding.presetMusicStereo,
        ),
      );
    case CallNetworkProfile.lowBandwidth:
      return const lk.RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultAudioCaptureOptions: _defaultAudioCapture,
        defaultCameraCaptureOptions: lk.CameraCaptureOptions(
          params: lk.VideoParametersPresets.h216_169,
          maxFrameRate: 15,
        ),
        defaultVideoPublishOptions: lk.VideoPublishOptions(
          simulcast: true,
          degradationPreference: lk.DegradationPreference.maintainFramerate,
          videoEncoding: lk.VideoEncoding(maxBitrate: 220000, maxFramerate: 15),
        ),
        defaultAudioPublishOptions: lk.AudioPublishOptions(
          dtx: true,
          red: true,
          encoding: lk.AudioEncoding.presetSpeech,
        ),
      );
    case CallNetworkProfile.audioOnly:
      return const lk.RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultAudioCaptureOptions: _defaultAudioCapture,
        defaultCameraCaptureOptions: lk.CameraCaptureOptions(
          params: lk.VideoParametersPresets.h180_169,
          maxFrameRate: 10,
        ),
        defaultVideoPublishOptions: lk.VideoPublishOptions(
          simulcast: false,
          degradationPreference: lk.DegradationPreference.maintainFramerate,
          videoEncoding: lk.VideoEncoding(maxBitrate: 100000, maxFramerate: 10),
        ),
        defaultAudioPublishOptions: lk.AudioPublishOptions(
          dtx: true,
          red: true,
          encoding: lk.AudioEncoding.presetSpeech,
        ),
      );
    case CallNetworkProfile.balanced:
    case CallNetworkProfile.auto:
      return const lk.RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultAudioCaptureOptions: _defaultAudioCapture,
        defaultCameraCaptureOptions: lk.CameraCaptureOptions(
          params: lk.VideoParametersPresets.h720_169,
          maxFrameRate: 24,
        ),
        defaultVideoPublishOptions: lk.VideoPublishOptions(
          simulcast: true,
          degradationPreference: lk.DegradationPreference.balanced,
          videoEncoding: lk.VideoEncoding(
            maxBitrate: 1200000,
            maxFramerate: 24,
          ),
        ),
        defaultAudioPublishOptions: lk.AudioPublishOptions(
          dtx: true,
          red: true,
          encoding: lk.AudioEncoding.presetMusic,
        ),
      );
  }
}

class AdaptiveCallOverlay extends StatefulWidget {
  final ChatService chat;

  const AdaptiveCallOverlay({super.key, required this.chat});

  @override
  State<AdaptiveCallOverlay> createState() => _AdaptiveCallOverlayState();
}

class _AdaptiveCallOverlayState extends State<AdaptiveCallOverlay> {
  final Map<String, lk.Room> _rooms = {};
  final Map<String, lk.EventsListener<lk.RoomEvent>> _listeners = {};
  final Set<String> _connectingSessions = {};
  final Set<String> _reconnectingSessions = {};
  final Map<String, String> _sessionErrors = {};
  final Map<String, String> _sessionWarnings = {};
  final Map<String, lk.ConnectionQuality> _sessionQualities = {};
  final Map<String, int> _poorSamplesBySession = {};
  final Map<String, bool> _wasHeldBySession = {};
  final Map<String, bool> _micMutedBySession = {};
  final Map<String, bool> _camOffBySession = {};
  final Map<String, bool> _screenShareBySession = {};
  final RtcProviderAdapter _rtcAdapter = createRtcProviderAdapter();
  bool _frontCamera = true;
  bool _speakerphoneOn = true;
  bool _showDiagnostics = false;

  bool get _isWidgetTest {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return true;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncRooms();
  }

  @override
  void didUpdateWidget(covariant AdaptiveCallOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRooms();
  }

  Future<void> _syncRooms() async {
    final activeEntries = widget.chat.activeCalls;
    final activeIds = activeEntries.map((c) => c.sessionId).toSet();

    // Dispose rooms that are no longer in activeCalls (leaveCall / call:ended)
    final staleIds = _rooms.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final staleId in staleIds) {
      await _disposeSingleRoom(staleId);
    }

    // Connect newly joined calls and sync hold / quality state across every live room
    for (final entry in activeEntries) {
      final sid = entry.sessionId;
      final existingRoom = _rooms[sid];
      if (existingRoom != null) {
        _applyHoldAndAudioOnlyState(entry, existingRoom);
        continue;
      }

      if (_connectingSessions.contains(sid)) continue;
      if (_isWidgetTest || entry.token == null || entry.serverUrl == null) {
        _camOffBySession.putIfAbsent(
          sid,
          () =>
              !entry.isVideo ||
              entry.networkProfile == CallNetworkProfile.audioOnly,
        );
        continue;
      }

      _connectingSessions.add(sid);
      _sessionErrors.remove(sid);
      _camOffBySession[sid] =
          !entry.isVideo ||
          entry.networkProfile == CallNetworkProfile.audioOnly;
      _micMutedBySession[sid] = entry.isOnHold;
      if (mounted) setState(() {});

      final room = lk.Room(
        roomOptions: buildAdaptiveRoomOptions(entry.networkProfile),
      );
      final listener = room.createListener();
      listener
        ..on<lk.RoomConnectedEvent>((_) {
          _connectingSessions.remove(sid);
          _reconnectingSessions.remove(sid);
          if (mounted) setState(() {});
        })
        ..on<lk.RoomReconnectingEvent>((_) {
          if (mounted) setState(() => _reconnectingSessions.add(sid));
        })
        ..on<lk.RoomReconnectedEvent>((_) {
          if (mounted) setState(() => _reconnectingSessions.remove(sid));
        })
        ..on<lk.RoomDisconnectedEvent>((_) {
          _reconnectingSessions.remove(sid);
          if (mounted) setState(() {});
        })
        ..on<lk.ParticipantConnectedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.ParticipantDisconnectedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.TrackSubscribedEvent>((_) {
          _applyRemoteHoldAudio(entry, room);
          if (mounted) setState(() {});
        })
        ..on<lk.TrackUnsubscribedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.LocalTrackPublishedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.ParticipantConnectionQualityUpdatedEvent>((ev) {
          if (ev.participant is lk.LocalParticipant && mounted) {
            setState(() => _sessionQualities[sid] = ev.connectionQuality);
            if (ev.connectionQuality == lk.ConnectionQuality.poor &&
                entry.networkProfile == CallNetworkProfile.auto) {
              final count = (_poorSamplesBySession[sid] ?? 0) + 1;
              _poorSamplesBySession[sid] = count;
              if (count >= 3) {
                _poorSamplesBySession[sid] = 0;
                unawaited(
                  widget.chat.setCallNetworkProfile(
                    sid,
                    CallNetworkProfile.lowBandwidth,
                  ),
                );
              }
            } else {
              _poorSamplesBySession[sid] = 0;
            }
          }
        });

      _rooms[sid] = room;
      _listeners[sid] = listener;

      try {
        await room.connect(entry.serverUrl!, entry.token!);
        _connectingSessions.remove(sid);
        final latestEntry =
            widget.chat.activeCalls
                .where((c) => c.sessionId == sid)
                .firstOrNull ??
            entry;
        final shouldMic = !latestEntry.isOnHold;
        final shouldCam =
            latestEntry.isVideo &&
            !latestEntry.isOnHold &&
            latestEntry.networkProfile != CallNetworkProfile.audioOnly;

        bool micEnabled = false;
        bool camEnabled = false;
        String? mediaWarning;

        if (shouldMic) {
          try {
            await room.localParticipant?.setMicrophoneEnabled(true);
            micEnabled = true;
          } catch (micErr) {
            mediaWarning =
                'Microphone blocked or unavailable ($micErr). Connected in listen-only mode.';
          }
        }

        if (shouldCam) {
          try {
            await room.localParticipant?.setCameraEnabled(true);
            camEnabled = true;
          } catch (_) {
            mediaWarning ??= 'Camera permission blocked or busy. Connected in audio/listen mode.';
          }
        }

        _wasHeldBySession[sid] = latestEntry.isOnHold;
        _micMutedBySession[sid] = !micEnabled;
        _camOffBySession[sid] = !camEnabled;
        if (mediaWarning != null) {
          _sessionWarnings[sid] = mediaWarning;
        } else {
          _sessionWarnings.remove(sid);
        }
        _applyRemoteHoldAudio(latestEntry, room);
        if (mounted) setState(() {});
      } catch (e) {
        _connectingSessions.remove(sid);
        if (mounted) {
          setState(() {
            _sessionErrors[sid] = 'Could not join LiveKit room: $e';
          });
        }
      }
    }
  }

  void _applyRemoteHoldAudio(ActiveLocalCallEntry entry, lk.Room room) {
    for (final remote in room.remoteParticipants.values) {
      for (final pub in remote.audioTrackPublications) {
        try {
          pub.track?.mediaStreamTrack.enabled = !entry.isOnHold;
        } catch (_) {
          // Ignore platform track toggle edge cases
        }
      }
    }
  }

  void _applyHoldAndAudioOnlyState(ActiveLocalCallEntry entry, lk.Room room) {
    final lp = room.localParticipant;
    if (lp == null) return;
    final sid = entry.sessionId;
    final wasHeld = _wasHeldBySession[sid] ?? false;
    _wasHeldBySession[sid] = entry.isOnHold;

    _applyRemoteHoldAudio(entry, room);

    if (entry.isOnHold) {
      unawaited(lp.setMicrophoneEnabled(false));
      unawaited(lp.setCameraEnabled(false));
      return;
    }

    if (wasHeld && !entry.isOnHold) {
      final restoreMic = !(_micMutedBySession[sid] ?? false);
      final restoreCam =
          entry.isVideo &&
          entry.networkProfile != CallNetworkProfile.audioOnly &&
          !(_camOffBySession[sid] ?? false);
      unawaited(lp.setMicrophoneEnabled(restoreMic));
      unawaited(lp.setCameraEnabled(restoreCam));
    } else if (entry.networkProfile == CallNetworkProfile.audioOnly) {
      unawaited(lp.setCameraEnabled(false));
    }
  }

  Future<void> _disposeSingleRoom(String sessionId) async {
    _connectingSessions.remove(sessionId);
    _sessionErrors.remove(sessionId);
    _sessionWarnings.remove(sessionId);
    _sessionQualities.remove(sessionId);
    _wasHeldBySession.remove(sessionId);
    _micMutedBySession.remove(sessionId);
    _camOffBySession.remove(sessionId);
    _screenShareBySession.remove(sessionId);
    await _listeners.remove(sessionId)?.dispose();
    final room = _rooms.remove(sessionId);
    if (room != null) {
      await room.disconnect();
      await room.dispose();
    }
  }

  Future<void> _disposeAllRooms() async {
    final keys = _rooms.keys.toList();
    for (final sid in keys) {
      await _disposeSingleRoom(sid);
    }
  }

  @override
  void dispose() {
    unawaited(_disposeAllRooms());
    super.dispose();
  }

  Future<void> _toggleMic(String sessionId) async {
    final nextMuted = !(_micMutedBySession[sessionId] ?? false);
    try {
      await _rooms[sessionId]?.localParticipant?.setMicrophoneEnabled(
        !nextMuted,
      );
      _micMutedBySession[sessionId] = nextMuted;
      if (!nextMuted) _sessionWarnings.remove(sessionId);
    } catch (e) {
      _micMutedBySession[sessionId] = true;
      _sessionWarnings[sessionId] =
          'Microphone permission blocked or unavailable. Connected in listen-only mode ($e).';
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleCam(String sessionId) async {
    final nextOff = !(_camOffBySession[sessionId] ?? false);
    try {
      await _rooms[sessionId]?.localParticipant?.setCameraEnabled(!nextOff);
      _camOffBySession[sessionId] = nextOff;
      if (!nextOff) _sessionWarnings.remove(sessionId);
    } catch (e) {
      _camOffBySession[sessionId] = true;
      _sessionWarnings[sessionId] =
          'Camera permission blocked or busy. Staying in audio/listen mode ($e).';
    }
    if (mounted) setState(() {});
  }

  Future<void> _retryMediaPermissions(String sessionId, bool wantsVideo) async {
    final room = _rooms[sessionId];
    if (room?.localParticipant == null) return;
    _sessionWarnings.remove(sessionId);
    try {
      await room!.localParticipant!.setMicrophoneEnabled(true);
      _micMutedBySession[sessionId] = false;
    } catch (e) {
      _micMutedBySession[sessionId] = true;
      _sessionWarnings[sessionId] =
          'Allow microphone/camera access in device/browser settings, then tap Retry ($e).';
    }
    if (wantsVideo) {
      try {
        await room!.localParticipant!.setCameraEnabled(true);
        _camOffBySession[sessionId] = false;
      } catch (_) {
        _camOffBySession[sessionId] = true;
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleScreenShare(String sessionId) async {
    final next = !(_screenShareBySession[sessionId] ?? false);
    setState(() => _screenShareBySession[sessionId] = next);
    await _rooms[sessionId]?.localParticipant?.setScreenShareEnabled(next);
  }

  Future<void> _switchCamera(String sessionId) async {
    final lp = _rooms[sessionId]?.localParticipant;
    if (lp == null) return;
    final camPub = lp.videoTrackPublications.firstOrNull;
    final track = camPub?.track;
    if (track is lk.LocalVideoTrack) {
      _frontCamera = !_frontCamera;
      await track.setCameraPosition(
        _frontCamera ? lk.CameraPosition.front : lk.CameraPosition.back,
      );
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.chat.focusedCall;
    if (focused == null) return const SizedBox.shrink();

    final room = _rooms[focused.sessionId];
    final connecting = _connectingSessions.contains(focused.sessionId);
    final connectionError = _sessionErrors[focused.sessionId];
    final mediaWarning = _sessionWarnings[focused.sessionId];
    final quality =
        _sessionQualities[focused.sessionId] ?? lk.ConnectionQuality.good;
    final micMuted = _micMutedBySession[focused.sessionId] ?? focused.isOnHold;
    final camOff =
        _camOffBySession[focused.sessionId] ??
        (!focused.isVideo ||
            focused.networkProfile == CallNetworkProfile.audioOnly);
    final screenSharing = _screenShareBySession[focused.sessionId] ?? false;

    final remoteParticipants =
        room?.remoteParticipants.values.toList() ?? const [];
    final localParticipant = room?.localParticipant;
    final isLowQuality =
        quality == lk.ConnectionQuality.poor ||
        focused.networkProfile == CallNetworkProfile.lowBandwidth ||
        focused.networkProfile == CallNetworkProfile.audioOnly;

    return Positioned.fill(
      child: Material(
        color: AppColors.chatWallpaperDark,
        child: SafeArea(
          child: Column(
            children: [
              // Top bar: Title + Connection Health + Network Quality + Minimize
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFF111B21),
                  border: Border(bottom: BorderSide(color: Color(0x1FFFFFFF))),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: focused.isOnHold
                            ? AppColors.warning
                            : (isLowQuality ? Colors.amber : AppColors.success),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            focused.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            '${focused.isDirect ? "1-on-1 Cinema" : "Group Room"} · ${focused.networkProfile.shortLabel}'
                            '${focused.isOnHold ? " · ON HOLD" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<CallNetworkProfile>(
                      tooltip: 'Adaptive Network Profile',
                      initialValue: focused.networkProfile,
                      onSelected: (profile) => widget.chat
                          .setCallNetworkProfile(focused.sessionId, profile),
                      itemBuilder: (context) => CallNetworkProfile.values
                          .map(
                            (p) => PopupMenuItem<CallNetworkProfile>(
                              value: p,
                              child: Text(p.label),
                            ),
                          )
                          .toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.network_check_rounded,
                              size: 16,
                              color: isLowQuality
                                  ? Colors.amber
                                  : Colors.greenAccent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              focused.networkProfile.shortLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Call diagnostics',
                      onPressed: () =>
                          setState(() => _showDiagnostics = !_showDiagnostics),
                      icon: Icon(
                        Icons.analytics_outlined,
                        color: _showDiagnostics
                            ? const Color(0xFFD4FF52)
                            : Colors.white70,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Minimize call',
                      onPressed: () => widget.chat.setCallMinimized(true),
                      icon: const Icon(
                        Icons.picture_in_picture_alt_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),

              if (_reconnectingSessions.contains(focused.sessionId))
                Container(
                  width: double.infinity,
                  color: Colors.amber.shade800.withValues(alpha: 0.9),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: const Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Reconnecting WebRTC media stream smoothly...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              if (_showDiagnostics)
                Container(
                  width: double.infinity,
                  color: const Color(0xFF0F172A),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text(
                        '${_rtcAdapter.kind.name.toUpperCase()} · ${quality.name.toUpperCase()}',
                        style: const TextStyle(
                          color: Color(0xFFD4FF52),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Profile: ${focused.networkProfile.shortLabel}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        'Participants: ${remoteParticipants.length + 1}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        'Audio: AEC ${_rtcAdapter.audioCaptureConfig.echoCancellation ? "ON" : "OFF"} · NS/AGC · DTX/RED',
                        style: const TextStyle(
                          color: Colors.greenAccent,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),

              // Simultaneous Multi-Call Switcher Strip
              if (widget.chat.activeCalls.length > 1)
                Container(
                  height: 44,
                  color: const Color(0xFF0F172A),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.chat.activeCalls.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final entry = widget.chat.activeCalls[idx];
                      final isFocused = entry.sessionId == focused.sessionId;
                      return ChoiceChip(
                        selected: isFocused,
                        onSelected: (_) =>
                            widget.chat.switchFocusedCall(entry.sessionId),
                        label: Text(
                          '${entry.title}${entry.isOnHold ? " (Hold)" : ""}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    },
                  ),
                ),

              // Weak Network Recovery Prompt
              if (quality == lk.ConnectionQuality.poor &&
                  focused.networkProfile != CallNetworkProfile.lowBandwidth &&
                  focused.networkProfile != CallNetworkProfile.audioOnly)
                Container(
                  width: double.infinity,
                  color: Colors.amber.withValues(alpha: 0.16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.signal_wifi_bad_rounded,
                        color: Colors.amber,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Weak network detected — switch to Low Bandwidth Safe (240p + RED audio) for stability.',
                          style: TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.chat.setCallNetworkProfile(
                          focused.sessionId,
                          CallNetworkProfile.lowBandwidth,
                        ),
                        child: const Text('Switch'),
                      ),
                    ],
                  ),
                ),

              if (focused.isOnHold)
                Container(
                  width: double.infinity,
                  color: Colors.deepOrange.withValues(alpha: 0.25),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.pause_circle_outline_rounded,
                        color: Colors.orangeAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Call is currently on hold on this device.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      FilledButton.tonal(
                        onPressed: () =>
                            widget.chat.toggleHoldCall(focused.sessionId),
                        child: const Text('Resume'),
                      ),
                    ],
                  ),
                ),

              if (mediaWarning != null)
                Container(
                  width: double.infinity,
                  color: Colors.amber.withValues(alpha: 0.16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.mic_off_rounded,
                        color: Colors.amber,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          mediaWarning,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _retryMediaPermissions(
                          focused.sessionId,
                          focused.isVideo &&
                              focused.networkProfile !=
                                  CallNetworkProfile.audioOnly,
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),

              // Main Stage: 1-on-1 Cinema Stage OR Responsive Group Grid
              Expanded(
                child: connecting
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 12),
                            Text(
                              'Connecting adaptive HD media room...',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      )
                    : connectionError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            connectionError,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      )
                    : focused.isDirect
                    ? _buildOneToOneCinemaStage(
                        focused,
                        remoteParticipants.firstOrNull,
                        localParticipant,
                        camOff,
                      )
                    : _buildGroupGrid(remoteParticipants, localParticipant),
              ),

              // Call Control Deck
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFF111B21),
                  border: Border(top: BorderSide(color: Color(0x1FFFFFFF))),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _CallActionButton(
                      icon: micMuted
                          ? Icons.mic_off_rounded
                          : Icons.mic_rounded,
                      label: micMuted ? 'Unmute' : 'Mute',
                      active: !micMuted,
                      onPressed: () => _toggleMic(focused.sessionId),
                    ),
                    _CallActionButton(
                      icon: camOff
                          ? Icons.videocam_off_rounded
                          : Icons.videocam_rounded,
                      label: camOff ? 'Start Cam' : 'Cam Off',
                      active: !camOff,
                      onPressed: () => _toggleCam(focused.sessionId),
                    ),
                    if (!kIsWeb &&
                        (defaultTargetPlatform == TargetPlatform.android ||
                            defaultTargetPlatform == TargetPlatform.iOS)) ...[
                      _CallActionButton(
                        icon: Icons.flip_camera_ios_rounded,
                        label: 'Flip',
                        active: true,
                        onPressed: () => _switchCamera(focused.sessionId),
                      ),
                      _CallActionButton(
                        icon: _speakerphoneOn
                            ? Icons.volume_up_rounded
                            : Icons.hearing_rounded,
                        label: _speakerphoneOn ? 'Speaker' : 'Earpiece',
                        active: _speakerphoneOn,
                        onPressed: () async {
                          final next = !_speakerphoneOn;
                          setState(() => _speakerphoneOn = next);
                          try {
                            await lk.Hardware.instance.setSpeakerphoneOn(next);
                          } catch (_) {}
                        },
                      ),
                    ],
                    _CallActionButton(
                      icon: screenSharing
                          ? Icons.stop_screen_share_rounded
                          : Icons.screen_share_rounded,
                      label: screenSharing ? 'Stop Share' : 'Share',
                      active: screenSharing,
                      highlight: screenSharing,
                      onPressed: () => _toggleScreenShare(focused.sessionId),
                    ),
                    _CallActionButton(
                      icon: focused.isOnHold
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      label: focused.isOnHold ? 'Resume' : 'Hold',
                      active: !focused.isOnHold,
                      onPressed: () =>
                          widget.chat.toggleHoldCall(focused.sessionId),
                    ),
                    _CallActionButton(
                      icon: Icons.call_end_rounded,
                      label: 'Leave',
                      destructive: true,
                      onPressed: () => widget.chat.leaveCall(
                        focused.sessionId,
                        endForAll: false,
                      ),
                    ),
                    _CallActionButton(
                      icon: Icons.power_settings_new_rounded,
                      label: 'End All',
                      destructive: true,
                      onPressed: () => widget.chat.leaveCall(
                        focused.sessionId,
                        endForAll: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOneToOneCinemaStage(
    ActiveLocalCallEntry entry,
    lk.RemoteParticipant? remote,
    lk.LocalParticipant? local,
    bool camOff,
  ) {
    final remoteTrack = _findFirstVideoTrack(remote);
    final localTrack = _findFirstVideoTrack(local);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (remoteTrack != null)
          lk.VideoTrackRenderer(remoteTrack, fit: lk.VideoViewFit.cover)
        else
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 42,
                  backgroundColor: AppColors.accentEmerald,
                  child: Text(
                    entry.title.isNotEmpty ? entry.title[0].toUpperCase() : 'P',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  remote == null
                      ? 'Waiting for ${entry.title} to join…'
                      : '${remote.name} (Audio / Cam off)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

        // Picture-in-Picture Local Self-View
        Positioned(
          right: 16,
          bottom: 16,
          width: 120,
          height: 168,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF202C33),
                border: Border.all(color: Colors.white30, width: 1.5),
              ),
              child: localTrack != null && !camOff
                  ? lk.VideoTrackRenderer(
                      localTrack,
                      fit: lk.VideoViewFit.cover,
                    )
                  : const Center(
                      child: Icon(
                        Icons.person_rounded,
                        color: Colors.white70,
                        size: 36,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGroupGrid(
    List<lk.RemoteParticipant> remotes,
    lk.LocalParticipant? local,
  ) {
    final all = <lk.Participant>[?local, ...remotes];
    if (all.isEmpty) {
      return const Center(
        child: Text(
          'Room ready — invite teammates to join from another device or channel.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900 ? 3 : 2;
        return GridView.builder(
          padding: const EdgeInsets.all(14),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 4 / 3,
          ),
          itemCount: all.length,
          itemBuilder: (context, idx) {
            final p = all[idx];
            final videoTrack = _findFirstVideoTrack(p);
            return ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                color: const Color(0xFF1F2937),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (videoTrack != null)
                      lk.VideoTrackRenderer(
                        videoTrack,
                        fit: lk.VideoViewFit.cover,
                      )
                    else
                      Center(
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.accentEmerald,
                          child: Text(
                            p.name.isNotEmpty ? p.name[0].toUpperCase() : 'U',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 10,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          p is lk.LocalParticipant ? '${p.name} (You)' : p.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  lk.VideoTrack? _findFirstVideoTrack(lk.Participant? participant) {
    if (participant == null) return null;
    for (final pub in participant.videoTrackPublications) {
      final track = pub.track;
      if (track is lk.VideoTrack && !pub.muted) {
        return track;
      }
    }
    return null;
  }
}

class FloatingCallDock extends StatelessWidget {
  final ChatService chat;

  const FloatingCallDock({super.key, required this.chat});

  @override
  Widget build(BuildContext context) {
    final focused = chat.focusedCall;
    if (focused == null || !chat.isCallMinimized) {
      return const SizedBox.shrink();
    }

    return Positioned(
      right: 16,
      bottom: 84,
      child: Material(
        elevation: 10,
        borderRadius: BorderRadius.circular(18),
        color: const Color(0xFF111B21),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: focused.isOnHold ? Colors.amber : AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                focused.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              if (chat.activeCalls.length > 1) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentTeal.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '+${chat.activeCalls.length - 1}',
                    style: const TextStyle(color: Colors.white, fontSize: 10.5),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Expand call',
                icon: const Icon(
                  Icons.open_in_full_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                onPressed: () => chat.setCallMinimized(false),
              ),
              IconButton(
                tooltip: 'Leave call',
                icon: const Icon(
                  Icons.call_end_rounded,
                  color: Colors.redAccent,
                  size: 18,
                ),
                onPressed: () =>
                    chat.leaveCall(focused.sessionId, endForAll: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CallActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool highlight;
  final bool destructive;
  final VoidCallback onPressed;

  const _CallActionButton({
    required this.icon,
    required this.label,
    this.active = false,
    this.highlight = false,
    this.destructive = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bg = destructive
        ? AppColors.error
        : (highlight
              ? AppColors.accentEmerald
              : (active
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.white.withValues(alpha: 0.08)));

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
