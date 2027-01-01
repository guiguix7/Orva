/// Pure weekly review calculations.
///
/// The weekly review is a read-only projection over records Orva already owns:
/// routine/obligation/meal-plan blocks for planned time, executions, study and
/// hobby sessions for real time, habit logs, mission occurrences, checklist
/// occurrences and completed goals. It never stores objective metrics, never
/// invents missing data and never changes the user's routine by itself.
library;

/// Monday-first local week start for [date].
DateTime weekStartFor(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

DateTime weekEndFor(DateTime date) {
  final start = weekStartFor(date);
  return DateTime(start.year, start.month, start.day + 6);
}

String weeklyDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Explicit metric contract shown in the review UI.
final class WeeklyMetricDefinition {
  const WeeklyMetricDefinition({
    required this.id,
    required this.label,
    required this.definition,
  });

  final String id;
  final String label;
  final String definition;
}

const weeklyMetricDefinitions = <WeeklyMetricDefinition>[
  WeeklyMetricDefinition(
    id: 'time',
    label: 'Tempo planejado e executado',
    definition:
        'Planejado: minutos únicos de blocos de rotina, obrigações e refeições '
        'planejadas na semana, sem contar sobreposições duas vezes. Executado: '
        'execuções reais (exceto as vinculadas a estudos e hobbies) mais sessões '
        'reais de estudo e de hobbies. Planejado nunca conta como executado.',
  ),
  WeeklyMetricDefinition(
    id: 'habits',
    label: 'Hábitos',
    definition:
        'Dias concluídos divididos pelos dias elegíveis dos hábitos ativos. Um '
        'dia conta como concluído quando atinge a meta diária (ou quando há '
        'registro positivo sem meta). Dias não agendados não entram no cálculo.',
  ),
  WeeklyMetricDefinition(
    id: 'study',
    label: 'Estudos',
    definition: 'Sessões e minutos reais registrados em estudos com data dentro da semana.',
  ),
  WeeklyMetricDefinition(
    id: 'missions',
    label: 'Missões',
    definition:
        'Concluídas: ocorrências de missão com data de conclusão na semana. '
        'Com prazo: ocorrências cujo período termina na semana.',
  ),
  WeeklyMetricDefinition(
    id: 'checklists',
    label: 'Checklists',
    definition:
        'Itens concluídos divididos pelo total de itens das ocorrências de '
        'checklist com data dentro da semana.',
  ),
  WeeklyMetricDefinition(
    id: 'activity',
    label: 'Dias ativos',
    definition:
        'Dias da semana com pelo menos um registro real: execução, sessão de '
        'estudo ou hobby, hábito com quantidade positiva ou item de checklist '
        'concluído. Abrir o app não conta.',
  ),
  WeeklyMetricDefinition(
    id: 'goals',
    label: 'Metas',
    definition: 'Metas com status concluído cuja última atualização ocorreu dentro da semana.',
  ),
  WeeklyMetricDefinition(
    id: 'distribution',
    label: 'Distribuição real',
    definition:
        'Minutos executados por categoria: execuções reais agrupadas pela '
        'categoria, mais Estudos e Hobbies pelas sessões reais desses módulos.',
  ),
];

/// Objective facts for one Monday-to-Sunday week, clamped to the review cutoff.
final class WeekFacts {
  const WeekFacts({
    required this.weekStart,
    required this.weekEnd,
    required this.plannedMinutes,
    required this.executedMinutes,
    required this.habitEligibleDays,
    required this.habitCompletedDays,
    required this.studySessions,
    required this.studyMinutes,
    required this.missionCompleted,
    required this.missionDue,
    required this.missionDueCompleted,
    required this.checklistCompleted,
    required this.checklistTotal,
    required this.activeDays,
    required this.goalsCompleted,
    required this.executedByCategory,
    required this.routineOverlapMinutes,
  });

  final String weekStart;
  final String weekEnd;
  final int plannedMinutes;
  final int executedMinutes;
  final int habitEligibleDays;
  final int habitCompletedDays;
  final int studySessions;
  final int studyMinutes;
  final int missionCompleted;
  final int missionDue;
  final int missionDueCompleted;
  final int checklistCompleted;
  final int checklistTotal;
  final int activeDays;
  final int goalsCompleted;
  final Map<String, int> executedByCategory;

  /// Minutes of weekday routine blocks that overlap each other (sum of
  /// durations minus the union of occupied minutes, per weekday).
  final int routineOverlapMinutes;

  bool get hasEvidence =>
      plannedMinutes > 0 ||
      executedMinutes > 0 ||
      habitEligibleDays > 0 ||
      studySessions > 0 ||
      missionDue > 0 ||
      missionCompleted > 0 ||
      checklistTotal > 0 ||
      activeDays > 0 ||
      goalsCompleted > 0;

  double? get executionCoverage =>
      plannedMinutes == 0 ? null : executedMinutes / plannedMinutes;

  double? get habitConsistency =>
      habitEligibleDays == 0 ? null : habitCompletedDays / habitEligibleDays;

  double? get checklistCompletion =>
      checklistTotal == 0 ? null : checklistCompleted / checklistTotal;
}

/// One habit's consistency in each of the last three review weeks.
final class HabitTrend {
  const HabitTrend({
    required this.habitId,
    required this.name,
    required this.consistencies,
    required this.eligibleDays,
  });

  final String habitId;
  final String name;

  /// Oldest first: [week - 2, week - 1, current week]. Null means no eligible
  /// opportunity in that week, so no percentage is invented.
  final List<double?> consistencies;
  final List<int> eligibleDays;
}

enum WeeklySuggestionTarget { routine, habits, goals, missions }

final class WeeklySuggestion {
  const WeeklySuggestion({
    required this.id,
    required this.title,
    required this.evidence,
    required this.actionLabel,
    required this.target,
  });

  final String id;
  final String title;
  final String evidence;
  final String actionLabel;
  final WeeklySuggestionTarget target;
}

final class WeeklyReviewReport {
  const WeeklyReviewReport({
    required this.weekStart,
    required this.weekEnd,
    required this.isCurrentWeek,
    required this.current,
    required this.previous,
    required this.habitTrends,
    required this.suggestions,
  });

  final String weekStart;
  final String weekEnd;
  final bool isCurrentWeek;
  final WeekFacts current;

  /// Facts for the previous complete week, or null when it has no records.
  final WeekFacts? previous;
  final List<HabitTrend> habitTrends;
  final List<WeeklySuggestion> suggestions;

  bool get hasPrevious => previous != null && previous!.hasEvidence;
  bool get hasEvidence => current.hasEvidence;
}

/// Builds the report and its evidence-based suggestions.
WeeklyReviewReport buildWeeklyReviewReport({
  required WeekFacts current,
  required WeekFacts previous,
  required bool isCurrentWeek,
  required List<HabitTrend> habitTrends,
}) {
  final suggestions = <WeeklySuggestion>[];
  final coverage = current.executionCoverage;
  if (current.plannedMinutes >= 60 &&
      coverage != null &&
      coverage < 0.75 &&
      current.plannedMinutes - current.executedMinutes >= 60) {
    suggestions.add(
      WeeklySuggestion(
        id: 'execution_gap',
        title: 'Tempo executado abaixo do planejado',
        evidence:
            'Você planejou ${formatReviewDuration(current.plannedMinutes)} e registrou '
            '${formatReviewDuration(current.executedMinutes)} '
            '(${formatReviewPercent(coverage)} do planejado).',
        actionLabel: 'Revisar rotina semanal',
        target: WeeklySuggestionTarget.routine,
      ),
    );
  }
  if (current.routineOverlapMinutes >= 30) {
    suggestions.add(
      WeeklySuggestion(
        id: 'routine_overlap',
        title: 'Sua rotina semanal tem blocos sobrepostos',
        evidence:
            'Há ${formatReviewDuration(current.routineOverlapMinutes)} de blocos '
            'semanais que ocupam o mesmo horário.',
        actionLabel: 'Ajustar rotina',
        target: WeeklySuggestionTarget.routine,
      ),
    );
  }
  for (final trend in habitTrends) {
    final values = trend.consistencies;
    if (values.length != 3 || trend.eligibleDays.length != 3) continue;
    if (trend.eligibleDays.any((days) => days < 2)) continue;
    final oldest = values[0];
    final middle = values[1];
    final newest = values[2];
    if (oldest != null && middle != null && newest != null) {
      if (oldest > middle && middle > newest && oldest - newest >= 0.15) {
        suggestions.add(
          WeeklySuggestion(
            id: 'habit_decline_${trend.habitId}',
            title: 'Hábito em queda: ${trend.name}',
            evidence:
                'Consistência nas últimas 3 semanas: ${formatReviewPercent(oldest)}, '
                '${formatReviewPercent(middle)} e ${formatReviewPercent(newest)}.',
            actionLabel: 'Revisar hábito',
            target: WeeklySuggestionTarget.habits,
          ),
        );
      }
    }
    if (values.every((value) => value == 0)) {
      suggestions.add(
        WeeklySuggestion(
          id: 'habit_unmet_${trend.habitId}',
          title: 'Hábito sem conclusão: ${trend.name}',
          evidence:
              'Nas últimas 3 semanas foram '
              '${trend.eligibleDays.fold<int>(0, (sum, days) => sum + days)} '
              'dias elegíveis e nenhum dia concluído.',
          actionLabel: 'Revisar meta ou frequência',
          target: WeeklySuggestionTarget.habits,
        ),
      );
    }
  }
  return WeeklyReviewReport(
    weekStart: current.weekStart,
    weekEnd: current.weekEnd,
    isCurrentWeek: isCurrentWeek,
    current: current,
    previous: previous,
    habitTrends: List.unmodifiable(habitTrends),
    suggestions: List.unmodifiable(suggestions),
  );
}

/// Excess minutes caused by overlapping intervals: sum of durations minus the
/// union length. A single interval or disjoint intervals return zero.
int overlapExcessMinutes(Iterable<(int, int)> intervals) {
  final starts = <(int, int)>[];
  var sum = 0;
  for (final interval in intervals) {
    if (interval.$2 <= interval.$1) continue;
    starts.add(interval);
    sum += interval.$2 - interval.$1;
  }
  starts.sort((a, b) => a.$1.compareTo(b.$1));
  var union = 0;
  var cursor = 0;
  for (final interval in starts) {
    final start = interval.$1 < cursor ? cursor : interval.$1;
    if (interval.$2 > start) {
      union += interval.$2 - start;
      cursor = interval.$2;
    }
  }
  return sum - union;
}

String formatReviewDuration(int minutes) {
  if (minutes <= 0) return '0min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '${rest}min';
  if (rest == 0) return '${hours}h';
  return '${hours}h ${rest}min';
}

String formatReviewPercent(double ratio) => '${(ratio * 100).round()}%';
