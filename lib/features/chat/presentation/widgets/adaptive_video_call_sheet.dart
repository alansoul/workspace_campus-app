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
  final Map<String, bool> _forceGridBySession = {};
  final Map<String, String?> _pinnedFeedIdBySession = {};
  final Map<String, bool> _swappedPipBySession = {};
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
        ..on<lk.TrackPublishedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.TrackUnpublishedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.LocalTrackPublishedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.LocalTrackUnpublishedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.TrackMutedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<lk.TrackUnmutedEvent>((_) {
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
                widget.chat.setCallNetworkProfile(
                  sid,
                  CallNetworkProfile.lowBandwidth,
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
    _forceGridBySession.remove(sessionId);
    _pinnedFeedIdBySession.remove(sessionId);
    _swappedPipBySession.remove(sessionId);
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
    final prev = _screenShareBySession[sessionId] ?? false;
    final next = !prev;
    setState(() => _screenShareBySession[sessionId] = next);
    try {
      await _rooms[sessionId]?.localParticipant?.setScreenShareEnabled(next);
      if (mounted && next) {
        _sessionWarnings.remove(sessionId);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _screenShareBySession[sessionId] = prev;
          _sessionWarnings[sessionId] =
              'Screen share unavailable or cancelled on this device ($e).';
        });
      }
    }
  }

  Future<void> _switchCamera(String sessionId) async {
    final lp = _rooms[sessionId]?.localParticipant;
    if (lp == null) return;
    final camPub =
        lp.videoTrackPublications
            .where((p) => p.source == lk.TrackSource.camera)
            .firstOrNull ??
        lp.videoTrackPublications
            .where((p) => !p.isScreenShare)
            .firstOrNull;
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
    final sessionMeta = widget.chat.availableRemoteCalls
        .where((s) => s.id == focused.sessionId || s.roomName == focused.roomName)
        .firstOrNull;
    final liveParticipantsCount = room != null
        ? remoteParticipants.length + (localParticipant != null ? 1 : 0)
        : (sessionMeta != null && sessionMeta.activeParticipantCount > 1
              ? sessionMeta.activeParticipantCount
              : 1);
    final feeds = _collectRoomFeeds(
      entry: focused,
      local: localParticipant,
      remotes: remoteParticipants,
      localCamOff: camOff,
    );
    final activeScreenShareCount = feeds.where((f) => f.isScreenShare).length;
    final forceGrid = _forceGridBySession[focused.sessionId] ?? false;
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
              // Top bar: Title + Participants Roster + Stage/Grid + Network Quality + Minimize
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFF111B21),
                  border: Border(bottom: BorderSide(color: Color(0x1FFFFFFF))),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: focused.isOnHold
                            ? AppColors.warning
                            : (isLowQuality ? Colors.amber : AppColors.success),
                      ),
                    ),
                    const SizedBox(width: 8),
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
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            '${focused.isDirect ? "1-on-1 Cinema" : "Group Room"} · ${focused.networkProfile.shortLabel}'
                            '${focused.isOnHold ? " · ON HOLD" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _openParticipantsSheet(
                        context,
                        entry: focused,
                        local: localParticipant,
                        remotes: remoteParticipants,
                        feeds: feeds,
                        sessionMeta: sessionMeta,
                      ),
                      child: Tooltip(
                        message: 'Session participants ($liveParticipantsCount)',
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: activeScreenShareCount > 0
                                ? AppColors.accentEmerald.withValues(alpha: 0.22)
                                : Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: activeScreenShareCount > 0
                                  ? AppColors.accentEmerald
                                  : Colors.white24,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                activeScreenShareCount > 0
                                    ? Icons.present_to_all_rounded
                                    : Icons.people_alt_rounded,
                                size: 15,
                                color: activeScreenShareCount > 0
                                    ? Colors.greenAccent
                                    : Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '$liveParticipantsCount',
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
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: forceGrid ? 'Stage view' : 'Grid view',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() {
                        _forceGridBySession[focused.sessionId] = !forceGrid;
                      }),
                      icon: Icon(
                        forceGrid
                            ? Icons.view_carousel_rounded
                            : Icons.grid_view_rounded,
                        color: forceGrid ? const Color(0xFFD4FF52) : Colors.white70,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 2),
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
                          horizontal: 8,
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
                              size: 15,
                              color: isLowQuality
                                  ? Colors.amber
                                  : Colors.greenAccent,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              focused.networkProfile.shortLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Call diagnostics',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      onPressed: () =>
                          setState(() => _showDiagnostics = !_showDiagnostics),
                      icon: Icon(
                        Icons.analytics_outlined,
                        color: _showDiagnostics
                            ? const Color(0xFFD4FF52)
                            : Colors.white70,
                        size: 19,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Minimize call',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      onPressed: () => widget.chat.setCallMinimized(true),
                      icon: const Icon(
                        Icons.picture_in_picture_alt_rounded,
                        color: Colors.white,
                        size: 19,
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
                    : _buildAdaptiveStage(
                        entry: focused,
                        feeds: feeds,
                        remotes: remoteParticipants,
                        forceGrid: forceGrid,
                      ),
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

  String _participantKey(lk.Participant p) =>
      p.sid.isNotEmpty ? p.sid : '${p.identity}_${p.hashCode}';

  String _participantDisplayName(
    lk.Participant p, {
    required String fallbackTitle,
  }) {
    final trimmed = p.name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (p is lk.LocalParticipant) return 'You';
    return fallbackTitle.isNotEmpty ? fallbackTitle : 'Campus Peer';
  }

  List<_CallVideoFeed> _collectRoomFeeds({
    required ActiveLocalCallEntry entry,
    required lk.LocalParticipant? local,
    required List<lk.RemoteParticipant> remotes,
    required bool localCamOff,
  }) {
    final participants = <lk.Participant>[...remotes, ?local];
    final screenFeeds = <_CallVideoFeed>[];
    final cameraFeeds = <_CallVideoFeed>[];

    for (final p in participants) {
      final isLocal = p is lk.LocalParticipant;
      final baseKey = _participantKey(p);
      final name = _participantDisplayName(p, fallbackTitle: entry.title);
      final isMicOn = isLocal
          ? !(_micMutedBySession[entry.sessionId] ?? entry.isOnHold)
          : p.isMicrophoneEnabled();

      // 1. Collect EVERY active ScreenShare video track on this participant
      for (final pub in p.videoTrackPublications) {
        final isScreen =
            pub.isScreenShare || pub.source == lk.TrackSource.screenShareVideo;
        final track = pub.track;
        if (isScreen && track is lk.VideoTrack && !pub.muted) {
          screenFeeds.add(
            _CallVideoFeed(
              id: '$baseKey::screen::${pub.sid}',
              participantId: baseKey,
              participant: p,
              track: track,
              isScreenShare: true,
              isLocal: isLocal,
              displayName: name,
              label: isLocal ? 'Your Screen' : "$name's Screen",
              isMicEnabled: isMicOn,
              isCamEnabled: true,
              isSpeaking: p.isSpeaking,
            ),
          );
        }
      }

      // 2. Collect this participant's Camera feed (always included so everyone
      //    in the session is visible even when their camera is muted/off).
      final camPub =
          p.videoTrackPublications
              .where(
                (pub) =>
                    !pub.isScreenShare &&
                    pub.source == lk.TrackSource.camera,
              )
              .firstOrNull ??
          p.videoTrackPublications
              .where(
                (pub) =>
                    !pub.isScreenShare &&
                    pub.source != lk.TrackSource.screenShareVideo,
              )
              .firstOrNull;
      final rawCamTrack = camPub?.track;
      final camEnabled =
          camPub != null &&
          rawCamTrack is lk.VideoTrack &&
          !camPub.muted &&
          !(isLocal && localCamOff);

      cameraFeeds.add(
        _CallVideoFeed(
          id: '$baseKey::cam',
          participantId: baseKey,
          participant: p,
          track: camEnabled ? rawCamTrack : null,
          isScreenShare: false,
          isLocal: isLocal,
          displayName: name,
          label: isLocal ? '$name (You)' : name,
          isMicEnabled: isMicOn,
          isCamEnabled: camEnabled,
          isSpeaking: p.isSpeaking,
        ),
      );
    }

    // Order: remote screen shares -> local screen shares -> remote cams -> local cam
    return <_CallVideoFeed>[
      ...screenFeeds.where((f) => !f.isLocal),
      ...screenFeeds.where((f) => f.isLocal),
      ...cameraFeeds.where((f) => !f.isLocal),
      ...cameraFeeds.where((f) => f.isLocal),
    ];
  }

  _CallVideoFeed? _resolveSpotlightFeed({
    required String sessionId,
    required List<_CallVideoFeed> feeds,
    required bool swappedDirect,
  }) {
    if (feeds.isEmpty) return null;
    final pinnedId = _pinnedFeedIdBySession[sessionId];
    if (pinnedId != null) {
      final pinned = feeds.where((f) => f.id == pinnedId).firstOrNull;
      if (pinned != null) return pinned;
    }

    final hasAnyScreenShare = feeds.any((f) => f.isScreenShare);
    if (!hasAnyScreenShare && swappedDirect && feeds.length <= 2) {
      final localCam = feeds.where((f) => f.isLocal).firstOrNull;
      if (localCam != null) return localCam;
    }

    // Auto-priority: remote screen share -> local screen share -> remote cam w/ video -> remote cam -> local cam
    return feeds.where((f) => f.isScreenShare && !f.isLocal).firstOrNull ??
        feeds.where((f) => f.isScreenShare).firstOrNull ??
        feeds.where((f) => !f.isLocal && f.track != null).firstOrNull ??
        feeds.where((f) => !f.isLocal).firstOrNull ??
        feeds.firstOrNull;
  }

  Widget _buildAdaptiveStage({
    required ActiveLocalCallEntry entry,
    required List<_CallVideoFeed> feeds,
    required List<lk.RemoteParticipant> remotes,
    required bool forceGrid,
  }) {
    if (feeds.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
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
                entry.isDirect
                    ? 'Waiting for ${entry.title} to join…'
                    : 'Room ready — waiting for teammates to join.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final hasScreenShare = feeds.any((f) => f.isScreenShare);
    final showGrid =
        forceGrid || (!entry.isDirect && !hasScreenShare && feeds.length > 1);
    if (showGrid) {
      return _buildFeedsGrid(entry.sessionId, feeds);
    }

    final swappedDirect = _swappedPipBySession[entry.sessionId] ?? false;
    final spotlight =
        _resolveSpotlightFeed(
          sessionId: entry.sessionId,
          feeds: feeds,
          swappedDirect: swappedDirect,
        ) ??
        feeds.first;
    final isManualPin = _pinnedFeedIdBySession[entry.sessionId] != null;

    // Pure 1-on-1 without screen sharing & at most 2 feeds: crisp full-bleed stage + swappable corner PiP
    if (!hasScreenShare && feeds.length <= 2) {
      final secondary = feeds.where((f) => f.id != spotlight.id).firstOrNull;
      return Stack(
        fit: StackFit.expand,
        children: [
          _buildFeedCanvas(
            spotlight,
            emptyHint: remotes.isEmpty
                ? 'Waiting for ${entry.title} to join…'
                : '${spotlight.displayName} (Audio / Cam off)',
          ),
          if (secondary != null)
            Positioned(
              right: 16,
              bottom: 16,
              width: 118,
              height: 162,
              child: GestureDetector(
                onTap: () => setState(() {
                  _pinnedFeedIdBySession.remove(entry.sessionId);
                  _swappedPipBySession[entry.sessionId] = !swappedDirect;
                }),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF202C33),
                      border: Border.all(
                        color: secondary.isSpeaking
                            ? AppColors.accentEmerald
                            : Colors.white30,
                        width: 1.5,
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (secondary.track != null)
                          lk.VideoTrackRenderer(
                            secondary.track!,
                            fit: lk.VideoViewFit.cover,
                          )
                        else
                          const Center(
                            child: Icon(
                              Icons.person_rounded,
                              color: Colors.white70,
                              size: 34,
                            ),
                          ),
                        Positioned(
                          left: 6,
                          right: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    secondary.isLocal
                                        ? 'You'
                                        : secondary.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.swap_horiz_rounded,
                                  color: Colors.greenAccent,
                                  size: 13,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    // Multi-participant OR Screen-Sharing Spotlight Stage + Clickable All-Feeds Filmstrip
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF090F14),
                  border: Border.all(
                    color: spotlight.isScreenShare
                        ? AppColors.accentEmerald.withValues(alpha: 0.6)
                        : Colors.white12,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildFeedCanvas(
                      spotlight,
                      emptyHint: '${spotlight.displayName} (Audio / Cam off)',
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      right: 10,
                      child: Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.68),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: spotlight.isScreenShare
                                      ? AppColors.accentEmerald
                                      : Colors.white24,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    spotlight.isScreenShare
                                        ? Icons.present_to_all_rounded
                                        : (spotlight.isMicEnabled
                                              ? Icons.mic_rounded
                                              : Icons.mic_off_rounded),
                                    size: 14,
                                    color: spotlight.isScreenShare
                                        ? Colors.greenAccent
                                        : (spotlight.isMicEnabled
                                              ? Colors.white
                                              : Colors.redAccent),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      spotlight.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (isManualPin) ...[
                            const SizedBox(width: 8),
                            ActionChip(
                              backgroundColor: Colors.black.withValues(alpha: 0.7),
                              side: const BorderSide(color: Colors.white24),
                              label: const Text(
                                'Auto',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: () => setState(() {
                                _pinnedFeedIdBySession.remove(entry.sessionId);
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Bottom Filmstrip of ALL Shared Screens & Participant Cameras
        SizedBox(
          height: 110,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
            scrollDirection: Axis.horizontal,
            itemCount: feeds.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final feed = feeds[idx];
              final isSelected = feed.id == spotlight.id;
              return GestureDetector(
                onTap: () => setState(() {
                  _pinnedFeedIdBySession[entry.sessionId] = feed.id;
                  _forceGridBySession[entry.sessionId] = false;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: feed.isScreenShare ? 156 : 124,
                  decoration: BoxDecoration(
                    color: const Color(0xFF17232B),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.accentEmerald
                          : (feed.isSpeaking
                                ? const Color(0xFFD4FF52)
                                : Colors.white24),
                      width: isSelected ? 2.2 : 1.2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12.5),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (feed.track != null)
                          lk.VideoTrackRenderer(
                            feed.track!,
                            fit: feed.isScreenShare
                                ? lk.VideoViewFit.contain
                                : lk.VideoViewFit.cover,
                          )
                        else
                          Center(
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: AppColors.accentEmerald,
                              child: Text(
                                feed.displayName.isNotEmpty
                                    ? feed.displayName[0].toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        if (feed.isScreenShare)
                          Positioned(
                            top: 5,
                            left: 5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentEmerald,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'SCREEN',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: 5,
                          right: 5,
                          bottom: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  feed.isMicEnabled
                                      ? Icons.mic_rounded
                                      : Icons.mic_off_rounded,
                                  size: 11,
                                  color: feed.isMicEnabled
                                      ? Colors.greenAccent
                                      : Colors.redAccent,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    feed.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFeedCanvas(_CallVideoFeed feed, {required String emptyHint}) {
    if (feed.track != null) {
      return lk.VideoTrackRenderer(
        feed.track!,
        fit: feed.isScreenShare
            ? lk.VideoViewFit.contain
            : lk.VideoViewFit.cover,
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 42,
            backgroundColor: AppColors.accentEmerald,
            child: Text(
              feed.displayName.isNotEmpty
                  ? feed.displayName[0].toUpperCase()
                  : 'P',
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            emptyHint,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedsGrid(String sessionId, List<_CallVideoFeed> feeds) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900
            ? 3
            : (constraints.maxWidth >= 320 ? 2 : 1);
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: constraints.maxWidth < 500 ? 0.95 : 4 / 3,
          ),
          itemCount: feeds.length,
          itemBuilder: (context, idx) {
            final feed = feeds[idx];
            return GestureDetector(
              onTap: () => setState(() {
                _pinnedFeedIdBySession[sessionId] = feed.id;
                _forceGridBySession[sessionId] = false;
              }),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF17232B),
                    border: Border.all(
                      color: feed.isScreenShare
                          ? AppColors.accentEmerald
                          : (feed.isSpeaking
                                ? const Color(0xFFD4FF52)
                                : Colors.white12),
                      width: feed.isScreenShare || feed.isSpeaking ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (feed.track != null)
                        lk.VideoTrackRenderer(
                          feed.track!,
                          fit: feed.isScreenShare
                              ? lk.VideoViewFit.contain
                              : lk.VideoViewFit.cover,
                        )
                      else
                        Center(
                          child: CircleAvatar(
                            radius: 26,
                            backgroundColor: AppColors.accentEmerald,
                            child: Text(
                              feed.displayName.isNotEmpty
                                  ? feed.displayName[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      if (feed.isScreenShare)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentEmerald,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'SCREEN SHARE',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.open_in_full_rounded,
                            color: Colors.white70,
                            size: 13,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                feed.isMicEnabled
                                    ? Icons.mic_rounded
                                    : Icons.mic_off_rounded,
                                size: 13,
                                color: feed.isMicEnabled
                                    ? Colors.greenAccent
                                    : Colors.redAccent,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  feed.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openParticipantsSheet(
    BuildContext context, {
    required ActiveLocalCallEntry entry,
    required lk.LocalParticipant? local,
    required List<lk.RemoteParticipant> remotes,
    required List<_CallVideoFeed> feeds,
    required ActiveCallSessionModel? sessionMeta,
  }) async {
    final screenFeeds = feeds.where((f) => f.isScreenShare).toList();
    final participants = <lk.Participant>[?local, ...remotes];
    final maxH = MediaQuery.of(context).size.height * 0.72;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF111B21),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final totalCount = participants.isNotEmpty
            ? participants.length
            : (sessionMeta?.activeParticipantCount ?? 1);
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.people_alt_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'In This Session ($totalCount)',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (screenFeeds.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentEmerald.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.accentEmerald),
                          ),
                          child: Text(
                            '${screenFeeds.length} Screen${screenFeeds.length == 1 ? '' : 's'} Shared',
                            style: const TextStyle(
                              color: Colors.greenAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: participants.isNotEmpty
                        ? ListView.separated(
                            shrinkWrap: true,
                            itemCount: participants.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final p = participants[idx];
                              final key = _participantKey(p);
                              final isLocal = p is lk.LocalParticipant;
                              final displayName = _participantDisplayName(
                                p,
                                fallbackTitle: entry.title,
                              );
                              final screenFeed = feeds
                                  .where(
                                    (f) =>
                                        f.participantId == key &&
                                        f.isScreenShare,
                                  )
                                  .firstOrNull;
                              final camFeed = feeds
                                  .where(
                                    (f) =>
                                        f.participantId == key &&
                                        !f.isScreenShare,
                                  )
                                  .firstOrNull;
                              final micOn =
                                  camFeed?.isMicEnabled ??
                                  p.isMicrophoneEnabled();
                              final camOn =
                                  camFeed?.isCamEnabled ?? p.isCameraEnabled();

                              return Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: p.isSpeaking
                                        ? AppColors.accentEmerald
                                        : Colors.white12,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 19,
                                      backgroundColor: AppColors.accentEmerald,
                                      child: Text(
                                        displayName.isNotEmpty
                                            ? displayName[0].toUpperCase()
                                            : 'U',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isLocal
                                                ? '$displayName (You)'
                                                : displayName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              _RosterStatusBadge(
                                                icon: micOn
                                                    ? Icons.mic_rounded
                                                    : Icons.mic_off_rounded,
                                                label: micOn
                                                    ? 'Mic On'
                                                    : 'Muted',
                                                color: micOn
                                                    ? Colors.greenAccent
                                                    : Colors.redAccent,
                                              ),
                                              _RosterStatusBadge(
                                                icon: camOn
                                                    ? Icons.videocam_rounded
                                                    : Icons.videocam_off_rounded,
                                                label: camOn
                                                    ? 'Cam On'
                                                    : 'Cam Off',
                                                color: camOn
                                                    ? Colors.white70
                                                    : Colors.white38,
                                              ),
                                              if (screenFeed != null)
                                                const _RosterStatusBadge(
                                                  icon: Icons
                                                      .present_to_all_rounded,
                                                  label: 'Sharing Screen',
                                                  color: Colors.greenAccent,
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (screenFeed != null) ...[
                                      const SizedBox(width: 6),
                                      FilledButton.tonal(
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              AppColors.accentEmerald,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          minimumSize: Size.zero,
                                        ),
                                        onPressed: () {
                                          Navigator.of(sheetCtx).pop();
                                          setState(() {
                                            _pinnedFeedIdBySession[entry
                                                    .sessionId] =
                                                screenFeed.id;
                                            _forceGridBySession[entry
                                                    .sessionId] =
                                                false;
                                          });
                                        },
                                        child: const Text(
                                          'Screen',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (camFeed != null) ...[
                                      const SizedBox(width: 6),
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          side: const BorderSide(
                                            color: Colors.white24,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          minimumSize: Size.zero,
                                        ),
                                        onPressed: () {
                                          Navigator.of(sheetCtx).pop();
                                          setState(() {
                                            _pinnedFeedIdBySession[entry
                                                    .sessionId] =
                                                camFeed.id;
                                            _forceGridBySession[entry
                                                    .sessionId] =
                                                false;
                                          });
                                        },
                                        child: const Text(
                                          'Cam',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          )
                        : ListView(
                            shrinkWrap: true,
                            children: [
                              ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.accentEmerald,
                                  child: const Icon(
                                    Icons.person_rounded,
                                    color: Colors.white,
                                  ),
                                ),
                                title: Text(
                                  '${entry.title} Room',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  sessionMeta != null &&
                                          sessionMeta.joinedDevices.isNotEmpty
                                      ? 'Connected devices: ${sessionMeta.joinedDevices.map((d) => d.platform).join(', ')}'
                                      : 'Connecting media participants…',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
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
      },
    );
  }
}

class _CallVideoFeed {
  final String id;
  final String participantId;
  final lk.Participant participant;
  final lk.VideoTrack? track;
  final bool isScreenShare;
  final bool isLocal;
  final String displayName;
  final String label;
  final bool isMicEnabled;
  final bool isCamEnabled;
  final bool isSpeaking;

  const _CallVideoFeed({
    required this.id,
    required this.participantId,
    required this.participant,
    required this.track,
    required this.isScreenShare,
    required this.isLocal,
    required this.displayName,
    required this.label,
    required this.isMicEnabled,
    required this.isCamEnabled,
    required this.isSpeaking,
  });
}

class _RosterStatusBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _RosterStatusBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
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
