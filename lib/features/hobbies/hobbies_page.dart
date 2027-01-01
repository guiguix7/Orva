import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/database/orva_repository.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/widgets/orva_widgets.dart';
import '../journey/gamification_feedback.dart';

class HobbiesPage extends ConsumerStatefulWidget {
  const HobbiesPage({super.key});
  @override
  ConsumerState<HobbiesPage> createState() => _HobbiesPageState();
}

class _HobbiesPageState extends ConsumerState<HobbiesPage> {
  bool _loading = true;
  List<Map<String, Object?>> _hobbies = [];
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final hobbies = await ref
          .read(repositoryProvider)
          .getWeeklyHobbyMinutes(
            date: DateTime.now(),
            includeArchived: _showArchived,
          );
      if (!mounted) return;
      setState(() {
        _hobbies = hobbies;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _loading = false);
        showOrvaError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'hobbies-create',
        onPressed: () async {
          await showHobbyEditor(context, ref);
          await _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Novo hobby'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const OrvaPageHeader(
              title: 'Hobbies',
              subtitle: 'Tempo realizado, meta semanal e tempo diário encaixado na rotina.',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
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
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _hobbies.isEmpty
                  ? ListView(
                      children: [
                        OrvaEmptyState(
                          icon: Icons.sports_esports_outlined,
                          title: _showArchived
                              ? 'Nenhum hobby arquivado'
                              : 'Abra espaço para o que você gosta',
                          message: _showArchived
                              ? 'Hobbies arquivados aparecerão aqui com seu histórico de sessões.'
                              : 'Cadastre um hobby, defina um tempo por dia e deixe o Orva encaixar na sua rotina.',
                          actionLabel: _showArchived ? null : 'Adicionar hobby',
                          onAction: _showArchived
                              ? null
                              : () async {
                                  await showHobbyEditor(context, ref);
                                  await _load();
                                },
                        ),
                      ],
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                        itemCount: _hobbies.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final hobby = _hobbies[index];
                          final actual = intValue(hobby['actual_minutes']);
                          final target = hobby['weekly_target_minutes'] as num?;
                          final ratio = target == null || target == 0
                              ? null
                              : (actual / target.toDouble()).clamp(0.0, 1.0);
                          final targetMinutes = target?.toInt();
                          final dailyMinutes = (hobby['daily_minutes'] as num?)
                              ?.toInt();
                          final scheduleStart =
                              (hobby['schedule_start_minute'] as num?)?.toInt();
                          final isArchived = intValue(hobby['is_active']) == 0;
                          return OrvaSurface(
                            onTap: () async {
                              await _showHobbyDetails(hobby);
                              await _load();
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: OrvaColors.terracotta.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      child: const Icon(
                                        Icons.sports_esports_outlined,
                                        color: OrvaColors.terracotta,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${hobby['name']}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          if ((hobby['category'] as String?)
                                                  ?.isNotEmpty ==
                                              true)
                                            Text(
                                              '${hobby['category']}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      formatMinutes(actual),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: OrvaColors.terracotta,
                                          ),
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (choice) async {
                                        if (choice == 'edit') {
                                          await showHobbyEditor(
                                            context,
                                            ref,
                                            hobby: hobby,
                                          );
                                          await _load();
                                        }
                                        if (choice == 'session') {
                                          await showHobbySessionEditor(
                                            context,
                                            ref,
                                            hobby,
                                          );
                                          await _load();
                                        }
                                        if (choice == 'archive') {
                                          final ok = await confirmAction(
                                            context,
                                            title: 'Arquivar hobby?',
                                            message: 'O hobby sairá da lista ativa e da rotina. O histórico de sessões será preservado.',
                                            actionLabel: 'Arquivar',
                                          );
                                          if (ok) {
                                            await ref
                                                .read(repositoryProvider)
                                                .archiveHobby(
                                                  hobby['id'] as String,
                                                );
                                            await _load();
                                          }
                                        }
                                        if (choice == 'restore') {
                                          await ref
                                              .read(repositoryProvider)
                                              .setHobbyActive(
                                                hobby['id'] as String,
                                                true,
                                              );
                                          await _load();
                                        }
                                        if (choice == 'delete') {
                                          final ok = await confirmAction(
                                            context,
                                            title: 'Excluir hobby e sessões?',
                                            message: 'O hobby, o horário na rotina e todos os registros de tempo associados serão removidos permanentemente.',
                                            actionLabel: 'Excluir',
                                            destructive: true,
                                          );
                                          if (ok) {
                                            await ref
                                                .read(repositoryProvider)
                                                .deleteHobby(
                                                  hobby['id'] as String,
                                                );
                                            await _load();
                                          }
                                        }
                                      },
                                      itemBuilder: (_) => [
                                        if (!isArchived)
                                          const PopupMenuItem(
                                            value: 'session',
                                            child: Text('Registrar sessão'),
                                          ),
                                        const PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Editar'),
                                        ),
                                        if (isArchived)
                                          const PopupMenuItem(
                                            value: 'restore',
                                            child: Text('Restaurar hobby'),
                                          ),
                                        if (!isArchived)
                                          const PopupMenuItem(
                                            value: 'archive',
                                            child: Text('Arquivar'),
                                          ),
                                        const PopupMenuItem(
                                          value: 'delete',
                                          child: Text(
                                            'Excluir hobby e sessões',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                if ((hobby['description'] as String?)
                                        ?.isNotEmpty ==
                                    true) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    '${hobby['description']}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ],
                                const SizedBox(height: 16),
                                if (ratio != null &&
                                    target != null &&
                                    targetMinutes != null) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: ratio,
                                            minHeight: 6,
                                            color: OrvaColors.terracotta,
                                            backgroundColor:
                                                OrvaColors.terracottaLight,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        '${((actual / target.toDouble()) * 100).round()}% da meta',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    'Meta semanal: ${formatMinutes(targetMinutes)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ] else
                                  Text(
                                    'Sem meta semanal definida · toque para ver o histórico',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                if (dailyMinutes != null &&
                                    dailyMinutes > 0) ...[
                                  const SizedBox(height: 7),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.event_repeat_rounded,
                                        size: 15,
                                        color: OrvaColors.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          scheduleStart == null
                                              ? '${formatMinutes(dailyMinutes)} por dia na rotina'
                                              : 'Todos os dias às ${formatClock(scheduleStart)} · ${formatMinutes(dailyMinutes)}/dia',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showHobbyDetails(Map<String, Object?> hobby) async {
    final repo = ref.read(repositoryProvider);
    var sessions = await repo.getHobbySessions(hobby['id'] as String);
    var blocks = await repo.getHobbyRoutineBlocks(hobby['id'] as String);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final firstBlock = blocks.isEmpty ? null : blocks.first;
          final start = (firstBlock?['start_minute'] as num?)?.toInt();
          final duration = firstBlock == null
              ? null
              : intValue(firstBlock['end_minute']) -
                    intValue(firstBlock['start_minute']);
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.72,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${hobby['name']}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'As sessões registradas são tempo realizado; metas de tempo não medem domínio da habilidade.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (firstBlock != null &&
                        start != null &&
                        duration != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: OrvaColors.primary100.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.event_repeat_rounded,
                              size: 18,
                              color: OrvaColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Rotina: todos os dias às ${formatClock(start)} · ${formatMinutes(duration)}/dia',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                final ok = await confirmAction(
                                  context,
                                  title: 'Remover da rotina?',
                                  message: 'Os blocos diários deste hobby sairão da rotina. As sessões registradas continuam.',
                                  actionLabel: 'Remover',
                                );
                                if (!ok) return;
                                await repo.clearHobbySchedule(
                                  hobby['id'] as String,
                                );
                                blocks = await repo.getHobbyRoutineBlocks(
                                  hobby['id'] as String,
                                );
                                if (sheetContext.mounted) {
                                  setSheetState(() {});
                                }
                              },
                              child: const Text('Remover'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Histórico de sessões',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (intValue(hobby['is_active']) == 1)
                          FilledButton.icon(
                            onPressed: () async {
                              await showHobbySessionEditor(context, ref, hobby);
                              sessions = await repo.getHobbySessions(
                                hobby['id'] as String,
                              );
                              if (sheetContext.mounted) setSheetState(() {});
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Registrar'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (sessions.isEmpty)
                      const Expanded(
                        child: OrvaEmptyState(
                          icon: Icons.timer_outlined,
                          title: 'Nenhuma sessão registrada',
                          message: 'Registre a duração de uma atividade quando ela acontecer.',
                          compact: true,
                        ),
                      )
                    else
                      Expanded(
                        child: ListView.separated(
                          itemCount: sessions.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final session = sessions[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.timer_outlined,
                                color: OrvaColors.terracotta,
                              ),
                              title: Text(
                                formatMinutes(
                                  intValue(session['duration_minutes']),
                                ),
                              ),
                              subtitle: Text(
                                '${session['session_date']}${(session['note'] as String?)?.isNotEmpty == true ? ' · ${session['note']}' : ''}',
                              ),
                              trailing: Wrap(
                                children: [
                                  if (intValue(hobby['is_active']) == 1)
                                    IconButton(
                                      tooltip: 'Editar sessão',
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () async {
                                        await showHobbySessionEditor(
                                          context,
                                          ref,
                                          hobby,
                                          session: session,
                                        );
                                        sessions = await repo.getHobbySessions(
                                          hobby['id'] as String,
                                        );
                                        if (sheetContext.mounted) {
                                          setSheetState(() {});
                                        }
                                      },
                                    ),
                                  IconButton(
                                    tooltip: 'Excluir sessão',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: OrvaColors.error,
                                    ),
                                    onPressed: () async {
                                      final ok = await confirmAction(
                                        context,
                                        title: 'Excluir sessão?',
                                        message: 'Este registro de tempo será removido.',
                                        actionLabel: 'Excluir',
                                        destructive: true,
                                      );
                                      if (ok) {
                                        await repo.deleteHobbySession(
                                          session['id'] as String,
                                        );
                                        sessions = await repo.getHobbySessions(
                                          hobby['id'] as String,
                                        );
                                        if (sheetContext.mounted) {
                                          setSheetState(() {});
                                        }
                                      }
                                    },
                                  ),
                                ],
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
          );
        },
      ),
    );
  }
}

Future<bool?> showHobbyEditor(
  BuildContext context,
  WidgetRef ref, {
  Map<String, Object?>? hobby,
}) async {
  final blocks = hobby == null
      ? const <Map<String, Object?>>[]
      : await ref
            .read(repositoryProvider)
            .getHobbyRoutineBlocks(hobby['id'] as String);
  if (!context.mounted) return null;
  return showDialog<bool>(
    context: context,
    builder: (_) => _HobbyEditorDialog(hobby: hobby, blocks: blocks),
  );
}

class _HobbyEditorDialog extends ConsumerStatefulWidget {
  const _HobbyEditorDialog({this.hobby, required this.blocks});
  final Map<String, Object?>? hobby;
  final List<Map<String, Object?>> blocks;

  @override
  ConsumerState<_HobbyEditorDialog> createState() => _HobbyEditorDialogState();
}

class _HobbyEditorDialogState extends ConsumerState<_HobbyEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _category;
  late final TextEditingController _target;
  late final TextEditingController _daily;
  String _scheduleMode = 'auto';
  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final hobby = widget.hobby;
    _name = TextEditingController(text: hobby?['name'] as String? ?? '');
    _description = TextEditingController(
      text: hobby?['description'] as String? ?? '',
    );
    _category = TextEditingController(
      text: hobby?['category'] as String? ?? '',
    );
    _target = TextEditingController(
      text: hobby?['weekly_target_minutes']?.toString() ?? '',
    );
    final firstBlock = widget.blocks.isEmpty ? null : widget.blocks.first;
    if (firstBlock != null) {
      final start = intValue(firstBlock['start_minute']);
      final end = intValue(firstBlock['end_minute']);
      final duration = end - start;
      _daily = TextEditingController(
        text: duration > 0 ? duration.toString() : '',
      );
      _scheduleMode = 'fixed';
      _startTime = TimeOfDay(hour: start ~/ 60, minute: start % 60);
    } else {
      _daily = TextEditingController();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _category.dispose();
    _target.dispose();
    _daily.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null && mounted) {
      setState(() => _startTime = picked);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      showOrvaMessage(context, 'Informe o nome do hobby.');
      return;
    }
    final rawTarget = _target.text.trim();
    final target = rawTarget.isEmpty ? null : int.tryParse(rawTarget);
    if (rawTarget.isNotEmpty && (target == null || target < 0)) {
      showOrvaMessage(context, 'Use minutos inteiros na meta semanal.');
      return;
    }
    final rawDaily = _daily.text.trim();
    int? daily;
    if (rawDaily.isNotEmpty) {
      daily = int.tryParse(rawDaily);
      if (daily == null || daily <= 0) {
        showOrvaMessage(context, 'Informe minutos por dia maiores que zero.');
        return;
      }
      if (daily > 1440) {
        showOrvaMessage(context, 'O tempo por dia deve ficar em até 24 horas.');
        return;
      }
      if (_scheduleMode == 'fixed' &&
          _startTime.hour * 60 + _startTime.minute + daily > 1440) {
        showOrvaMessage(context, 'O bloco precisa terminar no mesmo dia.');
        return;
      }
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .saveHobby(
            id: widget.hobby?['id'] as String?,
            name: name,
            description: _description.text,
            category: _category.text,
            weeklyTargetMinutes: target,
            dailyMinutes: daily,
            preferredStartMinute: daily != null && _scheduleMode == 'fixed'
                ? _startTime.hour * 60 + _startTime.minute
                : null,
            autoSchedule: daily != null && _scheduleMode == 'auto',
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
    final hasDaily = _daily.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.hobby == null ? 'Novo hobby' : 'Editar hobby'),
      content: SizedBox(
        width: 420,
        child: Form(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Nome *'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  decoration: const InputDecoration(
                    labelText: 'Descrição (opcional)',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _category,
                  decoration: const InputDecoration(
                    labelText: 'Categoria personalizada (opcional)',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _target,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Meta semanal em minutos (opcional)',
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Tempo por dia na rotina',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _daily,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Minutos por dia (opcional)',
                    helperText: 'Ex.: 30 = 30 min por dia · 90 = 1h30',
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final minutes in const [15, 30, 60, 90, 120])
                      ChoiceChip(
                        label: Text(
                          minutes >= 60 && minutes % 60 == 0
                              ? '${minutes ~/ 60}h'
                              : '${minutes}min',
                        ),
                        selected: _daily.text.trim() == '$minutes',
                        onSelected: (_) => setState(() {
                          _daily.text = '$minutes';
                        }),
                      ),
                  ],
                ),
                if (hasDaily) ...[
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'auto', label: Text('Automático')),
                      ButtonSegment(value: 'fixed', label: Text('Horário')),
                    ],
                    selected: {_scheduleMode},
                    showSelectedIcon: false,
                    onSelectionChanged: (value) =>
                        setState(() => _scheduleMode = value.first),
                  ),
                  const SizedBox(height: 8),
                  if (_scheduleMode == 'auto')
                    Text(
                      'O Orva escolhe um horário livre na rotina e encaixa o bloco todos os dias.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _pickTime,
                        icon: const Icon(Icons.schedule_rounded, size: 18),
                        label: Text(
                          'Todos os dias às ${_startTime.hour.toString().padLeft(2, '0')}:${_startTime.minute.toString().padLeft(2, '0')}',
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 8),
                Text(
                  'O progresso usa apenas sessões que você registrar. O horário criado fica na rotina e aparece na Agenda.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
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

Future<bool?> showHobbySessionEditor(
  BuildContext context,
  WidgetRef ref,
  Map<String, Object?> hobby, {
  Map<String, Object?>? session,
}) async {
  final repo = ref.read(repositoryProvider);
  final duration = TextEditingController(
    text: session?['duration_minutes']?.toString() ?? '',
  );
  final note = TextEditingController(text: session?['note'] as String? ?? '');
  DateTime date =
      DateTime.tryParse(session?['session_date'] as String? ?? '') ??
      DateTime.now();
  final key = GlobalKey<FormState>();
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(
          session == null
              ? 'Registrar sessão · ${hobby['name']}'
              : 'Editar sessão · ${hobby['name']}',
        ),
        content: SizedBox(
          width: 420,
          child: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: duration,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Duração em minutos *',
                    hintText: 'Ex.: 45',
                  ),
                  validator: (value) =>
                      int.tryParse(value ?? '') == null ||
                          int.parse(value!) <= 0
                      ? 'Informe minutos maiores que zero.'
                      : null,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setState(() => date = d);
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(DateFormat('dd/MM/yyyy').format(date)),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: note,
                  decoration: const InputDecoration(
                    labelText: 'Observação opcional',
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              if (!key.currentState!.validate()) return;
              try {
                await runGamificationAction(dialogContext, ref, () async {
                  await repo.addHobbySession(
                    id: session?['id'] as String?,
                    hobbyId: hobby['id'] as String,
                    sessionDate: repo.dateKey(date),
                    durationMinutes: int.parse(duration.text),
                    note: note.text,
                  );
                });
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext, true);
                }
              } catch (error) {
                if (dialogContext.mounted) {
                  showOrvaError(dialogContext, error);
                }
              }
            },
            child: Text(session == null ? 'Salvar sessão' : 'Atualizar sessão'),
          ),
        ],
      ),
    ),
  );
  duration.dispose();
  note.dispose();
  return result;
}
