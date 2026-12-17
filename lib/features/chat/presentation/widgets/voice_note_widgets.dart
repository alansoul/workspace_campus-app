// ============================================================================
// voice_note_widgets.dart
// Purpose: Voice note recording bar and inline chat audio playback bubble.
// Role in app: Mounted in the chat composer while recording voice messages and
//              inside AUDIO chat bubbles to fetch, cache, and play audio clips.
// ============================================================================

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/services/chat_service.dart';

/// Inline composer bar that records a voice note and uploads it to `chat`.
class FlutterVoiceRecorderBar extends StatefulWidget {
  /// Chat service used to upload the recorded audio attachment.
  final ChatService chat;

  /// Optional message ID attached as the reply target when sending.
  final String? replyToId;

  /// Optional callback invoked after send to clear the active reply preview.
  final VoidCallback? onSentClearReply;

  /// Callback invoked when the user discards the recording or completes sending.
  final VoidCallback onClose;

  /// Creates an inline voice note recorder bar.
  const FlutterVoiceRecorderBar({
    super.key,
    required this.chat,
    this.replyToId,
    this.onSentClearReply,
    required this.onClose,
  });

  /// Creates mutable state for `FlutterVoiceRecorderBar`.
  @override
  State<FlutterVoiceRecorderBar> createState() =>
      _FlutterVoiceRecorderBarState();
}

/// State controller managing microphone recording, level polling, and upload.
class _FlutterVoiceRecorderBarState extends State<FlutterVoiceRecorderBar> {
  /// Platform audio recorder instance from the `record` package.
  final AudioRecorder _recorder = AudioRecorder();

  /// Periodic 1-second timer updating elapsed seconds and waveform amplitude.
  Timer? _timer;

  /// Whether the microphone is actively capturing audio.
  bool _isRecording = false;

  /// Whether the recorded audio is currently being uploaded.
  bool _isUploading = false;

  /// Total elapsed recording duration in seconds.
  int _elapsedSec = 0;

  /// Normalized microphone input level (`0.12` to `1.0`) for the waveform bars.
  double _level = 0.25;

  /// Optional error message displayed beneath the recorder controls.
  String? _error;

  /// Starts microphone recording immediately when the recorder bar mounts.
  @override
  void initState() {
    super.initState();
    unawaited(_startRecording());
  }

