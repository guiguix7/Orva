/// Pure helpers that fit a daily hobby block into free routine time.
///
/// The persisted source of truth for planned time remains `routine_blocks`.
/// This module only calculates candidate intervals and never writes records.
library;

/// Half-open minute range inside a local day (0..1440).
final class MinuteRange {
  const MinuteRange(this.start, this.end);

  final int start;
  final int end;

  int get minutes => end - start;
}

/// First free interval of [durationMinutes] inside
/// [windowStart, windowEnd] that does not overlap any range in [busy].
///
/// Candidates step by [step] minutes from [windowStart]. Returns null when no
/// free interval fits. Overlapping or touching busy ranges are merged first,
/// so a slot never collides with an existing block.
int? findHobbySlot({
  required List<MinuteRange> busy,
  required int durationMinutes,
  int windowStart = 8 * 60,
  int windowEnd = 22 * 60,
  int step = 15,
}) {
  if (durationMinutes <= 0 || durationMinutes > 1440) return null;
  if (windowStart < 0) windowStart = 0;
  if (windowEnd > 1440) windowEnd = 1440;
  if (windowEnd - windowStart < durationMinutes) return null;
  final safeStep = step <= 0 ? 15 : step;
  final merged = busy.where((range) => range.end > range.start).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  final ranges = <MinuteRange>[];
  for (final range in merged) {
    if (ranges.isNotEmpty && range.start <= ranges.last.end) {
      final last = ranges.removeLast();
      ranges.add(
        MinuteRange(last.start, range.end > last.end ? range.end : last.end),
      );
    } else {
      ranges.add(range);
    }
  }

  var candidate = windowStart;
  while (candidate + durationMinutes <= windowEnd) {
    final end = candidate + durationMinutes;
    int? conflictEnd;
    for (final range in ranges) {
      if (range.end <= candidate) continue;
      if (range.start >= end) break;
      conflictEnd = range.end;
      break;
    }
    if (conflictEnd == null) return candidate;
    final next = ((conflictEnd + safeStep - 1) ~/ safeStep) * safeStep;
    if (next <= candidate) return null;
    candidate = next;
  }
  return null;
}

/// Finds a start that is free on every weekday. Falls back to [windowStart]
/// 0..1440 when [preferDaytime] finds nothing.
int? findDailyHobbySlot({
  required List<MinuteRange> busyEveryDay,
  required int durationMinutes,
}) {
  return findHobbySlot(busy: busyEveryDay, durationMinutes: durationMinutes) ??
      findHobbySlot(
        busy: busyEveryDay,
        durationMinutes: durationMinutes,
        windowStart: 0,
        windowEnd: 1440,
      );
}
