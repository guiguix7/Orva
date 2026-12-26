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
  for (var offset = 0; offset < 14; offset++) {
    final day = DateTime(today.year, today.month, today.day + offset);
    if (!activeWeekdays.contains(day.weekday)) continue;
    if (pauseDay != null && !day.isAfter(pauseDay)) continue;
    final candidate = DateTime(
      day.year,
      day.month,
      day.day,
      safeMinute ~/ 60,
      safeMinute % 60,
    );
    if (offset == 0) {
      if (todayActive) continue;
      if (!candidate.isAfter(now)) continue;
    }
    return candidate;
  }
  return null;
}
