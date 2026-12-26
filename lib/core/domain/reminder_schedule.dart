/// Pure reminder scheduling policy. It only picks the next eligible local day
/// and time; native code owns the alarm. Reminders are opt-in and skip rest,
/// paused and already-active days.
DateTime? nextReminderDateTime({
  required DateTime now,
  required int minute,
  required Set<int> activeWeekdays,
  required DateTime? pausedUntil,
  required bool todayActive,
}) {
  final safeMinute = minute.clamp(0, 1439);
  final today = DateTime(now.year, now.month, now.day);
  final pauseDay = pausedUntil == null
      ? null
      : DateTime(pausedUntil.year, pausedUntil.month, pausedUntil.day);
  // A long pause must not exhaust the search window: start on the first day
  // after the pause instead of always searching from today.
  final firstDay = pauseDay != null && pauseDay.isAfter(today)
      ? DateTime(pauseDay.year, pauseDay.month, pauseDay.day + 1)
      : today;
  for (var offset = 0; offset < 14; offset++) {
    final day = DateTime(firstDay.year, firstDay.month, firstDay.day + offset);
    if (!activeWeekdays.contains(day.weekday)) continue;
    final candidate = DateTime(
      day.year,
      day.month,
      day.day,
      safeMinute ~/ 60,
      safeMinute % 60,
    );
    if (day.isAtSameMomentAs(today)) {
      if (todayActive) continue;
      if (!candidate.isAfter(now)) continue;
    }
    return candidate;
  }
  return null;
}
