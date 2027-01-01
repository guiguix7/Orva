/// Pure habit progress calculations for Habits 2.0.
///
/// History is derived from real `habit_logs`. Unscheduled days are never
/// treated as failures, and future days are not shown as missed.
library;

enum HabitDayStatus { completed, notCompleted, notScheduled, future }

final class HabitMonthHistory {
  const HabitMonthHistory({
    required this.month,
    required this.days,
    required this.completed,
    required this.eligible,
  });

  final DateTime month;
  final List<HabitDayStatus> days;
  final int completed;
  final int eligible;
}

/// Status for each day of [month] for one habit.
///
/// A scheduled day in the past without a target-reaching log is
/// `notCompleted` (not a failure label, just missing completion). Days after
/// [today] and days before the habit start date are excluded from eligibility.
HabitMonthHistory buildHabitMonthHistory({
  required Set<int> activeWeekdays,
  required DateTime? startDate,
  required bool paused,
  required DateTime month,
  required DateTime today,
  required Map<String, double> logsByDate,
  double? target,
}) {
  final first = DateTime(month.year, month.month, 1);
  final last = DateTime(month.year, month.month + 1, 0);
  final todayDate = DateTime(today.year, today.month, today.day);
  final startDay = startDate == null
      ? null
      : DateTime(startDate.year, startDate.month, startDate.day);
  final days = <HabitDayStatus>[];
  var completed = 0;
  var eligible = 0;
  for (
    var day = first;
    !day.isAfter(last);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    final scheduled =
        activeWeekdays.isEmpty || activeWeekdays.contains(day.weekday);
    final beforeStart = startDay != null && day.isBefore(startDay);
    final isFuture = day.isAfter(todayDate);
    if (!scheduled || beforeStart) {
      days.add(HabitDayStatus.notScheduled);
      continue;
    }
    if (isFuture) {
      days.add(HabitDayStatus.future);
      continue;
    }
    eligible++;
    final quantity = logsByDate[_key(day)] ?? 0;
    final done = target != null && target > 0
        ? quantity >= target
        : quantity > 0;
    if (done) {
      completed++;
      days.add(HabitDayStatus.completed);
    } else {
      days.add(HabitDayStatus.notCompleted);
    }
  }
  return HabitMonthHistory(
    month: first,
    days: List.unmodifiable(days),
    completed: completed,
    eligible: eligible,
  );
}

/// Count of target-reaching days inside the Monday-first week of [date].
int habitWeeklyCompleted({
  required DateTime date,
  required Set<int> activeWeekdays,
  required DateTime? startDate,
  required Map<String, double> logsByDate,
  double? target,
}) {
  final day = DateTime(date.year, date.month, date.day);
  final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
  var completed = 0;
  for (var offset = 0; offset < 7; offset++) {
    final current = DateTime(monday.year, monday.month, monday.day + offset);
    if (activeWeekdays.isNotEmpty &&
        !activeWeekdays.contains(current.weekday)) {
      continue;
    }
    if (startDate != null) {
      final start = DateTime(startDate.year, startDate.month, startDate.day);
      if (current.isBefore(start)) continue;
    }
    if (current.isAfter(day)) continue;
    final quantity = logsByDate[_key(current)] ?? 0;
    final done = target != null && target > 0
        ? quantity >= target
        : quantity > 0;
    if (done) completed++;
  }
  return completed;
}

String _key(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
