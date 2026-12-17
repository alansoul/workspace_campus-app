// ============================================================================
// atlas_copilot_screen.dart
// Purpose: Full-featured Atlas AI & Mochi Copilot workspace screen with
//          multimodal chat, 56+ choreographed avatar acts, appearance studio,
//          scheduled routines, media library, bookmarks, and prompt history.
// Role in app: Rendered as a standalone screen or inside `MochiCopilotSheet`
//              (`isModal: true`). Reads Riverpod providers (`mochiConfigProvider`,
//              `academicsServiceProvider`, `authControllerProvider`,
//              `workspaceActivityProvider`, `apiClientProvider`) and adapts
//              between a 248px desktop sidebar (`width >= 900`) and
//              scrollable mobile pill tabs (`width < 900`).
// ============================================================================

import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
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
import '../widgets/atlas_markdown_view.dart';
import '../widgets/mochi_avatar_widget.dart';

/// Workspace tabs available in the desktop sidebar and mobile pill bar.
enum AtlasSidebarSection {
  /// Main multimodal chat canvas and prompt composer.
  orchestrator,
  /// One-tap recurring study routines and attendance checks.
  scheduled,
  /// Previously attached images, videos, and files.
  library,
  /// Interactive browser of 56+ choreographed companion animations.
  acts,
  /// Companion appearance customizer (persona, theme, ears, accessories, aura).
  studio,
  /// Overview of live academic signals synced from Campus Mind.
  campusMind,
  /// Study notes synced from Academics Drive.
  materials,
  /// Saved AI answers pinned by the user.
  bookmarks,
  /// Searchable log of past tracked prompts.
  history,
}

/// Local representation of an image, video, or file attached to a prompt.
class _CopilotAttachment {
  /// Creates a `_CopilotAttachment` with optional raw bytes or extracted text.
  const _CopilotAttachment({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.kind,
    required this.size,
    this.base64DataUrl,
    this.bytes,
    this.extractedText,
  });

  /// Unique local identifier for this attachment.
  final String id;
  /// Display filename shown in composer chips and the media library.
  final String name;
  /// MIME type sent to the backend (for example, `image/jpeg`).
  final String mimeType;
  /// High-level media category (`image`, `video`, `document`, or `file`).
  final String kind; // image | video | document | file
  /// File size in bytes.
  final int size;
  /// Base64 data URL used for API upload and lightweight persistence.
  final String? base64DataUrl;
  /// In-memory file bytes for immediate image thumbnail rendering.
  final Uint8List? bytes;
  /// Textual fallback description or extracted preview text for non-image files.
  final String? extractedText;

  /// Converts this attachment into the JSON format expected by `ApiEndpoints.copilotChat`.
  Map<String, dynamic> toApiJson() => {
        'name': name,
        'mimeType': mimeType,
        'kind': kind,
        'size': size,
        if (base64DataUrl != null) 'dataUrlOrBase64': base64DataUrl,
        if (extractedText != null) 'extractedText': extractedText,
      };

  /// Converts this attachment for `SharedPreferences`, skipping large base64 strings (>= 140000 bytes).
  Map<String, dynamic> toStorageJson() => {
        'id': id,
        'name': name,
        'mimeType': mimeType,
        'kind': kind,
        'size': size,
        if (extractedText != null) 'extractedText': extractedText,
        if (base64DataUrl != null && size < 140000) 'base64DataUrl': base64DataUrl,
      };

  /// Restores an attachment from stored JSON, safely ignoring malformed base64 data.
  factory _CopilotAttachment.fromJson(Map<String, dynamic> map) {
    final dataUrl = map['base64DataUrl'] as String?;
    Uint8List? decoded;
    if (dataUrl != null && dataUrl.contains('base64,')) {
      try {
        decoded = base64Decode(dataUrl.split('base64,').last);
      } catch (_) {}
    }
    return _CopilotAttachment(
      id: map['id'] as String? ?? '${DateTime.now().millisecondsSinceEpoch}',
      name: map['name'] as String? ?? 'attachment',
      mimeType: map['mimeType'] as String? ?? 'application/octet-stream',
      kind: map['kind'] as String? ?? 'file',
      size: (map['size'] as num?)?.toInt() ?? 0,
      base64DataUrl: dataUrl,
      bytes: decoded,
      extractedText: map['extractedText'] as String?,
    );
  }
}

/// Single user or assistant chat message displayed in the copilot thread.
class _CopilotMsg {
  /// Creates a `_CopilotMsg` bubble entry.
  const _CopilotMsg({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.actIcon,
    this.actName,
    this.writingStyle,
    this.citations = const [],
    this.followUps = const [],
    this.attachments = const [],
    this.activeModel,
  });

  /// Unique message identifier used for bookmarking and deduplication.
  final String id;
  /// True when authored by the student; false for Atlas AI replies.
  final bool isUser;
  /// Plain text (user) or Markdown (assistant) message body.
  final String text;
  /// Formatted time label or `'Now'` fallback.
  final String timestamp;
  /// Emoji icon of the avatar act triggered alongside this reply.
  final String? actIcon;
  /// Display name of the triggered avatar act.
  final String? actName;
  /// Writing style preset active when this reply was generated.
  final String? writingStyle;
  /// Source labels or citations returned by the AI backend.
  final List<String> citations;
  /// Clickable follow-up prompt chips offered below the latest assistant reply.
  final List<String> followUps;
  /// Media attachments sent with this user message.
  final List<_CopilotAttachment> attachments;
  /// Name of the backend model that produced this response.
  final String? activeModel;

