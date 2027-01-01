import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/calendar_layout.dart';
import '../domain/home_overview.dart';
import '../domain/weekly_review.dart';
import 'calendar_repository.dart';
import 'habits_repository.dart';
import 'orva_repository.dart';

/// Read model and local reflection storage for the weekly personal review.
///
/// All objective metrics are derived from existing source records at read
/// time. Only the user's written reflection and dismissed suggestions are
/// stored, so no second activity record is created.
extension WeeklyReviewRepository on OrvaRepository {
  Future<WeeklyReviewReport> loadWeeklyReviewReport({
    DateTime? weekStart,
    DateTime? now,
  }) async {
    final today = _dateOnly(now ?? DateTime.now());
    final start = _dateOnly(weekStart ?? weekStartFor(today));
    final currentCutoff = start.isAfter(today)
        ? _dateOnly(start)
        : (today.isBefore(weekEndFor(start)) ? today : weekEndFor(start));
    final current = await _loadWeekFacts(start, currentCutoff, today);
    final previousStart = DateTime(start.year, start.month, start.day - 7);
    final previousEnd = DateTime(start.year, start.month, start.day - 1);
    final previous = await _loadWeekFacts(
      previousStart,
      previousEnd,
      previousEnd,
    );
    final trendStarts = [
      DateTime(start.year, start.month, start.day - 14),
      previousStart,
      start,
    ];
    final trendCuts = [
      DateTime(start.year, start.month, start.day - 8),
      previousEnd,
      currentCutoff,
    ];
    final trends = await _loadHabitTrends(trendStarts, trendCuts);
    return buildWeeklyReviewReport(
      current: current,
      previous: previous,
      isCurrentWeek: _sameDate(start, weekStartFor(today)),
      habitTrends: trends,
    );
  }

