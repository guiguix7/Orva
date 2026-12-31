import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/orva_repository.dart';
import '../../core/platform/widget_sync.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/theme/orva_tokens.dart';
import '../../core/widgets/orva_skeleton.dart';
import '../../core/widgets/orva_widgets.dart';
import 'routine_editor.dart';

const _weekdayNames = <int, String>{
  1: 'Segunda-feira',
  2: 'Terça-feira',
  3: 'Quarta-feira',
  4: 'Quinta-feira',
  5: 'Sexta-feira',
  6: 'Sábado',
  7: 'Domingo',
};

/// Weekly routine editor. It is a view over the existing weekday routine
/// blocks: a block saved here repeats every week on its weekday and is the
/// same record the calendar, Home and the Android routine widget read.
class WeeklyRoutinePage extends ConsumerStatefulWidget {
  const WeeklyRoutinePage({super.key});

  @override
  ConsumerState<WeeklyRoutinePage> createState() => _WeeklyRoutinePageState();
}

class _WeeklyRoutinePageState extends ConsumerState<WeeklyRoutinePage> {
  bool _loading = true;
  bool _creatingSample = false;
  List<Map<String, Object?>> _blocks = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = ref.read(repositoryProvider);
      final all = await repo.getRoutineBlocks();
      if (!mounted) return;
      setState(() {
        _blocks = all
            .where((block) => block['block_kind'] == 'weekday')
            .toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      showOrvaError(context, error);
    }
  }

  List<Map<String, Object?>> _blocksFor(int weekday) {
    final list =
        _blocks.where((block) => intValue(block['weekday']) == weekday).toList()
          ..sort(
            (a, b) =>
                intValue(a['start_minute'])
                    .compareTo(intValue(b['start_minute'])),
          );
    return list;
  }

  Future<void> _afterChange() async {
    await _load();
    if (!mounted) return;
    unawaited(WidgetSyncService(ref).refresh());
  }