  /// Cancels the level-polling timer and releases the audio recorder.
  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_recorder.dispose());
    super.dispose();
  }

  /// Requests mic permission, configures platform encoding, and begins recording.
  Future<void> _startRecording() async {
    setState(() {
      _error = null;
      _elapsedSec = 0;
    });
    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        if (!mounted) return;
        setState(() {
          _error = 'Microphone permission denied. Enable mic access in settings.';
        });
        return;
      }

      // Web records Opus/WebM into a browser blob (empty path); native saves a WAV file.
      final encoder = kIsWeb ? AudioEncoder.opus : AudioEncoder.wav;
      // Pick the matching container extension and local filename for native recording.
      final ext = kIsWeb ? 'webm' : 'wav';
      final path = kIsWeb
          ? ''
          : 'voice_note_${DateTime.now().millisecondsSinceEpoch}.$ext';

      await _recorder.start(
        RecordConfig(
          encoder: encoder,
          sampleRate: 22050,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          autoGain: true,
        ),
        path: path,
      );

      if (!mounted) return;
      setState(() => _isRecording = true);

      // Poll microphone amplitude every second to advance the timer and animate bars.
      _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
        if (!mounted) return;
        double ampLevel = 0.35;
        try {
          final amp = await _recorder.getAmplitude();
          // dBFS typically ranges from -60 (silent) to 0 (max)
          final norm = ((amp.current + 60) / 60).clamp(0.12, 1.0);
          ampLevel = norm;
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          _elapsedSec += 1;
          _level = ampLevel;
        });
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _error = 'Could not start voice recording: $e';
      });
    }
  }

  /// Cancels the active recording and closes the recorder bar without sending.
  Future<void> _discard() async {
    _timer?.cancel();
    try {
      if (_isRecording) {
        await _recorder.cancel();
      }
    } catch (_) {}
    widget.onClose();
  }

  /// Stops recording, reads audio bytes, validates size, and uploads as an `AUDIO` message.
  Future<void> _stopAndSend() async {
    _timer?.cancel();
    setState(() {
      _isRecording = false;
      _isUploading = true;
      _error = null;
    });

    try {
      final path = await _recorder.stop();
      if (path == null || path.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isUploading = false;
          _error = 'No audio captured. Please try again.';
        });
        return;
      }

      // Fetch bytes from the browser blob URL on web, or read the local file on native.
      Uint8List bytes;
      if (kIsWeb && path.startsWith('blob:')) {
        final res = await widget.chat.dio.get<List<int>>(
          path,
          options: Options(responseType: ResponseType.bytes),
        );
        bytes = Uint8List.fromList(res.data ?? const <int>[]);
      } else {
        bytes = await XFile(path).readAsBytes();
      }

      // Reject empty or corrupted captures shorter than 128 bytes.
      if (bytes.length < 128) {
        if (!mounted) return;
        setState(() {
          _isUploading = false;
          _error = 'Voice recording was too short or empty.';
        });
        return;
      }

      // Upload as an AUDIO message; clear reply state and close on success.
      final ext = kIsWeb ? 'webm' : 'wav';
      final duration = _elapsedSec < 1 ? 1 : _elapsedSec;
      final err = await widget.chat.uploadAndSendAttachment(
        bytes: bytes,
        fileName: 'voice-note-${DateTime.now().millisecondsSinceEpoch}.$ext',
        caption: '🎤 Voice note (${duration}s)',
        replyToId: widget.replyToId,
        messageTypeOverride: 'AUDIO',
      );
      if (!mounted) return;
      if (err != null) {
        setState(() {
          _isUploading = false;
          _error = err;
        });
      } else {
        widget.onSentClearReply?.call();
        widget.onClose();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _error = 'Voice note upload failed: $e';
      });
    }
  }

  /// Builds the live timer, animated waveform preview, discard button, and send action.
  @override
  Widget build(BuildContext context) {
    // Format elapsed recording duration as M:SS.
    final mins = (_elapsedSec ~/ 60).toString();
    final secs = (_elapsedSec % 60).toString().padLeft(2, '0');

    return Container(
      key: const ValueKey('flutter-voice-recorder-bar'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.accentEmerald.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.accentEmerald.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Main control row: live mic dot, elapsed time, animated waveform, discard, send.
          Row(
            children: [
              Icon(
                _isRecording ? Icons.fiber_manual_record_rounded : Icons.mic_rounded,
                size: 16,
                color: _isRecording ? AppColors.error : AppColors.accentEmerald,
              ),
              const SizedBox(width: 6),
              Text(
                _isUploading ? 'Sending voice note…' : '$mins:$secs',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMain(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 18,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final mult in const [0.4, 0.7, 1.0, 0.8, 0.5, 0.9, 0.6, 0.4])
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 4,
                          height: (18 * (_level * mult)).clamp(4.0, 18.0),
                          decoration: BoxDecoration(
                            color: AppColors.accentEmerald,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Discard voice note',
                onPressed: _isUploading ? null : _discard,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppColors.error,
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentEmerald,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _isUploading || !_isRecording ? null : _stopAndSend,
                icon: _isUploading
                    ? const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 14),
                label: const Text('Send'),
              ),
            ],
          ),
          // Inline error banner if mic permission, capture, or upload fails.
          if (_error != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _error!,
                style: const TextStyle(fontSize: 11, color: AppColors.error),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Inline chat bubble audio player that downloads, caches, and plays a voice note.
class FlutterVoiceNotePlayer extends StatefulWidget {
  /// Chat service used to resolve media URLs and download audio bytes with auth headers.
  final ChatService chat;

  /// Raw or relative media URL pointing to the uploaded audio file.
  final String fileUrl;

  /// Whether this message bubble belongs to the current user (adapts contrast colors).
  final bool isMe;

  /// Creates an inline voice note player for a chat bubble.
  const FlutterVoiceNotePlayer({
    super.key,
    required this.chat,
    required this.fileUrl,
    required this.isMe,
  });

  /// Creates mutable state for `FlutterVoiceNotePlayer`.
  @override
  State<FlutterVoiceNotePlayer> createState() => _FlutterVoiceNotePlayerState();
}

/// State controller managing `AudioPlayer` streams, byte caching, and playback progress.
class _FlutterVoiceNotePlayerState extends State<FlutterVoiceNotePlayer> {
  /// Underlying audio player instance from `audioplayers`.
  final AudioPlayer _player = AudioPlayer();

  /// Whether audio bytes are currently being downloaded or initialized.
  bool _loading = false;

  /// Whether the voice note is actively playing.
  bool _playing = false;

  /// Current playback offset within the clip.
  Duration _position = Duration.zero;

  /// Total duration reported by the audio decoder.
  Duration _duration = Duration.zero;

  /// Error message shown if fetching or decoding the audio fails.
  String? _error;

  /// In-memory byte cache so replaying the same bubble avoids re-downloading.
  Uint8List? _cachedBytes;

  /// Subscription tracking play/pause/complete state changes.
  StreamSubscription<PlayerState>? _stateSub;

  /// Subscription tracking playback position ticks.
  StreamSubscription<Duration>? _posSub;

  /// Subscription tracking resolved total clip duration.
  StreamSubscription<Duration>? _durSub;

  /// Subscribes to player state, position, and total duration streams.
  @override
  void initState() {
    super.initState();
    _stateSub = _player.onPlayerStateChanged.listen((st) {
      if (!mounted) return;
      setState(() => _playing = st == PlayerState.playing);
    });
    _posSub = _player.onPositionChanged.listen((pos) {
      if (!mounted) return;
      setState(() => _position = pos);
    });
    _durSub = _player.onDurationChanged.listen((dur) {
      if (!mounted) return;
      setState(() => _duration = dur);
    });
  }

  /// Cancels stream subscriptions and disposes the underlying audio player.
  @override
  void dispose() {
    unawaited(_stateSub?.cancel());
    unawaited(_posSub?.cancel());
    unawaited(_durSub?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  /// Toggles playback, lazily downloading and caching the audio bytes on first play.
  Future<void> _togglePlay() async {
    if (_playing) {
      await _player.pause();
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Reuse cached bytes when replaying; otherwise resolve the URL and fetch via Dio.
      Uint8List bytes;
      if (_cachedBytes != null) {
        bytes = _cachedBytes!;
      } else {
        final resolved = widget.chat.resolveMediaUrl(widget.fileUrl);
        if (resolved == null || resolved.isEmpty) {
          throw Exception('Audio URL unavailable');
        }
        final res = await widget.chat.dio.get<List<int>>(
          resolved,
          options: Options(responseType: ResponseType.bytes),
        );
        bytes = Uint8List.fromList(res.data ?? const <int>[]);
        if (bytes.isEmpty) {
          throw Exception('Empty audio payload');
        }
        _cachedBytes = bytes;
      }

      await _player.play(BytesSource(bytes));
    } catch (_) {
      // Fall back to an inline error label when URL resolution, fetch, or decode fails.
      if (mounted) {
        setState(() => _error = 'Unable to play voice note');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Formats a `Duration` as `M:SS` for the progress label.
  String _fmt(Duration d) {
    final m = d.inMinutes.toString();
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  /// Builds the voice note playback card with play/pause button and progress bar.
  @override
  Widget build(BuildContext context) {
    // Adapt foreground and muted text colors for sender vs. receiver bubble styling.
    final fg = widget.isMe ? Colors.white : AppColors.textMain(context);
    final muted = widget.isMe ? Colors.white70 : AppColors.textMuted(context);
    final progress = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      width: 224,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: widget.isMe
            ? Colors.white.withValues(alpha: 0.16)
            : AppColors.bg(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Main playback row: circular play/pause button plus progress bar and timestamp.
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _loading ? null : _togglePlay,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: widget.isMe ? Colors.white : AppColors.accentEmerald,
                    shape: BoxShape.circle,
                  ),
                  child: _loading
                      ? Padding(
                          padding: const EdgeInsets.all(8),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: widget.isMe
                                ? AppColors.accentEmerald
                                : Colors.white,
                          ),
                        )
                      : Icon(
                          _playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: widget.isMe
                              ? AppColors.accentEmerald
                              : Colors.white,
                          size: 20,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor: muted.withValues(alpha: 0.3),
                        valueColor: AlwaysStoppedAnimation<Color>(fg),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _duration.inSeconds > 0
                          ? '${_fmt(_position)} / ${_fmt(_duration)}'
                          : 'Tap to play voice note',
                      style: TextStyle(fontSize: 10.5, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Inline error text shown beneath the progress bar if playback fails.
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(
              _error!,
              style: const TextStyle(fontSize: 10, color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }
}
