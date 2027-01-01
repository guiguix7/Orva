import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/behaviors_repository.dart';
import '../../core/database/orva_repository.dart';
import '../../core/domain/behavior_analytics.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/widgets/orva_widgets.dart';

const _weekdayNames = <int, String>{
  1: 'segunda',
  2: 'terça',
  3: 'quarta',
  4: 'quinta',
  5: 'sexta',
  6: 'sábado',
  7: 'domingo',
};

class BehaviorsPage extends ConsumerStatefulWidget {
  const BehaviorsPage({super.key});
  @override
  ConsumerState<BehaviorsPage> createState() => _BehaviorsPageState();
}

class _BehaviorsEntry {
  const _BehaviorsEntry({required this.behavior, required this.analytics});
  final Map<String, Object?> behavior;
  final BehaviorAnalytics analytics;
}

class _BehaviorsPageState extends ConsumerState<BehaviorsPage> {
  bool _loading = true;
  bool _showArchived = false;
  List<_BehaviorsEntry> _entries = [];
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    setState(() => _loading = true);
    try {
      final repo = ref.read(repositoryProvider);
      final behaviors = await repo.getBehaviors(includeArchived: _showArchived);
      final entries = <_BehaviorsEntry>[];
      for (final behavior in behaviors) {
        final id = behavior['id'] as String;
        entries.add(
          _BehaviorsEntry(
            behavior: behavior,
            analytics: buildBehaviorAnalytics(
              occurrences: await repo.getBehaviorOccurrences(id),
              urges: await repo.getBehaviorUrges(id),
              now: DateTime.now(),
              baselineFrequency: (behavior['baseline_frequency'] as num?)
                  ?.toDouble(),
              targetFrequency: (behavior['target_frequency'] as num?)
                  ?.toDouble(),
            ),
          ),
        );
      }
      if (!mounted || token != _loadToken) return;
      setState(() {
        _entries = entries;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || token != _loadToken) return;
      setState(() => _loading = false);
      showOrvaError(context, error);
    }
  }

