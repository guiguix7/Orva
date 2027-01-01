import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/gamification_repository.dart';
import '../../core/database/orva_repository.dart';
import '../../core/domain/gamification.dart';
import '../../core/logging/orva_diagnostics.dart';
import '../../core/platform/app_icon_bridge.dart';
import '../../core/platform/reminder_bridge.dart';
import '../../core/platform/reminder_service.dart';
import '../../core/platform/widget_sync.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/widgets/orva_widgets.dart';

const _weekdayShort = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
const _weekdayLong = [
  'Segunda-feira',
  'Terça-feira',
  'Quarta-feira',
  'Quinta-feira',
  'Sexta-feira',
  'Sábado',
  'Domingo',
];

class JourneyPage extends ConsumerStatefulWidget {
  const JourneyPage({super.key});

  @override
  ConsumerState<JourneyPage> createState() => _JourneyPageState();
}

class _JourneyPageState extends ConsumerState<JourneyPage> {
  GamificationState? _state;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  bool _widgetShowChama = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repository = ref.read(repositoryProvider);
      final state = await repository.loadGamificationState();
      final widgetChip = await repository.getSetting('widget_show_chama');
      if (!mounted) return;
      setState(() {
        _state = state;
        _widgetShowChama = widgetChip == '1';
        _loading = false;
        _error = null;
      });
      unawaited(OrvaReminderService.sync(repo: repository, state: state));
    } catch (error, stackTrace) {
      OrvaDiagnostics.instance.recordException(
        error,
        stackTrace,
        category: 'ui-operation',
        module: 'journey',
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Não foi possível carregar sua jornada agora. Seus registros continuam salvos neste aparelho.';
      });
    }
  }

  Future<void> _run(
    Future<GamificationState> Function() action, {
    String? message,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final state = await action();
      if (!mounted) return;
      setState(() {
        _state = state;
        _busy = false;
      });
      if (message != null) showOrvaMessage(context, message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showOrvaError(context, error);
    }
  }

  Future<void> _selectPalette(String paletteId) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(repositoryProvider)
          .setGamificationAccentPalette(paletteId);
      ref.invalidate(accentPaletteProvider);
      await _load();
      if (!mounted) return;
      setState(() => _busy = false);
      showOrvaMessage(context, 'Paleta aplicada. Ela aparece em todo o app.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showOrvaError(context, error);
    }
  }

  Future<void> _toggleReminder(bool enabled) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (enabled) {
        final granted = OrvaReminderBridge.isSupported
            ? await OrvaReminderBridge.requestPermission()
            : false;
        if (!granted) {
          if (!mounted) return;
          setState(() => _busy = false);
          showOrvaMessage(
            context,
            OrvaReminderBridge.isSupported
                ? 'Permissão de notificações não concedida. O lembrete continua desligado.'
                : 'Lembretes locais estão disponíveis no Android.',
          );
          return;
        }
      }
      final repository = ref.read(repositoryProvider);
      final state = await repository.setGamificationReminderEnabled(enabled);
      await OrvaReminderService.sync(repo: repository, state: state);
      if (!mounted) return;
      setState(() {
        _state = state;
        _busy = false;
      });
      showOrvaMessage(
        context,
        enabled ? 'Lembrete opcional ativado.' : 'Lembrete desativado.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showOrvaError(context, error);
    }
  }

  Future<void> _pickReminderTime() async {
    final state = _state;
    if (state == null) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: state.reminderMinute ~/ 60,
        minute: state.reminderMinute % 60,
      ),
    );
    if (picked == null || !mounted) return;
    final minute = picked.hour * 60 + picked.minute;
    try {
      final repository = ref.read(repositoryProvider);
      final updated = await repository.setGamificationReminderMinute(minute);
      await OrvaReminderService.sync(repo: repository, state: updated);
      if (!mounted) return;
      setState(() => _state = updated);
      showOrvaMessage(context, 'Horário do lembrete atualizado.');
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _toggleWidgetChip(bool enabled) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(repositoryProvider)
          .setSetting('widget_show_chama', enabled ? '1' : '0');
      if (!mounted) return;
      setState(() {
        _widgetShowChama = enabled;
        _busy = false;
      });
      unawaited(WidgetSyncService(ref).refresh());
      showOrvaMessage(
        context,
        enabled
            ? 'Chip da Chama ativado nos widgets.'
            : 'Chip da Chama desativado nos widgets.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showOrvaError(context, error);
    }
  }

  Future<void> _selectAppIcon(String iconId, {String? successMessage}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final state = await ref
          .read(repositoryProvider)
          .setGamificationAppIcon(iconId);
      final applied = await OrvaAppIconBridge.apply(state.appIconId);
      if (!mounted) return;
      setState(() {
        _state = state;
        _busy = false;
      });
      showOrvaMessage(
        context,
        applied
            ? (successMessage ?? 'Ícone do app atualizado.')
            : 'Preferência salva. O ícone muda em builds Android.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showOrvaError(context, error);
    }
  }

  Future<void> _editWeekdays() async {
    final state = _state;
    if (state == null) return;
    final selected = {...state.activeWeekdays};
    final result = await showModalBottomSheet<Set<int>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Dias ativos da semana',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Nos dias desmarcados, a Chama fica protegida e não exige ação. A mudança vale para frente e não reescreve o passado.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                for (var day = 1; day <= 7; day++)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: selected.contains(day),
                    title: Text(_weekdayLong[day - 1]),
                    onChanged: (value) {
                      setSheetState(() {
                        if (value == true) {
                          selected.add(day);
                        } else {
                          selected.remove(day);
                        }
                      });
                    },
                  ),
                if (selected.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Mantenha pelo menos um dia ativo na semana.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: OrvaColors.error),
                    ),
                  ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(sheetContext, selected),
                  child: const Text('Salvar dias'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    await _run(
      () => ref.read(repositoryProvider).setGamificationActiveWeekdays(result),
      message: 'Dias ativos atualizados.',
    );
  }

  Future<void> _startPause() async {
    final days = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pausar Chama',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Sua sequência fica protegida e nenhum dia é cobrado durante a pausa. Você pode retomar quando quiser.',
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              for (final option in const [1, 3, 7, 14, 30])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.pause_circle_outline_rounded),
                  title: Text(
                    option == 1
                        ? 'Pausar por 1 dia'
                        : 'Pausar por $option dias',
                  ),
                  onTap: () => Navigator.pop(sheetContext, option),
                ),
            ],
          ),
        ),
      ),
    );
    if (days == null || !mounted) return;
    await _run(
      () => ref.read(repositoryProvider).startGamificationPause(days),
      message: 'Chama pausada por $days dias.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Minha jornada'),
        actions: [
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || state == null
          ? OrvaEmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Não foi possível carregar',
              message: _error ?? 'Tente novamente.',
              actionLabel: 'Tentar novamente',
              onAction: _load,
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
                children: [
                  Text(
                    'Chama, experiência e desbloqueios. Seu progresso é local e vem de ações registradas de verdade.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  _streakCard(context, state),
                  if (state.pendingRecoveryDates.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _recoveryCard(context, state),
                  ],
                  const SizedBox(height: 12),
                  _levelCard(context, state),
                  const SizedBox(height: 12),
                  _streakSettingsCard(context, state),
                  const SizedBox(height: 24),
                  Text(
                    'Desbloqueios',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Só personalização. Funções essenciais, privacidade e as cinco paletas originais continuam livres.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  _unlocksCard(context, state),
                  const SizedBox(height: 24),
                  Text(
                    'Conquistas',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  _badgesCard(context, state),
                  const SizedBox(height: 18),
                  const OrvaSurface(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          color: OrvaColors.information,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Privado por padrão: sem ranking, sem conta e sem compartilhamento. XP e Chama nunca leem notas, diário, saúde ou alimentação.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _streakCard(BuildContext context, GamificationState state) {
    final days = state.currentStreak;
    final paused = state.pausedUntil != null;
    final status = paused
        ? 'Chama pausada até ${_shortDate(state.pausedUntil)}. Aproveite o descanso.'
        : switch (state.todayState) {
            'active' => 'Chama acesa hoje.',
            'rest' => 'Hoje é dia de descanso. Sua chama fica protegida.',
            _ when days > 0 => 'Um passo hoje mantém sua chama.',
            _ => 'Sua chama começa com um passo real.',
          };
    return OrvaSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                paused
                    ? Icons.pause_circle_outline_rounded
                    : Icons.local_fire_department_rounded,
                color: paused ? OrvaColors.information : OrvaColors.terracotta,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Chama',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (state.celebrationStyleId == 'faisca')
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: OrvaColors.mustard,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            days == 1 ? '1 dia' : '$days dias',
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 4),
          Text(status, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(
            'Maior sequência: ${state.longestStreak == 1 ? '1 dia' : '${state.longestStreak} dias'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            Gamification.nextStreakMilestone(state.longestStreak) == null
                ? 'Você passou por todos os marcos da Chama.'
                : 'Próximo marco: ${Gamification.milestoneLabel(Gamification.nextStreakMilestone(state.longestStreak)!)} de Chama',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final day in state.recentDays)
                Expanded(child: _dayStripCell(context, day)),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _InfoBadge(
                icon: Icons.shield_outlined,
                label:
                    '${state.shieldsAvailable} de ${Gamification.maxShields} escudos',
              ),
              _InfoBadge(
                icon: Icons.flag_outlined,
                label: state.todayGoalMet
                    ? 'Meta diária concluída'
                    : 'Hoje: ${state.todayActions} de ${state.dailyGoal} ${state.dailyGoal == 1 ? 'ação' : 'ações'}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dayStripCell(BuildContext context, GamificationDayView day) {
    final date = Gamification.parseDateKey(day.date);
    final icon = switch (day.state) {
      'active' => Icons.local_fire_department_rounded,
      'shielded' => Icons.shield_rounded,
      'rest' => Icons.bedtime_outlined,
      'paused' => Icons.pause_circle_outline_rounded,
      'missed' => Icons.remove_circle_outline_rounded,
      'pending' => Icons.local_fire_department_outlined,
      _ => Icons.circle_outlined,
    };
    final color = switch (day.state) {
      'active' => OrvaColors.terracotta,
      'shielded' => OrvaColors.information,
      'rest' || 'paused' => OrvaColors.primary500,
      'missed' => OrvaColors.tertiaryText,
      'pending' => OrvaColors.primary,
      _ => OrvaColors.tertiaryText,
    };
    final short = switch (day.state) {
      'active' => 'feito',
      'shielded' => 'escudo',
      'rest' => 'folga',
      'paused' => 'pausa',
      'missed' => '—',
      'pending' => 'hoje',
      _ => '',
    };
    return Semantics(
      label:
          '${_weekdayLong[date.weekday - 1]}, ${_shortDate(day.date)}: ${_longState(day.state)}',
      child: ExcludeSemantics(
        child: Column(
          children: [
            Text(
              _weekdayShort[date.weekday - 1],
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 10),
            ),
            const SizedBox(height: 4),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: day.isToday
                    ? color.withValues(alpha: 0.12)
                    : Colors.transparent,
                shape: BoxShape.circle,
                border: day.isToday
                    ? Border.all(color: color.withValues(alpha: 0.55))
                    : null,
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(height: 3),
            Text(
              short,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recoveryCard(BuildContext context, GamificationState state) {
    final count = state.pendingRecoveryDates.length;
    final shields = state.shieldsAvailable;
    return OrvaSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_fire_department_outlined,
                color: OrvaColors.terracotta,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  count == 1 ? 'Faltou 1 dia' : 'Faltaram $count dias',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            state.canUseShield
                ? 'Você tem ${shields == 1 ? '1 escudo' : '$shields escudos'}. Quer usar para manter sua chama? Sem culpa: sua maior sequência continua sua.'
                : 'Seus escudos não cobrem todos os dias perdidos. Sua chama vai recomeçar, mas a maior sequência e seus desbloqueios ficam salvos.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (state.canUseShield)
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          () =>
                              ref.read(repositoryProvider).useRecoveryShield(),
                          message: 'Escudo usado. Sua chama continua.',
                        ),
                  icon: const Icon(Icons.shield_rounded, size: 18),
                  label: const Text('Usar escudo'),
                ),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => ref.read(repositoryProvider).declineRecovery(),
                        message: 'Tudo bem recomeçar. Sua maior sequência fica salva.',
                      ),
                child: Text(state.canUseShield ? 'Recomeçar' : 'Entendi'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _levelCard(BuildContext context, GamificationState state) {
    final ratio = state.xpForNextLevel <= 0
        ? 0.0
        : (state.xpIntoLevel / state.xpForNextLevel).clamp(0.0, 1.0);
    return OrvaSurface(
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.military_tech_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.displayTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${state.totalXp} XP no total',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: Theme.of(context).colorScheme.primary
                    .withValues(alpha: 0.12),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${state.xpIntoLevel} de ${state.xpForNextLevel} XP para o nível ${state.level + 1}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'XP é progresso dentro do Orva, não uma medida do seu valor.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: const Text('Como ganhar XP'),
                subtitle: const Text('Fontes reais, limites e histórico'),
                children: [
                  for (final rule in Gamification.xpRules.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              Gamification.sourceLabel(rule.sourceType),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          Text(
                            rule.sourceType == 'mission'
                                ? '5 a 100 XP · definido na missão'
                                : '${rule.points} XP${rule.dailyCap == null
                                      ? ' · uma vez'
                                      : rule.dailyCap == 1
                                      ? ' · 1/dia'
                                      : ' · até ${rule.dailyCap}/dia'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Abrir o app, criar planos, editar registros, diário e dados sensíveis não dão XP. O limite diário das fontes repetíveis é ${Gamification.repeatableDailyXpCap} XP. Apagar ou desmarcar um registro gera um ajuste transparente no histórico.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Histórico recente',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  if (state.history.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Text(
                        'Nenhum XP ainda. Registre uma ação real para começar.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  else
                    for (final entry in state.history)
                      _historyTile(context, entry),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historyTile(BuildContext context, XpHistoryEntry entry) {
    final positive = entry.points > 0;
    final label = entry.isReversal
        ? 'Ajuste: registro desfeito'
        : Gamification.sourceLabel(entry.sourceType);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            positive ? Icons.add_circle_outline_rounded : Icons.undo_rounded,
            size: 17,
            color: positive ? OrvaColors.success : OrvaColors.tertiaryText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label · ${_shortDate(entry.sourceDate)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Text(
            '${positive ? '+' : ''}${entry.points} XP',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: positive ? OrvaColors.success : OrvaColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _streakSettingsCard(BuildContext context, GamificationState state) {
    final activeDays = state.activeWeekdays.toList()..sort();
    final allDays = activeDays.length == 7;
    final daysLabel = allDays
        ? 'Todos os dias'
        : activeDays.map((day) => _weekdayShort[day - 1]).join(', ');
    final paused = state.pausedUntil != null;
    return OrvaSurface(
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ajustes da Chama',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'A Chama precisa de uma ação real por dia ativo. A meta diária dá um bônus de XP, mas nunca é obrigatória para manter a Chama.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Text('Meta diária', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (var value = 1; value <= Gamification.maxDailyGoal; value++)
                  ChoiceChip(
                    label: Text(value == 1 ? '1 ação' : '$value ações'),
                    selected: state.dailyGoal == value,
                    onSelected: _busy || state.dailyGoal == value
                        ? null
                        : (_) => _run(
                            () => ref
                                .read(repositoryProvider)
                                .setGamificationDailyGoal(value),
                            message: 'Meta diária atualizada.',
                          ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined, size: 20),
              title: const Text('Dias ativos da semana'),
              subtitle: Text(daysLabel),
              trailing: TextButton(
                onPressed: _busy ? null : _editWeekdays,
                child: const Text('Alterar'),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.shield_outlined, size: 20),
              title: const Text('Escudos'),
              subtitle: Text(
                '${state.shieldsAvailable} de ${Gamification.maxShields} disponíveis. Você ganha 1 a cada ${Gamification.shieldEarnEvery} dias de Chama.',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Proteger automaticamente'),
              subtitle: const Text(
                'Usa um escudo quando ele cobre todos os dias perdidos',
              ),
              value: state.autoShield,
              onChanged: _busy
                  ? null
                  : (value) => _run(
                      () => ref
                          .read(repositoryProvider)
                          .setGamificationAutoShield(value),
                      message: value
                          ? 'Escudos automáticos ativados.'
                          : 'Escudos automáticos desativados.',
                    ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.pause_circle_outline_rounded, size: 20),
              title: Text(
                paused
                    ? 'Chama pausada até ${_shortDate(state.pausedUntil)}'
                    : 'Pausar Chama',
              ),
              subtitle: const Text(
                'Preserva a sequência por 1 a 30 dias. Dias pausados não contam como falha.',
              ),
              trailing: TextButton(
                onPressed: _busy
                    ? null
                    : () async {
                        if (paused) {
                          await _run(
                            () => ref
                                .read(repositoryProvider)
                                .endGamificationPause(),
                            message: 'Chama retomada.',
                          );
                        } else {
                          await _startPause();
                        }
                      },
                child: Text(paused ? 'Retomar' : 'Pausar'),
              ),
            ),
            const Divider(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_none_rounded, size: 20),
              title: const Text('Lembrete opcional'),
              subtitle: Text(
                state.reminderEnabled
                    ? 'Um aviso gentil às ${_clockLabel(state.reminderMinute)}, sem dados do seu dia.'
                    : 'Desligado. Um aviso gentil, sem culpa e sem dados sensíveis.',
              ),
              trailing: Switch(
                value: state.reminderEnabled,
                onChanged: _busy ? null : _toggleReminder,
              ),
            ),
            if (state.reminderEnabled)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.schedule_outlined, size: 20),
                title: const Text('Horário do lembrete'),
                subtitle: Text(_clockLabel(state.reminderMinute)),
                trailing: TextButton(
                  onPressed: _busy ? null : _pickReminderTime,
                  child: const Text('Alterar'),
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.widgets_outlined, size: 20),
              title: const Text('Chip da Chama nos widgets'),
              subtitle: const Text(
                'Mostra Chama e nível no widget Orva Hoje. Nunca aparece com bloqueio ativo.',
              ),
              value: _widgetShowChama,
              onChanged: _busy ? null : _toggleWidgetChip,
            ),
          ],
        ),
      ),
    );
  }

  String _clockLabel(int minute) {
    final safe = minute.clamp(0, 1439);
    return '${(safe ~/ 60).toString().padLeft(2, '0')}:${(safe % 60).toString().padLeft(2, '0')}';
  }

  Widget _unlocksCard(BuildContext context, GamificationState state) {
    final paletteItems = Gamification.catalog
        .where((item) => item.kind == UnlockKind.palette)
        .toList();
    final titleItems = Gamification.catalog
        .where((item) => item.kind == UnlockKind.title)
        .toList();
    final heroItems = Gamification.catalog
        .where((item) => item.kind == UnlockKind.heroStyle)
        .toList();
    final celebrationItems = Gamification.catalog
        .where((item) => item.kind == UnlockKind.celebrationStyle)
        .toList();
    final iconItems = Gamification.catalog
        .where((item) => item.kind == UnlockKind.icon)
        .toList();
    return OrvaSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel(context, 'Cores de destaque'),
          for (final item in paletteItems)
            _unlockRow(
              context,
              item: item,
              unlocked: state.hasUnlock(item.key),
              selected: OrvaColors.accent.id == item.id,
              onUse: () => _selectPalette(item.id),
            ),
          const Divider(height: 24),
          _sectionLabel(context, 'Títulos'),
          _choiceRow(
            context,
            title: 'Sem título',
            description: 'Usa apenas o número do nível.',
            unlocked: true,
            selected: state.selectedTitleKey.isEmpty,
            onUse: () => _run(
              () => ref.read(repositoryProvider).setGamificationTitle(null),
              message: 'Título atualizado.',
            ),
          ),
          for (final item in titleItems)
            _unlockRow(
              context,
              item: item,
              unlocked: state.hasUnlock(item.key),
              selected: state.selectedTitleKey == item.key,
              onUse: () => _run(
                () =>
                    ref.read(repositoryProvider).setGamificationTitle(item.key),
                message: 'Título atualizado.',
              ),
            ),
          const Divider(height: 24),
          _sectionLabel(context, 'Estilo do card Seu Dia'),
          _choiceRow(
            context,
            title: 'Clássico',
            description: 'O visual atual do Orva.',
            unlocked: true,
            selected: state.heroStyleId == Gamification.freeHeroStyle,
            onUse: () => _run(
              () => ref
                  .read(repositoryProvider)
                  .setGamificationHeroStyle(Gamification.freeHeroStyle),
              message: 'Estilo do Seu Dia atualizado.',
            ),
          ),
          for (final item in heroItems)
            _unlockRow(
              context,
              item: item,
              unlocked: state.hasUnlock(item.key),
              selected: state.heroStyleId == item.id,
              onUse: () => _run(
                () => ref
                    .read(repositoryProvider)
                    .setGamificationHeroStyle(item.id),
                message: 'Estilo do Seu Dia atualizado.',
              ),
            ),
          const Divider(height: 24),
          _sectionLabel(context, 'Celebração'),
          _choiceRow(
            context,
            title: 'Sutil',
            description: 'Sem enfeites extras.',
            unlocked: true,
            selected:
                state.celebrationStyleId == Gamification.freeCelebrationStyle,
            onUse: () => _run(
              () => ref
                  .read(repositoryProvider)
                  .setGamificationCelebrationStyle(
                    Gamification.freeCelebrationStyle,
                  ),
              message: 'Estilo de celebração atualizado.',
            ),
          ),
          for (final item in celebrationItems)
            _unlockRow(
              context,
              item: item,
              unlocked: state.hasUnlock(item.key),
              selected: state.celebrationStyleId == item.id,
              onUse: () => _run(
                () => ref
                    .read(repositoryProvider)
                    .setGamificationCelebrationStyle(item.id),
                message: 'Estilo de celebração atualizado.',
              ),
            ),
          const Divider(height: 24),
          _sectionLabel(context, 'Ícone do app'),
          _choiceRow(
            context,
            title:
                Gamification.appIconLabels[Gamification.freeIconId] ??
                'Clássico',
            description: 'O ícone atual do Orva.',
            unlocked: true,
            selected: state.appIconId == Gamification.freeIconId,
            onUse: () => _selectAppIcon(Gamification.freeIconId),
          ),
          for (final item in iconItems)
            _choiceRow(
              context,
              title: item.label,
              description: state.hasUnlock(item.key)
                  ? item.description
                  : Gamification.requirementLabel(item),
              unlocked: state.hasUnlock(item.key),
              selected: state.appIconId == item.id,
              onUse: () => _selectAppIcon(item.id),
            ),
        ],
      ),
    );
  }

  Widget _badgesCard(BuildContext context, GamificationState state) {
    final badges = Gamification.catalog
        .where((item) => item.kind == UnlockKind.badge)
        .toList();
    return OrvaSurface(
      child: Column(
        children: [
          for (final item in badges)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(
                    state.hasUnlock(item.key)
                        ? Icons.workspace_premium_rounded
                        : Icons.lock_outline_rounded,
                    color: state.hasUnlock(item.key)
                        ? OrvaColors.mustard
                        : OrvaColors.tertiaryText,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.label,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          state.hasUnlock(item.key)
                              ? '${item.description} · Conquistado em ${_shortDate(state.unlockDateFor(item.key))}'
                              : '${item.description} · ${Gamification.requirementLabel(item)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (state.hasUnlock(item.key))
                    Text(
                      'Conquistado',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: OrvaColors.success),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(label, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _unlockRow(
    BuildContext context, {
    required UnlockableItem item,
    required bool unlocked,
    required bool selected,
    required VoidCallback onUse,
  }) {
    return _choiceRow(
      context,
      title: item.label,
      description: unlocked
          ? item.description
          : Gamification.requirementLabel(item),
      unlocked: unlocked,
      selected: selected,
      onUse: onUse,
    );
  }

  Widget _choiceRow(
    BuildContext context, {
    required String title,
    required String description,
    required bool unlocked,
    required bool selected,
    required VoidCallback onUse,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            unlocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
            size: 19,
            color: unlocked
                ? Theme.of(context).colorScheme.primary
                : OrvaColors.tertiaryText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 2),
                Text(description, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!unlocked)
            const SizedBox.shrink()
          else if (selected)
            Text(
              'Em uso',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            TextButton(
              onPressed: _busy ? null : onUse,
              child: const Text('Usar'),
            ),
        ],
      ),
    );
  }

  String _shortDate(String? key) {
    if (key == null || key.length < 10) return '';
    return '${key.substring(8, 10)}/${key.substring(5, 7)}';
  }

  String _longState(String state) => switch (state) {
    'active' => 'chama acesa',
    'shielded' => 'protegido por escudo',
    'rest' => 'dia de descanso',
    'paused' => 'pausado',
    'missed' => 'sem ação',
    'pending' => 'hoje, ainda sem ação',
    _ => 'antes do início',
  };
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: OrvaColors.secondaryText),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
