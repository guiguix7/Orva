import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/habits_repository.dart';
import '../../core/database/orva_repository.dart';
import '../../core/domain/habit_progress.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/widgets/orva_widgets.dart';
import '../journey/gamification_feedback.dart';

const _weekdayLabels = <int, String>{
  1: 'Seg',
  2: 'Ter',
  3: 'Qua',
  4: 'Qui',
  5: 'Sex',
  6: 'Sáb',
  7: 'Dom',
};

class HabitsPage extends ConsumerStatefulWidget {
  const HabitsPage({super.key});
  @override
  ConsumerState<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends ConsumerState<HabitsPage> {
  bool _loading = true;
  bool _showArchived = false;
  List<Map<String, Object?>> _habits = [];
  final Map<String, double> _today = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(repositoryProvider);
      final habits = await repo.getHabits(includeInactive: _showArchived);
      final now = DateTime.now();
      final totals = <String, double>{};
      for (final h in habits) {
        final id = h['id'] as String;
        final logs = await repo.getHabitLogs(id, from: now, to: now);
        totals[id] = logs.isEmpty
            ? 0
            : (logs.first['quantity'] as num).toDouble();
      }
      if (!mounted) return;
      setState(() {
        _habits = habits;
        _today
          ..clear()
          ..addAll(totals);
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _loading = false);
        showOrvaError(context, error);
      }
    }
  }

  Future<void> _edit([Map<String, Object?>? habit]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _HabitEditorDialog(habit: habit),
    );
    if (saved == true) await _load();
  }

  Future<void> _register(Map<String, Object?> habit) async {
    final id = habit['id'] as String;
    final initial = _today[id] ?? 0;
    final ctrl = TextEditingController(
      text: initial == initial.roundToDouble()
          ? initial.round().toString()
          : initial.toString(),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Registrar ${habit['name']}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: habit['unit'] as String? ?? 'quantidade',
            helperText: 'O valor substitui o registro de hoje.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) {
      ctrl.dispose();
      return;
    }
    final qty = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
    ctrl.dispose();
    if (qty == null || !qty.isFinite || qty < 0) {
      showOrvaMessage(context, 'Informe uma quantidade válida.');
      return;
    }
    try {
      await runGamificationAction(context, ref, () async {
        await ref
            .read(repositoryProvider)
            .logHabit(habitId: id, date: DateTime.now(), quantity: qty);
      });
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _toggleDone(Map<String, Object?> habit) async {
    final id = habit['id'] as String;
    final target = (habit['target_value'] as num?)?.toDouble();
    final today = _today[id] ?? 0;
    final done = target != null && target > 0 ? today >= target : today > 0;
    try {
      await runGamificationAction(context, ref, () async {
        await ref
            .read(repositoryProvider)
            .setHabitDone(
              habitId: id,
              date: DateTime.now(),
              targetValue: target,
              done: !done,
            );
      });
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _showHistory(Map<String, Object?> habit) async {
    final repo = ref.read(repositoryProvider);
    final now = DateTime.now();
    final month = DateTime(now.year, now.month, 1);
    final logs = await repo.getHabitLogs(
      habit['id'] as String,
      from: month,
      to: DateTime(now.year, now.month + 1, 0),
    );
    if (!mounted) return;
    final logsByDate = <String, double>{
      for (final row in logs)
        row['log_date'] as String: (row['quantity'] as num?)?.toDouble() ?? 0,
    };
    final history = buildHabitMonthHistory(
      activeWeekdays: _parseDays(habit['active_days_json']),
      startDate: DateTime.tryParse(habit['start_date'] as String? ?? ''),
      paused: intValue(habit['is_paused'], 0) == 1,
      month: month,
      today: now,
      logsByDate: logsByDate,
      target: (habit['target_value'] as num?)?.toDouble(),
    );
    final firstWeekday = month.weekday;
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Histórico de ${habit['name']}'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${now.year} · ${history.completed} de '
                '${history.eligible} dias no alvo',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 7,
                mainAxisSpacing: 5,
                crossAxisSpacing: 5,
                children: [
                  for (var i = 0; i < firstWeekday - 1; i++)
                    const SizedBox.shrink(),
                  for (var index = 0; index < history.days.length; index++)
                    Tooltip(
                      message:
                          'Dia ${index + 1}: '
                          '${_dayStatusLabel(history.days[index])}',
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _dayStatusColor(history.days[index]),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Verde: concluído no alvo. Cinza: dia agendado sem conclusão. '
                'Sem cor: não agendado ou futuro.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _setArchived(Map<String, Object?> habit, bool archived) async {
    try {
      await ref
          .read(repositoryProvider)
          .setHabitActive(habit['id'] as String, !archived);
      await _load();
      if (mounted) {
        showOrvaMessage(
          context,
          archived ? 'Hábito arquivado.' : 'Hábito restaurado.',
        );
      }
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _delete(Map<String, Object?> habit) async {
    final ok = await confirmAction(
      context,
      title: 'Excluir hábito?',
      message: 'O hábito e todo o histórico de registros serão removidos.',
      actionLabel: 'Excluir',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(repositoryProvider).deleteHabit(habit['id'] as String);
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  String _activeDaysLabel(Object? raw) {
    final days = _parseDays(raw);
    if (days.isEmpty) return 'Todos os dias';
    if (days.length == 7) return 'Todos os dias';
    if (days.length == 5 && [1, 2, 3, 4, 5].every(days.contains)) {
      return 'Seg a Sex';
    }
    return [
      for (final day in days.toList()..sort()) _weekdayLabels[day] ?? '$day',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hábitos')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'habits-create',
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Novo hábito'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Ativos')),
                  ButtonSegment(value: true, label: Text('Arquivados')),
                ],
                selected: {_showArchived},
                showSelectedIcon: false,
                onSelectionChanged: (value) {
                  setState(() => _showArchived = value.first);
                  _load();
                },
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _habits.isEmpty
                  ? ListView(
                      children: [
                        OrvaEmptyState(
                          icon: Icons.track_changes_outlined,
                          title: _showArchived
                              ? 'Nenhum hábito arquivado'
                              : 'Nenhum hábito ainda',
                          message: _showArchived
                              ? 'Hábitos arquivados preservam o histórico de registros.'
                              : 'Crie um hábito e marque como feito direto na tela inicial.',
                          actionLabel: _showArchived ? null : 'Criar hábito',
                          onAction: _showArchived ? null : () => _edit(),
                        ),
                      ],
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                        itemCount: _habits.length,
                        itemBuilder: (context, index) =>
                            _habitCard(context, _habits[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _habitCard(BuildContext context, Map<String, Object?> h) {
    final id = h['id'] as String;
    final today = _today[id] ?? 0;
    final target = (h['target_value'] as num?)?.toDouble();
    final hasTarget = target != null && target > 0;
    final done = hasTarget ? today >= target : today > 0;
    final progress = hasTarget ? (today / target).clamp(0.0, 1.0) : null;
    final archived = intValue(h['is_active'], 1) == 0;
    final unit = h['unit'] as String? ?? 'vezes';
    final category = (h['category'] as String?)?.trim() ?? '';
    final quantityText = _formatQuantity(today);
    final targetText = hasTarget ? _formatQuantity(target) : null;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${h['name']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          '$quantityText${targetText != null ? ' de $targetText' : ''} $unit hoje',
                          if ((h['habit_kind'] as String? ?? 'positive') ==
                              'reduction')
                            'Reduzir'
                          else
                            'Construir',
                          if (intValue(h['is_paused'], 0) == 1) 'Pausado',
                          if ((h['weekly_target'] as num?) != null)
                            'meta semanal ${(h['weekly_target'] as num).toInt()}',
                          if (category.isNotEmpty) category,
                          _activeDaysLabel(h['active_days_json']),
                        ].join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (!archived)
                  IconButton(
                    tooltip: done
                        ? 'Desmarcar hábito de hoje'
                        : 'Marcar como feito hoje',
                    onPressed: () => _toggleDone(h),
                    icon: Icon(
                      done
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: done ? OrvaColors.success : OrvaColors.primary,
                    ),
                  ),
                PopupMenuButton<String>(
                  tooltip: 'Ações do hábito',
                  onSelected: (choice) {
                    if (choice == 'register') _register(h);
                    if (choice == 'history') _showHistory(h);
                    if (choice == 'edit') _edit(h);
                    if (choice == 'archive') _setArchived(h, true);
                    if (choice == 'restore') _setArchived(h, false);
                    if (choice == 'delete') _delete(h);
                  },
                  itemBuilder: (_) => [
                    if (!archived)
                      const PopupMenuItem(
                        value: 'register',
                        child: Text('Registrar quantidade'),
                      ),
                    const PopupMenuItem(
                      value: 'history',
                      child: Text('Histórico do mês'),
                    ),
                    const PopupMenuItem(value: 'edit', child: Text('Editar')),
                    if (!archived)
                      const PopupMenuItem(
                        value: 'archive',
                        child: Text('Arquivar'),
                      ),
                    if (archived)
                      const PopupMenuItem(
                        value: 'restore',
                        child: Text('Restaurar'),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Excluir hábito'),
                    ),
                  ],
                ),
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    color: done ? OrvaColors.success : OrvaColors.primary,
                    backgroundColor: OrvaColors.primary100,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HabitEditorDialog extends ConsumerStatefulWidget {
  const _HabitEditorDialog({this.habit});
  final Map<String, Object?>? habit;

  @override
  ConsumerState<_HabitEditorDialog> createState() => _HabitEditorDialogState();
}

class _HabitEditorDialogState extends ConsumerState<_HabitEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _unit;
  late final TextEditingController _target;
  late final TextEditingController _category;
  late final TextEditingController _weeklyTarget;
  late Set<int> _activeDays;
  String _kind = 'positive';
  bool _paused = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final habit = widget.habit;
    _name = TextEditingController(text: habit?['name'] as String? ?? '');
    _unit = TextEditingController(text: habit?['unit'] as String? ?? 'vezes');
    final target = (habit?['target_value'] as num?)?.toDouble();
    _target = TextEditingController(
      text: target == null ? '' : _formatQuantity(target),
    );
    _category = TextEditingController(
      text: habit?['category'] as String? ?? '',
    );
    _weeklyTarget = TextEditingController(
      text: (habit?['weekly_target'] as num?)?.toInt().toString() ?? '',
    );
    _activeDays = _parseDays(habit?['active_days_json']);
    _kind = habit?['habit_kind'] as String? ?? 'positive';
    _paused = intValue(habit?['is_paused'], 0) == 1;
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _target.dispose();
    _category.dispose();
    _weeklyTarget.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      showOrvaMessage(context, 'Informe o nome do hábito.');
      return;
    }
    final rawTarget = _target.text.trim().replaceAll(',', '.');
    final target = rawTarget.isEmpty ? null : double.tryParse(rawTarget);
    if (rawTarget.isNotEmpty &&
        (target == null || !target.isFinite || target <= 0)) {
      showOrvaMessage(context, 'A meta deve ser maior que zero.');
      return;
    }
    final unit = _unit.text.trim().isEmpty ? 'vezes' : _unit.text.trim();
    final weeklyRaw = _weeklyTarget.text.trim();
    final weeklyTarget = weeklyRaw.isEmpty ? null : int.tryParse(weeklyRaw);
    if (weeklyRaw.isNotEmpty && (weeklyTarget == null || weeklyTarget <= 0)) {
      showOrvaMessage(
        context,
        'A meta semanal deve ser um número maior que zero.',
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .saveHabit(
            id: widget.habit?['id'] as String?,
            name: name,
            unit: unit,
            targetValue: target,
            category: _category.text.trim(),
            activeDays: _activeDays.toList()..sort(),
            kind: _kind,
            weeklyTarget: weeklyTarget,
            startDate: widget.habit?['start_date'] as String?,
            paused: _paused,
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
    return AlertDialog(
      title: Text(widget.habit == null ? 'Novo hábito' : 'Editar hábito'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Nome *'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _unit,
                      decoration: const InputDecoration(
                        labelText: 'Unidade',
                        hintText: 'vezes, páginas, min',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _target,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Meta diária (opcional)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _category,
                decoration: const InputDecoration(labelText: 'Categoria'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _kind,
                decoration: const InputDecoration(labelText: 'Tipo de hábito'),
                items: const [
                  DropdownMenuItem(
                    value: 'positive',
                    child: Text('Construir (hábito positivo)'),
                  ),
                  DropdownMenuItem(
                    value: 'reduction',
                    child: Text('Reduzir (menos frequência)'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _kind = value ?? 'positive'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _weeklyTarget,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Meta semanal (opcional)',
                  helperText: 'Veja o progresso no histórico do mês.',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hábito pausado'),
                subtitle: const Text('O histórico é preservado.'),
                value: _paused,
                onChanged: (value) => setState(() => _paused = value),
              ),
              const SizedBox(height: 8),
              Text(
                'Dias ativos',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var day = 1; day <= 7; day++)
                    FilterChip(
                      label: Text(_weekdayLabels[day]!),
                      selected: _activeDays.contains(day),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _activeDays.add(day);
                        } else {
                          _activeDays.remove(day);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () =>
                        setState(() => _activeDays = {1, 2, 3, 4, 5, 6, 7}),
                    child: const Text('Todos os dias'),
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => _activeDays = {1, 2, 3, 4, 5}),
                    child: const Text('Seg a Sex'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _activeDays.clear()),
                    child: const Text('Limpar'),
                  ),
                ],
              ),
              Text(
                'Sem dias marcados, o hábito vale todos os dias. A meta diária define quando ele conta como feito.',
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
}

Set<int> _parseDays(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) return <int>{};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<num>()
          .map((value) => value.toInt())
          .where((value) => value >= 1 && value <= 7)
          .toSet();
    }
  } on FormatException {
    // Malformed preference falls back to every day.
  }
  return <int>{};
}

String _formatQuantity(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toStringAsFixed(1).replaceAll('.', ',');
}

String _dayStatusLabel(HabitDayStatus status) => switch (status) {
  HabitDayStatus.completed => 'concluído',
  HabitDayStatus.notCompleted => 'agendado sem conclusão',
  HabitDayStatus.future => 'futuro',
  HabitDayStatus.notScheduled => 'não agendado',
};

Color _dayStatusColor(HabitDayStatus status) => switch (status) {
  HabitDayStatus.completed => OrvaColors.success.withValues(alpha: 0.35),
  HabitDayStatus.notCompleted => OrvaColors.tertiaryText.withValues(
    alpha: 0.18,
  ),
  HabitDayStatus.future => OrvaColors.primary.withValues(alpha: 0.10),
  HabitDayStatus.notScheduled => Colors.transparent,
};
