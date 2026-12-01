import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/activity_tracker.dart';
import '../../../academics/data/services/academics_service.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/models/atlas_animations.dart';
import '../../data/models/mochi_settings.dart';
import '../widgets/atlas_avatar_widget.dart';
import '../widgets/mochi_avatar_widget.dart';

enum AtlasSidebarSection {
  orchestrator,
  acts,
  studio,
  campusMind,
  materials,
  bookmarks,
  history,
}

class _CopilotMsg {
  const _CopilotMsg({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.actIcon,
    this.actName,
    this.writingStyle,
  });

  final String id;
  final bool isUser;
  final String text;
  final String timestamp;
  final String? actIcon;
  final String? actName;
  final String? writingStyle;

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'timestamp': timestamp,
        'actIcon': actIcon,
        'actName': actName,
        'writingStyle': writingStyle,
      };

  factory _CopilotMsg.fromJson(Map<String, dynamic> map) => _CopilotMsg(
        id: map['id'] as String? ?? '${DateTime.now().millisecondsSinceEpoch}',
        isUser: map['isUser'] as bool? ?? false,
        text: map['text'] as String? ?? '',
        timestamp: map['timestamp'] as String? ?? 'Now',
        actIcon: map['actIcon'] as String?,
        actName: map['actName'] as String?,
        writingStyle: map['writingStyle'] as String?,
      );
}

class AtlasCopilotScreen extends ConsumerStatefulWidget {
  const AtlasCopilotScreen({
    super.key,
    this.isModal = false,
  });

  final bool isModal;

  @override
  ConsumerState<AtlasCopilotScreen> createState() => _AtlasCopilotScreenState();
}

class _AtlasCopilotScreenState extends ConsumerState<AtlasCopilotScreen> {
  static const _bookmarksKey = 'atlas_copilot_bookmarks_v1';
  static const _writingStyles = [
    (id: 'balanced', label: 'Balanced'),
    (id: 'concise', label: 'Concise'),
    (id: 'deep', label: 'Deep Breakdown'),
    (id: 'exam', label: 'Exam Prep'),
  ];

  final _inputCtrl = TextEditingController();
  final _actSearchCtrl = TextEditingController();
  final _threadSearchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  AtlasSidebarSection _section = AtlasSidebarSection.orchestrator;
  String _writingStyle = 'balanced';
  bool _attachContext = true;
  bool _includeCitations = true;
  bool _sending = false;
  MochiMood _mood = MochiMood.happy;
  String? _actId;
  int _actTrigger = 0;
  String _actStatusLabel = '✨ Ready · 56+ Acts';

  String _actCategory = 'All';
  String _actSearch = '';
  String _threadSearch = '';

  final List<_CopilotMsg> _messages = [];
  List<_CopilotMsg> _bookmarks = [];
  final List<String> _recentActIds = [];

  @override
  void initState() {
    super.initState();
    _loadBookmarks();
  }

