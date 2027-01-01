import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/database/executions_repository.dart';
import '../../core/database/orva_repository.dart';
import '../../core/domain/focus_timer.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/widgets/orva_widgets.dart';
import '../journey/gamification_feedback.dart';
import 'focus_mode_page.dart';

const _focusWorkKey = 'focus_work_minutes';
const _focusBreakKey = 'focus_break_minutes';
const _focusLongBreakKey = 'focus_long_break_minutes';
const _focusCyclesKey = 'focus_cycles_before_long_break';

/// Manual execution editor shared by the executions screen and the Home quick
/// actions. It always persists through the executions repository, so a real
/// record exists exactly once and is never inferred from a planned block.
Future<bool?> showExecutionEditor(
  BuildContext context,
  WidgetRef ref, {
  String initialTitle = '',
  String initialCategory = '',
  int initialMinutes = 25,
}) async {
  // The dialog owns its controllers until the route is fully removed. Reading
  // and disposing them immediately after `showDialog` could hit the exit
  // animation in newer Flutter versions.
  final draft = await showDialog<_ManualExecutionDraft>(
    context: context,
    builder: (_) => _ManualExecutionDialog(
      initialTitle: initialTitle,
      initialCategory: initialCategory,
      initialMinutes: initialMinutes,
    ),
  );
  if (draft == null) return false;
  try {
    final now = DateTime.now();
    await runGamificationAction(context, ref, () async {
      await ref
          .read(repositoryProvider)
          .saveExecution(
            title: draft.title,
            category: draft.category,
            durationMinutes: draft.minutes <= 0 ? 1 : draft.minutes,
            startedAt: now,
            source: 'manual',
            referenceDate: now,
          );
    }, today: now);
    return true;
  } catch (error) {
    if (context.mounted) showOrvaError(context, error);
    return false;
  }
}

class _ManualExecutionDraft {
  const _ManualExecutionDraft({
    required this.title,
    required this.category,
    required this.minutes,
  });

  final String title;
  final String category;
  final int minutes;
}

class _ManualExecutionDialog extends StatefulWidget {
  const _ManualExecutionDialog({
    required this.initialTitle,
    required this.initialCategory,
    required this.initialMinutes,
  });

  final String initialTitle;
  final String initialCategory;
  final int initialMinutes;

  @override
  State<_ManualExecutionDialog> createState() => _ManualExecutionDialogState();
}

class _ManualExecutionDialogState extends State<_ManualExecutionDialog> {
  late final _titleCtrl = TextEditingController(text: widget.initialTitle);
  late final _categoryCtrl = TextEditingController(
    text: widget.initialCategory,
  );
  late final _minutesCtrl = TextEditingController(
    text: '${widget.initialMinutes}',
  );

  @override
  void dispose() {
    _titleCtrl.dispose();
    _categoryCtrl.dispose();
    _minutesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Registrar execução manual'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _titleCtrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Título *'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _categoryCtrl,
          decoration: const InputDecoration(labelText: 'Categoria'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _minutesCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Minutos'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Salvar')),
    ],
  );

  void _submit() {
    Navigator.pop(
      context,
      _ManualExecutionDraft(
        title: _titleCtrl.text.trim(),
        category: _categoryCtrl.text.trim(),
        minutes: int.tryParse(_minutesCtrl.text.trim()) ?? 0,
      ),
    );
  }
}

enum _TimerMode { stopwatch, pomodoro, focus }

class ExecutionsPage extends ConsumerStatefulWidget {
  const ExecutionsPage({super.key});
  @override
  ConsumerState<ExecutionsPage> createState() => _ExecutionsPageState();
}

class _ExecutionsPageState extends ConsumerState<ExecutionsPage> {
  bool _loading = true;
  List<Map<String, Object?>> _items = [];
  _TimerMode _mode = _TimerMode.stopwatch;

  // Stopwatch
  Stopwatch? _stopwatch;
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _running = false;