  Future<WeekFacts> _loadWeekFacts(
    DateTime start,
    DateTime cutoff,
    DateTime today,
  ) async {
    final end = weekEndFor(start);
    final startKey = weeklyDateKey(start);
    final cutoffKey = weeklyDateKey(cutoff);
    if (cutoff.isBefore(start)) {
      return WeekFacts(
        weekStart: startKey,
        weekEnd: weeklyDateKey(end),
        plannedMinutes: 0,
        executedMinutes: 0,
        habitEligibleDays: 0,
        habitCompletedDays: 0,
        studySessions: 0,
        studyMinutes: 0,
        missionCompleted: 0,
        missionDue: 0,
        missionDueCompleted: 0,
        checklistCompleted: 0,
        checklistTotal: 0,
        activeDays: 0,
        goalsCompleted: 0,
        executedByCategory: const {},
        routineOverlapMinutes: 0,
      );
    }

    // Planned minutes come from the calendar projection per local day, so
    // recurrence, exceptions and overlaps are handled by the same code as the
    // calendar and Home. Real execution minutes follow the Home weekly rule:
    // executions not linked to study/hobby plus real study and hobby sessions.
    var plannedMinutes = 0;
    for (
      var day = start;
      !day.isAfter(cutoff);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final entries = await loadCalendarEntries(day);
      plannedMinutes += plannedEntriesMinutes(entries);
    }

    final executionRows = await rows(
      '''SELECT reference_date, category, SUM(duration_minutes) AS minutes
         FROM executions
         WHERE reference_date >= ? AND reference_date <= ?
           AND reference_type NOT IN ('study','hobby')
         GROUP BY reference_date, category''',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    );
    var executedMinutes = 0;
    final byCategory = <String, int>{};
    for (final row in executionRows) {
      final minutes = (row['minutes'] as num?)?.toInt() ?? 0;
      executedMinutes += minutes;
      final category = (row['category'] as String? ?? '').trim();
      final key = category.isEmpty ? 'Sem categoria' : category;
      byCategory[key] = (byCategory[key] ?? 0) + minutes;
    }

    final studyRows = await rows(
      '''SELECT COUNT(*) AS sessions, COALESCE(SUM(duration_minutes),0) AS minutes
         FROM study_sessions
         WHERE session_date >= ? AND session_date <= ?''',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    );
    final studySessions = (studyRows.first['sessions'] as num?)?.toInt() ?? 0;
    final studyMinutes = (studyRows.first['minutes'] as num?)?.toInt() ?? 0;
    if (studyMinutes > 0) {
      executedMinutes += studyMinutes;
      byCategory['Estudos'] = (byCategory['Estudos'] ?? 0) + studyMinutes;
    }

    final hobbyRows = await rows(
      '''SELECT COALESCE(SUM(duration_minutes),0) AS minutes
         FROM hobby_sessions
         WHERE session_date >= ? AND session_date <= ?''',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    );
    final hobbyMinutes = (hobbyRows.first['minutes'] as num?)?.toInt() ?? 0;
    if (hobbyMinutes > 0) {
      executedMinutes += hobbyMinutes;
      byCategory['Hobbies'] = (byCategory['Hobbies'] ?? 0) + hobbyMinutes;
    }

    final habits = await getHabits();
    final habitLogs = await rows(
      '''SELECT habit_id, log_date, quantity FROM habit_logs
         WHERE log_date >= ? AND log_date <= ?''',
      [
        Variable.withString(weeklyDateKey(trendStartsFor(start).first)),
        Variable.withString(cutoffKey),
      ],
    );
    final logsByHabit = <String, Map<String, double>>{};
    for (final row in habitLogs) {
      final habitId = row['habit_id'] as String?;
      final date = row['log_date'] as String?;
      if (habitId == null || date == null) continue;
      final quantity = (row['quantity'] as num?)?.toDouble() ?? 0;
      logsByHabit.putIfAbsent(habitId, () => <String, double>{})[date] =
          quantity;
    }
    final habitTotals = _habitWeekTotals(
      habits: habits,
      logsByHabit: logsByHabit,
      weekStart: start,
      cutoff: cutoff,
    );
    var habitEligibleDays = 0;
    var habitCompletedDays = 0;
    for (final totals in habitTotals.values) {
      habitEligibleDays += totals.$1;
      habitCompletedDays += totals.$2;
    }

    final missionCompletedRows = await rows(
      '''SELECT COUNT(*) AS total FROM mission_occurrences
         WHERE status = 'completed' AND completed_date >= ? AND completed_date <= ?''',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    );
    final missionDueRows = await rows(
      '''SELECT COUNT(*) AS total,
                COALESCE(SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END),0) AS done
         FROM mission_occurrences
         WHERE period_end >= ? AND period_end <= ?''',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    );

    final checklistRows = await rows(
      '''SELECT COUNT(*) AS total, COALESCE(SUM(oi.completed),0) AS done
         FROM checklist_occurrence_items oi
         JOIN checklist_occurrences o ON o.id = oi.occurrence_id
         WHERE o.reference_date >= ? AND o.reference_date <= ?''',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    );

    final dayKeys = <String>{};
    for (final row in await rows(
      'SELECT DISTINCT reference_date AS key FROM executions WHERE reference_date >= ? AND reference_date <= ?',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    )) {
      final key = row['key'] as String?;
      if (key != null) dayKeys.add(key);
    }
    for (final row in await rows(
      'SELECT DISTINCT session_date AS key FROM study_sessions WHERE session_date >= ? AND session_date <= ?',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    )) {
      final key = row['key'] as String?;
      if (key != null) dayKeys.add(key);
    }
    for (final row in await rows(
      'SELECT DISTINCT session_date AS key FROM hobby_sessions WHERE session_date >= ? AND session_date <= ?',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    )) {
      final key = row['key'] as String?;
      if (key != null) dayKeys.add(key);
    }
    for (final row in await rows(
      'SELECT DISTINCT log_date AS key FROM habit_logs WHERE log_date >= ? AND log_date <= ? AND quantity > 0',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    )) {
      final key = row['key'] as String?;
      if (key != null) dayKeys.add(key);
    }
    for (final row in await rows(
      '''SELECT DISTINCT o.reference_date AS key
         FROM checklist_occurrence_items oi
         JOIN checklist_occurrences o ON o.id = oi.occurrence_id
         WHERE oi.completed = 1 AND o.reference_date >= ? AND o.reference_date <= ?''',
      [Variable.withString(startKey), Variable.withString(cutoffKey)],
    )) {
      final key = row['key'] as String?;
      if (key != null) dayKeys.add(key);
    }

    final nextDay = DateTime(cutoff.year, cutoff.month, cutoff.day + 1);
    final goalsRows = await rows(
      '''SELECT COUNT(*) AS total FROM goals
         WHERE status = 'completed' AND updated_at >= ? AND updated_at < ?''',
      [
        Variable.withString('${startKey}T00:00:00'),
        Variable.withString('${weeklyDateKey(nextDay)}T00:00:00'),
      ],
    );

    final weeklyBlocks = await rows(
      "SELECT weekday, start_minute, end_minute FROM routine_blocks WHERE block_kind='weekday' AND weekday IS NOT NULL",
    );
    final intervalsByDay = <int, List<(int, int)>>{};
    for (final row in weeklyBlocks) {
      final day = (row['weekday'] as num?)?.toInt();
      final begin = (row['start_minute'] as num?)?.toInt();
      final finish = (row['end_minute'] as num?)?.toInt();
      if (day == null || begin == null || finish == null) continue;
      intervalsByDay.putIfAbsent(day, () => <(int, int)>[]).add((
        begin,
        finish,
      ));
    }
    var overlap = 0;
    for (final intervals in intervalsByDay.values) {
      overlap += overlapExcessMinutes(intervals);
    }

    return WeekFacts(
      weekStart: startKey,
      weekEnd: weeklyDateKey(end),
      plannedMinutes: plannedMinutes,
      executedMinutes: executedMinutes,
      habitEligibleDays: habitEligibleDays,
      habitCompletedDays: habitCompletedDays,
      studySessions: studySessions,
      studyMinutes: studyMinutes,
      missionCompleted:
          (missionCompletedRows.first['total'] as num?)?.toInt() ?? 0,
      missionDue: (missionDueRows.first['total'] as num?)?.toInt() ?? 0,
      missionDueCompleted: (missionDueRows.first['done'] as num?)?.toInt() ?? 0,
      checklistCompleted: (checklistRows.first['done'] as num?)?.toInt() ?? 0,
      checklistTotal: (checklistRows.first['total'] as num?)?.toInt() ?? 0,
      activeDays: dayKeys.length,
      goalsCompleted: (goalsRows.first['total'] as num?)?.toInt() ?? 0,
      executedByCategory: Map.unmodifiable(byCategory),
      routineOverlapMinutes: overlap,
    );
  }

