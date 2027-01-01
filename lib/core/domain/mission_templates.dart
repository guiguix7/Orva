/// Reusable mission templates that feed the existing mission engine.
///
/// Templates never create a second progression system: starting a template
/// calls `saveMission` with the existing cadence, mode, criteria and XP rules.
library;

final class MissionTemplate {
  const MissionTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.cadence,
    required this.mode,
    this.criteriaType,
    this.sourceType,
    this.threshold = 1,
    this.defaultDays = 30,
    this.requiresHabit = false,
  });

  final String id;
  final String title;
  final String description;
  final String cadence;
  final String mode;
  final String? criteriaType;
  final String? sourceType;
  final double threshold;
  final int defaultDays;
  final bool requiresHabit;
}

const missionTemplates = <MissionTemplate>[
  MissionTemplate(
    id: 'consistency_7',
    title: 'Desafio de 7 dias',
    description: 'Conclua uma missão manual por dia durante 7 dias.',
    cadence: 'daily',
    mode: 'manual',
    defaultDays: 7,
  ),
  MissionTemplate(
    id: 'habit_30',
    title: 'Hábito em 30 dias',
    description:
        'Escolha um hábito existente e atinja a meta diária dele por 30 dias.',
    cadence: 'daily',
    mode: 'integrated',
    criteriaType: 'active_days',
    sourceType: 'habit',
    threshold: 1,
    defaultDays: 30,
    requiresHabit: true,
  ),
  MissionTemplate(
    id: 'study_consistency',
    title: 'Estudante consistente',
    description:
        'Registre pelo menos 30 minutos de estudo por dia durante 14 dias.',
    cadence: 'daily',
    mode: 'integrated',
    criteriaType: 'minutes',
    sourceType: 'study',
    threshold: 30,
    defaultDays: 14,
  ),
  MissionTemplate(
    id: 'reading_challenge',
    title: 'Desafio de leitura',
    description:
        'Atingir a meta diária do hábito de leitura escolhido por 30 dias.',
    cadence: 'daily',
    mode: 'integrated',
    criteriaType: 'active_days',
    sourceType: 'habit',
    threshold: 1,
    defaultDays: 30,
    requiresHabit: true,
  ),
  MissionTemplate(
    id: 'reduce_distractions',
    title: 'Reduzir distrações',
    description: 'Uma missão manual por dia para manter o foco longe de distrações por 14 dias.',
    cadence: 'daily',
    mode: 'manual',
    defaultDays: 14,
  ),
  MissionTemplate(
    id: 'morning_routine',
    title: 'Rotina da manhã',
    description:
        'Use checklists em pelo menos 5 dias por semana durante 4 semanas.',
    cadence: 'weekly',
    mode: 'integrated',
    criteriaType: 'active_days',
    sourceType: 'checklist',
    threshold: 5,
    defaultDays: 28,
  ),
  MissionTemplate(
    id: 'organization',
    title: 'Organização pessoal',
    description:
        'Use checklists em pelo menos 5 dias por semana por 4 semanas.',
    cadence: 'weekly',
    mode: 'integrated',
    criteriaType: 'active_days',
    sourceType: 'checklist',
    threshold: 5,
    defaultDays: 28,
  ),
];
