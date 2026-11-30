import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import 'package:campus_mobile/core/network/api_client.dart';
import 'package:campus_mobile/core/services/activity_tracker.dart';
import '../../../settings/presentation/screens/mochi_settings_screen.dart';
import '../../data/models/mochi_settings.dart';
import '../widgets/mochi_avatar_widget.dart';

class _CopilotEntry {
  const _CopilotEntry({required this.isUser, required this.text});
  final bool isUser;
  final String text;
}

class MochiCopilotSheet extends ConsumerStatefulWidget {
  const MochiCopilotSheet({super.key});

  @override
  ConsumerState<MochiCopilotSheet> createState() => _MochiCopilotSheetState();
}

class _MochiCopilotSheetState extends ConsumerState<MochiCopilotSheet> {
  final TextEditingController _promptController = TextEditingController();
  final List<_CopilotEntry> _messages = [];
  MochiMood _mood = MochiMood.idle;
  MochiAction _action = MochiAction.idle;
  int _actionTrigger = 0;
  double _audioLevel = 0.0;
  int _boopCount = 0;
  bool _sending = false;
  Timer? _decayTimer;
  Timer? _actionDecayTimer;

  void _triggerAction(MochiAction nextAction, {Duration duration = const Duration(milliseconds: 1700)}) {
    _actionDecayTimer?.cancel();
    setState(() {
      _action = nextAction;
      if (nextAction != MochiAction.idle) {
        _actionTrigger += 1;
      }
    });
    if (nextAction != MochiAction.idle) {
      _actionDecayTimer = Timer(duration, () {
        if (mounted) {
          setState(() => _action = MochiAction.idle);
        }
      });
    }
  }

  @override
  void dispose() {
    _decayTimer?.cancel();
    _actionDecayTimer?.cancel();
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _sendPrompt([String? presetText]) async {
    final text = (presetText ?? _promptController.text).trim();
    if (text.isEmpty || _sending) return;

    _decayTimer?.cancel();
    _promptController.clear();
    ref.read(workspaceActivityProvider.notifier).recordQuestion(text);
    setState(() {
      _messages.add(_CopilotEntry(isUser: true, text: text));
      _sending = true;
      _mood = MochiMood.thinking;
      _audioLevel = 0.25;
    });
    _triggerAction(MochiAction.swimPulse, duration: const Duration(milliseconds: 1650));

    try {
      final dio = ref.read(apiClientProvider);
      final resp = await dio.post<Map<String, dynamic>>(
        '/copilot/chat',
        data: {
          'message': text,
          'options': {'citations': true},
        },
      );
      final reply = (resp.data?['content'] as String?) ?? 'Done! How else can I help?';
      final nextMood = inferMochiMoodFromText(text, reply);

      if (!mounted) return;
      setState(() {
        _messages.add(_CopilotEntry(isUser: false, text: reply));
        _mood = nextMood;
        _audioLevel = 0.72;
        if (nextMood == MochiMood.happy) _boopCount += 1;
      });
      _triggerAction(
        nextMood == MochiMood.happy
            ? MochiAction.celebrateTwirl
            : nextMood == MochiMood.alert || nextMood == MochiMood.confused
            ? MochiAction.startledShake
            : MochiAction.excitedHop,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          const _CopilotEntry(
            isUser: false,
            text: 'Could not reach Campus AI right now. Check connection and try again.',
          ),
        );
        _mood = MochiMood.alert;
        _audioLevel = 0.0;
      });
      _triggerAction(MochiAction.startledShake, duration: const Duration(milliseconds: 1100));
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _decayTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _mood = MochiMood.idle;
              _audioLevel = 0.0;
            });
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(mochiConfigProvider);
    final isDark = AppColors.isDark(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mochi AI Copilot',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textMain,
                        ),
                      ),
                      Text(
                        'Reacts live to your prompts & voice',
                        style: TextStyle(fontSize: 11, color: textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Customize Mochi & Colors',
                  icon: Icon(Icons.tune_rounded, color: textMuted),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MochiSettingsScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          if (config.enabled)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  MochiAvatarWidget(
                    size: 132,
                    mood: _mood,
                    audioLevel: _audioLevel,
                    boopTrigger: _boopCount,
                    action: _action,
                    actionTrigger: _actionTrigger,
                    allowWeb3D: config.useWeb3D,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0C4A6E).withValues(alpha: 0.45)
                                : const Color(0xFFF0F9FF),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF0369A1)
                                  : const Color(0xFFBAE6FD),
                            ),
                          ),
                          child: Text(
                            _action != MochiAction.idle
                                ? 'Action: ${_action.name.toUpperCase()}'
                                : 'State: ${_mood.name.toUpperCase()}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? const Color(0xFF7DD3FC)
                                  : const Color(0xFF0369A1),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap to boop, drag to peek, or trigger a Jellyfish gesture:',
                          style: TextStyle(fontSize: 11, color: textMuted),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            (label: 'Wave', act: MochiAction.waveTentacles),
                            (label: 'Swim', act: MochiAction.swimPulse),
                            (label: 'Twirl', act: MochiAction.celebrateTwirl),
                            (label: 'Hop', act: MochiAction.excitedHop),
                          ].map((item) {
                            return InkWell(
                              onTap: () => _triggerAction(item.act),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF1E293B)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isDark
                                        ? border
                                        : const Color(0xFFBAE6FD),
                                  ),
                                ),
                                child: Text(
                                  item.label,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? const Color(0xFF38BDF8)
                                        : const Color(0xFF0284C7),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 8),

          Expanded(
            child: _messages.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          'Check my 75% attendance buffer',
                          'Show today lecture schedule',
                          'Open Flutter bounties',
                        ]
                            .map(
                              (q) => ActionChip(
                                label: Text(q, style: const TextStyle(fontSize: 12)),
                                onPressed: () => _sendPrompt(q),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: _messages.length,
                    itemBuilder: (_, idx) {
                      final entry = _messages[idx];
                      return Align(
                        alignment: entry.isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.78,
                          ),
                          decoration: BoxDecoration(
                            color: entry.isUser
                                ? (isDark
                                    ? const Color(0xFF4F46E5)
                                    : const Color(0xFF0F172A))
                                : (isDark
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            entry.text,
                            style: TextStyle(
                              fontSize: 13,
                              color: entry.isUser ? Colors.white : textMain,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                8,
                14,
                MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _promptController,
                      style: TextStyle(color: textMain),
                      onChanged: (txt) {
                        if (!_sending && txt.trim().isNotEmpty) {
                          setState(() => _mood = inferMochiMoodFromText(txt));
                          if (txt.trim().length % 5 == 3) {
                            _triggerAction(
                              MochiAction.typingCurious,
                              duration: const Duration(milliseconds: 1100),
                            );
                          }
                        }
                      },
                      onSubmitted: (_) => _sendPrompt(),
                      decoration: InputDecoration(
                        hintText: 'Ask Mochi Copilot...',
                        hintStyle: TextStyle(color: textMuted),
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: border),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _sending ? null : _sendPrompt,
                    style: FilledButton.styleFrom(
                      shape: const CircleBorder(),
                      padding: const EdgeInsets.all(14),
                    ),
                    child: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.arrow_upward_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