  Future<List<HabitTrend>> _loadHabitTrends(
    List<DateTime> starts,
    List<DateTime> cuts,
  ) async {
    final habits = await getHabits();
    if (habits.isEmpty) return const [];
    final logsByHabit = <String, Map<String, double>>{};
    for (final habit in habits) {
      final habitId = habit['id'] as String;
      final logs = await getHabitLogs(habitId);
      logsByHabit[habitId] = {
        for (final row in logs)
          row['log_date'] as String: (row['quantity'] as num?)?.toDouble() ?? 0,
      };
    }
    final weekTotals = <Map<String, (int, int)>>[];
    for (var index = 0; index < starts.length; index++) {
      weekTotals.add(
        _habitWeekTotals(
          habits: habits,
          logsByHabit: logsByHabit,
          weekStart: starts[index],
          cutoff: cuts[index],
        ),
      );
    }
    final trends = <HabitTrend>[];
    for (final habit in habits) {
      final id = habit['id'] as String;
      final consistencies = <double?>[];
      final eligible = <int>[];
      for (final totals in weekTotals) {
        final week = totals[id];
        final eligibleDays = week?.$1 ?? 0;
        final completedDays = week?.$2 ?? 0;
        consistencies.add(
          eligibleDays == 0 ? null : completedDays / eligibleDays,
        );
        eligible.add(eligibleDays);
      }
      if (eligible.every((days) => days == 0)) continue;
      trends.add(
        HabitTrend(
          habitId: id,
          name: habit['name'] as String? ?? '',
          consistencies: List.unmodifiable(consistencies),
          eligibleDays: List.unmodifiable(eligible),
        ),
      );
    }
    return trends;
  }

