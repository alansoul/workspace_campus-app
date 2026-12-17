// ============================================================================
// activity_tracker.dart
// Purpose: Tracks local weekly workspace activity counts by category and a
//          recent history of user questions, persisted via SharedPreferences.
// Role in app: Managed through `workspaceActivityProvider` (Riverpod
//              `StateNotifierProvider`) for local analytics and prompt history.
// ============================================================================

import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Immutable record of a user-submitted question and its inferred category.
class TrackedQuestionItem {
  /// Creates a tracked question entry with its unique `id`, text, `category`, and ISO timestamp.
  const TrackedQuestionItem({
    required this.id,
    required this.question,
    required this.category,
    required this.timestampIso,
  });

  /// Unique string ID (microsecond epoch timestamp at creation).
  final String id;

  /// Trimmed question text entered by the user.
  final String question;

  /// Auto-classified category (`AI`, `Academics`, `Marketplace`, or `Communication`).
  final String category;

  /// ISO-8601 UTC/local creation timestamp string.
  final String timestampIso;

  /// Serializes this entry into a JSON-compatible map for local persistence.
  Map<String, dynamic> toJson() => {
        'id': id,
        'question': question,
        'category': category,
        'timestampIso': timestampIso,
      };

  /// Reconstructs a `TrackedQuestionItem` from persisted JSON, defaulting missing strings safely.
  factory TrackedQuestionItem.fromJson(Map<String, dynamic> json) =>
      TrackedQuestionItem(
        id: (json['id'] as String?) ?? '',
        question: (json['question'] as String?) ?? '',
        category: (json['category'] as String?) ?? 'AI',
        timestampIso: (json['timestampIso'] as String?) ?? '',
      );
}

/// Immutable Riverpod state holding weekly activity counts and recent questions.
class WorkspaceActivityState {
  /// Creates an activity state defaulting to empty buckets and question history.
  const WorkspaceActivityState({
    this.weeklyBuckets = const {},
    this.questions = const [],
  });

  /// day ("Mon".."Sun") -> category ("AI","Academics","Marketplace","Communication") -> count
  final Map<String, Map<String, int>> weeklyBuckets;

  /// Most recent unique questions ordered newest-first (capped at 40).
  final List<TrackedQuestionItem> questions;
}

/// Riverpod `StateNotifier` managing activity hydration, classification, and local persistence.
class WorkspaceActivityNotifier extends StateNotifier<WorkspaceActivityState> {
  static const _bucketsKey = 'northstar_mobile_activity_v1';
  static const _questionsKey = 'northstar_mobile_questions_v1';

  /// Ordered weekday labels matching `DateTime.weekday` (`1` = Mon .. `7` = Sun).
  static const weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// Initializes empty state and asynchronously loads cached activity from disk.
  WorkspaceActivityNotifier() : super(const WorkspaceActivityState()) {
    _hydrate();
  }

  /// Returns the short weekday key (`Mon`..`Sun`) for `now` (or the current clock time).
  static String todayLabel([DateTime? now]) {
    final dt = now ?? DateTime.now();
    // Subtract 1 because `DateTime.weekday` is 1-based (Monday=1..Sunday=7).
    return weekDays[(dt.weekday - 1).clamp(0, 6)];
  }

  /// Infers an activity category from keywords inside `text`, defaulting to `'AI'`.
  static String classifyQuestion(String text) {
    final q = text.toLowerCase();
    // Match academic workflow keywords first.
    if (q.contains('attendance') ||
        q.contains('timetable') ||
        q.contains('lecture') ||
        q.contains('exam') ||
        q.contains('note')) {
      return 'Academics';
    }
    // Match freelance / marketplace keywords.
    if (q.contains('bounty') ||
        q.contains('freelance') ||
        q.contains('gig') ||
        q.contains('escrow')) {
      return 'Marketplace';
    }
    // Match real-time chat / calling keywords.
    if (q.contains('channel') ||
        q.contains('chat') ||
        q.contains('voice') ||
        q.contains('call')) {
      return 'Communication';
    }
    return 'AI';
  }

  /// Loads previously stored buckets and questions from `SharedPreferences`.
  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bRaw = prefs.getString(_bucketsKey);
      final qRaw = prefs.getString(_questionsKey);
      final buckets = <String, Map<String, int>>{};
      // Decode nested weekday -> category -> integer count maps.
      if (bRaw != null) {
        final decoded = jsonDecode(bRaw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          final inner = (entry.value as Map<String, dynamic>).map(
            (k, v) => MapEntry(k, (v as num).toInt()),
          );
          buckets[entry.key] = inner;
        }
      }
      // Decode saved recent question history list.
      final questions = <TrackedQuestionItem>[];
      if (qRaw != null) {
        final list = jsonDecode(qRaw) as List<dynamic>;
        for (final item in list) {
          questions.add(
            TrackedQuestionItem.fromJson(item as Map<String, dynamic>),
          );
        }
      }
      state = WorkspaceActivityState(weeklyBuckets: buckets, questions: questions);
    } catch (_) {
      // Ignore in test harness
    }
  }

  /// Persists the current `weeklyBuckets` and `questions` snapshot to `SharedPreferences`.
  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_bucketsKey, jsonEncode(state.weeklyBuckets));
      await prefs.setString(
        _questionsKey,
        jsonEncode(state.questions.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      // Ignore
    }
  }

  /// Increments today's activity counter for `category` by `weight` and saves asynchronously.
  void recordCategoryEvent(String category, {int weight = 1}) {
    final day = todayLabel();
    // Deep-copy inner maps so Riverpod sees a new immutable state object.
    final nextBuckets = <String, Map<String, int>>{
      for (final e in state.weeklyBuckets.entries)
        e.key: Map<String, int>.from(e.value),
    };
    final dayMap = nextBuckets.putIfAbsent(day, () => <String, int>{});
    dayMap[category] = (dayMap[category] ?? 0) + weight;

    state = WorkspaceActivityState(
      weeklyBuckets: nextBuckets,
      questions: state.questions,
    );
    _save();
  }

  /// Records a non-empty `question`, deduplicates history (max 40), bumps today's
  /// inferred category count, and saves asynchronously.
  void recordQuestion(String question) {
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;
    final category = classifyQuestion(trimmed);
    final item = TrackedQuestionItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      question: trimmed,
      category: category,
      timestampIso: DateTime.now().toIso8601String(),
    );
    // Remove older case-insensitive duplicates so the latest phrasing moves to the top.
    final deduped = state.questions
        .where((q) => q.question.toLowerCase() != trimmed.toLowerCase())
        .toList();
    // Cap stored question history at 40 entries to keep SharedPreferences lightweight.
    final nextQuestions = [item, ...deduped].take(40).toList();

    // Deep-copy weekly buckets and increment today's bucket for the classified category.
    final day = todayLabel();
    final nextBuckets = <String, Map<String, int>>{
      for (final e in state.weeklyBuckets.entries)
        e.key: Map<String, int>.from(e.value),
    };
    final dayMap = nextBuckets.putIfAbsent(day, () => <String, int>{});
    dayMap[category] = (dayMap[category] ?? 0) + 1;

    state = WorkspaceActivityState(
      weeklyBuckets: nextBuckets,
      questions: nextQuestions,
    );
    _save();
  }
}

/// Global Riverpod provider exposing `WorkspaceActivityNotifier` and its `WorkspaceActivityState`.
final workspaceActivityProvider =
    StateNotifierProvider<WorkspaceActivityNotifier, WorkspaceActivityState>(
  (ref) => WorkspaceActivityNotifier(),
);
