import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/services/chat_service.dart';

class FlutterVoiceRecorderBar extends StatefulWidget {
  final ChatService chat;
  final String? replyToId;
  final VoidCallback? onSentClearReply;
  final VoidCallback onClose;

  const FlutterVoiceRecorderBar({
    super.key,
    required this.chat,
    this.replyToId,
    this.onSentClearReply,
    required this.onClose,
  });

  @override
  State<FlutterVoiceRecorderBar> createState() =>
      _FlutterVoiceRecorderBarState();
}

class _FlutterVoiceRecorderBarState extends State<FlutterVoiceRecorderBar> {
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _timer;
  bool _isRecording = false;
  bool _isUploading = false;
  int _elapsedSec = 0;
  double _level = 0.25;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_startRecording());
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_recorder.dispose());
    super.dispose();
  }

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

      final encoder = kIsWeb ? AudioEncoder.opus : AudioEncoder.wav;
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

  Future<void> _discard() async {
    _timer?.cancel();
    try {
      if (_isRecording) {
        await _recorder.cancel();
      }
    } catch (_) {}
    widget.onClose();
  }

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

      if (bytes.length < 128) {
        if (!mounted) return;
        setState(() {
          _isUploading = false;
          _error = 'Voice recording was too short or empty.';
        });
        return;
      }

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

  @override
  Widget build(BuildContext context) {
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

class FlutterVoiceNotePlayer extends StatefulWidget {
  final ChatService chat;
  final String fileUrl;
  final bool isMe;

  const FlutterVoiceNotePlayer({
    super.key,
    required this.chat,
    required this.fileUrl,
    required this.isMe,
  });

  @override
  State<FlutterVoiceNotePlayer> createState() => _FlutterVoiceNotePlayerState();
}

class _FlutterVoiceNotePlayerState extends State<FlutterVoiceNotePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _loading = false;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String? _error;
  Uint8List? _cachedBytes;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;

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

  @override
  void dispose() {
    unawaited(_stateSub?.cancel());
    unawaited(_posSub?.cancel());
    unawaited(_durSub?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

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
      if (mounted) {
        setState(() => _error = 'Unable to play voice note');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.toString();
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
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
