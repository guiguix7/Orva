import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/database/habits_repository.dart';
import '../../core/database/missions_repository.dart';
import '../../core/database/orva_repository.dart';
import '../../core/domain/mission_templates.dart';
import '../../core/domain/missions.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/widgets/orva_widgets.dart';
import '../journey/gamification_feedback.dart';

class MissionsPage extends ConsumerStatefulWidget {
  const MissionsPage({super.key});
  @override
  ConsumerState<MissionsPage> createState() => _MissionsPageState();
}

class _MissionsPageState extends ConsumerState<MissionsPage> {
  bool _loading = true;
  bool _showArchived = false;
  List<MissionBoardItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await ref.read(repositoryProvider).loadMissionBoard();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      showOrvaError(context, error);
    }
  }

  Future<void> _edit([MissionBoardItem? item]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _MissionEditor(item: item),
    );
    if (saved == true) await _load();
  }

  Future<void> _showTemplates() async {
    final selected = await showModalBottomSheet<MissionTemplate>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Text(
              'Modelos de missão',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Escolha um modelo, ajuste a duração e comece. O XP segue as '
              'regras atuais de missões.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            for (final template in missionTemplates)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.flag_circle_outlined),
                title: Text(template.title),
                subtitle: Text(template.description),
                onTap: () => Navigator.pop(sheetContext, template),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    final repo = ref.read(repositoryProvider);
    final habits = selected.requiresHabit
        ? await repo.getHabits()
        : const <Map<String, Object?>>[];
    if (!mounted) return;
    if (selected.requiresHabit && habits.isEmpty) {
      showOrvaMessage(
        context,
        'Crie um hábito ativo antes de usar este modelo.',
      );
      return;
    }
    final days = TextEditingController(text: '${selected.defaultDays}');
    String? habitId = habits.isEmpty ? null : habits.first['id'] as String;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => DialogDisposer(
        onDispose: days.dispose,
        child: StatefulBuilder(
          builder: (context, setDialog) => AlertDialog(
            title: Text(selected.title),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(selected.description),
                    const SizedBox(height: 12),
                    TextField(
                      controller: days,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Duração em dias',
                      ),
                    ),
                    if (selected.requiresHabit) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: habitId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Hábito vinculado',
                        ),
                        items: [
                          for (final habit in habits)
                            DropdownMenuItem(
                              value: habit['id'] as String,
                              child: Text('${habit['name']}'),
                            ),
                        ],
                        onChanged: (value) => setDialog(() => habitId = value),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      'Começa hoje. O progresso integrado usa os registros reais '
                      'existentes.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Começar missão'),
              ),
            ],
          ),
        ),
      ),
    );
    try {
      if (confirmed == true) {
        final duration = int.tryParse(days.text.trim());
        if (duration == null || duration < 1 || duration > 365) {
          if (mounted)
            showOrvaMessage(context, 'Use uma duração de 1 a 365 dias.');
          return;
        }
        final today = DateTime.now();
        final start = DateTime(today.year, today.month, today.day);
        final end = DateTime(start.year, start.month, start.day + duration - 1);
        await repo.saveMission(
          title: selected.title,
          description: selected.description,
          cadence: selected.cadence,
          mode: selected.mode,
          criteriaType: selected.criteriaType,
          sourceType: selected.sourceType,
          sourceId: habitId,
          threshold: selected.threshold,
          startDate: repo.dateKey(start),
          endDate: repo.dateKey(end),
        );
        await _load();
      }
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _complete(MissionBoardItem item) async {
    final occurrenceId = item.occurrenceId;
    if (occurrenceId == null) return;
    try {
      await runGamificationAction(
        context,
        ref,
        () =>
            ref.read(repositoryProvider).completeMissionManually(occurrenceId),
        message: 'Missão concluída.',
      );
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _reopen(MissionBoardItem item) async {
    final occurrenceId = item.occurrenceId;
    if (occurrenceId == null) return;
    try {
      await runGamificationAction(
        context,
        ref,
        () =>
            ref.read(repositoryProvider).reopenMissionOccurrence(occurrenceId),
        message: 'Missão reaberta. O XP foi ajustado.',
      );
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _toggleArchive(MissionBoardItem item) async {
    try {
      if (!item.archived) {
        final ok = await confirmAction(
          context,
          title: 'Arquivar missão?',
          message:
              '“${item.title}” deixa de gerar novas ocorrências. O histórico e o XP já ganhos são preservados.',
          actionLabel: 'Arquivar',
        );
        if (!ok || !mounted) return;
      }
      await ref
          .read(repositoryProvider)
          .setMissionArchived(item.missionId, !item.archived);
      await _load();
      if (mounted) {
        showOrvaMessage(
          context,
          item.archived ? 'Missão restaurada.' : 'Missão arquivada.',
        );
      }
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _history(MissionBoardItem item) async {
    final history = await ref
        .read(repositoryProvider)
        .getMissionOccurrences(item.missionId);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Histórico · ${item.title}',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Cada ocorrência preserva a regra e o período em que foi criada.',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: history.isEmpty
                      ? const OrvaEmptyState(
                          icon: Icons.history_rounded,
                          title: 'Sem ocorrências ainda',
                          message: 'As ocorrências aparecem quando o período atual começa.',
                          compact: true,
                        )
                      : ListView.separated(
                          itemCount: history.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final row = history[index];
                            final completed = row['status'] == 'completed';
                            final period =
                                '${_shortDate(row['period_start'] as String)} – ${_shortDate(row['period_end'] as String)}';
                            final source = row['completed_source'] == 'manual'
                                ? 'manual'
                                : 'automática';
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                completed
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: completed
                                    ? OrvaColors.success
                                    : OrvaColors.tertiaryText,
                              ),
                              title: Text('${row['title_snapshot']}'),
                              subtitle: Text(
                                completed
                                    ? 'Concluída ($source) · ${_shortDate((row['completed_date'] as String?) ?? '')}'
                                    : 'Em aberto · $period',
                              ),
                              trailing: Text(
                                '+${row['reward_xp_snapshot']} XP',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Fechar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _shortDate(String key) {
    if (key.length < 10) return key;
    return '${key.substring(8, 10)}/${key.substring(5, 7)}';
  }

  String _periodLabel(MissionBoardItem item) {
    if (item.periodStart == null || item.periodEnd == null) {
      if (item.startDate != null && item.endDate != null) {
        return 'Fora do período ativo';
      }
      if (item.startDate != null) {
        return 'Começa em ${DateFormat('dd/MM/yyyy').format(DateTime.parse(item.startDate!))}';
      }
      return 'Fora do período ativo';
    }
    final start = DateTime.parse(item.periodStart!);
    final end = DateTime.parse(item.periodEnd!);
    if (item.cadence == MissionCadence.daily) {
      return DateFormat("d 'de' MMMM", 'pt_BR').format(start);
    }
    return '${DateFormat('dd/MM').format(start)} – ${DateFormat('dd/MM/yyyy').format(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final visible = _items
        .where((item) => item.archived == _showArchived)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Missões'),
        actions: [
          IconButton(
            tooltip: 'Modelos de missão',
            icon: const Icon(Icons.library_books_outlined),
            onPressed: _showTemplates,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'missions-create',
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Nova missão'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text(
              'Objetivos com período definido. Missões manuais você conclui; integradas usam seus registros reais.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Ativas')),
                ButtonSegment(value: true, label: Text('Arquivadas')),
              ],
              selected: {_showArchived},
              showSelectedIcon: false,
              onSelectionChanged: (value) =>
                  setState(() => _showArchived = value.first),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : visible.isEmpty
                ? ListView(
                    children: [
                      OrvaEmptyState(
                        icon: Icons.flag_circle_outlined,
                        title: _showArchived
                            ? 'Nenhuma missão arquivada'
                            : 'Nenhuma missão ainda',
                        message: _showArchived
                            ? 'Missões arquivadas preservam o histórico das ocorrências.'
                            : 'Crie uma missão diária, semanal, mensal ou anual e receba XP ao concluir.',
                        actionLabel: _showArchived ? null : 'Criar missão',
                        onAction: _showArchived ? null : () => _edit(),
                      ),
                    ],
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) =>
                          _missionCard(context, visible[index]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _missionCard(BuildContext context, MissionBoardItem item) {
    final integrated = item.isIntegrated;
    final ratio = integrated && item.threshold > 0
        ? (item.progress / item.threshold).clamp(0.0, 1.0)
        : (item.completed ? 1.0 : 0.0);
    return OrvaSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: OrvaColors.mustard.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  integrated ? Icons.auto_awesome_rounded : Icons.flag_outlined,
                  color: const Color(0xFF9B701A),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${MissionCadence.label(item.cadence)} · '
                      '${integrated ? 'Integrada' : 'Manual'} · '
                      '${_periodLabel(item)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Ações da missão',
                onSelected: (choice) {
                  if (choice == 'edit') _edit(item);
                  if (choice == 'history') _history(item);
                  if (choice == 'archive') _toggleArchive(item);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Editar')),
                  const PopupMenuItem(
                    value: 'history',
                    child: Text('Histórico'),
                  ),
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(
                      item.archived ? 'Restaurar missão' : 'Arquivar',
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (item.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              item.description,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 12),
          if (integrated && item.criteriaType != null && !item.archived) ...[
            Text(
              '${MissionCriteria.criteriaLabel(item.criteriaType!)}'
              '${item.sourceType != null ? ' · ${MissionCriteria.sourceLabel(item.sourceType!)}' : ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 5,
                color: OrvaColors.primary,
                backgroundColor: OrvaColors.primary100,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  item.archived
                      ? 'Arquivada · histórico preservado'
                      : item.occurrenceId == null
                      ? 'Sem ocorrência no período atual'
                      : item.completed
                      ? (item.completedSource == 'integrated'
                            ? 'Concluída automaticamente'
                            : 'Concluída por você')
                      : item.progressText,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: OrvaColors.mustard.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '+${item.rewardXp} XP',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: const Color(0xFF9B701A),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (!item.archived && item.occurrenceId != null && !integrated) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (item.completed)
                  OutlinedButton(
                    onPressed: () => _reopen(item),
                    child: const Text('Reabrir'),
                  )
                else
                  FilledButton.icon(
                    onPressed: () => _complete(item),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Concluir'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MissionEditor extends ConsumerStatefulWidget {
  const _MissionEditor({this.item});
  final MissionBoardItem? item;

  @override
  ConsumerState<_MissionEditor> createState() => _MissionEditorState();
}

class _MissionEditorState extends ConsumerState<_MissionEditor> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _threshold;
  late String _cadence;
  late String _mode;
  late String? _criteria;
  late String? _source;
  String? _habitId;
  String? _startDate;
  String? _endDate;
  List<Map<String, Object?>> _habits = const [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _title = TextEditingController(text: item?.title ?? '');
    _description = TextEditingController(text: item?.description ?? '');
    _threshold = TextEditingController(
      text: item == null ? '1' : _number(item.threshold),
    );
    _cadence = item?.cadence ?? MissionCadence.daily;
    _mode = item?.mode ?? 'manual';
    _criteria = item?.criteriaType;
    _source = item?.sourceType;
    _habitId = item?.sourceType == MissionCriteria.habit
        ? item?.sourceId
        : null;
    _startDate = item?.startDate;
    _endDate = item?.endDate;
    _loadHabits();
  }

  String _number(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';

  Future<void> _loadHabits() async {
    try {
      final habits = await ref.read(repositoryProvider).getHabits();
      if (mounted) setState(() => _habits = habits);
    } catch (_) {
      // The habit selector simply stays empty if loading fails.
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _threshold.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final current = DateTime.tryParse((start ? _startDate : _endDate) ?? '');
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final key =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      if (start) {
        _startDate = key;
      } else {
        _endDate = key;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final threshold =
        double.tryParse(_threshold.text.trim().replaceAll(',', '.')) ?? 1;
    if (_title.text.trim().isEmpty) {
      showOrvaMessage(context, 'Informe um título para a missão.');
      return;
    }
    if (_mode == 'integrated' &&
        (_criteria == null ||
            _source == null ||
            threshold <= 0 ||
            (_source == MissionCriteria.habit &&
                (_habitId == null || _habitId!.isEmpty)))) {
      showOrvaMessage(context, 'Complete o critério, a fonte e o limiar.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .saveMission(
            id: widget.item?.missionId,
            title: _title.text,
            description: _description.text,
            cadence: _cadence,
            mode: _mode,
            criteriaType: _mode == 'integrated' ? _criteria : null,
            sourceType: _mode == 'integrated' ? _source : null,
            sourceId: _mode == 'integrated' && _source == MissionCriteria.habit
                ? _habitId
                : null,
            threshold: _mode == 'integrated' ? threshold : 1,
            startDate: _startDate,
            endDate: _endDate,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showOrvaError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sources = _criteria == null
        ? const <String>[]
        : MissionCriteria.sourcesFor(_criteria!);
    if (_source != null && !sources.contains(_source)) _source = null;
    return AlertDialog(
      title: Text(widget.item == null ? 'Nova missão' : 'Editar missão'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Título *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _description,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Descrição (opcional)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _cadence,
                decoration: const InputDecoration(labelText: 'Cadência'),
                items: [
                  for (final cadence in MissionCadence.all)
                    DropdownMenuItem(
                      value: cadence,
                      child: Text(MissionCadence.label(cadence)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _cadence = value ?? MissionCadence.daily),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'manual', label: Text('Manual')),
                  ButtonSegment(value: 'integrated', label: Text('Integrada')),
                ],
                selected: {_mode},
                showSelectedIcon: false,
                onSelectionChanged: (value) =>
                    setState(() => _mode = value.first),
              ),
              if (_mode == 'integrated') ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _criteria,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Critério'),
                  items: [
                    for (final criteria in MissionCriteria.all)
                      DropdownMenuItem(
                        value: criteria,
                        child: Text(MissionCriteria.criteriaLabel(criteria)),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _criteria = value;
                    final allowed = value == null
                        ? const <String>[]
                        : MissionCriteria.sourcesFor(value);
                    if (_source != null && !allowed.contains(_source)) {
                      _source = null;
                    }
                    if (value == MissionCriteria.checklistItems) {
                      _source = MissionCriteria.checklist;
                    }
                    if (value == MissionCriteria.habitQuantity) {
                      _source = MissionCriteria.habit;
                    }
                  }),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: sources.contains(_source) ? _source : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Fonte dos registros',
                  ),
                  items: [
                    for (final source in sources)
                      DropdownMenuItem(
                        value: source,
                        child: Text(MissionCriteria.sourceLabel(source)),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _source = value;
                    if (value != MissionCriteria.habit) _habitId = null;
                  }),
                ),
                if (_source == MissionCriteria.habit) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _habits.any((h) => h['id'] == _habitId)
                        ? _habitId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Hábito'),
                    items: [
                      for (final habit in _habits)
                        DropdownMenuItem(
                          value: habit['id'] as String,
                          child: Text(
                            '${habit['name']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() => _habitId = value),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: _threshold,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Limiar *',
                    helperText: _criteria == null
                        ? null
                        : 'Unidade: ${MissionCriteria.unitFor(_criteria!)}',
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: OrvaColors.mustard.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Recompensa fixa: ${MissionRewards.label(_cadence)} '
                  'ao concluir. O valor não é editável.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickDate(start: true),
                      child: Text(
                        _startDate == null
                            ? 'Início opcional'
                            : 'Início ${_short(_startDate!)}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickDate(start: false),
                      child: Text(
                        _endDate == null
                            ? 'Fim opcional'
                            : 'Fim ${_short(_endDate!)}',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Editar uma missão mantém o histórico das ocorrências já concluídas.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Salvar'),
        ),
      ],
    );
  }

  String _short(String key) {
    if (key.length < 10) return key;
    return '${key.substring(8, 10)}/${key.substring(5, 7)}';
  }
}
