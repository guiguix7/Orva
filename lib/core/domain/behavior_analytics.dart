/// Pure analytics for the private Comportamentos module.
///
/// Baseline and target frequencies are interpreted per week. Progress is based
/// on real occurrence frequency, not only on consecutive days without an
/// occurrence. Nothing here awards or removes XP or Chama.
library;

final class BehaviorAnalytics {
  const BehaviorAnalytics({
    required this.totalOccurrences,
    required this.last7Occurrences,
    required this.last30Occurrences,
    required this.longestIntervalDays,
    required this.topTriggers,
    required this.weekdayCounts,
    required this.topWeekday,
    required this.topHour,
    required this.urgeCount,
    required this.actedUrgeCount,
    required this.averageUrgeIntensity,
    required this.baselineFrequency,
    required this.targetFrequency,
  });

  final int totalOccurrences;
  final int last7Occurrences;
  final int last30Occurrences;

  /// Longest gap in days between two recorded occurrences, or null when fewer
  /// than two occurrences exist.
  final int? longestIntervalDays;
  final List<MapEntry<String, int>> topTriggers;
  final Map<int, int> weekdayCounts;
  final int? topWeekday;
  final int? topHour;
  final int urgeCount;
  final int actedUrgeCount;
  final double? averageUrgeIntensity;
  final double? baselineFrequency;
  final double? targetFrequency;

  /// Weekly-equivalent change from the initial baseline over the last 30 days.
  /// Negative means fewer occurrences than the baseline.
  double? get weeklyChangeFromBaseline {
    final baseline = baselineFrequency;
    if (baseline == null) return null;
    return last30Occurrences / 30 * 7 - baseline;
  }

  bool get meetsTarget {
    final target = targetFrequency;
    if (target == null || target < 0) return false;
    return last7Occurrences <= target;
  }
}

BehaviorAnalytics buildBehaviorAnalytics({
  required List<Map<String, Object?>> occurrences,
  required List<Map<String, Object?>> urges,
  required DateTime now,
  double? baselineFrequency,
  double? targetFrequency,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final dates = <DateTime>[];
  final triggers = <String, int>{};
  final weekdayCounts = <int, int>{};
  final hourCounts = <int, int>{};
  var last7 = 0;
  var last30 = 0;
  for (final row in occurrences) {
    final parsed = DateTime.tryParse((row['occurred_at'] as String?) ?? '')
        ?.toLocal();
    if (parsed == null) continue;
    final day = DateTime(parsed.year, parsed.month, parsed.day);
    dates.add(day);
    final diff = today.difference(day).inDays;
    if (diff >= 0 && diff <= 6) last7++;
    if (diff >= 0 && diff <= 29) last30++;
    weekdayCounts[day.weekday] = (weekdayCounts[day.weekday] ?? 0) + 1;
    hourCounts[parsed.hour] = (hourCounts[parsed.hour] ?? 0) + 1;
    final trigger = (row['trigger_text'] as String? ?? '').trim();
    if (trigger.isNotEmpty) {
      triggers[trigger] = (triggers[trigger] ?? 0) + 1;
    }
  }
  dates.sort();
  int? longest;
  for (var index = 1; index < dates.length; index++) {
    final gap = dates[index].difference(dates[index - 1]).inDays;
    if (longest == null || gap > longest) longest = gap;
  }
  final triggerList = triggers.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  int? topKey(Map<int, int> counts) {
    if (counts.isEmpty) return null;
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.first.key;
  }

  var urgedSum = 0;
  var acted = 0;
  for (final row in urges) {
    final intensity = (row['intensity'] as num?)?.toInt() ?? 0;
    urgedSum += intensity;
    if (row['acted'] == 1) acted++;
  }
  return BehaviorAnalytics(
    totalOccurrences: dates.length,
    last7Occurrences: last7,
    last30Occurrences: last30,
    longestIntervalDays: longest,
    topTriggers: List.unmodifiable(triggerList.take(3)),
    weekdayCounts: Map.unmodifiable(weekdayCounts),
    topWeekday: topKey(weekdayCounts),
    topHour: topKey(hourCounts),
    urgeCount: urges.length,
    actedUrgeCount: acted,
    averageUrgeIntensity: urges.isEmpty ? null : urgedSum / urges.length,
    baselineFrequency: baselineFrequency,
    targetFrequency: targetFrequency,
  );
}

String behaviorTypeLabel(String type) => switch (type) {
  'limit' => 'Limitar',
  'avoid' => 'Evitar',
  _ => 'Reduzir',
};

String behaviorStatusLabel(String status) => switch (status) {
  'paused' => 'Pausado',
  'archived' => 'Arquivado',
  _ => 'Ativo',
};