  /// Eligible and completed habit-days per habit for one week, clamped to the
  /// habit creation date so a habit never counts before it existed.
  Map<String, (int, int)> _habitWeekTotals({
    required List<Map<String, Object?>> habits,
    required Map<String, Map<String, double>> logsByHabit,
    required DateTime weekStart,
    required DateTime cutoff,
  }) {
    final totals = <String, (int, int)>{};
    for (final habit in habits) {
      final id = habit['id'] as String;
      final created = DateTime.tryParse(
        (habit['created_at'] as String? ?? '').trim().length >= 10
            ? (habit['created_at'] as String).trim().substring(0, 10)
            : '',
      );
      final start = created != null && created.isAfter(weekStart)
          ? created
          : weekStart;
      if (start.isAfter(cutoff)) {
        totals[id] = (0, 0);
        continue;
      }
      final report = buildHabitReport(
        habits: [_habitRecord(habit)],
        logsByHabit: logsByHabit,
        windowStart: start,
        today: cutoff,
      );
      totals[id] = (report.eligibleDays, report.loggedDays);
    }
    return totals;
  }

  HabitRecord _habitRecord(Map<String, Object?> row) {
    final days = <int>{};
    try {
      final decoded = jsonDecode(row['active_days_json'] as String? ?? '[]');
      if (decoded is List) {
        days.addAll(
          decoded
              .whereType<num>()
              .map((value) => value.toInt())
              .where((value) => value >= 1 && value <= 7),
        );
      }
    } catch (_) {
      // A malformed weekday list means "every day", matching habit scheduling.
    }
    return HabitRecord(
      id: row['id'] as String,
      name: row['name'] as String? ?? '',
      unit: row['unit'] as String? ?? 'vezes',
      target: (row['target_value'] as num?)?.toDouble(),
      activeWeekdays: days,
    );
  }

  Future<Map<String, Object?>?> getWeeklyReviewReflection(
    DateTime weekStart,
  ) async {
    final result = await rows(
      'SELECT * FROM weekly_reviews WHERE week_start = ?',
      [Variable.withString(weeklyDateKey(weekStartFor(weekStart)))],
    );
    return result.isEmpty ? null : result.first;
  }

  Future<void> saveWeeklyReviewReflection({
    required DateTime weekStart,
    required String wentWell,
    required String blocker,
    required String toImprove,
  }) async {
    final key = weeklyDateKey(weekStartFor(weekStart));
    final now = timestamp();
    final existing = await rows(
      'SELECT week_start FROM weekly_reviews WHERE week_start = ?',
      [Variable.withString(key)],
    );
    if (existing.isEmpty) {
      await execute(
        '''INSERT INTO weekly_reviews(
          week_start, went_well, blocker, to_improve, created_at, updated_at
        ) VALUES(?,?,?,?,?,?)''',
        [key, wentWell.trim(), blocker.trim(), toImprove.trim(), now, now],
      );
    } else {
      await execute(
        '''UPDATE weekly_reviews
           SET went_well=?, blocker=?, to_improve=?, updated_at=?
           WHERE week_start=?''',
        [wentWell.trim(), blocker.trim(), toImprove.trim(), now, key],
      );
    }
  }

  Future<void> deleteWeeklyReviewReflection(DateTime weekStart) => execute(
    'DELETE FROM weekly_reviews WHERE week_start = ?',
    [weeklyDateKey(weekStartFor(weekStart))],
  );

  Future<Set<String>> getDismissedWeeklySuggestions(DateTime weekStart) async {
    final key =
        'weekly_review_dismissed_${weeklyDateKey(weekStartFor(weekStart))}';
    final value = await getSetting(key);
    if (value == null || value.trim().isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(value);
      if (decoded is List) return decoded.whereType<String>().toSet();
    } catch (_) {
      // A corrupted preference must not block the review screen.
    }
    return <String>{};
  }

  Future<void> dismissWeeklySuggestion(
    DateTime weekStart,
    String suggestionId,
  ) async {
    final key =
        'weekly_review_dismissed_${weeklyDateKey(weekStartFor(weekStart))}';
    final current = await getDismissedWeeklySuggestions(weekStart)
      ..add(suggestionId);
    await setSetting(key, jsonEncode(current.toList()..sort()));
  }
}

List<DateTime> trendStartsFor(DateTime weekStart) => [
  DateTime(weekStart.year, weekStart.month, weekStart.day - 14),
  DateTime(weekStart.year, weekStart.month, weekStart.day - 7),
  _dateOnly(weekStart),
];

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

bool _sameDate(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Planned minutes from calendar entries without double counting overlaps.
int plannedEntriesMinutes(Iterable<CalendarEntry> entries) =>
    plannedMinutes(entries);
