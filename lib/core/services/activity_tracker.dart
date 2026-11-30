import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TrackedQuestionItem {
  const TrackedQuestionItem({
    required this.id,
    required this.question,
    required this.category,
    required this.timestampIso,
  });

  final String id;
  final String question;
  final String category;
  final String timestampIso;

  Map<String, dynamic> toJson() => {
        'id': id,
        'question': question,
        'category': category,
        'timestampIso': timestampIso,
      };

  factory TrackedQuestionItem.fromJson(Map<String, dynamic> json) =>
      TrackedQuestionItem(
        id: (json['id'] as String?) ?? '',
        question: (json['question'] as String?) ?? '',
        category: (json['category'] as String?) ?? 'AI',
        timestampIso: (json['timestampIso'] as String?) ?? '',
      );
}

class WorkspaceActivityState {
  const WorkspaceActivityState({
    this.weeklyBuckets = const {},
    this.questions = const [],
  });

  /// day ("Mon".."Sun") -> category ("AI","Academics","Marketplace","Communication") -> count
  final Map<String, Map<String, int>> weeklyBuckets;
  final List<TrackedQuestionItem> questions;
}

class WorkspaceActivityNotifier extends StateNotifier<WorkspaceActivityState> {
  static const _bucketsKey = 'northstar_mobile_activity_v1';
  static const _questionsKey = 'northstar_mobile_questions_v1';
  static const weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  WorkspaceActivityNotifier() : super(const WorkspaceActivityState()) {
    _hydrate();
  }

  static String todayLabel([DateTime? now]) {
    final dt = now ?? DateTime.now();
    return weekDays[(dt.weekday - 1).clamp(0, 6)];
  }

  static String classifyQuestion(String text) {
    final q = text.toLowerCase();
    if (q.contains('attendance') ||
        q.contains('timetable') ||
        q.contains('lecture') ||
        q.contains('exam') ||
        q.contains('note')) {
      return 'Academics';
    }
    if (q.contains('bounty') ||
        q.contains('freelance') ||
        q.contains('gig') ||
        q.contains('escrow')) {
      return 'Marketplace';
    }
    if (q.contains('channel') ||
        q.contains('chat') ||
        q.contains('voice') ||
        q.contains('call')) {
      return 'Communication';
    }
    return 'AI';
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bRaw = prefs.getString(_bucketsKey);
      final qRaw = prefs.getString(_questionsKey);
      final buckets = <String, Map<String, int>>{};
      if (bRaw != null) {
        final decoded = jsonDecode(bRaw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          final inner = (entry.value as Map<String, dynamic>).map(
            (k, v) => MapEntry(k, (v as num).toInt()),
          );
          buckets[entry.key] = inner;
        }
      }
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

  void recordCategoryEvent(String category, {int weight = 1}) {
    final day = todayLabel();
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
    final deduped = state.questions
        .where((q) => q.question.toLowerCase() != trimmed.toLowerCase())
        .toList();
    final nextQuestions = [item, ...deduped].take(40).toList();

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

final workspaceActivityProvider =
    StateNotifierProvider<WorkspaceActivityNotifier, WorkspaceActivityState>(
  (ref) => WorkspaceActivityNotifier(),
);
