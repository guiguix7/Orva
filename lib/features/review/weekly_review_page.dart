import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/orva_repository.dart';
import '../../core/database/weekly_review_repository.dart';
import '../../core/domain/weekly_review.dart';
import '../../core/widgets/orva_widgets.dart';
import '../goals/goals_page.dart';
import '../habits/habits_page.dart';
import '../missions/missions_page.dart';
import '../routine/weekly_routine_page.dart';

class WeeklyReviewPage extends ConsumerStatefulWidget {
  const WeeklyReviewPage({super.key});

  @override
  ConsumerState<WeeklyReviewPage> createState() => _WeeklyReviewPageState();
}

class _WeeklyReviewPageState extends ConsumerState<WeeklyReviewPage> {
  bool _loading = true;
  bool _saving = false;
  DateTime _weekStart = weekStartFor(DateTime.now());
  WeeklyReviewReport? _report;
  Set<String> _dismissed = const {};
  Map<String, Object?>? _reflection;
  int _loadToken = 0;
  final _wentWell = TextEditingController();
  final _blocker = TextEditingController();
  final _toImprove = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _wentWell.dispose();
    _blocker.dispose();
    _toImprove.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    setState(() => _loading = true);
    try {
      final repo = ref.read(repositoryProvider);
      final report = await repo.loadWeeklyReviewReport(weekStart: _weekStart);
      final reflection = await repo.getWeeklyReviewReflection(_weekStart);
      final dismissed = await repo.getDismissedWeeklySuggestions(_weekStart);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _report = report;
        _reflection = reflection;
        _dismissed = dismissed;
        _wentWell.text = (reflection?['went_well'] as String?) ?? '';
        _blocker.text = (reflection?['blocker'] as String?) ?? '';
        _toImprove.text = (reflection?['to_improve'] as String?) ?? '';
        _loading = false;
      });
    } catch (error) {
      if (!mounted || token != _loadToken) return;
      setState(() => _loading = false);
      showOrvaError(context, error);
    }
  }

  void _moveWeek(int weeks) {
    final candidate = DateTime(
      _weekStart.year,
      _weekStart.month,
      _weekStart.day + weeks * 7,
    );
    if (candidate.isAfter(weekStartFor(DateTime.now()))) return;
    _weekStart = candidate;
    _load();
  }

  Future<void> _saveReflection() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .saveWeeklyReviewReflection(
            weekStart: _weekStart,
            wentWell: _wentWell.text,
            blocker: _blocker.text,
            toImprove: _toImprove.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Revisão salva.')));
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _dismiss(WeeklySuggestion suggestion) async {
    try {
      await ref
          .read(repositoryProvider)
          .dismissWeeklySuggestion(_weekStart, suggestion.id);
      if (!mounted) return;
      setState(() => _dismissed = {..._dismissed, suggestion.id});
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  void _openTarget(WeeklySuggestionTarget target) {
    final Widget page = switch (target) {
      WeeklySuggestionTarget.routine => const WeeklyRoutinePage(),
      WeeklySuggestionTarget.habits => const HabitsPage(),
      WeeklySuggestionTarget.goals => const GoalsPage(),
      WeeklySuggestionTarget.missions => const MissionsPage(),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  String _formatRange(String startKey, String endKey) {
    final start = DateTime.tryParse(startKey);
    final end = DateTime.tryParse(endKey);
    if (start == null || end == null) return '$startKey – $endKey';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(start.day)}/${two(start.month)} – '
        '${two(end.day)}/${two(end.month)}/${end.year}';
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Revisão semanal'),
        actions: [
          IconButton(
            tooltip: 'Semana anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _moveWeek(-1),
          ),
          IconButton(
            tooltip: 'Próxima semana',
            icon: const Icon(Icons.chevron_right),
            onPressed: _weekStart.isBefore(weekStartFor(DateTime.now()))
                ? () => _moveWeek(1)
                : null,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : report == null
          ? OrvaEmptyState(
              icon: Icons.summarize_outlined,
              title: 'Revisão indisponível',
              message: 'Não foi possível carregar a revisão desta semana.',
              actionLabel: 'Tentar novamente',
              onAction: _load,
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  _header(report),
                  const SizedBox(height: 16),
                  if (!report.hasEvidence)
                    const OrvaSurface(
                      child: Text(
                        'Ainda não há registros reais nesta semana. '
                        'Planeje, registre atividades e volte no fim da semana '
                        'para revisar.',
                      ),
                    )
                  else ...[
                    _sectionTitle(context, 'Resumo da semana'),
                    _metricCard(
                      context,
                      icon: Icons.schedule_outlined,
                      title: 'Tempo',
                      value:
                          '${formatReviewDuration(report.current.executedMinutes)} '
                          'executados de '
                          '${formatReviewDuration(report.current.plannedMinutes)} '
                          'planejados',
                      detail: report.current.executionCoverage == null
                          ? 'Nada foi planejado nesta semana.'
                          : '${formatReviewPercent(report.current.executionCoverage!)} '
                                'do tempo planejado foi executado.',
                    ),
                    _metricCard(
                      context,
                      icon: Icons.check_circle_outline,
                      title: 'Hábitos',
                      value: report.current.habitConsistency == null
                          ? 'Sem dias elegíveis'
                          : '${report.current.habitCompletedDays} de '
                                '${report.current.habitEligibleDays} dias '
                                'no alvo (${formatReviewPercent(report.current.habitConsistency!)})',
                      detail: report.current.habitConsistency == null
                          ? 'Nenhum hábito ativo estava agendado nesta semana.'
                          : null,
                    ),
                    _metricCard(
                      context,
                      icon: Icons.school_outlined,
                      title: 'Estudos',
                      value:
                          '${report.current.studySessions} sessão(ões) · '
                          '${formatReviewDuration(report.current.studyMinutes)}',
                    ),
                    _metricCard(
                      context,
                      icon: Icons.flag_circle_outlined,
                      title: 'Missões',
                      value: report.current.missionDue == 0
                          ? '${report.current.missionCompleted} concluída(s)'
                          : '${report.current.missionDueCompleted} de '
                                '${report.current.missionDue} com prazo '
                                'na semana concluída(s)',
                      detail: report.current.missionDue == 0
                          ? 'Nenhuma missão tinha prazo nesta semana.'
                          : '${report.current.missionCompleted} conclusão(ões) '
                                'registradas na semana.',
                    ),
                    _metricCard(
                      context,
                      icon: Icons.checklist_outlined,
                      title: 'Checklists',
                      value: report.current.checklistCompletion == null
                          ? 'Sem ocorrências'
                          : '${report.current.checklistCompleted} de '
                                '${report.current.checklistTotal} itens '
                                'concluídos',
                    ),
                    _metricCard(
                      context,
                      icon: Icons.calendar_today_outlined,
                      title: 'Dias ativos',
                      value:
                          '${report.current.activeDays} dia(s) com registros',
                    ),
                    _metricCard(
                      context,
                      icon: Icons.track_changes_outlined,
                      title: 'Metas concluídas',
                      value: '${report.current.goalsCompleted}',
                    ),
                    if (report.current.executedByCategory.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _sectionTitle(context, 'Distribuição real por categoria'),
                      OrvaSurface(
                        child: Column(
                          children: [
                            for (final entry
                                in report.current.executedByCategory.entries
                                    .toList()
                                  ..sort((a, b) => b.value.compareTo(a.value)))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(child: Text(entry.key)),
                                    Text(formatReviewDuration(entry.value)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _sectionTitle(context, 'Comparação com a semana anterior'),
                    _comparisonCard(context, report),
                  ],
                  if (report.suggestions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _sectionTitle(
                      context,
                      'Sugestões baseadas nos seus registros',
                    ),
                    for (final suggestion in report.suggestions)
                      if (!_dismissed.contains(suggestion.id))
                        _suggestionCard(context, suggestion),
                  ],
                  const SizedBox(height: 16),
                  _sectionTitle(context, 'Reflexão da semana'),
                  OrvaSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _reflectionField(
                          _wentWell,
                          'O que funcionou bem nesta semana?',
                        ),
                        const SizedBox(height: 10),
                        _reflectionField(
                          _blocker,
                          'O que atrapalhou seus planos?',
                        ),
                        const SizedBox(height: 10),
                        _reflectionField(
                          _toImprove,
                          'O que você deseja melhorar na próxima semana?',
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            FilledButton(
                              onPressed: _saving ? null : _saveReflection,
                              child: Text(
                                _saving ? 'Salvando...' : 'Salvar revisão',
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (_reflection != null)
                              Expanded(
                                child: Text(
                                  'Salva neste dispositivo.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _sectionTitle(context, 'Ajustar a próxima semana'),
                  const Text(
                    'Nada muda sozinho. Abra um módulo para ajustar suas '
                    'escolhas com calma.',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () =>
                            _openTarget(WeeklySuggestionTarget.routine),
                        child: const Text('Rotina semanal'),
                      ),
                      OutlinedButton(
                        onPressed: () =>
                            _openTarget(WeeklySuggestionTarget.habits),
                        child: const Text('Hábitos'),
                      ),
                      OutlinedButton(
                        onPressed: () =>
                            _openTarget(WeeklySuggestionTarget.goals),
                        child: const Text('Metas'),
                      ),
                      OutlinedButton(
                        onPressed: () =>
                            _openTarget(WeeklySuggestionTarget.missions),
                        child: const Text('Missões'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Como calculamos estes números'),
                    children: [
                      for (final metric in weeklyMetricDefinitions)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                metric.label,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                metric.definition,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _header(WeeklyReviewReport report) => OrvaSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _formatRange(report.weekStart, report.weekEnd),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (report.isCurrentWeek) Chip(label: const Text('Em andamento')),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          report.isCurrentWeek
              ? 'A semana atual ainda não terminou. Os números mostram apenas '
                    'os dias até hoje.'
              : 'Semana encerrada. Os números usam os registros reais do período.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _metricCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    String? detail,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: OrvaSurface(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(value),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(detail, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _comparisonCard(BuildContext context, WeeklyReviewReport report) {
    if (!report.hasPrevious) {
      return const OrvaSurface(
        child: Text(
          'Sem dados suficientes da semana anterior para comparar. '
          'Os números não são tratados como zero.',
        ),
      );
    }
    final previous = report.previous!;
    final current = report.current;
    String diff(int now, int before) {
      final delta = now - before;
      if (delta == 0) return 'igual';
      return delta > 0
          ? '+${formatReviewDuration(delta)}'
          : '-${formatReviewDuration(-delta)}';
    }

    String countDiff(int now, int before) {
      final delta = now - before;
      if (delta == 0) return 'igual';
      return delta > 0 ? '+$delta' : '$delta';
    }

    final rows = <(String, String, String)>[
      (
        'Tempo executado',
        formatReviewDuration(current.executedMinutes),
        diff(current.executedMinutes, previous.executedMinutes),
      ),
      (
        'Tempo planejado',
        formatReviewDuration(current.plannedMinutes),
        diff(current.plannedMinutes, previous.plannedMinutes),
      ),
      (
        'Hábitos no alvo',
        '${current.habitCompletedDays}/${current.habitEligibleDays}',
        countDiff(current.habitCompletedDays, previous.habitCompletedDays),
      ),
      (
        'Sessões de estudo',
        '${current.studySessions}',
        countDiff(current.studySessions, previous.studySessions),
      ),
      (
        'Missões concluídas',
        '${current.missionCompleted}',
        countDiff(current.missionCompleted, previous.missionCompleted),
      ),
      (
        'Dias ativos',
        '${current.activeDays}',
        countDiff(current.activeDays, previous.activeDays),
      ),
    ];
    return OrvaSurface(
      child: Column(
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(row.$1)),
                  Text('${row.$2} · ${row.$3}'),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _suggestionCard(BuildContext context, WeeklySuggestion suggestion) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: OrvaSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                suggestion.title,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(suggestion.evidence),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: () => _openTarget(suggestion.target),
                    child: Text(suggestion.actionLabel),
                  ),
                  TextButton(
                    onPressed: () => _dismiss(suggestion),
                    child: const Text('Dispensar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _reflectionField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(labelText: label),
      );
}