  Future<void> _addBlock(int weekday) async {
    try {
      final saved = await showRoutineEditor(
        context,
        ref,
        initialBlockKind: 'weekday',
        initialWeekday: weekday,
      );
      if (saved == true) await _afterChange();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _editBlock(Map<String, Object?> block) async {
    try {
      final saved = await showRoutineEditor(context, ref, block: block);
      if (saved == true) await _afterChange();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _deleteBlock(Map<String, Object?> block) async {
    final accepted = await confirmAction(
      context,
      title: 'Excluir bloco da rotina?',
      message:
          '“${block['title']}” deixará de aparecer em todas as semanas. Blocos de datas específicas não são afetados.',
      actionLabel: 'Excluir',
      destructive: true,
    );
    if (!accepted || !mounted) return;
    try {
      await ref
          .read(repositoryProvider)
          .deleteRoutineBlock(block['id'] as String);
      await _afterChange();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _createSampleRoutine() async {
    if (_creatingSample) return;
    setState(() => _creatingSample = true);
    try {
      await ref.read(repositoryProvider).createSampleWeeklyRoutine();
      await _afterChange();
      if (mounted) {
        showOrvaMessage(
          context,
          'Rotina de exemplo criada. Edite ou exclua os blocos como quiser.',
        );
      }
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    } finally {
      if (mounted) setState(() => _creatingSample = false);
    }
  }

  Future<void> _openTemplates() async {
    final applied = await showRoutineTemplatesDialog(context, ref);
    if (applied == true && mounted) await _afterChange();
  }

  @override
  Widget build(BuildContext context) {
    final totalMinutes = _blocks.fold<int>(
      0,
      (sum, block) =>
          sum +
          (intValue(block['end_minute']) - intValue(block['start_minute'])),
    );
    final activeDays = <int>{
      for (final block in _blocks) intValue(block['weekday']),
    }.length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rotina semanal'),
        actions: [
          IconButton(
            tooltip: 'Modelos semanais',
            onPressed: _openTemplates,
            icon: const Icon(Icons.view_week_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'weekly-routine-create',
        onPressed: () => _addBlock(DateTime.now().weekday),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo bloco'),
      ),
      body: SafeArea(
        child: _loading
            ? const OrvaListSkeleton(
                itemCount: 4,
                padding: EdgeInsets.fromLTRB(20, 4, 20, 112),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 112),
                  children: [
                    _RoutineHero(
                      totalBlocks: _blocks.length,
                      totalMinutes: totalMinutes,
                      activeDays: activeDays,
                    ),
                    const SizedBox(height: 16),
                    if (_blocks.isEmpty) ...[
                      _EmptyRoutineCard(
                        creating: _creatingSample,
                        onCreateSample: _createSampleRoutine,
                        onAddFirst: () => _addBlock(DateTime.now().weekday),
                      ),
                      const SizedBox(height: 16),
                    ],
                    for (var index = 0; index < 7; index++) ...[
                      _Reveal(
                        key: ValueKey(index + 1),
                        index: index,
                        child: _buildDay(context, index + 1),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildDay(BuildContext context, int weekday) {
    final blocks = _blocksFor(weekday);
    final isToday = DateTime.now().weekday == weekday;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isToday
        ? OrvaColors.primary.withValues(alpha: isDark ? 0.75 : 0.45)
        : (isDark ? OrvaColors.darkBorder : OrvaColors.border);
    return Container(
      decoration: BoxDecoration(
        color: isDark ? OrvaColors.darkSurface : OrvaColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: isToday ? 1.4 : 1),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.035),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isToday
                        ? OrvaColors.primary
                        : OrvaColors.primary.withValues(
                            alpha: isDark ? 0.28 : 0.1,
                          ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Text(
                    '$weekday',
                    style: orvaMonoStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isToday ? Colors.white : OrvaColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _weekdayNames[weekday] ?? '',
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: isToday ? OrvaColors.primary : null,
                                  ),
                            ),
                          ),
                          if (isToday) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: OrvaColors.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Hoje',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: OrvaColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        blocks.isEmpty
                            ? 'Sem blocos fixos neste dia'
                            : '${blocks.length} ${blocks.length == 1 ? 'bloco' : 'blocos'} · toda semana',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _addBlock(weekday),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Adicionar'),
                ),
              ],
            ),
          ),
          if (blocks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Column(
                children: [
                  for (var index = 0; index < blocks.length; index++) ...[
                    _RoutineBlockTile(
                      block: blocks[index],
                      onEdit: () => _editBlock(blocks[index]),
                      onDelete: () => _deleteBlock(blocks[index]),
                    ),
                    if (index < blocks.length - 1) const SizedBox(height: 8),
                  ],
                ],
              ),
            )
          else
            const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _RoutineHero extends StatelessWidget {
  const _RoutineHero({
    required this.totalBlocks,
    required this.totalMinutes,
    required this.activeDays,
  });

  final int totalBlocks;
  final int totalMinutes;
  final int activeDays;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [OrvaColors.primary900, OrvaColors.primary],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -34,
              top: -44,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Positioned(
              right: 38,
              bottom: -62,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: OrvaColors.terracotta.withValues(alpha: 0.22),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.event_repeat_rounded,
                          color: Colors.white,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'ROTINA SEMANAL',
                        style: textTheme.bodySmall?.copyWith(
                          color: OrvaColors.primary300,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Sua semana, pronta uma vez só.',
                    style: textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontSize: 21,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Cada bloco se repete toda semana no dia escolhido, sem precisar recriar.',
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _HeroMetric(
                        value: '$totalBlocks',
                        label: totalBlocks == 1 ? 'bloco' : 'blocos',
                      ),
                      _heroDivider(),
                      _HeroMetric(
                        value: totalMinutes == 0
                            ? '—'
                            : formatMinutes(totalMinutes),
                        label: 'por semana',
                      ),
                      _heroDivider(),
                      _HeroMetric(
                        value: '$activeDays',
                        label: activeDays == 1 ? 'dia ativo' : 'dias ativos',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroDivider() => Container(
    width: 1,
    height: 32,
    color: Colors.white.withValues(alpha: 0.16),
  );
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: orvaMonoStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 11,
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyRoutineCard extends StatelessWidget {
  const _EmptyRoutineCard({
    required this.creating,
    required this.onCreateSample,
    required this.onAddFirst,
  });

  final bool creating;
  final VoidCallback onCreateSample;
  final VoidCallback onAddFirst;

  @override
  Widget build(BuildContext context) {
    return OrvaSurface(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: OrvaColors.terracottaLight.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: OrvaColors.terracotta,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Sua rotina está vazia',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Crie seu primeiro bloco ou comece com uma rotina de exemplo pronta para editar e excluir.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: creating ? null : onCreateSample,
              icon: creating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                creating ? 'Criando exemplo…' : 'Criar rotina de exemplo',
              ),
            ),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: onAddFirst,
            child: const Text('Prefiro adicionar um bloco do zero'),
          ),
        ],
      ),
    );
  }
}

class _RoutineBlockTile extends StatelessWidget {
  const _RoutineBlockTile({
    required this.block,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, Object?> block;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final category = (block['category'] as String?) ?? '';
    final color = OrvaCategoryPalette.of(context, category);
    final start = intValue(block['start_minute']);
    final end = intValue(block['end_minute']);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onEdit,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(10, 10, 2, 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.18 : 0.09),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 42,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatClock(start)} – ${formatClock(end)}',
                      style: orvaMonoStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark ? color : OrvaColors.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${block['title']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        formatMinutes(end - start),
                        if (category.trim().isNotEmpty) category,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Opções do bloco',
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('Editar'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, size: 18),
                        SizedBox(width: 8),
                        Text('Excluir'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) return child;
    final start = (index * 0.045).clamp(0.0, 0.35);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
