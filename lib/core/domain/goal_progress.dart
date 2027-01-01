/// Pure intelligent-goal calculations.
///
/// Linked goals derive progress only from authoritative source records. Manual
/// goals keep the user's value. The distinction is explicit in `progress_mode`.
library;

const goalLinkSources = <String, String>{
  'habit': 'Hábito (quantidade registrada)',
  'study': 'Estudos (minutos registrados)',
  'checklist': 'Checklists (itens concluídos)',
  'mission': 'Missões (ocorrências concluídas)',
};

String goalLinkSourceLabel(String? source) =>
    source == null ? 'Manual' : goalLinkSources[source] ?? source;

/// Percentage from a recorded total and a positive configured target.
double linkedGoalProgress({required double recorded, required double target}) {
  if (!target.isFinite || target <= 0) return 0;
  final value = (recorded / target) * 100;
  if (!value.isFinite) return 0;
  return value.clamp(0, 100).toDouble();
}

/// Returns whether automatic progress should be recalculated for this goal:
/// it must be linked to a source and have a positive target.
bool shouldRefreshGoalProgress(Map<String, Object?> goal) =>
    goal['link_source'] != null &&
    (goal['link_target'] as num?) != null &&
    (goal['link_target'] as num).toDouble() > 0;