  /// Serializes this message so bookmarked answers can be saved to `SharedPreferences`.
  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'timestamp': timestamp,
        'actIcon': actIcon,
        'actName': actName,
        'writingStyle': writingStyle,
        'citations': citations,
        'followUps': followUps,
        'activeModel': activeModel,
      };

  /// Reconstructs a `_CopilotMsg` from a persisted JSON map.
  factory _CopilotMsg.fromJson(Map<String, dynamic> map) => _CopilotMsg(
        id: map['id'] as String? ?? '${DateTime.now().millisecondsSinceEpoch}',
        isUser: map['isUser'] as bool? ?? false,
        text: map['text'] as String? ?? '',
        timestamp: map['timestamp'] as String? ?? 'Now',
        actIcon: map['actIcon'] as String?,
        actName: map['actName'] as String?,
        writingStyle: map['writingStyle'] as String?,
        citations: (map['citations'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        followUps: (map['followUps'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        activeModel: map['activeModel'] as String?,
      );
}

/// Starter prompt suggestion shown before a conversation starts.
class _CopilotSuggestion {
  /// Creates a `_CopilotSuggestion` with prompt text and category tag.
  const _CopilotSuggestion({
    required this.text,
    required this.category,
  });

  /// Full prompt string sent to Atlas when tapped.
  final String text;
  /// Short category label (its first letter renders inside the circular badge).
  final String category;
}

/// One-tap recurring prompt routine displayed in the Scheduled section.
class _ScheduledPromptItem {
  /// Creates a `_ScheduledPromptItem`.
  const _ScheduledPromptItem({
    required this.id,
    required this.title,
    required this.prompt,
    required this.cadence,
    required this.enabled,
  });

  /// Unique identifier for the routine.
  final String id;
  /// Short routine title shown in the list card.
  final String title;
  /// Prompt text executed when the user taps Run.
  final String prompt;
  /// Human-readable schedule cadence (for example, `'Weekdays'` or `'Weekly'`).
  final String cadence;
  /// Whether this routine is currently enabled.
  final bool enabled;

  /// Returns a copy of this routine with an updated `enabled` flag.
  _ScheduledPromptItem copyWith({bool? enabled}) => _ScheduledPromptItem(
        id: id,
        title: title,
        prompt: prompt,
        cadence: cadence,
        enabled: enabled ?? this.enabled,
      );

  /// Serializes this routine to JSON for local storage.
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'prompt': prompt,
        'cadence': cadence,
        'enabled': enabled,
      };

  /// Reconstructs a `_ScheduledPromptItem` from stored JSON with safe defaults.
  factory _ScheduledPromptItem.fromJson(Map<String, dynamic> m) => _ScheduledPromptItem(
        id: m['id'] as String? ?? '${DateTime.now().millisecondsSinceEpoch}',
        title: m['title'] as String? ?? 'Routine',
        prompt: m['prompt'] as String? ?? '',
        cadence: m['cadence'] as String? ?? 'Daily',
        enabled: m['enabled'] as bool? ?? true,
      );
}

/// User-created folder shown in the desktop sidebar for organizing topics.
class _CopilotFolder {
  /// Creates a `_CopilotFolder`.
  const _CopilotFolder({
    required this.id,
    required this.name,
  });

  /// Unique folder identifier.
  final String id;
  /// User-provided folder name.
  final String name;

  /// Serializes this folder to JSON for `SharedPreferences`.
  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  /// Reconstructs a `_CopilotFolder` from stored JSON.
  factory _CopilotFolder.fromJson(Map<String, dynamic> m) => _CopilotFolder(
        id: m['id'] as String? ?? '',
        name: m['name'] as String? ?? 'Project',
      );
}

/// Selectable AI model entry shown in the model configuration sheet.
class _CopilotModelOption {
  /// Creates a `_CopilotModelOption`.
  const _CopilotModelOption({
    required this.id,
    required this.label,
    required this.provider,
    required this.badge,
  });

  /// Backend model identifier (or `'auto'` for the cascade router).
  final String id;
  /// Human-friendly model name shown in the AppBar and selector chips.
  final String label;
  /// Provider key (`system`, `gemini`, `groq`, `huggingface`, or `openai`).
  final String provider;
  /// Short capability badge shown next to the model name.
  final String badge;
}

/// Supported AI engines ranging from Northstar Auto Cascade to BYOK Omni.
const List<_CopilotModelOption> _kModelOptions = [
  _CopilotModelOption(
    id: 'auto',
    label: 'Northstar Auto Cascade',
    provider: 'system',
    badge: 'Smart Route',
  ),
  _CopilotModelOption(
    id: 'gemini-2.5-flash',
    label: 'Gemini 2.5 Flash',
    provider: 'gemini',
    badge: 'Vision + PDF',
  ),
  _CopilotModelOption(
    id: 'gemini-3.8-flash',
    label: 'Gemini 3.8 Flash',
    provider: 'gemini',
    badge: 'Live Search',
  ),
  _CopilotModelOption(
    id: 'gemini-2.5-flash-lite',
    label: 'Gemini 2.5 Flash-Lite',
    provider: 'gemini',
    badge: 'Fastest',
  ),
  _CopilotModelOption(
    id: 'llama-3.3-70b-versatile',
    label: 'Llama 3.3 70B',
    provider: 'groq',
    badge: 'Groq LPU',
  ),
  _CopilotModelOption(
    id: 'deepseek-r1-distill-llama-70b',
    label: 'DeepSeek R1 70B',
    provider: 'groq',
    badge: 'Reasoning',
  ),
  _CopilotModelOption(
    id: 'Qwen/Qwen2.5-7B-Instruct',
    label: 'Qwen 2.5 7B',
    provider: 'huggingface',
    badge: 'Open Weights',
  ),
  _CopilotModelOption(
    id: 'gpt-4o-mini',
    label: 'GPT-4o Mini',
    provider: 'openai',
    badge: 'BYOK Omni',
  ),
];

/// Full-screen Atlas AI & Mochi Copilot workspace widget.
class AtlasCopilotScreen extends ConsumerStatefulWidget {
  /// Creates an `AtlasCopilotScreen`.
  ///
  /// Set `isModal` to `true` when presenting inside a bottom sheet so a close
  /// button appears in the AppBar.
  const AtlasCopilotScreen({
    super.key,
    this.isModal = false,
  });

  /// True when presented inside `MochiCopilotSheet` rather than a full route.
  final bool isModal;

  /// Creates the state managing copilot chat, companion acts, and settings.
  @override
  ConsumerState<AtlasCopilotScreen> createState() => _AtlasCopilotScreenState();
}

/// State for `AtlasCopilotScreen`, handling persistence, API calls, and layout.
class _AtlasCopilotScreenState extends ConsumerState<AtlasCopilotScreen> {
  // SharedPreferences keys used to persist workspace data locally across launches.
  static const _bookmarksKey = 'atlas_copilot_bookmarks_v2';
  static const _libraryKey = 'atlas_copilot_library_v1';
  static const _scheduledKey = 'atlas_copilot_scheduled_v1';
  static const _foldersKey = 'atlas_copilot_folders_v1';
  static const _modelKey = 'atlas_copilot_model_v1';
  static const _providerKey = 'atlas_copilot_provider_v1';

  // Response formatting presets selectable from the bottom composer bar.
  static const _writingStyles = [
    (id: 'balanced', label: 'Clarity: Balanced'),
    (id: 'concise', label: 'Clarity: Concise'),
    (id: 'academic', label: 'Clarity: Deep Academic'),
    (id: 'coding', label: 'Clarity: Code & Arch'),
    (id: 'tutor', label: 'Clarity: Step Tutor'),
  ];

  // Text input, filter search, scroll, and native media picker controllers.
  final _inputCtrl = TextEditingController();
  final _actSearchCtrl = TextEditingController();
  final _threadSearchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();

  // Active workspace tab, selected AI model/provider, BYOK key, and request flags.
  AtlasSidebarSection _section = AtlasSidebarSection.orchestrator;
  String _writingStyle = 'balanced';
  String _selectedProvider = 'system';
  String _selectedModelId = 'auto';
  String _userApiKey = '';
  bool _attachContext = true;
  bool _includeCitations = true;
  bool _sending = false;
  bool _loadingSuggestions = false;
  int _suggestionSeed = 0;

  // Live companion avatar mood and choreographed animation act state.
  MochiMood _mood = MochiMood.happy;
  String? _actId;
  int _actTrigger = 0;
  String _actStatusLabel = '✨ Ready · 56+ Acts';

  // Search/category filter queries for the Acts grid and History list.
  String _actCategory = 'All';
  String _actSearch = '';
  String _threadSearch = '';

  // In-memory conversation thread and persisted workspace collections.
  final List<_CopilotMsg> _messages = [];
  final List<_CopilotAttachment> _pendingAttachments = [];
  List<_CopilotAttachment> _library = [];
  List<_CopilotMsg> _bookmarks = [];
  List<_CopilotSuggestion> _serverSuggestions = [];
  List<_CopilotFolder> _folders = [];
  List<_ScheduledPromptItem> _scheduled = [
    const _ScheduledPromptItem(
      id: 'sched-1',
      title: 'Morning Lecture & Attendance Brief',
      prompt: 'Give me a structured summary of today’s lectures and flag courses below 75%.',
      cadence: 'Weekdays',
      enabled: true,
    ),
    const _ScheduledPromptItem(
      id: 'sched-2',
      title: 'Weekend Exam & Task Audit',
      prompt: 'Prioritize my open tasks and upcoming exams into a revision checklist.',
      cadence: 'Weekly',
      enabled: false,
    ),
  ];
  // Rolling history of recently played act IDs so consecutive picks stay varied.
  final List<String> _recentActIds = [];

  /// Loads cached state and fetches dynamic starter suggestions on startup.
  @override
  void initState() {
    super.initState();
    _loadPersisted();
    // Skip network calls under Flutter widget tests to avoid pending timer failures.
    final isTest =
        WidgetsBinding.instance.runtimeType.toString().contains('TestWidgetsFlutterBinding');
    if (!isTest) {
      _fetchServerSuggestions();
    }
  }

  /// Restores saved bookmarks, library attachments, routines, folders, and model choice.
  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawBm = prefs.getString(_bookmarksKey);
      final rawLib = prefs.getString(_libraryKey);
      final rawSched = prefs.getString(_scheduledKey);
      final rawFolders = prefs.getString(_foldersKey);
      final savedModel = prefs.getString(_modelKey);
      final savedProv = prefs.getString(_providerKey);

      // Guard against widget disposal while reading SharedPreferences asynchronously.
      if (!mounted) return;
      setState(() {
        if (savedModel != null && savedModel.isNotEmpty) _selectedModelId = savedModel;
        if (savedProv != null && savedProv.isNotEmpty) _selectedProvider = savedProv;
        if (rawBm != null && rawBm.isNotEmpty) {
          final list = jsonDecode(rawBm) as List<dynamic>;
          _bookmarks = list
              .whereType<Map<String, dynamic>>()
              .map(_CopilotMsg.fromJson)
              .toList();
        }
        if (rawLib != null && rawLib.isNotEmpty) {
          final list = jsonDecode(rawLib) as List<dynamic>;
          _library = list
              .whereType<Map<String, dynamic>>()
              .map(_CopilotAttachment.fromJson)
              .toList();
        }
        if (rawSched != null && rawSched.isNotEmpty) {
          final list = jsonDecode(rawSched) as List<dynamic>;
          _scheduled = list
              .whereType<Map<String, dynamic>>()
              .map(_ScheduledPromptItem.fromJson)
              .toList();
        }
        if (rawFolders != null && rawFolders.isNotEmpty) {
          final list = jsonDecode(rawFolders) as List<dynamic>;
          _folders = list
              .whereType<Map<String, dynamic>>()
              .map(_CopilotFolder.fromJson)
              .toList();
        }
      });
    } catch (_) {
      // Ignore corrupt or incompatible local cache so the screen still boots cleanly.
    }
  }

  /// Encodes `data` as JSON and saves it under `key` in `SharedPreferences`.
  Future<void> _saveJsonList(String key, List<Map<String, dynamic>> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(data));
    } catch (_) {}
  }

  /// Fetches personalized starter prompts from the backend with short timeouts.
  Future<void> _fetchServerSuggestions({String mode = 'telemetry'}) async {
    setState(() {
      _loadingSuggestions = true;
      _suggestionSeed++;
    });
    try {
      final dio = ref.read(apiClientProvider);
      // Use tight timeouts so cold-booting servers do not stall the empty state.
      final res = await dio.get<dynamic>(
        ApiEndpoints.copilotSuggestions,
        queryParameters: {'seed': '$_suggestionSeed', 'mode': mode},
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      final data = res.data;
      if (data is Map<String, dynamic> && data['suggestions'] is List) {
        final parsed = (data['suggestions'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(
              (m) => _CopilotSuggestion(
                text: (m['text'] ?? '').toString(),
                category: (m['category'] ?? 'Workspace').toString(),
              ),
            )
            .where((s) => s.text.isNotEmpty)
            .toList();
        if (mounted && parsed.isNotEmpty) {
          setState(() => _serverSuggestions = parsed);
        }
      }
    } catch (_) {
      // Smoothly falls back to live local telemetry suggestions
    } finally {
      if (mounted) setState(() => _loadingSuggestions = false);
    }
  }

  /// Returns up to 4 starter prompts from server results or live local `academics` telemetry.
  List<_CopilotSuggestion> _buildDynamicStarterSuggestions(
    AcademicsService academics,
    String branch,
    int semester,
    List<String> skills,
  ) {
    // Prefer AI-generated server suggestions once available.
    if (_serverSuggestions.isNotEmpty) return _serverSuggestions;

    final list = <_CopilotSuggestion>[];
    // Highlight the lowest-attendance subject first to surface urgent risks.
    if (academics.attendance.isNotEmpty) {
      final sorted = [...academics.attendance]
        ..sort((a, b) => a.attendancePct.compareTo(b.attendancePct));
      final risk = sorted.first;
      list.add(
        _CopilotSuggestion(
          text: risk.attendancePct < 75
              ? 'How many consecutive classes do I need in ${risk.subject} (${risk.attendancePct.round()}%) to cross 75%?'
              : 'Audit my attendance safety margin across ${risk.subject} (${risk.attendancePct.round()}%) and other subjects',
          category: 'Attendance',
        ),
      );
    }
    if (academics.assignments.isNotEmpty) {
      final a = academics.assignments.first;
      list.add(
        _CopilotSuggestion(
          text: 'Break down deliverables and a study plan for "${a.title}" (${a.subject})',
          category: 'Coursework',
        ),
      );
    }
    if (academics.exams.isNotEmpty) {
      final ex = academics.exams.first;
      list.add(
        _CopilotSuggestion(
          text: 'Create an active-recall checklist for ${ex.subject} (${ex.dateStr})',
          category: 'Exams',
        ),
      );
    }
    if (academics.notices.isNotEmpty) {
      final notice = academics.notices.first;
      list.add(
        _CopilotSuggestion(
          text: 'Summarize action items from "${notice.title}"',
          category: 'Notices',
        ),
      );
    }

    // Backfill up to 4 tiles using today's timetable and a rotating user skill.
    final dayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    final today = dayNames[DateTime.now().weekday % 7];
    final skill = skills.isNotEmpty ? skills[_suggestionSeed % skills.length] : branch;

    final fillPool = [
      _CopilotSuggestion(
        text: 'Summarize $today’s $branch Sem $semester schedule and priority tasks',
        category: 'Timetable',
      ),
      _CopilotSuggestion(
        text: 'Compare clean patterns & common mistakes in $skill with a structured table',
        category: skill,
      ),
      const _CopilotSuggestion(
        text: 'Attach a photo, video clip, or slide to convert into clear study notes',
        category: 'Multimodal',
      ),
      _CopilotSuggestion(
        text: 'Plan a focused 5-day revision roadmap for $branch Sem $semester',
        category: 'Study Plan',
      ),
    ];

    for (final item in fillPool) {
      if (list.length >= 4) break;
      list.add(item);
    }
    return list.take(4).toList();
  }

  /// Adds or removes `msg` from saved bookmarks and persists the updated list.
  void _toggleBookmark(_CopilotMsg msg) {
    final exists = _bookmarks.any((b) => b.id == msg.id);
    setState(() {
      if (exists) {
        _bookmarks.removeWhere((b) => b.id == msg.id);
      } else {
        _bookmarks = [msg, ..._bookmarks];
      }
    });
    _saveJsonList(_bookmarksKey, _bookmarks.map((e) => e.toJson()).toList());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(exists ? 'Removed from Bookmarks' : 'Saved to Bookmarks'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Triggers the avatar animation `id` by incrementing the trigger counter.
  void _triggerAct(String id) {
    setState(() {
      _actId = id;
      _actTrigger++;
    });
  }

  /// Picks and plays a context-appropriate avatar act for `text` without immediate repeats.
  AtlasAnimationDef _triggerPromptMatchedAct(String text) {
    final pool = matchAtlasActsForPrompt(text);
    final chosen = pickRandomAtlasAct(pool, _recentActIds);
    // Keep a rolling window of the last 6 acts so animations stay varied.
    _recentActIds.add(chosen.id);
    if (_recentActIds.length > 6) _recentActIds.removeAt(0);
    _triggerAct(chosen.id);
    return chosen;
  }

  /// Formats live timetable, attendance, task, exam, and notice data into prompt context.
  String _buildAttachedAcademicContext(AcademicsService academics) {
    if (!_attachContext) return '';
    final now = DateTime.now();
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final weekdayName = weekdays[now.weekday - 1];
    final todayClasses = academics.timetable
        .where((d) => d.isToday)
        .expand((d) => d.slots)
        .map((s) => '${s.startTime}-${s.endTime}: ${s.subjectName} (${s.room})')
        .join('; ');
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
    final latestNotices = academics.notices.take(3).map((n) => n.title).join('; ');
    return [
      'Current Date & Time: $weekdayName ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      'Branch: ${academics.selectedBranch} · Sem ${academics.selectedSemester} · Batch: ${academics.selectedBatch}',
      if (todayClasses.isNotEmpty) "Today's Classes: $todayClasses",
      if (lowAtt.isNotEmpty) 'Below-75% subjects: $lowAtt',
      if (pendingTasks.isNotEmpty) 'Pending tasks: $pendingTasks',
      if (upcomingExams.isNotEmpty) 'Upcoming exams: $upcomingExams',
      if (latestNotices.isNotEmpty) 'Recent notices: $latestNotices',
    ].join('\n');
  }

  /// Opens the platform gallery or camera to stage an image or video attachment.
  Future<void> _pickMedia({required bool isVideo, bool fromCamera = false}) async {
    try {
      if (isVideo) {
        final XFile? file = await _picker.pickVideo(
          source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        );
        if (file == null) return;
        final len = await file.length();
        final att = _CopilotAttachment(
          id: 'vid-${DateTime.now().millisecondsSinceEpoch}',
          name: file.name,
          mimeType: 'video/mp4',
          kind: 'video',
          size: len,
          extractedText: 'Video clip uploaded: ${file.name} (${(len / 1024).round()} KB)',
        );
        setState(() => _pendingAttachments.add(att));
        _triggerPromptMatchedAct('video');
        return;
      }

      // Downscale images slightly (`maxWidth: 1280`) to keep base64 uploads fast.
      final XFile? img = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 84,
      );
      if (img == null) return;
      final bytes = await img.readAsBytes();
      final dataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      final att = _CopilotAttachment(
        id: 'img-${DateTime.now().millisecondsSinceEpoch}',
        name: img.name,
        mimeType: 'image/jpeg',
        kind: 'image',
        size: bytes.length,
        base64DataUrl: dataUrl,
        bytes: bytes,
      );
      setState(() => _pendingAttachments.add(att));
      _triggerPromptMatchedAct('photo picture');
    } catch (e) {
      // Fall back gracefully on desktop/web environments lacking native pickers.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Media picker unavailable on this platform ($e)')),
      );
    }
  }

  /// Displays a bottom sheet for picking photos, videos, camera shots, or live telemetry.
  void _openAttachSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Photos, Videos & Context',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Color(0xFFA855F7)),
                title: const Text('Upload Photo or Screenshot'),
                subtitle: const Text('Analyze diagrams, handwritten notes, errors'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickMedia(isVideo: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.videocam_outlined, color: Color(0xFFEC4899)),
                title: const Text('Attach Video Clip'),
                subtitle: const Text('Attach lecture recording or demo clip'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickMedia(isVideo: true);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: Color(0xFF0EA5E9)),
                title: const Text('Take Photo with Camera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickMedia(isVideo: false, fromCamera: true);
                },
              ),
              SwitchListTile(
                value: _attachContext,
                title: const Text('Include Live Campus Telemetry'),
                subtitle: const Text('Attendance, timetable, tasks & exams'),
                onChanged: (v) {
                  setState(() => _attachContext = v);
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens a modal sheet to pick the AI provider/model and optional BYOK key.
  void _openModelSelectorSheet() {
    final keyCtrl = TextEditingController(text: _userApiKey);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // StatefulBuilder lets ChoiceChips inside the sheet repaint immediately on tap.
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.viewInsetsOf(ctx).bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select AI Engine & Model',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose an engine or enter your own API key',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted(ctx)),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _kModelOptions.map((opt) {
                      final active = _selectedModelId == opt.id && _selectedProvider == opt.provider;
                      return ChoiceChip(
                        selected: active,
                        label: Text('${opt.label} (${opt.badge})',
                            style: const TextStyle(fontSize: 11.5)),
                        onSelected: (_) {
                          setSheetState(() {
                            _selectedModelId = opt.id;
                            _selectedProvider = opt.provider;
                          });
                          // Keep parent state synchronized so the AppBar chip updates immediately.
                          setState(() {
                            _selectedModelId = opt.id;
                            _selectedProvider = opt.provider;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: keyCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Optional BYOK API Key (Gemini / Groq / OpenAI / HF)',
                      hintText: 'Leave blank to use Northstar Cloud',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final cleanKey = keyCtrl.text.trim();
                        setState(() => _userApiKey = cleanKey);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString(_modelKey, _selectedModelId);
                        await prefs.setString(_providerKey, _selectedProvider);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Apply Model Configuration'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Switches Atlas to listening mood and opens a keyboard voice-dictation sheet.
  void _openVoiceTalkSheet() {
    final dictateCtrl = TextEditingController(text: _inputCtrl.text);
    setState(() => _mood = MochiMood.listening);
    _triggerAct('listening_ear_perk');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.viewInsetsOf(ctx).bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.graphic_eq_rounded, color: Color(0xFFA855F7)),
                  SizedBox(width: 8),
                  Text(
                    'Voice Dictation & Talk',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Tap the microphone key on your system keyboard below to dictate live into Atlas, then press Send.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted(ctx)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: dictateCtrl,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Speak or dictate your prompt here...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      setState(() => _mood = MochiMood.idle);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () {
                      final txt = dictateCtrl.text.trim();
                      Navigator.pop(ctx);
                      // Dispatch dictated text if present; otherwise return avatar to idle.
                      if (txt.isNotEmpty) {
                        _send(txt);
                      } else {
                        setState(() => _mood = MochiMood.idle);
                      }
                    },
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: const Text('Send to Atlas'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Sends the prompt (and any staged attachments) to the AI backend and appends the reply.
  Future<void> _send([String? overrideText]) async {
    final rawText = (overrideText ?? _inputCtrl.text).trim();
    // Ignore empty submissions and prevent overlapping requests while already sending.
    if ((rawText.isEmpty && _pendingAttachments.isEmpty) || _sending) return;

    final text = rawText.isNotEmpty
        ? rawText
        : 'Analyze these ${_pendingAttachments.length} attached media file(s) clearly.';

    if (overrideText == null) _inputCtrl.clear();
    // Move staged attachments into the persisted Media Library (capped at 24 entries).
    final sentAttachments = List<_CopilotAttachment>.from(_pendingAttachments);
    if (sentAttachments.isNotEmpty) {
      setState(() {
        _pendingAttachments.clear();
        _library = [...sentAttachments, ..._library].take(24).toList();
      });
      _saveJsonList(_libraryKey, _library.map((a) => a.toStorageJson()).toList());
    }

    // Ensure the user sees the chat canvas when triggering prompts from another sidebar tab.
    if (_section != AtlasSidebarSection.orchestrator) {
      setState(() => _section = AtlasSidebarSection.orchestrator);
    }

    final academics = ref.read(academicsServiceProvider);
    final cfg = ref.read(mochiConfigProvider);
    _triggerPromptMatchedAct(text);
    final nowStr =
        '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}';

    // Record the prompt in global workspace analytics/history.
    ref.read(workspaceActivityProvider.notifier).recordQuestion(text);

    // Append the user's bubble optimistically and enter the loading state.
    setState(() {
      _messages.add(
        _CopilotMsg(
          id: 'u-${DateTime.now().millisecondsSinceEpoch}',
          isUser: true,
          text: text,
          timestamp: nowStr,
          attachments: sentAttachments,
        ),
      );
      _sending = true;
      _mood = inferMochiMoodFromText(text);
    });

    try {
      final dio = ref.read(apiClientProvider);
      final attachedCtx = _buildAttachedAcademicContext(academics);
      String replyText = '';
      var citations = <String>[];
      var followUps = <String>[];
      String? modelUsed;

      try {
        // Send only the first/recent window of 10 turns plus active workspace options.
        final historyPayload = _messages
            .take(10)
            .map((m) => {'role': m.isUser ? 'user' : 'assistant', 'content': m.text})
            .toList();

        final requestBody = {
          'message': text,
          'history': historyPayload,
          'options': {
            'citations': _includeCitations,
            'writingStyle': _writingStyle,
            'model': _selectedModelId,
            'provider': _selectedProvider,
            if (_userApiKey.isNotEmpty) 'userApiKey': _userApiKey,
            'persona': cfg.persona,
            if (attachedCtx.isNotEmpty) 'attachedContext': attachedCtx,
            if (sentAttachments.isNotEmpty)
              'attachments': sentAttachments.map((a) => a.toApiJson()).toList(),
          },
        };

        // Call the primary copilot endpoint, retrying once on transient gateway/timeout errors
        // (common when the backend is waking up from cold sleep).
        Response<dynamic> res;
        try {
          res = await dio.post<dynamic>(
            ApiEndpoints.copilotChat,
            data: requestBody,
          );
        } on DioException catch (firstErr) {
          final status = firstErr.response?.statusCode ?? 0;
          final isTransient = status == 502 ||
              status == 503 ||
              status == 504 ||
              firstErr.type == DioExceptionType.connectionTimeout ||
              firstErr.type == DioExceptionType.receiveTimeout;
          if (!isTransient) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 1400));
          res = await dio.post<dynamic>(
            ApiEndpoints.copilotChat,
            data: requestBody,
          );
        }

        final data = res.data;
        if (data is Map<String, dynamic>) {
          replyText = (data['content'] ?? data['reply'] ?? data['answer'] ?? '').toString();
          if (data['citations'] is List) {
            citations = (data['citations'] as List<dynamic>).map((e) => e.toString()).toList();
          }
          if (data['suggestedFollowUps'] is List) {
            followUps =
                (data['suggestedFollowUps'] as List<dynamic>).map((e) => e.toString()).toList();
          }
          modelUsed = data['activeModel']?.toString();
        }
      } on DioException catch (e) {
        // Fallback path: if the newer copilot endpoint returns 404/502/503, try legacy `aiChat`.
        final code = e.response?.statusCode ?? 0;
        if (code == 404 || code == 502 || code == 503) {
          try {
            final fallback = await dio.post<dynamic>(
              ApiEndpoints.aiChat,
              data: {
                'model': _selectedModelId == 'auto' ? 'gemini-2.5-flash' : _selectedModelId,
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
          } catch (_) {
            if (code == 404) rethrow;
          }
          if (replyText.trim().isEmpty) rethrow;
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
            citations: citations,
            followUps: followUps,
            activeModel: modelUsed,
          ),
        );
      });
    } catch (err) {
      if (!mounted) return;
      // Offline/cold-boot fallback: answer date queries from the local clock, otherwise
      // surface a clear status message explaining the HTTP/timeout failure.
      final isDateQuery = RegExp(
        r"\b(today'?s date|current date|what date|what day|today is|time now)\b",
        caseSensitive: false,
      ).hasMatch(text);
      String friendlyReply;
      if (isDateQuery) {
        final localNow = DateTime.now();
        const weekdays = [
          'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
        ];
        const months = [
          'January', 'February', 'March', 'April', 'May', 'June',
          'July', 'August', 'September', 'October', 'November', 'December'
        ];
        final wd = weekdays[localNow.weekday - 1];
        final mo = months[localNow.month - 1];
        friendlyReply =
            "Today's date is **$wd, $mo ${localNow.day}, ${localNow.year}** (device clock). *(Render backend was waking up from cold sleep — tap send again if you need live server sync.)*";
      } else {
        var shortReason = 'Temporary server wake-up or timeout';
        if (err is DioException) {
          final code = err.response?.statusCode;
          if (code != null) {
            shortReason = 'Server returned HTTP $code (likely cold-booting on Render)';
          } else if (err.type == DioExceptionType.connectionTimeout ||
              err.type == DioExceptionType.receiveTimeout) {
            shortReason = 'Connection timed out while backend was waking up';
          } else if (err.message != null && err.message!.trim().isNotEmpty) {
            shortReason = err.message!.split('\n').first.trim();
          }
        }
        friendlyReply =
            'Atlas AI is temporarily unreachable ($shortReason). Please retry in a few seconds.';
      }
      setState(() {
        _mood = isDateQuery ? MochiMood.happy : MochiMood.alert;
        _messages.add(
          _CopilotMsg(
            id: 'e-${DateTime.now().millisecondsSinceEpoch}',
            isUser: false,
            text: friendlyReply,
            timestamp: 'Now',
          ),
        );
      });
    } finally {
      // Clear the spinner and smoothly scroll the thread to the new reply after layout.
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

  /// Copies an assistant reply `m` with its preceding prompt and sources as formatted Markdown.
  void _copyMarkdownExport(_CopilotMsg m, int idx) {
    final prevQuestion = idx > 0 ? _messages[idx - 1].text : 'Atlas AI Insight';
    final md = '# $prevQuestion\n\n> Generated by Atlas AI (${m.activeModel ?? _selectedModelId})\n\n${m.text}${m.citations.isNotEmpty ? '\n\n## Sources\n- ${m.citations.join('\n- ')}' : ''}';
    Clipboard.setData(ClipboardData(text: md));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Formatted Markdown (.md) answer copied for saving/sharing'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  /// Opens a quick-reference dialog describing companion gestures and upload shortcuts.
  void _showHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atlas AI Copilot Guide'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('• Tap Atlas to boop and trigger sparkle physics.'),
            SizedBox(height: 6),
            Text('• Drag across Atlas for 3D eye tracking and petting.'),
            SizedBox(height: 6),
            Text('• Tap + to upload photos, videos, or pin live campus telemetry.'),
            SizedBox(height: 6),
            Text('• Tap the top model chip to switch between Northstar Auto, Gemini 2.5, Groq, or BYOK keys.'),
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

  /// Disposes all text editing and scroll controllers when the screen unmounts.
  @override
  void dispose() {
    _inputCtrl.dispose();
    _actSearchCtrl.dispose();
    _threadSearchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Builds the adaptive copilot workspace with desktop sidebar or mobile pill navigation.
  @override
  Widget build(BuildContext context) {
    // Subscribe to companion config, live academic telemetry, user profile, and prompt history.
    final cfg = ref.watch(mochiConfigProvider);
    final cfgNotifier = ref.read(mochiConfigProvider.notifier);
    final academics = ref.watch(academicsServiceProvider);
    final user = ref.watch(authControllerProvider).value;
    final activity = ref.watch(workspaceActivityProvider);
    // Responsive breakpoint: >= 900px shows a 248px left sidebar; < 900px uses top pill tabs.
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;
    final isDark = AppColors.isDark(context);
    final bg = AppColors.bg(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    // Prepare dynamic starter prompts from backend suggestions or local user telemetry.
    final starterSuggestions = _buildDynamicStarterSuggestions(
      academics,
      user?.branch ?? academics.selectedBranch,
      user?.semester ?? academics.selectedSemester,
      user?.skills ?? const [],
    );

    // Look up the human-readable model label shown in the AppBar and status strip.
    final activeModelLabel = _kModelOptions
        .firstWhere(
          (m) => m.id == _selectedModelId && m.provider == _selectedProvider,
          orElse: () => _kModelOptions.first,
        )
        .label;

    // Navigation entries shared between the desktop sidebar and mobile AppBar pill strip.
    final sidebarItems = [
      (sec: AtlasSidebarSection.orchestrator, icon: Icons.auto_awesome, label: 'Orchestrator', badge: null),
      (sec: AtlasSidebarSection.acts, icon: Icons.theater_comedy_outlined, label: '56+ Acts', badge: '${kAtlasAnimations.length}'),
      (sec: AtlasSidebarSection.studio, icon: Icons.palette_outlined, label: 'Atlas Studio', badge: null),
      (sec: AtlasSidebarSection.scheduled, icon: Icons.schedule_rounded, label: 'Scheduled', badge: '${_scheduled.length}'),
      (sec: AtlasSidebarSection.library, icon: Icons.photo_library_outlined, label: 'Library', badge: _library.isEmpty ? null : '${_library.length}'),
      (sec: AtlasSidebarSection.campusMind, icon: Icons.school_outlined, label: 'Campus Mind', badge: null),
      (sec: AtlasSidebarSection.materials, icon: Icons.folder_copy_outlined, label: 'Materials', badge: '${academics.notes.length}'),
      (sec: AtlasSidebarSection.bookmarks, icon: Icons.bookmark_outline_rounded, label: 'Bookmarks', badge: _bookmarks.isEmpty ? null : '${_bookmarks.length}'),
      (sec: AtlasSidebarSection.history, icon: Icons.history_rounded, label: 'History', badge: activity.questions.isEmpty ? null : '${activity.questions.length}'),
    ];

    // Local helper: builds the persistent left sidebar (brand header, tabs, folders, actions).
    Widget buildSidebarList({bool closeDrawer = false}) {
      return Column(
        children: [
          // Brand header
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
                        'Atlas AI',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: textMain),
                      ),
                      Text(
                        'Multimodal Workspace',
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
              children: [
                ...sidebarItems.map((item) {
                  final selected = _section == item.sec;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 3),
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
                }),
                const SizedBox(height: 8),
                // User-created project folders header with inline creation dialog.
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'FOLDERS (${_folders.length})',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: textMuted),
                      ),
                    ),
                    IconButton(
                      iconSize: 16,
                      tooltip: 'New Folder',
                      icon: const Icon(Icons.create_new_folder_outlined),
                      onPressed: () {
                        final folderCtrl = TextEditingController();
                        showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('New Project Folder'),
                            content: TextField(
                              controller: folderCtrl,
                              autofocus: true,
                              decoration: const InputDecoration(hintText: 'e.g. Exam Prep, Thesis'),
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                              FilledButton(
                                onPressed: () {
                                  final name = folderCtrl.text.trim();
                                  if (name.isNotEmpty) {
                                    setState(() {
                                      _folders = [
                                        _CopilotFolder(id: 'f-${DateTime.now().millisecondsSinceEpoch}', name: name),
                                        ..._folders,
                                      ];
                                    });
                                    _saveJsonList(_foldersKey, _folders.map((f) => f.toJson()).toList());
                                  }
                                  Navigator.pop(ctx);
                                },
                                child: const Text('Create'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
                for (final fld in _folders)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.folder_outlined, size: 17),
                    title: Text(fld.name, style: TextStyle(fontSize: 12.5, color: textMain)),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded, size: 15),
                      onPressed: () {
                        setState(() => _folders.removeWhere((x) => x.id == fld.id));
                        _saveJsonList(_foldersKey, _folders.map((f) => f.toJson()).toList());
                      },
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: border),
          // Sidebar footer actions: quick guide modal and start-fresh thread button.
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

    // Local helper: builds the active content pane for the chosen sidebar section.
    Widget buildBody() {
      switch (_section) {
        // Section 1: One-tap scheduled study routines.
        case AtlasSidebarSection.scheduled:
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Scheduled Study Routines (${_scheduled.length})',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textMain)),
              const SizedBox(height: 4),
              Text('One-tap prompts for attendance checks, lecture briefings, and exam sprints.',
                  style: TextStyle(fontSize: 12, color: textMuted)),
              const SizedBox(height: 12),
              ..._scheduled.map((task) => Card(
                    color: card,
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: border),
                    ),
                    child: ListTile(
                      title: Text('${task.title} · ${task.cadence}',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: textMain)),
                      subtitle: Text(task.prompt, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: FilledButton.tonal(
                        onPressed: () => _send(task.prompt),
                        child: const Text('Run'),
                      ),
                    ),
                  )),
            ],
          );

        // Section 2: Persisted media and file attachments library.
        case AtlasSidebarSection.library:
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Media & Files Library (${_library.length})',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textMain)),
              const SizedBox(height: 10),
              if (_library.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    'No photos or videos attached yet. Tap + in Copilot to analyze images or video clips.',
                    style: TextStyle(color: textMuted, fontSize: 12.5),
                  ),
                )
              else
                ..._library.map((item) => Card(
                      color: card,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: border),
                      ),
                      child: ListTile(
                        leading: item.bytes != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(item.bytes!, width: 42, height: 42, fit: BoxFit.cover),
                              )
                            : Icon(
                                item.kind == 'video' ? Icons.videocam_outlined : Icons.insert_drive_file_outlined,
                                color: const Color(0xFFA855F7),
                              ),
                        title: Text(item.name, style: TextStyle(fontWeight: FontWeight.w700, color: textMain)),
                        subtitle: Text('${item.mimeType} · ${(item.size / 1024).round()} KB'),
                        trailing: TextButton(
                          onPressed: () {
                            setState(() => _pendingAttachments.add(item));
                            _send('Analyze "${item.name}" and summarize its key takeaways.');
                          },
                          child: const Text('Ask Atlas'),
                        ),
                      ),
                    )),
            ],
          );

        // Section 3: Searchable gallery of 56+ choreographed companion acts.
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
              // Live companion preview + Surprise Me randomizer button.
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
                      allowWeb3D: cfg.useWeb3D,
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
                // Responsive grid: 4 columns on desktop (>= 900px), 2 columns on mobile.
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

        // Section 4: Companion customization studio (persona, colors, accessories, motion).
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

        // Section 5: Live Campus Mind academic telemetry overview.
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

        // Section 6: Study notes and documents synced from Academics Drive.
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

        // Section 7: Saved Markdown answers bookmarked by the user.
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
                            AtlasMarkdownView(
                              content: b.text,
                              textMain: textMain,
                              textMuted: textMuted,
                              border: border,
                              isDark: isDark,
                            ),
                          ],
                        ),
                      ),
                    )),
            ],
          );

        // Section 8: Searchable history of past user prompts.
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

        // Section 9: Main multimodal AI chat canvas, hero avatar, and prompt composer.
        case AtlasSidebarSection.orchestrator:
          return Stack(
            children: [
              // Ambient Multi-Stop Gradient Aura Radiating from Atlas Across Canvas
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.42),
                        radius: 1.05,
                        colors: [
                          Color(cfg.atlasGlowColor).withValues(alpha: isDark ? 0.22 : 0.20),
                          const Color(0xFF818CF8).withValues(alpha: isDark ? 0.10 : 0.12),
                          const Color(0xFF38BDF8).withValues(alpha: isDark ? 0.05 : 0.07),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                children: [
                  // Compact Non-Overlapping Companion Strip (ONLY shown during active conversation)
                  if (_messages.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      constraints: const BoxConstraints(maxWidth: 740),
                      decoration: BoxDecoration(
                        color: card.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          if (cfg.persona == 'mochi')
                            MochiAvatarWidget(
                              size: 46,
                              mood: _mood,
                              allowWeb3D: cfg.useWeb3D,
                            )
                          else
                            AtlasAvatarWidget(
                              size: 48,
                              mood: _mood,
                              actId: _actId,
                              actTrigger: _actTrigger,
                              showActPill: false,
                              allowWeb3D: cfg.useWeb3D,
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  cfg.persona == 'mochi' ? 'Mochi AI Companion' : 'Atlas AI Companion',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: textMain,
                                  ),
                                ),
                                Text(
                                  _sending ? 'Thinking ($_actStatusLabel)...' : activeModelLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF8B5CF6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.graphic_eq_rounded, size: 14),
                            label: const Text('Talk', style: TextStyle(fontSize: 11)),
                            onPressed: _openVoiceTalkSheet,
                          ),
                        ],
                      ),
                    ),

                  Expanded(
                    child: _messages.isEmpty
                        // Empty state: hero avatar, greeting, and refreshable starter prompt tiles.
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 680),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (cfg.persona == 'mochi')
                                      MochiAvatarWidget(
                                        size: 168,
                                        mood: _mood,
                                        showActPill: false,
                                        allowWeb3D: cfg.useWeb3D,
                                      )
                                    else
                                      AtlasAvatarWidget(
                                        size: 178,
                                        mood: _mood,
                                        actId: _actId,
                                        actTrigger: _actTrigger,
                                        showActPill: false,
                                        allowWeb3D: cfg.useWeb3D,
                                        onActStatusChange: (s) {
                                          if (mounted) {
                                            setState(() => _actStatusLabel = '${s.icon} ${s.name}');
                                          }
                                        },
                                      ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Ask Atlas AI Anything',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                        color: textMain,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'SUGGESTED STARTERS',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.8,
                                              color: textMuted,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          borderRadius: BorderRadius.circular(999),
                                          onTap: _loadingSuggestions
                                              ? null
                                              : () => _fetchServerSuggestions(mode: 'ai'),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: card.withValues(alpha: 0.76),
                                              borderRadius: BorderRadius.circular(999),
                                              border: Border.all(color: border),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (_loadingSuggestions)
                                                  const SizedBox(
                                                    width: 12,
                                                    height: 12,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                                  )
                                                else
                                                  Icon(
                                                    Icons.refresh_rounded,
                                                    size: 13,
                                                    color: textMuted,
                                                  ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'Refresh Prompts',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: textMain,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    LayoutBuilder(
                                      builder: (ctx, box) {
                                        // Use two starter columns when available width is >= 540px.
                                        final twoCols = box.maxWidth >= 540;
                                        final tileWidth = twoCols
                                            ? (box.maxWidth - 10) / 2
                                            : box.maxWidth;
                                        return Wrap(
                                          spacing: 10,
                                          runSpacing: 10,
                                          children: starterSuggestions.map((item) {
                                            return SizedBox(
                                              width: tileWidth,
                                              child: Material(
                                                color: card.withValues(
                                                  alpha: isDark ? 0.72 : 0.84,
                                                ),
                                                borderRadius: BorderRadius.circular(16),
                                                child: InkWell(
                                                  onTap: () => _send(item.text),
                                                  borderRadius: BorderRadius.circular(16),
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 11,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(16),
                                                      border: Border.all(color: border),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Container(
                                                          width: 26,
                                                          height: 26,
                                                          decoration: BoxDecoration(
                                                            color: Color(
                                                              cfg.atlasGlowColor,
                                                            ).withValues(alpha: 0.14),
                                                            shape: BoxShape.circle,
                                                          ),
                                                          child: Center(
                                                            child: Text(
                                                              item.category.characters
                                                                  .take(1)
                                                                  .toString()
                                                                  .toUpperCase(),
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                fontWeight: FontWeight.w800,
                                                                color: Color(
                                                                  cfg.atlasGlowColor,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(width: 10),
                                                        Expanded(
                                                          child: Text(
                                                            item.text,
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              height: 1.3,
                                                              fontWeight: FontWeight.w600,
                                                              color: textMain,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(width: 6),
                                                        Icon(
                                                          Icons
                                                              .arrow_forward_ios_rounded,
                                                          size: 12,
                                                          color: textMuted,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        // Active conversation thread (plus a trailing loading row while `_sending`).
                        : Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 740),
                              child: ListView.builder(
                                controller: _scrollCtrl,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                itemCount: _messages.length + (_sending ? 1 : 0),
                                itemBuilder: (_, idx) {
                                  // Extra final slot displays the live thinking indicator.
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
                                  final isLatest = idx == _messages.length - 1;
                                  // Align student prompts to the right and Atlas replies to the left.
                                  return Align(
                                    alignment:
                                        m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(14),
                                      constraints: const BoxConstraints(maxWidth: 640),
                                      decoration: BoxDecoration(
                                        color: m.isUser ? const Color(0xFF6366F1) : card,
                                        borderRadius: BorderRadius.circular(20),
                                        border: m.isUser ? null : Border.all(color: border),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          // User bubble: optional attachment previews followed by prompt text.
                                          if (m.isUser) ...[
                                            if (m.attachments.isNotEmpty) ...[
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: m.attachments.map((att) {
                                                  if (att.bytes != null) {
                                                    return ClipRRect(
                                                      borderRadius: BorderRadius.circular(10),
                                                      child: Image.memory(
                                                        att.bytes!,
                                                        width: 110,
                                                        height: 82,
                                                        fit: BoxFit.cover,
                                                      ),
                                                    );
                                                  }
                                                  return Chip(
                                                    label: Text(att.name,
                                                        style: const TextStyle(fontSize: 11)),
                                                  );
                                                }).toList(),
                                              ),
                                              const SizedBox(height: 8),
                                            ],
                                            Text(
                                              m.text,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                height: 1.4,
                                                color: Colors.white,
                                              ),
                                            ),
                                          // Assistant bubble: rich Markdown body, source pills, actions, and follow-ups.
                                          ] else ...[
                                            AtlasMarkdownView(
                                              content: m.text,
                                              textMain: textMain,
                                              textMuted: textMuted,
                                              border: border,
                                              isDark: isDark,
                                            ),
                                            if (m.citations.isNotEmpty) ...[
                                              const SizedBox(height: 10),
                                              // Citation pills returned by the backend.
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: m.citations.map((c) {
                                                  return Container(
                                                    padding: const EdgeInsets.symmetric(
                                                        horizontal: 9, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: isDark
                                                          ? const Color(0xFF1E293B)
                                                          : const Color(0xFFF1F5F9),
                                                      borderRadius: BorderRadius.circular(999),
                                                      border: Border.all(color: border),
                                                    ),
                                                    child: Text(
                                                      c,
                                                      style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: textMain),
                                                    ),
                                                  );
                                                }).toList(),
                                              ),
                                            ],
                                            const SizedBox(height: 10),
                                            // Reply action bar: copy plain text, export .md, retry, bookmark, model tag.
                                            Wrap(
                                              spacing: 10,
                                              runSpacing: 4,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                InkWell(
                                                  onTap: () {
                                                    Clipboard.setData(ClipboardData(text: m.text));
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      const SnackBar(content: Text('Answer copied')),
                                                    );
                                                  },
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.copy_rounded,
                                                          size: 14, color: textMuted),
                                                      const SizedBox(width: 4),
                                                      Text('Copy',
                                                          style: TextStyle(
                                                              fontSize: 11, color: textMuted)),
                                                    ],
                                                  ),
                                                ),
                                                InkWell(
                                                  onTap: () => _copyMarkdownExport(m, idx),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.download_rounded,
                                                          size: 14, color: textMuted),
                                                      const SizedBox(width: 4),
                                                      Text('Download .md',
                                                          style: TextStyle(
                                                              fontSize: 11, color: textMuted)),
                                                    ],
                                                  ),
                                                ),
                                                InkWell(
                                                  onTap: () {
                                                    if (idx > 0) _send(_messages[idx - 1].text);
                                                  },
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.refresh_rounded,
                                                          size: 14, color: textMuted),
                                                      const SizedBox(width: 4),
                                                      Text('Retry',
                                                          style: TextStyle(
                                                              fontSize: 11, color: textMuted)),
                                                    ],
                                                  ),
                                                ),
                                                InkWell(
                                                  onTap: () => _toggleBookmark(m),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        isBookmarked
                                                            ? Icons.bookmark_rounded
                                                            : Icons.bookmark_outline_rounded,
                                                        size: 15,
                                                        color: isBookmarked
                                                            ? const Color(0xFFA855F7)
                                                            : textMuted,
                                                      ),
                                                      const SizedBox(width: 3),
                                                      Text(
                                                        isBookmarked ? 'Saved' : 'Save',
                                                        style: TextStyle(
                                                            fontSize: 11, color: textMuted),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                if (m.activeModel != null)
                                                  Text(
                                                    m.activeModel!,
                                                    style: TextStyle(
                                                        fontSize: 10, color: textMuted),
                                                  ),
                                              ],
                                            ),
                                            // Clickable follow-up prompts displayed only on the latest reply.
                                            if (isLatest && m.followUps.isNotEmpty) ...[
                                              const SizedBox(height: 10),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: m.followUps.map((f) {
                                                  return ActionChip(
                                                    label: Text(f,
                                                        style: const TextStyle(fontSize: 11)),
                                                    onPressed: () => _send(f),
                                                  );
                                                }).toList(),
                                              ),
                                            ],
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                  ),
                  // Seamlessly Blended Controls + Capsule Composer
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      10,
                      12,
                      math.max(12, MediaQuery.paddingOf(context).bottom + 6),
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          bg.withValues(alpha: 0.0),
                          bg.withValues(alpha: 0.72),
                          bg,
                        ],
                        stops: const [0.0, 0.25, 0.55],
                      ),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 740),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Staged attachment chips that can be removed before sending.
                            if (_pendingAttachments.isNotEmpty) ...[
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: _pendingAttachments.map((att) {
                                    return Container(
                                      margin: const EdgeInsets.only(right: 8, bottom: 6),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF1E293B)
                                            : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: border),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (att.bytes != null)
                                            ClipRRect(
                                              borderRadius: BorderRadius.circular(6),
                                              child: Image.memory(att.bytes!,
                                                  width: 24, height: 24, fit: BoxFit.cover),
                                            )
                                          else
                                            Icon(
                                              att.kind == 'video'
                                                  ? Icons.videocam_outlined
                                                  : Icons.attach_file_rounded,
                                              size: 16,
                                              color: const Color(0xFFA855F7),
                                            ),
                                          const SizedBox(width: 6),
                                          Text(att.name, style: const TextStyle(fontSize: 11)),
                                          const SizedBox(width: 4),
                                          InkWell(
                                            onTap: () => setState(
                                              () => _pendingAttachments
                                                  .removeWhere((x) => x.id == att.id),
                                            ),
                                            child: const Icon(Icons.close_rounded, size: 14),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                            // Prompt option bar: campus telemetry toggle, citations toggle, and writing style.
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  FilterChip(
                                    label: Text(_attachContext ? 'Context On' : 'Context Off',
                                        style: const TextStyle(fontSize: 11)),
                                    visualDensity: VisualDensity.compact,
                                    selected: _attachContext,
                                    onSelected: (v) => setState(() => _attachContext = v),
                                  ),
                                  const SizedBox(width: 6),
                                  FilterChip(
                                    label: const Text('Cite Sources',
                                        style: TextStyle(fontSize: 11)),
                                    visualDensity: VisualDensity.compact,
                                    selected: _includeCitations,
                                    onSelected: (v) => setState(() => _includeCitations = v),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    height: 32,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: card.withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: border),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: _writingStyle,
                                        isDense: true,
                                        icon: Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 16,
                                          color: textMuted,
                                        ),
                                        items: _writingStyles
                                            .map((s) => DropdownMenuItem(
                                                  value: s.id,
                                                  child: Text(
                                                    s.label,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: textMain,
                                                    ),
                                                  ),
                                                ))
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) setState(() => _writingStyle = v);
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            // Capsule prompt bar: attachment sheet (+), text input, voice dictation, and send.
                            Container(
                              padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
                              decoration: BoxDecoration(
                                color: card.withValues(alpha: 0.96),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: border),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    onPressed: _openAttachSheet,
                                    tooltip: 'Upload Photos, Videos & Context',
                                    visualDensity: VisualDensity.compact,
                                    style: IconButton.styleFrom(
                                      backgroundColor: isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : const Color(0xFFF3E8FF).withValues(alpha: 0.7),
                                    ),
                                    icon: const Icon(Icons.add_rounded, size: 19),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: TextField(
                                      controller: _inputCtrl,
                                      minLines: 1,
                                      maxLines: 3,
                                      textInputAction: TextInputAction.send,
                                      onSubmitted: (_) => _send(),
                                      style: TextStyle(fontSize: 13.5, color: textMain),
                                      decoration: InputDecoration(
                                        hintText: 'Ask Atlas AI anything...',
                                        hintStyle: TextStyle(
                                          fontSize: 13,
                                          color: textMuted,
                                        ),
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 8,
                                        ),
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _openVoiceTalkSheet,
                                    tooltip: 'Voice & Talk Input',
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.mic_none_rounded,
                                      size: 20,
                                      color: textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  FilledButton(
                                    onPressed: _sending ? null : _send,
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(38, 38),
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                    ),
                                    child: const Icon(Icons.send_rounded, size: 17),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
      }
    }

    final titleLabel = sidebarItems.firstWhere((e) => e.sec == _section).label;
    final screenW = MediaQuery.sizeOf(context).width;
    // Narrow viewports (< 600px) condense the AppBar title and model chip into an icon.
    final isCompactBar = screenW < 600;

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
                isCompactBar ? 'Atlas AI' : 'Atlas AI · $titleLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textMain,
                ),
              ),
            ),
          ],
        ),
        // Actions adapt to narrow screens and include a close button when displayed modally.
        actions: [
          if (isCompactBar)
            IconButton(
              tooltip: 'Model: $activeModelLabel',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.tune_rounded, size: 19),
              onPressed: _openModelSelectorSheet,
            )
          else
            TextButton.icon(
              onPressed: _openModelSelectorSheet,
              icon: const Icon(Icons.tune_rounded, size: 15),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  activeModelLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          IconButton(
            tooltip: 'New Thread',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_comment_outlined, size: 19),
            onPressed: () => setState(() {
              _messages.clear();
              _section = AtlasSidebarSection.orchestrator;
            }),
          ),
          IconButton(
            tooltip: 'Guide',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.help_outline_rounded, size: 19),
            onPressed: _showHelpDialog,
          ),
          if (widget.isModal)
            IconButton(
              tooltip: 'Close',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
        ],
        // On mobile/tablet (< 900px), render workspace tabs as scrollable AppBar pills.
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
                                        color: selected ? Colors.white : textMuted,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        item.label,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: selected ? Colors.white : textMain,
                                        ),
                                      ),
                                      if (item.badge != null) ...[
                                        const SizedBox(width: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? Colors.white.withValues(alpha: 0.22)
                                                : const Color(0xFFA855F7)
                                                    .withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(999),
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
                          if (i < sidebarItems.length - 1) const SizedBox(width: 7),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
      ),
      // Responsive shell: 248px fixed sidebar + body on desktop (>= 900px), full-width body on mobile.
      body: isDesktop
          ? Row(
              children: [
                Container(
                  width: 248,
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