  // Pomodoro
  int _workMinutes = FocusTimer.defaultWorkMinutes;
  int _shortBreakMinutes = FocusTimer.defaultShortBreakMinutes;
  int _longBreakMinutes = FocusTimer.defaultLongBreakMinutes;
  int _cyclesBeforeLong = FocusTimer.defaultCyclesBeforeLongBreak;
  PomodoroPhase _phase = PomodoroPhase.work;
  int _pomodoroRemaining = FocusTimer.defaultWorkMinutes * 60;
  bool _pomodoroRunning = false;
  bool _savingPomodoro = false;
  int _completedWorkSessions = 0;
  DateTime? _pomodoroDeadline;
  Timer? _pomodoroTimer;
  final _pomodoroTitle = TextEditingController(text: 'Sessão Pomodoro');
  final _pomodoroCategory = TextEditingController(text: 'Foco');

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pomodoroTimer?.cancel();
    _pomodoroTitle.dispose();
    _pomodoroCategory.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    try {
      final repo = ref.read(repositoryProvider);
      final work = int.tryParse(await repo.getSetting(_focusWorkKey) ?? '');
      final shortBreak = int.tryParse(
        await repo.getSetting(_focusBreakKey) ?? '',
      );
      final longBreak = int.tryParse(
        await repo.getSetting(_focusLongBreakKey) ?? '',
      );
      final cycles = int.tryParse(await repo.getSetting(_focusCyclesKey) ?? '');
      if (!mounted) return;
      setState(() {
        _workMinutes = FocusTimer.clampMinutes(
          work ?? FocusTimer.defaultWorkMinutes,
          min: FocusTimer.minWorkMinutes,
          max: FocusTimer.maxWorkMinutes,
        );
        _shortBreakMinutes = FocusTimer.clampMinutes(
          shortBreak ?? FocusTimer.defaultShortBreakMinutes,
          min: FocusTimer.minBreakMinutes,
          max: FocusTimer.maxBreakMinutes,
        );
        _longBreakMinutes = FocusTimer.clampMinutes(
          longBreak ?? FocusTimer.defaultLongBreakMinutes,
          min: FocusTimer.minBreakMinutes,
          max: FocusTimer.maxBreakMinutes,
        );
        _cyclesBeforeLong = FocusTimer.clampMinutes(
          cycles ?? FocusTimer.defaultCyclesBeforeLongBreak,
          min: FocusTimer.minCycles,
          max: FocusTimer.maxCycles,
        );
        if (!_pomodoroRunning && !_savingPomodoro) {
          _phase = PomodoroPhase.work;
          _pomodoroRemaining = _workMinutes * 60;
        }
      });
    } catch (_) {
      // Prefer default durations when stored preferences cannot be read.
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await ref
          .read(repositoryProvider)
          .getExecutions(from: DateTime.now(), to: DateTime.now());
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _loading = false);
        showOrvaError(context, error);
      }
    }
  }

  // Stopwatch ---------------------------------------------------------------

  void _startStopwatch() {
    _stopwatch = Stopwatch()..start();
    _running = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsedSeconds = _stopwatch!.elapsed.inSeconds);
      }
    });
    setState(() {});
  }

  void _pauseStopwatch() {
    _stopwatch?.stop();
    _running = false;
    _timer?.cancel();
    setState(() {});
  }

  void _resumeStopwatch() {
    _stopwatch?.start();
    _running = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsedSeconds = _stopwatch!.elapsed.inSeconds);
      }
    });
    setState(() {});
  }

  Future<void> _finishStopwatch() async {
    _stopwatch?.stop();
    _timer?.cancel();
    final seconds = _stopwatch?.elapsed.inSeconds ?? _elapsedSeconds;
    final minutes = (seconds / 60).ceil().clamp(1, 100000);
    _running = false;
    _elapsedSeconds = 0;
    _stopwatch = null;
    setState(() {});

    final titleCtrl = TextEditingController();
    final categoryCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Registrar tempo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Tempo decorrido: ${_format(seconds)}'),
            const SizedBox(height: 8),
            TextField(
              controller: titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Título *'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: categoryCtrl,
              decoration: const InputDecoration(labelText: 'Categoria'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Descartar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (ok != true) {
      titleCtrl.dispose();
      categoryCtrl.dispose();
      return;
    }
    try {
      final now = DateTime.now();
      await runGamificationAction(context, ref, () async {
        await ref
            .read(repositoryProvider)
            .saveExecution(
              title: titleCtrl.text,
              category: categoryCtrl.text,
              durationMinutes: minutes,
              startedAt: now.subtract(Duration(seconds: seconds)),
              endedAt: now,
              source: 'timer',
              referenceDate: now,
            );
      }, today: now);
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    } finally {
      titleCtrl.dispose();
      categoryCtrl.dispose();
    }
  }

  // Pomodoro ----------------------------------------------------------------

  int _secondsForPhase(PomodoroPhase phase) => FocusTimer.phaseSeconds(
    phase,
    workMinutes: _workMinutes,
    shortBreakMinutes: _shortBreakMinutes,
    longBreakMinutes: _longBreakMinutes,
  );

  void _startPomodoro() {
    if (_pomodoroRunning || _savingPomodoro) return;
    if (_pomodoroRemaining <= 0) {
      _pomodoroRemaining = _secondsForPhase(_phase);
    }
    _pomodoroRunning = true;
    _pomodoroDeadline = DateTime.now().add(
      Duration(seconds: _pomodoroRemaining),
    );
    _pomodoroTimer?.cancel();
    _pomodoroTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _tickPomodoro(),
    );
    setState(() {});
  }

  void _pausePomodoro() {
    if (!_pomodoroRunning) return;
    _pomodoroTimer?.cancel();
    _pomodoroTimer = null;
    final remaining = _pomodoroDeadline?.difference(DateTime.now()).inSeconds;
    if (remaining != null && remaining >= 0) {
      _pomodoroRemaining = remaining;
    }
    _pomodoroDeadline = null;
    _pomodoroRunning = false;
    setState(() {});
  }

  void _tickPomodoro() {
    final deadline = _pomodoroDeadline;
    if (deadline == null) return;
    final remaining = deadline.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      _pomodoroTimer?.cancel();
      _pomodoroTimer = null;
      _pomodoroDeadline = null;
      _pomodoroRunning = false;
      _pomodoroRemaining = 0;
      if (mounted) setState(() {});
      _completePomodoroPhase();
      return;
    }
    if (mounted) setState(() => _pomodoroRemaining = remaining);
  }

  Future<void> _completePomodoroPhase() async {
    if (_savingPomodoro) return;
    if (_phase == PomodoroPhase.work) {
      final recorded = await _recordPomodoroSession();
      if (!mounted) return;
      if (recorded) _completedWorkSessions++;
      final next = FocusTimer.nextPhase(
        current: PomodoroPhase.work,
        completedWorkSessions: _completedWorkSessions,
        cyclesBeforeLongBreak: _cyclesBeforeLong,
      );
      setState(() {
        _phase = next;
        _pomodoroRemaining = _secondsForPhase(next);
        _pomodoroRunning = false;
      });
      if (mounted) {
        showOrvaMessage(
          context,
          recorded
              ? (next == PomodoroPhase.longBreak
                    ? 'Ciclo concluído. Pausa longa liberada.'
                    : 'Sessão registrada. Pausa curta liberada.')
              : 'Tempo de foco terminado. A sessão não foi registrada.',
        );
      }
      return;
    }
    setState(() {
      _phase = PomodoroPhase.work;
      _pomodoroRemaining = _secondsForPhase(PomodoroPhase.work);
      _pomodoroRunning = false;
    });
    if (mounted)
      showOrvaMessage(context, 'Pausa concluída. Pronto para o próximo ciclo?');
  }

  Future<bool> _recordPomodoroSession() async {
    if (_savingPomodoro) return false;
    setState(() => _savingPomodoro = true);
    final now = DateTime.now();
    final title = _pomodoroTitle.text.trim().isEmpty
        ? 'Sessão Pomodoro'
        : _pomodoroTitle.text.trim();
    try {
      await runGamificationAction(
        context,
        ref,
        () async {
          await ref
              .read(repositoryProvider)
              .saveExecution(
                title: title,
                category: _pomodoroCategory.text.trim(),
                durationMinutes: _workMinutes,
                startedAt: now.subtract(Duration(minutes: _workMinutes)),
                endedAt: now,
                source: 'pomodoro',
                referenceDate: now,
              );
        },
        today: now,
        message: 'Sessão Pomodoro registrada.',
      );
      if (mounted) setState(() => _savingPomodoro = false);
      await _load();
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() => _savingPomodoro = false);
      showOrvaError(context, error);
      return false;
    }
  }

  void _skipPomodoroPhase() {
    if (_savingPomodoro) return;
    _pomodoroTimer?.cancel();
    _pomodoroTimer = null;
    _pomodoroDeadline = null;
    _pomodoroRunning = false;
    setState(() {
      _phase = _phase == PomodoroPhase.work
          ? PomodoroPhase.shortBreak
          : PomodoroPhase.work;
      _pomodoroRemaining = _secondsForPhase(_phase);
    });
  }

  void _resetPomodoroCycle() {
    _pomodoroTimer?.cancel();
    _pomodoroTimer = null;
    _pomodoroDeadline = null;
    _pomodoroRunning = false;
    setState(() {
      _phase = PomodoroPhase.work;
      _completedWorkSessions = 0;
      _pomodoroRemaining = _workMinutes * 60;
    });
  }

  Future<void> _editPomodoroSettings() async {
    if (_pomodoroRunning) {
      showOrvaMessage(context, 'Pause o Pomodoro antes de mudar os tempos.');
      return;
    }
    final result = await showDialog<_PomodoroSettings>(
      context: context,
      builder: (_) => _PomodoroSettingsDialog(
        workMinutes: _workMinutes,
        shortBreakMinutes: _shortBreakMinutes,
        longBreakMinutes: _longBreakMinutes,
        cyclesBeforeLong: _cyclesBeforeLong,
      ),
    );
    if (result == null || !mounted) return;
    try {
      final repo = ref.read(repositoryProvider);
      await repo.setSetting(_focusWorkKey, '${result.workMinutes}');
      await repo.setSetting(_focusBreakKey, '${result.shortBreakMinutes}');
      await repo.setSetting(_focusLongBreakKey, '${result.longBreakMinutes}');
      await repo.setSetting(_focusCyclesKey, '${result.cyclesBeforeLong}');
      if (!mounted) return;
      setState(() {
        _workMinutes = result.workMinutes;
        _shortBreakMinutes = result.shortBreakMinutes;
        _longBreakMinutes = result.longBreakMinutes;
        _cyclesBeforeLong = result.cyclesBeforeLong;
        _phase = PomodoroPhase.work;
        _pomodoroRemaining = _workMinutes * 60;
      });
      showOrvaMessage(context, 'Tempos do Pomodoro atualizados.');
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _openFocusMode() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => FocusModePage(
          initialMinutes: _workMinutes,
          initialTitle: _pomodoroTitle.text.trim().isEmpty
              ? 'Sessão de foco'
              : _pomodoroTitle.text.trim(),
          initialCategory: _pomodoroCategory.text.trim(),
        ),
      ),
    );
    if (saved == true) await _load();
  }

  String _format(int seconds) => FocusTimer.format(seconds);

  Future<void> _manual() async {
    await showExecutionEditor(context, ref);
    await _load();
  }

  Future<void> _deleteExecution(Map<String, Object?> e) async {
    final ok = await confirmAction(
      context,
      title: 'Excluir?',
      message: 'Remover este registro?',
      actionLabel: 'Excluir',
      destructive: true,
    );
    if (!ok) return;
    try {
      await runGamificationAction(context, ref, () async {
        await ref.read(repositoryProvider).deleteExecution(e['id'] as String);
      });
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tempo e foco')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Registrar execução manual',
        onPressed: _manual,
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: SegmentedButton<_TimerMode>(
                segments: const [
                  ButtonSegment(
                    value: _TimerMode.stopwatch,
                    icon: Icon(Icons.timer_outlined),
                    label: Text('Cronômetro'),
                  ),
                  ButtonSegment(
                    value: _TimerMode.pomodoro,
                    icon: Icon(Icons.hourglass_bottom_rounded),
                    label: Text('Pomodoro'),
                  ),
                  ButtonSegment(
                    value: _TimerMode.focus,
                    icon: Icon(Icons.center_focus_strong_rounded),
                    label: Text('Foco'),
                  ),
                ],
                selected: {_mode},
                showSelectedIcon: false,
                onSelectionChanged: (value) =>
                    setState(() => _mode = value.first),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  children: [
                    switch (_mode) {
                      _TimerMode.stopwatch => _stopwatchCard(context),
                      _TimerMode.pomodoro => _pomodoroCard(context),
                      _TimerMode.focus => _focusCard(context),
                    },
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Registros de hoje',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_items.isEmpty)
                      const OrvaEmptyState(
                        icon: Icons.timer_outlined,
                        title: 'Nenhuma execução hoje',
                        message: 'Use o cronômetro, o Pomodoro ou o modo foco. O tempo realizado aparece aqui.',
                        compact: true,
                      )
                    else
                      for (final e in _items) _executionTile(context, e),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stopwatchCard(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Text(
            _format(_elapsedSeconds),
            style: orvaMonoStyle(
              fontSize: 40,
              fontWeight: FontWeight.w700,
              color: OrvaColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Cronômetro simples para medir uma atividade real.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!_running && _elapsedSeconds == 0)
                FilledButton.icon(
                  onPressed: _startStopwatch,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Iniciar'),
                )
              else if (_running)
                FilledButton.icon(
                  onPressed: _pauseStopwatch,
                  icon: const Icon(Icons.pause),
                  label: const Text('Pausar'),
                )
              else ...[
                FilledButton.icon(
                  onPressed: _resumeStopwatch,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Continuar'),
                ),
                FilledButton.icon(
                  onPressed: _finishStopwatch,
                  icon: const Icon(Icons.stop),
                  label: const Text('Encerrar'),
                ),
              ],
              if (_elapsedSeconds > 0 && !_running)
                OutlinedButton.icon(
                  onPressed: () {
                    _stopwatch?.stop();
                    _timer?.cancel();
                    _elapsedSeconds = 0;
                    _stopwatch = null;
                    setState(() {});
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Descartar'),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _pomodoroCard(BuildContext context) {
    final phaseLabel = FocusTimer.phaseLabel(_phase);
    final isWork = _phase == PomodoroPhase.work;
    final progress = _secondsForPhase(_phase) == 0
        ? 0.0
        : (1 - (_pomodoroRemaining / _secondsForPhase(_phase))).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: (isWork ? OrvaColors.terracotta : OrvaColors.success)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    phaseLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: isWork
                          ? OrvaColors.terracotta
                          : OrvaColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '${_completedWorkSessions} ${_completedWorkSessions == 1 ? 'sessão' : 'sessões'} concluídas',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                IconButton(
                  tooltip: 'Configurar tempos do Pomodoro',
                  onPressed: _pomodoroRunning ? null : _editPomodoroSettings,
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _format(_pomodoroRemaining),
              textAlign: TextAlign.center,
              style: orvaMonoStyle(
                fontSize: 44,
                fontWeight: FontWeight.w700,
                color: isWork ? OrvaColors.terracotta : OrvaColors.success,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                color: isWork ? OrvaColors.terracotta : OrvaColors.success,
                backgroundColor: OrvaColors.border,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pomodoroTitle,
              enabled: !_pomodoroRunning && !_savingPomodoro,
              decoration: const InputDecoration(
                labelText: 'Título da sessão',
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pomodoroCategory,
              enabled: !_pomodoroRunning && !_savingPomodoro,
              decoration: const InputDecoration(
                labelText: 'Categoria',
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_pomodoroRunning)
                  FilledButton.icon(
                    onPressed: _pausePomodoro,
                    icon: const Icon(Icons.pause),
                    label: const Text('Pausar'),
                  )
                else
                  FilledButton.icon(
                    onPressed: _savingPomodoro ? null : _startPomodoro,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(
                      _pomodoroRemaining == _secondsForPhase(_phase)
                          ? 'Iniciar'
                          : 'Continuar',
                    ),
                  ),
                OutlinedButton(
                  onPressed: _savingPomodoro ? null : _skipPomodoroPhase,
                  child: const Text('Pular fase'),
                ),
                TextButton(
                  onPressed: _pomodoroRunning ? null : _resetPomodoroCycle,
                  child: const Text('Reiniciar ciclo'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Ao concluir uma sessão de foco, o tempo é registrado automaticamente. '
              'Pausas não geram execução.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _focusCard(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.center_focus_strong_rounded,
            size: 42,
            color: OrvaColors.terracotta,
          ),
          const SizedBox(height: 10),
          Text(
            'Modo foco',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Uma tela limpa com só o seu tempo e o que você vai fazer. '
            'Escolha a duração, inicie e encerre quando terminar: o tempo vira uma execução real.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _openFocusMode,
            icon: const Icon(Icons.center_focus_strong_rounded),
            label: const Text('Entrar em modo foco'),
          ),
          const SizedBox(height: 8),
          Text(
            'Começa com a duração de foco do Pomodoro (${_workMinutes}min).',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );

  Widget _executionTile(BuildContext context, Map<String, Object?> e) {
    final startedRaw = e['started_at'] as String?;
    final started = startedRaw == null ? null : DateTime.tryParse(startedRaw);
    final category = (e['category'] as String?)?.trim() ?? '';
    final source = e['source'] == 'pomodoro'
        ? 'Pomodoro'
        : e['source'] == 'timer'
        ? 'Cronômetro'
        : 'Manual';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text('${e['title']}'),
        subtitle: Text(
          [
            if (category.isNotEmpty) category,
            formatMinutes(intValue(e['duration_minutes'])),
            if (started != null) DateFormat('HH:mm').format(started),
            source,
          ].join(' • '),
        ),
        trailing: IconButton(
          tooltip: 'Excluir execução',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _deleteExecution(e),
        ),
      ),
    );
  }
}

class _PomodoroSettings {
  const _PomodoroSettings({
    required this.workMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
    required this.cyclesBeforeLong,
  });

  final int workMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int cyclesBeforeLong;
}

class _PomodoroSettingsDialog extends StatefulWidget {
  const _PomodoroSettingsDialog({
    required this.workMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
    required this.cyclesBeforeLong,
  });

  final int workMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int cyclesBeforeLong;

  @override
  State<_PomodoroSettingsDialog> createState() =>
      _PomodoroSettingsDialogState();
}

class _PomodoroSettingsDialogState extends State<_PomodoroSettingsDialog> {
  late final _work = TextEditingController(text: '${widget.workMinutes}');
  late final _shortBreak = TextEditingController(
    text: '${widget.shortBreakMinutes}',
  );
  late final _longBreak = TextEditingController(
    text: '${widget.longBreakMinutes}',
  );
  late final _cycles = TextEditingController(
    text: '${widget.cyclesBeforeLong}',
  );
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _work.dispose();
    _shortBreak.dispose();
    _longBreak.dispose();
    _cycles.dispose();
    super.dispose();
  }

  int? _parseInRange(String raw, int min, int max) {
    final value = int.tryParse(raw.trim());
    if (value == null || value < min || value > max) return null;
    return value;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _PomodoroSettings(
        workMinutes: int.parse(_work.text.trim()),
        shortBreakMinutes: int.parse(_shortBreak.text.trim()),
        longBreakMinutes: int.parse(_longBreak.text.trim()),
        cyclesBeforeLong: int.parse(_cycles.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tempos do Pomodoro'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _work,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Foco (min)',
                  helperText:
                      '${FocusTimer.minWorkMinutes} a ${FocusTimer.maxWorkMinutes} minutos',
                ),
                validator: (value) =>
                    _parseInRange(
                          value ?? '',
                          FocusTimer.minWorkMinutes,
                          FocusTimer.maxWorkMinutes,
                        ) ==
                        null
                    ? 'Use ${FocusTimer.minWorkMinutes} a ${FocusTimer.maxWorkMinutes}.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _shortBreak,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pausa curta (min)',
                ),
                validator: (value) =>
                    _parseInRange(
                          value ?? '',
                          FocusTimer.minBreakMinutes,
                          FocusTimer.maxBreakMinutes,
                        ) ==
                        null
                    ? 'Use ${FocusTimer.minBreakMinutes} a ${FocusTimer.maxBreakMinutes}.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _longBreak,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pausa longa (min)',
                ),
                validator: (value) =>
                    _parseInRange(
                          value ?? '',
                          FocusTimer.minBreakMinutes,
                          FocusTimer.maxBreakMinutes,
                        ) ==
                        null
                    ? 'Use ${FocusTimer.minBreakMinutes} a ${FocusTimer.maxBreakMinutes}.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _cycles,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Sessões até a pausa longa',
                ),
                validator: (value) =>
                    _parseInRange(
                          value ?? '',
                          FocusTimer.minCycles,
                          FocusTimer.maxCycles,
                        ) ==
                        null
                    ? 'Use ${FocusTimer.minCycles} a ${FocusTimer.maxCycles}.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Salvar')),
      ],
    );
  }
}