  Future<void> _loadBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_bookmarksKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        if (!mounted) return;
        setState(() {
          _bookmarks = list
              .whereType<Map<String, dynamic>>()
              .map(_CopilotMsg.fromJson)
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _saveBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _bookmarksKey,
        jsonEncode(_bookmarks.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  void _toggleBookmark(_CopilotMsg msg) {
    final exists = _bookmarks.any((b) => b.id == msg.id);
    setState(() {
      if (exists) {
        _bookmarks.removeWhere((b) => b.id == msg.id);
      } else {
        _bookmarks = [msg, ..._bookmarks];
      }
    });
    _saveBookmarks();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(exists ? 'Removed from Bookmarks' : 'Saved to Bookmarks'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _triggerAct(String id) {
    setState(() {
      _actId = id;
      _actTrigger++;
    });
  }

  AtlasAnimationDef _triggerPromptMatchedAct(String text) {
    final pool = matchAtlasActsForPrompt(text);
    final chosen = pickRandomAtlasAct(pool, _recentActIds);
    _recentActIds.add(chosen.id);
    if (_recentActIds.length > 6) _recentActIds.removeAt(0);
    _triggerAct(chosen.id);
    return chosen;
  }

  String _buildAttachedAcademicContext(AcademicsService academics) {
    if (!_attachContext) return '';
    final lowAtt = academics.attendance
        .where((a) => a.attendancePct < 75)
        .map((a) => '${a.subject} (${a.attendancePct}%)')
        .join(', ');
    final pendingTasks = academics.tasks
        .where((t) => !t.isCompleted)
        .take(5)
        .map((t) => '${t.title} [${t.priority}]')
        .join('; ');
    final upcomingExams = academics.exams
        .take(4)
        .map((e) => '${e.subject} (${e.dateStr})')
        .join('; ');
    final latestNotices = academics.notices
        .take(3)
        .map((n) => n.title)
        .join('; ');
    return [
      'Branch: ${academics.selectedBranch} · Sem ${academics.selectedSemester}',
      if (lowAtt.isNotEmpty) 'Below-75% subjects: $lowAtt',
      if (pendingTasks.isNotEmpty) 'Pending tasks: $pendingTasks',
      if (upcomingExams.isNotEmpty) 'Upcoming exams: $upcomingExams',
      if (latestNotices.isNotEmpty) 'Recent notices: $latestNotices',
    ].join('\n');
  }

  Future<void> _send([String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending) return;

    if (overrideText == null) _inputCtrl.clear();
    if (_section != AtlasSidebarSection.orchestrator) {
      setState(() => _section = AtlasSidebarSection.orchestrator);
    }

    final academics = ref.read(academicsServiceProvider);
    final cfg = ref.read(mochiConfigProvider);
    final promptAct = _triggerPromptMatchedAct(text);
    final nowStr =
        '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}';

    ref.read(workspaceActivityProvider.notifier).recordQuestion(text);

    setState(() {
      _messages.add(
        _CopilotMsg(
          id: 'u-${DateTime.now().millisecondsSinceEpoch}',
          isUser: true,
          text: text,
          timestamp: nowStr,
        ),
      );
      _sending = true;
      _mood = inferMochiMoodFromText(text);
    });

    try {
      final dio = ref.read(apiClientProvider);
      final attachedCtx = _buildAttachedAcademicContext(academics);
      String replyText = '';

      try {
        final res = await dio.post<dynamic>(
          ApiEndpoints.copilotChat,
          data: {
            'prompt': text,
            'history': _messages
                .take(10)
                .map((m) => {'role': m.isUser ? 'user' : 'assistant', 'content': m.text})
                .toList(),
            'options': {
              'includeCitations': _includeCitations,
              'writingStyle': _writingStyle,
              'persona': cfg.persona,
              if (attachedCtx.isNotEmpty) 'attachedContext': attachedCtx,
            },
          },
        );
        final data = res.data;
        if (data is Map<String, dynamic>) {
          replyText = (data['reply'] ?? data['answer'] ?? data['content'] ?? '')
              .toString();
        }
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          final fallback = await dio.post<dynamic>(
            ApiEndpoints.aiChat,
            data: {
              'model': 'gemini-3.8-flash',
              'thinkingLevel': 'medium',
              if (attachedCtx.isNotEmpty) 'pageContext': attachedCtx,
              'messages': _messages
                  .take(10)
                  .map((m) => {'role': m.isUser ? 'user' : 'assistant', 'content': m.text})
                  .toList(),
            },
          );
          final data = fallback.data;
          if (data is Map<String, dynamic>) {
            replyText = (data['reply'] ?? data['content'] ?? '').toString();
          }
        } else {
          rethrow;
        }
      }

      if (replyText.trim().isEmpty) {
        replyText = 'Atlas processed your request cleanly.';
      }

      final replyAct = _triggerPromptMatchedAct(replyText);
      if (!mounted) return;
      setState(() {
        _mood = inferMochiMoodFromText(text, replyText);
        _messages.add(
          _CopilotMsg(
            id: 'a-${DateTime.now().millisecondsSinceEpoch}',
            isUser: false,
            text: replyText,
            timestamp: nowStr,
            actIcon: replyAct.icon,
            actName: replyAct.name,
            writingStyle: _writingStyle,
          ),
        );
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _mood = MochiMood.alert;
        _messages.add(
          _CopilotMsg(
            id: 'e-${DateTime.now().millisecondsSinceEpoch}',
            isUser: false,
            text:
                'Could not reach Atlas AI backend (${promptAct.icon} $err). Verify your session or API connection and try again.',
            timestamp: 'Now',
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.animateTo(
              _scrollCtrl.position.maxScrollExtent,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
            );
          }
        });
      }
    }
  }

  void _showHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atlas AI Copilot Guide'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('• Tap Atlas to boop and trigger sparkle physics.'),
            SizedBox(height: 6),
            Text('• Drag across the orb to make eyes follow and rub-to-pet for hearts.'),
            SizedBox(height: 6),
            Text('• Double-tap Atlas or hit Surprise Me to trigger any of 56+ choreographed acts.'),
            SizedBox(height: 6),
            Text('• Enable Context Attach to pass attendance, exam, timetable, and notice data privately into prompts.'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _actSearchCtrl.dispose();
    _threadSearchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(mochiConfigProvider);
    final cfgNotifier = ref.read(mochiConfigProvider.notifier);
    final academics = ref.watch(academicsServiceProvider);
    final user = ref.watch(authControllerProvider).value;
    final activity = ref.watch(workspaceActivityProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;
    final isDark = AppColors.isDark(context);
    final bg = AppColors.bg(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final sidebarItems = [
      (sec: AtlasSidebarSection.orchestrator, icon: Icons.auto_awesome, label: 'Orchestrator', badge: 'Live'),
      (sec: AtlasSidebarSection.acts, icon: Icons.theater_comedy_outlined, label: '56+ Acts', badge: '${kAtlasAnimations.length}'),
      (sec: AtlasSidebarSection.studio, icon: Icons.palette_outlined, label: 'Atlas Studio', badge: null),
      (sec: AtlasSidebarSection.campusMind, icon: Icons.school_outlined, label: 'Campus Mind', badge: null),
      (sec: AtlasSidebarSection.materials, icon: Icons.folder_copy_outlined, label: 'Materials', badge: '${academics.notes.length}'),
      (sec: AtlasSidebarSection.bookmarks, icon: Icons.bookmark_outline_rounded, label: 'Bookmarks', badge: _bookmarks.isEmpty ? null : '${_bookmarks.length}'),
      (sec: AtlasSidebarSection.history, icon: Icons.history_rounded, label: 'History', badge: activity.questions.isEmpty ? null : '${activity.questions.length}'),
    ];

    Widget buildSidebarList({bool closeDrawer = false}) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6366F1), Color(0xFFA855F7)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Atlas Copilot',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: textMain),
                      ),
                      Text(
                        '${kAtlasAnimations.length} Acts • Studio',
                        style: TextStyle(fontSize: 11, color: textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: border),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(10),
              children: sidebarItems.map((item) {
                final selected = _section == item.sec;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    selected: selected,
                    selectedTileColor: isDark
                        ? const Color(0xFF6366F1).withValues(alpha: 0.2)
                        : const Color(0xFFEEF2FF),
                    leading: Icon(
                      item.icon,
                      size: 19,
                      color: selected ? const Color(0xFF8B5CF6) : textMuted,
                    ),
                    title: Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: textMain,
                      ),
                    ),
                    trailing: item.badge == null
                        ? null
                        : Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.1)
                                  : const Color(0xFFF3E8FF),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.badge!,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : const Color(0xFF6B21A8),
                              ),
                            ),
                          ),
                    onTap: () {
                      setState(() => _section = item.sec);
                      if (closeDrawer) Navigator.pop(context);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Divider(height: 1, color: border),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _showHelpDialog,
                    icon: const Icon(Icons.help_outline_rounded, size: 15),
                    label: const Text('Guide', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      setState(() {
                        _messages.clear();
                        _section = AtlasSidebarSection.orchestrator;
                      });
                      if (closeDrawer) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.add_rounded, size: 15),
                    label: const Text('New', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget buildBody() {
      switch (_section) {
        case AtlasSidebarSection.acts:
          final acts = kAtlasAnimations.where((a) {
            final matchesCat = _actCategory == 'All' || a.category == _actCategory;
            final q = _actSearch.trim().toLowerCase();
            final matchesQ = q.isEmpty ||
                a.name.toLowerCase().contains(q) ||
                a.category.toLowerCase().contains(q);
            return matchesCat && matchesQ;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    AtlasAvatarWidget(
                      size: 132,
                      mood: _mood,
                      actId: _actId,
                      actTrigger: _actTrigger,
                      showActPill: false,
                      onActStatusChange: (s) {
                        if (mounted) {
                          setState(() => _actStatusLabel = '${s.icon} ${s.name}');
                        }
                      },
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '56+ Choreographed Acts',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textMain),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _actStatusLabel,
                            style: TextStyle(fontSize: 12, color: textMuted),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: () {
                              final rnd = pickRandomAtlasAct(kAtlasAnimations, _recentActIds);
                              _recentActIds.add(rnd.id);
                              if (_recentActIds.length > 6) _recentActIds.removeAt(0);
                              _triggerAct(rnd.id);
                            },
                            icon: const Icon(Icons.casino_outlined, size: 16),
                            label: const Text('Surprise Me', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _actSearchCtrl,
                  onChanged: (v) => setState(() => _actSearch = v),
                  decoration: InputDecoration(
                    hintText: 'Filter 56 acts (backflip, laser, super, hug...)',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    filled: true,
                    fillColor: card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: border),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: kAtlasAnimationCategories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final cat = kAtlasAnimationCategories[idx];
                    return ChoiceChip(
                      label: Text(cat, style: const TextStyle(fontSize: 11)),
                      selected: _actCategory == cat,
                      onSelected: (_) => setState(() => _actCategory = cat),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isDesktop ? 4 : 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.35,
                  ),
                  itemCount: acts.length,
                  itemBuilder: (_, i) {
                    final act = acts[i];
                    final active = _actId == act.id;
                    return InkWell(
                      onTap: () => _triggerAct(act.id),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: active
                              ? (isDark
                                  ? const Color(0xFF7C3AED).withValues(alpha: 0.25)
                                  : const Color(0xFFF3E8FF))
                              : card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: active ? const Color(0xFFA855F7) : border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(act.icon, style: const TextStyle(fontSize: 18)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    act.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: textMain,
                                    ),
                                  ),
                                  Text(
                                    act.category,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 9.5, color: textMuted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );

        case AtlasSidebarSection.studio:
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: AtlasAvatarWidget(
                  size: 180,
                  mood: _mood,
                  actId: _actId,
                  actTrigger: _actTrigger,
                ),
              ),
              const SizedBox(height: 16),
              Text('COMPANION PERSONA',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Atlas 3D Bot'),
                    selected: cfg.persona != 'mochi',
                    onSelected: (_) => cfgNotifier.update((c) => c.copyWith(persona: 'atlas')),
                  ),
                  ChoiceChip(
                    label: const Text('Mochi-Puff Fur'),
                    selected: cfg.persona == 'mochi',
                    onSelected: (_) => cfgNotifier.update((c) => c.copyWith(persona: 'mochi')),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('ATLAS COLOR THEMES (8 PRESETS)',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kAtlasPresets.map((p) {
                  return ChoiceChip(
                    selected: cfg.atlasPresetName == p.name,
                    avatar: CircleAvatar(backgroundColor: Color(p.glowColor)),
                    label: Text(p.name, style: const TextStyle(fontSize: 11.5)),
                    onSelected: (_) => cfgNotifier.applyAtlasPreset(p),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text('EAR & HEAD STYLE',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kAtlasEarStyles.map((e) {
                  return ChoiceChip(
                    selected: cfg.atlasEarStyle == e.id,
                    label: Text(e.label, style: const TextStyle(fontSize: 11.5)),
                    onSelected: (_) =>
                        cfgNotifier.update((c) => c.copyWith(atlasEarStyle: e.id)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text('ACCESSORY',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kAtlasAccessories.map((a) {
                  return ChoiceChip(
                    selected: cfg.atlasAccessory == a.id,
                    label: Text(a.label, style: const TextStyle(fontSize: 11.5)),
                    onSelected: (_) =>
                        cfgNotifier.update((c) => c.copyWith(atlasAccessory: a.id)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text('AURA PARTICLES & SCENE',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kAtlasParticleStyles.map((p) {
                  return ChoiceChip(
                    selected: cfg.atlasParticleStyle == p.id,
                    label: Text(p.label, style: const TextStyle(fontSize: 11.5)),
                    onSelected: (_) =>
                        cfgNotifier.update((c) => c.copyWith(atlasParticleStyle: p.id)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kAtlasBgThemes.map((b) {
                  return ChoiceChip(
                    selected: cfg.atlasBgTheme == b.id,
                    label: Text(b.label, style: const TextStyle(fontSize: 11.5)),
                    onSelected: (_) =>
                        cfgNotifier.update((c) => c.copyWith(atlasBgTheme: b.id)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Living Idle Auto-Acts',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                subtitle: const Text('Performs expressive acts automatically while idle',
                    style: TextStyle(fontSize: 11.5)),
                value: cfg.atlasAutoAct,
                onChanged: (v) =>
                    cfgNotifier.update((c) => c.copyWith(atlasAutoAct: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Double Orbital Halo Ring',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                value: cfg.atlasDoubleRing,
                onChanged: (v) =>
                    cfgNotifier.update((c) => c.copyWith(atlasDoubleRing: v)),
              ),
              Row(
                children: [
                  Text('Scale (${cfg.atlasScale.toStringAsFixed(2)}x)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textMain)),
                  Expanded(
                    child: Slider(
                      value: cfg.atlasScale,
                      min: 0.75,
                      max: 1.25,
                      onChanged: (v) => cfgNotifier.update((c) => c.copyWith(atlasScale: v)),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Text('Act Speed (${cfg.atlasAnimSpeed.toStringAsFixed(1)}x)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textMain)),
                  Expanded(
                    child: Slider(
                      value: cfg.atlasAnimSpeed,
                      min: 0.5,
                      max: 2.0,
                      onChanged: (v) =>
                          cfgNotifier.update((c) => c.copyWith(atlasAnimSpeed: v)),
                    ),
                  ),
                ],
              ),
            ],
          );

        case AtlasSidebarSection.campusMind:
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Campus Mind Graph',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textMain)),
              const SizedBox(height: 4),
              Text(
                '${user?.universityName ?? 'Global Workspace'} • ${academics.selectedBranch} Sem ${academics.selectedSemester}',
                style: TextStyle(fontSize: 12, color: textMuted),
              ),
              const SizedBox(height: 14),
              Card(
                color: card,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Live Academic Signals',
                          style: TextStyle(fontWeight: FontWeight.w700, color: textMain)),
                      const SizedBox(height: 8),
                      Text('• Attendance records: ${academics.attendance.length}',
                          style: TextStyle(fontSize: 12.5, color: textMuted)),
                      Text('• Active assignments: ${academics.assignments.length}',
                          style: TextStyle(fontSize: 12.5, color: textMuted)),
                      Text('• Scheduled exams: ${academics.exams.length}',
                          style: TextStyle(fontSize: 12.5, color: textMuted)),
                      Text('• Campus notices: ${academics.notices.length}',
                          style: TextStyle(fontSize: 12.5, color: textMuted)),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => _send(
                            'Give me a briefing of my attendance risks, pending tasks, and upcoming exams.'),
                        icon: const Icon(Icons.auto_awesome, size: 16),
                        label: const Text('Ask Atlas for Full Briefing'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );

        case AtlasSidebarSection.materials:
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Study Materials & Notes (${academics.notes.length})',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textMain)),
              const SizedBox(height: 10),
              if (academics.notes.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    'No notes synced in Academics Drive yet. Upload study material in Academics to summarize with Atlas.',
                    style: TextStyle(color: textMuted, fontSize: 12.5),
                  ),
                )
              else
                ...academics.notes.map((n) => Card(
                      color: card,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: border),
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: Text(n.title, style: TextStyle(fontWeight: FontWeight.w700, color: textMain)),
                        subtitle: Text('${n.subject} · ${n.branch} · ${n.authorName}'),
                        trailing: TextButton(
                          onPressed: () =>
                              _send('Help me revise key concepts from ${n.subject}: ${n.title}'),
                          child: const Text('Ask Atlas'),
                        ),
                      ),
                    )),
            ],
          );

        case AtlasSidebarSection.bookmarks:
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Bookmarked AI Answers (${_bookmarks.length})',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textMain)),
              const SizedBox(height: 10),
              if (_bookmarks.isEmpty)
                Text('Tap the bookmark icon on any Atlas response to pin it here.',
                    style: TextStyle(fontSize: 12.5, color: textMuted))
              else
                ..._bookmarks.map((b) => Card(
                      color: card,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('${b.actIcon ?? '✨'} ${b.timestamp}',
                                    style: TextStyle(fontSize: 11, color: textMuted)),
                                const Spacer(),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                                  onPressed: () => _toggleBookmark(b),
                                ),
                              ],
                            ),
                            Text(b.text, style: TextStyle(fontSize: 13, color: textMain)),
                          ],
                        ),
                      ),
                    )),
            ],
          );

        case AtlasSidebarSection.history:
          final qFilter = _threadSearch.trim().toLowerCase();
          final items = activity.questions
              .where((q) => qFilter.isEmpty || q.question.toLowerCase().contains(qFilter))
              .toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Tracked Prompt History (${items.length})',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textMain)),
              const SizedBox(height: 10),
              TextField(
                controller: _threadSearchCtrl,
                onChanged: (v) => setState(() => _threadSearch = v),
                decoration: InputDecoration(
                  hintText: 'Search tracked prompts...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  isDense: true,
                  filled: true,
                  fillColor: card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: border),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (items.isEmpty)
                Text('Your conversation queries appear here automatically.',
                    style: TextStyle(fontSize: 12.5, color: textMuted))
              else
                ...items.map((q) => Card(
                      color: card,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: border),
                      ),
                      child: ListTile(
                        title: Text(q.question,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textMain)),
                        subtitle: Text(q.category, style: TextStyle(fontSize: 11, color: textMuted)),
                        trailing: const Icon(Icons.replay_rounded, size: 18),
                        onTap: () => _send(q.question),
                      ),
                    )),
            ],
          );

        case AtlasSidebarSection.orchestrator:
          return Column(
            children: [
              // Interactive 3D-shaded Atlas / Mochi Stage
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                child: Column(
                  children: [
                    if (cfg.persona == 'mochi')
                      MochiAvatarWidget(
                        size: _messages.isEmpty ? 168 : 112,
                        mood: _mood,
                        allowWeb3D: cfg.useWeb3D,
                      )
                    else
                      AtlasAvatarWidget(
                        size: _messages.isEmpty ? 186 : 122,
                        mood: _mood,
                        actId: _actId,
                        actTrigger: _actTrigger,
                        showActPill: _messages.isEmpty,
                        allowWeb3D: cfg.useWeb3D,
                        onActStatusChange: (s) {
                          if (mounted) {
                            setState(() => _actStatusLabel = '${s.icon} ${s.name}');
                          }
                        },
                      ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ActionChip(
                            avatar: const Text('🎲'),
                            label: const Text('Surprise Me', style: TextStyle(fontSize: 11)),
                            onPressed: () {
                              final rnd = pickRandomAtlasAct(kAtlasAnimations, _recentActIds);
                              _recentActIds.add(rnd.id);
                              if (_recentActIds.length > 6) _recentActIds.removeAt(0);
                              _triggerAct(rnd.id);
                            },
                          ),
                          const SizedBox(width: 6),
                          for (final qa in const [
                            (id: 'wave_bounce', label: '👋 Wave'),
                            (id: 'happy_spin', label: '🌪️ Spin'),
                            (id: 'love_struck_float', label: '😍 Love'),
                            (id: 'victory_backflip', label: '🤸 Flip'),
                          ]) ...[
                            ActionChip(
                              label: Text(qa.label, style: const TextStyle(fontSize: 11)),
                              onPressed: () => _triggerAct(qa.id),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _messages.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(
                            'Ask Atlas AI Anything',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: textMain),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '56+ reactive gestures, live academic context & multi-style answers.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: textMuted),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: const [
                              'Calculate my 75% attendance buffer',
                              'What lectures are scheduled today?',
                              'Summarize my upcoming exam dates',
                              'Debug my Flutter or TypeScript architecture',
                            ].map((prompt) {
                              return ActionChip(
                                label: Text(prompt, style: const TextStyle(fontSize: 11.5)),
                                onPressed: () => _send(prompt),
                              );
                            }).toList(),
                          ),
                        ],
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        itemCount: _messages.length + (_sending ? 1 : 0),
                        itemBuilder: (_, idx) {
                          if (idx == _messages.length) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                  const SizedBox(width: 8),
                                  Text('Atlas is thinking ($_actStatusLabel)...',
                                      style: TextStyle(fontSize: 12, color: textMuted)),
                                ],
                              ),
                            );
                          }
                          final m = _messages[idx];
                          final isBookmarked = _bookmarks.any((b) => b.id == m.id);
                          return Align(
                            alignment:
                                m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              constraints: const BoxConstraints(maxWidth: 520),
                              decoration: BoxDecoration(
                                color: m.isUser
                                    ? const Color(0xFF6366F1)
                                    : card,
                                borderRadius: BorderRadius.circular(18),
                                border: m.isUser ? null : Border.all(color: border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.text,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.4,
                                      color: m.isUser ? Colors.white : textMain,
                                    ),
                                  ),
                                  if (!m.isUser) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (m.actIcon != null)
                                          Text('${m.actIcon} ${m.actName}',
                                              style: TextStyle(fontSize: 10, color: textMuted)),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () => _toggleBookmark(m),
                                          child: Icon(
                                            isBookmarked
                                                ? Icons.bookmark_rounded
                                                : Icons.bookmark_outline_rounded,
                                            size: 15,
                                            color: isBookmarked
                                                ? const Color(0xFFA855F7)
                                                : textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              // Controls + Prompt Input
              Container(
                padding: EdgeInsets.fromLTRB(
                  12,
                  8,
                  12,
                  math.max(12, MediaQuery.paddingOf(context).bottom + 6),
                ),
                decoration: BoxDecoration(
                  color: card,
                  border: Border(top: BorderSide(color: border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilterChip(
                            label: Text(_attachContext ? 'Context On' : 'Context Off',
                                style: const TextStyle(fontSize: 11)),
                            selected: _attachContext,
                            onSelected: (v) => setState(() => _attachContext = v),
                          ),
                          const SizedBox(width: 6),
                          FilterChip(
                            label: const Text('Citations', style: TextStyle(fontSize: 11)),
                            selected: _includeCitations,
                            onSelected: (v) => setState(() => _includeCitations = v),
                          ),
                          const SizedBox(width: 6),
                          DropdownButton<String>(
                            value: _writingStyle,
                            underline: const SizedBox.shrink(),
                            isDense: true,
                            items: _writingStyles
                                .map((s) => DropdownMenuItem(
                                      value: s.id,
                                      child: Text(s.label, style: const TextStyle(fontSize: 11.5)),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _writingStyle = v);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inputCtrl,
                            minLines: 1,
                            maxLines: 3,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: 'Ask Atlas AI (triggers matching 3D act)...',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(color: border),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _sending ? null : _send,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Icon(Icons.send_rounded, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
      }
    }

    final titleLabel = sidebarItems.firstWhere((e) => e.sec == _section).label;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        titleSpacing: isDesktop ? 16 : 8,
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFFA855F7)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                'Atlas AI · $titleLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: textMain,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'New Thread',
            icon: const Icon(Icons.add_comment_outlined, size: 19),
            onPressed: () => setState(() {
              _messages.clear();
              _section = AtlasSidebarSection.orchestrator;
            }),
          ),
          IconButton(
            tooltip: 'Guide',
            icon: const Icon(Icons.help_outline_rounded, size: 19),
            onPressed: _showHelpDialog,
          ),
          if (widget.isModal)
            IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
        ],
        bottom: isDesktop
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: SizedBox(
                  height: 46,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                    child: Row(
                      children: [
                        for (var i = 0; i < sidebarItems.length; i++) ...[
                          Builder(
                            builder: (_) {
                              final item = sidebarItems[i];
                              final selected = _section == item.sec;
                              return GestureDetector(
                                onTap: () => setState(() => _section = item.sec),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFF6366F1)
                                        : (isDark
                                            ? const Color(0xFF1E293B)
                                            : const Color(0xFFF1F5F9)),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: selected
                                          ? const Color(0xFF818CF8)
                                          : border,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        item.icon,
                                        size: 14,
                                        color: selected
                                            ? Colors.white
                                            : textMuted,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        item.label,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: selected
                                              ? Colors.white
                                              : textMain,
                                        ),
                                      ),
                                      if (item.badge != null) ...[
                                        const SizedBox(width: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? Colors.white
                                                    .withValues(alpha: 0.22)
                                                : const Color(0xFFA855F7)
                                                    .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            item.badge!,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              color: selected
                                                  ? Colors.white
                                                  : const Color(0xFF9333EA),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          if (i < sidebarItems.length - 1)
                            const SizedBox(width: 7),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
      ),
      body: isDesktop
          ? Row(
              children: [
                Container(
                  width: 240,
                  decoration: BoxDecoration(
                    color: card,
                    border: Border(right: BorderSide(color: border)),
                  ),
                  child: buildSidebarList(),
                ),
                Expanded(child: buildBody()),
              ],
            )
          : buildBody(),
    );
  }
}