  Future<void> _edit([Map<String, Object?>? behavior]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BehaviorEditorDialog(behavior: behavior),
    );
    if (saved == true) await _load();
  }

  Future<void> _logUrge(Map<String, Object?> behavior) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _UrgeDialog(behaviorId: behavior['id'] as String),
    );
    if (ok == true) await _load();
  }

  Future<void> _logOccurrence(Map<String, Object?> behavior) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _OccurrenceDialog(behaviorId: behavior['id'] as String),
    );
    if (ok == true) await _load();
  }

  Future<void> _setStatus(Map<String, Object?> behavior, String status) async {
    try {
      await ref
          .read(repositoryProvider)
          .setBehaviorStatus(behavior['id'] as String, status);
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _delete(Map<String, Object?> behavior) async {
    final ok = await confirmAction(
      context,
      title: 'Excluir comportamento?',
      message:
          '“${behavior['name']}” e todos os registros de vontades e ocorrências '
          'serão apagados deste dispositivo.',
      actionLabel: 'Excluir',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref
          .read(repositoryProvider)
          .deleteBehavior(behavior['id'] as String);
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  void _showDetails(_BehaviorsEntry entry) {
    final a = entry.analytics;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Text(
              '${entry.behavior['name']}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              '${behaviorTypeLabel(entry.behavior['behavior_type'] as String? ?? 'reduce')} · '
              '${behaviorStatusLabel(entry.behavior['status'] as String? ?? 'active')}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            _detailRow('Ocorrências (total)', '${a.totalOccurrences}'),
            _detailRow('Últimos 7 dias', '${a.last7Occurrences}'),
            _detailRow('Últimos 30 dias', '${a.last30Occurrences}'),
            _detailRow(
              'Maior intervalo entre ocorrências',
              a.longestIntervalDays == null
                  ? 'Sem dados suficientes'
                  : '${a.longestIntervalDays} dia(s)',
            ),
            _detailRow(
              'Frequência inicial (por semana)',
              a.baselineFrequency == null
                  ? 'Não informada'
                  : _formatNumber(a.baselineFrequency!),
            ),
            _detailRow(
              'Meta (por semana)',
              a.targetFrequency == null
                  ? 'Não informada'
                  : _formatNumber(a.targetFrequency!),
            ),
            if (a.targetFrequency != null)
              _detailRow(
                'Meta da última semana',
                a.meetsTarget
                    ? 'Dentro da meta'
                    : 'Acima da meta (${a.last7Occurrences} ocorrência(s))',
              ),
            if (a.weeklyChangeFromBaseline != null)
              _detailRow(
                'Comparação com a frequência inicial',
                a.weeklyChangeFromBaseline! <= 0
                    ? 'Abaixo ou igual à inicial'
                    : 'Acima da inicial',
              ),
            _detailRow(
              'Dia mais recorrente',
              a.topWeekday == null
                  ? 'Sem dados'
                  : _weekdayNames[a.topWeekday] ?? '${a.topWeekday}',
            ),
            _detailRow(
              'Horário mais recorrente',
              a.topHour == null
                  ? 'Sem dados'
                  : '${a.topHour!.toString().padLeft(2, '0')}:00',
            ),
            _detailRow(
              'Gatilhos mais identificados',
              a.topTriggers.isEmpty
                  ? 'Nenhum gatilho registrado'
                  : a.topTriggers
                        .map((e) => '${e.key} (${e.value})')
                        .join(', '),
            ),
            _detailRow('Vontades registradas', '${a.urgeCount}'),
            _detailRow('Vontades em que agiu', '${a.actedUrgeCount}'),
            _detailRow(
              'Intensidade média das vontades',
              a.averageUrgeIntensity == null
                  ? 'Sem dados'
                  : a.averageUrgeIntensity!.toStringAsFixed(1),
            ),
            if ((entry.behavior['motivation'] as String? ?? '')
                .trim()
                .isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Motivo para mudar',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text('${entry.behavior['motivation']}'),
            ],
            if ((entry.behavior['replacement_strategy'] as String? ?? '')
                .trim()
                .isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Estratégia de substituição',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text('${entry.behavior['replacement_strategy']}'),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comportamentos'),
        actions: [
          IconButton(
            tooltip: _showArchived ? 'Ver ativos' : 'Ver arquivados',
            icon: Icon(
              _showArchived
                  ? Icons.visibility_outlined
                  : Icons.archive_outlined,
            ),
            onPressed: () {
              setState(() => _showArchived = !_showArchived);
              _load();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'behaviors-create',
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Novo comportamento'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _entries.isEmpty
            ? ListView(
                children: [
                  OrvaEmptyState(
                    icon: Icons.psychology_outlined,
                    title: _showArchived
                        ? 'Nenhum comportamento arquivado'
                        : 'Nenhum comportamento ainda',
                    message:
                        'Cadastre um comportamento que você quer reduzir, '
                        'limitar ou evitar. Os registros ficam somente neste '
                        'dispositivo.',
                    actionLabel: _showArchived ? null : 'Criar',
                    onAction: _showArchived ? null : () => _edit(),
                  ),
                ],
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  children: [
                    Text(
                      'Privado por padrão: estes dados não aparecem em widgets, '
                      'notificações, logs, XP ou Chama. O banco local não é '
                      'criptografado em repouso.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    for (final entry in _entries) _card(context, entry),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _card(BuildContext context, _BehaviorsEntry entry) {
    final b = entry.behavior;
    final a = entry.analytics;
    final status = b['status'] as String? ?? 'active';
    final active = status == 'active';
    final target = a.targetFrequency;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OrvaSurface(
        onTap: () => _showDetails(entry),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${b['name']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Ações do comportamento',
                  onSelected: (choice) {
                    if (choice == 'edit') _edit(b);
                    if (choice == 'pause') _setStatus(b, 'paused');
                    if (choice == 'resume') _setStatus(b, 'active');
                    if (choice == 'archive') _setStatus(b, 'archived');
                    if (choice == 'delete') _delete(b);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Editar')),
                    if (active)
                      const PopupMenuItem(
                        value: 'pause',
                        child: Text('Pausar'),
                      ),
                    if (status == 'paused')
                      const PopupMenuItem(
                        value: 'resume',
                        child: Text('Retomar'),
                      ),
                    if (status != 'archived')
                      const PopupMenuItem(
                        value: 'archive',
                        child: Text('Arquivar'),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Excluir permanentemente'),
                    ),
                  ],
                ),
              ],
            ),
            Text(
              [
                behaviorTypeLabel(b['behavior_type'] as String? ?? 'reduce'),
                behaviorStatusLabel(status),
                '${a.last7Occurrences} ocorrência(s) em 7 dias',
                if (target != null) 'meta ${_formatNumber(target)} por semana',
              ].join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (active) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _logUrge(b),
                    icon: const Icon(Icons.bolt_outlined, size: 16),
                    label: const Text('Vontade'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _logOccurrence(b),
                    icon: const Icon(Icons.monitor_heart_outlined, size: 16),
                    label: const Text('Ocorrência'),
                  ),
                ],
              ),
            ],
            if (target != null) ...[
              const SizedBox(height: 6),
              Text(
                a.meetsTarget
                    ? 'Dentro da meta da última semana.'
                    : 'Acima da meta na última semana.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: a.meetsTarget ? OrvaColors.success : null,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BehaviorEditorDialog extends ConsumerStatefulWidget {
  const _BehaviorEditorDialog({this.behavior});
  final Map<String, Object?>? behavior;
  @override
  ConsumerState<_BehaviorEditorDialog> createState() =>
      _BehaviorEditorDialogState();
}

class _BehaviorEditorDialogState extends ConsumerState<_BehaviorEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _baseline;
  late final TextEditingController _target;
  late final TextEditingController _motivation;
  late final TextEditingController _replacement;
  String _type = 'reduce';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final b = widget.behavior;
    _name = TextEditingController(text: b?['name'] as String? ?? '');
    _description = TextEditingController(
      text: b?['description'] as String? ?? '',
    );
    _baseline = TextEditingController(
      text: _initialNumber(b?['baseline_frequency'] as num?),
    );
    _target = TextEditingController(
      text: _initialNumber(b?['target_frequency'] as num?),
    );
    _motivation = TextEditingController(
      text: b?['motivation'] as String? ?? '',
    );
    _replacement = TextEditingController(
      text: b?['replacement_strategy'] as String? ?? '',
    );
    _type = b?['behavior_type'] as String? ?? 'reduce';
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _baseline.dispose();
    _target.dispose();
    _motivation.dispose();
    _replacement.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final baseline = _parseOptional(_baseline.text);
    final target = _parseOptional(_target.text);
    if ((_baseline.text.trim().isNotEmpty && baseline == null) ||
        (_target.text.trim().isNotEmpty && target == null)) {
      showOrvaMessage(
        context,
        'Informe frequências válidas ou deixe em branco.',
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .saveBehavior(
            id: widget.behavior?['id'] as String?,
            name: _name.text,
            description: _description.text,
            behaviorType: _type,
            baselineFrequency: baseline,
            targetFrequency: target,
            motivation: _motivation.text,
            replacementStrategy: _replacement.text,
            status: widget.behavior?['status'] as String? ?? 'active',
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
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.behavior == null ? 'Novo comportamento' : 'Editar comportamento',
    ),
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
            TextField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Descrição'),
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Objetivo'),
              items: const [
                DropdownMenuItem(value: 'reduce', child: Text('Reduzir')),
                DropdownMenuItem(value: 'limit', child: Text('Limitar')),
                DropdownMenuItem(value: 'avoid', child: Text('Evitar')),
              ],
              onChanged: (value) => setState(() => _type = value ?? 'reduce'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _baseline,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Frequência inicial',
                      helperText: 'por semana',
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
                      labelText: 'Meta',
                      helperText: 'por semana',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _motivation,
              decoration: const InputDecoration(labelText: 'Motivo para mudar'),
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _replacement,
              decoration: const InputDecoration(
                labelText: 'Estratégia de substituição',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 8),
            Text(
              'Os registros são privados e não alteram XP, Chama ou conquistas.',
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

class _UrgeDialog extends ConsumerStatefulWidget {
  const _UrgeDialog({required this.behaviorId});
  final String behaviorId;
  @override
  ConsumerState<_UrgeDialog> createState() => _UrgeDialogState();
}

class _UrgeDialogState extends ConsumerState<_UrgeDialog> {
  final _trigger = TextEditingController();
  final _emotion = TextEditingController();
  final _note = TextEditingController();
  int _intensity = 3;
  bool _acted = false;
  bool _saving = false;

  @override
  void dispose() {
    _trigger.dispose();
    _emotion.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .saveBehaviorUrge(
            behaviorId: widget.behaviorId,
            intensity: _intensity,
            trigger: _trigger.text,
            emotion: _emotion.text,
            acted: _acted,
            note: _note.text,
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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Registrar vontade'),
    content: SizedBox(
      width: 400,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Intensidade: $_intensity de 5'),
            Slider(
              value: _intensity.toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              label: '$_intensity',
              onChanged: (value) => setState(() => _intensity = value.round()),
            ),
            TextField(
              controller: _trigger,
              decoration: const InputDecoration(
                labelText: 'Gatilho ou contexto',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _emotion,
              decoration: const InputDecoration(
                labelText: 'Estado emocional (opcional)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Reflexão (opcional)',
              ),
              maxLines: 2,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Agi sobre a vontade'),
              value: _acted,
              onChanged: (value) => setState(() => _acted = value),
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
        child: const Text('Registrar'),
      ),
    ],
  );
}

class _OccurrenceDialog extends ConsumerStatefulWidget {
  const _OccurrenceDialog({required this.behaviorId});
  final String behaviorId;
  @override
  ConsumerState<_OccurrenceDialog> createState() => _OccurrenceDialogState();
}

class _OccurrenceDialogState extends ConsumerState<_OccurrenceDialog> {
  final _quantity = TextEditingController();
  final _duration = TextEditingController();
  final _context = TextEditingController();
  final _trigger = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _quantity.dispose();
    _duration.dispose();
    _context.dispose();
    _trigger.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final quantity = _parseOptional(_quantity.text);
    final duration = _parseOptional(_duration.text);
    if (_quantity.text.trim().isNotEmpty &&
        (quantity == null || quantity <= 0)) {
      showOrvaMessage(context, 'Informe uma quantidade maior que zero.');
      return;
    }
    if (_duration.text.trim().isNotEmpty &&
        (duration == null ||
            duration <= 0 ||
            duration != duration.roundToDouble())) {
      showOrvaMessage(context, 'Informe uma duração em minutos válida.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .saveBehaviorOccurrence(
            behaviorId: widget.behaviorId,
            quantity: quantity,
            durationMinutes: duration?.round(),
            context: _context.text,
            trigger: _trigger.text,
            note: _note.text,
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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Registrar ocorrência'),
    content: SizedBox(
      width: 400,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Quantidade (opcional)',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _duration,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Minutos (opcional)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _context,
              decoration: const InputDecoration(labelText: 'Contexto'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _trigger,
              decoration: const InputDecoration(labelText: 'Gatilho'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Observação'),
              maxLines: 2,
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
        child: const Text('Registrar'),
      ),
    ],
  );
}

Widget _detailRow(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: Text(label)),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  ),
);

double? _parseOptional(String raw) {
  final text = raw.trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  final value = double.tryParse(text);
  return value != null && value.isFinite ? value : null;
}

String _initialNumber(num? value) =>
    value == null ? '' : _formatNumber(value.toDouble());

String _formatNumber(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toStringAsFixed(1).replaceAll('.', ',');
