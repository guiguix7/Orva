import 'gamification.dart';

/// Pure mission cadence and period policy. Period boundaries are local dates
/// and the week starts on Monday (pt-BR default), matching the rest of Orva.
abstract final class MissionCadence {
  static const daily = 'daily';
  static const weekly = 'weekly';
  static const monthly = 'monthly';
  static const yearly = 'yearly';
  static const all = [daily, weekly, monthly, yearly];

  static String label(String cadence) => switch (cadence) {
    daily => 'Diária',
    weekly => 'Semanal',
    monthly => 'Mensal',
    yearly => 'Anual',
    _ => 'Período',
  };
}

/// Fixed mission rewards by cadence. Mission XP is never user-defined, so the
/// same objective always pays the same amount and the ledger stays auditable.
abstract final class MissionRewards {
  static const Map<String, int> fixedByCadence = {
    MissionCadence.daily: 10,
    MissionCadence.weekly: 25,
    MissionCadence.monthly: 50,
    MissionCadence.yearly: 100,
  };

  static int xpFor(String cadence) => fixedByCadence[cadence] ?? 10;

  static String label(String cadence) => '${xpFor(cadence)} XP';
}

class MissionPeriod {
  const MissionPeriod({
    required this.key,
    required this.start,
    required this.end,
  });

  final String key;
  final String start;
  final String end;
}

MissionPeriod missionPeriodFor(String cadence, DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  switch (cadence) {
    case MissionCadence.weekly:
      final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
      final start = Gamification.dateKey(monday);
      final end = Gamification.addDays(start, 6);
      return MissionPeriod(key: start, start: start, end: end);
    case MissionCadence.monthly:
      final start = Gamification.dateKey(DateTime(day.year, day.month, 1));
      final end = Gamification.dateKey(DateTime(day.year, day.month + 1, 0));
      return MissionPeriod(
        key:
            '${day.year.toString().padLeft(4, '0')}-'
            '${day.month.toString().padLeft(2, '0')}',
        start: start,
        end: end,
      );
    case MissionCadence.yearly:
      final year = day.year.toString().padLeft(4, '0');
      return MissionPeriod(key: year, start: '$year-01-01', end: '$year-12-31');
    case MissionCadence.daily:
    default:
      final key = Gamification.dateKey(day);
      return MissionPeriod(key: key, start: key, end: key);
  }
}

/// Every stable local period that contains at least one day between
/// [startKey] and [endKey] (both inclusive), in chronological order.
List<MissionPeriod> missionPeriodsBetween(
  String cadence,
  String startKey,
  String endKey,
) {
  if (endKey.compareTo(startKey) < 0) return const [];
  final lastDate = Gamification.parseDateKey(endKey);
  var cursor = Gamification.parseDateKey(startKey);
  final periods = <MissionPeriod>[];
  // Safety bound (~54 years of daily periods) against malformed dates.
  for (var guard = 0; guard < 20000 && !cursor.isAfter(lastDate); guard++) {
    final period = missionPeriodFor(cadence, cursor);
    periods.add(period);
    final next = Gamification.parseDateKey(Gamification.addDays(period.end, 1));
    cursor = DateTime(next.year, next.month, next.day);
  }
  return periods;
}

/// Typed criteria for integrated missions. No arbitrary SQL is accepted from
/// users; each type maps to a fixed, auditable query in the repository.
abstract final class MissionCriteria {
  static const sessions = 'sessions';
  static const minutes = 'minutes';
  static const checklistItems = 'checklist_items';
  static const habitQuantity = 'habit_quantity';
  static const activeDays = 'active_days';
  static const all = [
    sessions,
    minutes,
    checklistItems,
    habitQuantity,
    activeDays,
  ];

  static const study = 'study';
  static const hobby = 'hobby';
  static const execution = 'execution';
  static const checklist = 'checklist';
  static const habit = 'habit';
  static const sources = [study, hobby, execution, checklist, habit];

  static String criteriaLabel(String criteria) => switch (criteria) {
    sessions => 'Sessões concluídas',
    minutes => 'Minutos registrados',
    checklistItems => 'Itens de checklist concluídos',
    habitQuantity => 'Quantidade de hábito',
    activeDays => 'Dias distintos com ação',
    _ => 'Critério',
  };

  static String sourceLabel(String source) => switch (source) {
    study => 'Estudos',
    hobby => 'Hobbies',
    execution => 'Execuções',
    checklist => 'Checklists',
    habit => 'Hábitos',
    _ => 'Fonte',
  };

  /// Sources accepted for each criteria type.
  static List<String> sourcesFor(String criteria) => switch (criteria) {
    sessions || minutes => const [study, hobby, execution],
    checklistItems => const [checklist],
    habitQuantity => const [habit],
    activeDays => const [study, hobby, execution, checklist, habit],
    _ => const [],
  };

  static String unitFor(String criteria) => switch (criteria) {
    sessions => 'sessão(ões)',
    minutes => 'minuto(s)',
    checklistItems => 'item(ns)',
    habitQuantity => 'de quantidade',
    activeDays => 'dia(s)',
    _ => '',
  };
}

class MissionBoardItem {
  const MissionBoardItem({
    required this.missionId,
    required this.title,
    required this.description,
    required this.cadence,
    required this.mode,
    required this.criteriaType,
    required this.sourceType,
    required this.sourceId,
    required this.threshold,
    required this.rewardXp,
    required this.archived,
    required this.startDate,
    required this.endDate,
    required this.occurrenceId,
    required this.periodKey,
    required this.periodStart,
    required this.periodEnd,
    required this.progress,
    required this.completed,
    required this.completedSource,
    required this.completedAt,
  });

  final String missionId;
  final String title;
  final String description;
  final String cadence;
  final String mode;
  final String? criteriaType;
  final String? sourceType;
  final String? sourceId;
  final double threshold;
  final int rewardXp;
  final bool archived;
  final String? startDate;
  final String? endDate;
  final String? occurrenceId;
  final String? periodKey;
  final String? periodStart;
  final String? periodEnd;
  final double progress;
  final bool completed;
  final String? completedSource;
  final String? completedAt;

  bool get isIntegrated => mode == 'integrated';

  String get progressText {
    final value = progress == progress.roundToDouble()
        ? progress.round().toString()
        : progress.toStringAsFixed(1);
    final target = threshold == threshold.roundToDouble()
        ? threshold.round().toString()
        : threshold.toStringAsFixed(1);
    final unit = criteriaType == null
        ? ''
        : ' ${MissionCriteria.unitFor(criteriaType!)}';
    return isIntegrated
        ? '$value de $target$unit'
        : completed
        ? 'Concluída manualmente'
        : 'Aguardando sua conclusão';
  }
}
