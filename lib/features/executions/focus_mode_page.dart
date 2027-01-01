import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/executions_repository.dart';
import '../../core/database/orva_repository.dart';
import '../../core/domain/focus_timer.dart';
import '../../core/theme/orva_theme.dart';
import '../../core/widgets/orva_widgets.dart';
import '../journey/gamification_feedback.dart';

const _focusSurface = Color(0xFF0E1B19);
const _focusText = Color(0xFFF4F1EA);
const _focusMuted = Color(0xFFB9C4C1);

/// Distraction-free focus timer. It runs only while this page is open and
/// records the elapsed time as a real execution when the user finishes.
class FocusModePage extends ConsumerStatefulWidget {
  const FocusModePage({
    super.key,
    this.initialMinutes = FocusTimer.defaultWorkMinutes,
    this.initialTitle = 'Sessão de foco',
    this.initialCategory = '',
  });

  final int initialMinutes;
  final String initialTitle;
  final String initialCategory;

  @override
  ConsumerState<FocusModePage> createState() => _FocusModePageState();
}

class _FocusModePageState extends ConsumerState<FocusModePage> {
  late final TextEditingController _title;
  late final TextEditingController _category;
  late int _totalSeconds;
  late int _remainingSeconds;
  bool _running = false;
  bool _started = false;
  bool _saving = false;
  DateTime? _deadline;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final minutes = FocusTimer.clampMinutes(
      widget.initialMinutes,
      min: FocusTimer.minWorkMinutes,
      max: FocusTimer.maxWorkMinutes,
    );
    _totalSeconds = minutes * 60;
    _remainingSeconds = _totalSeconds;
    _title = TextEditingController(
      text: widget.initialTitle.trim().isEmpty
          ? 'Sessão de foco'
          : widget.initialTitle.trim(),
    );
    _category = TextEditingController(text: widget.initialCategory.trim());
    _setImmersive(true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _title.dispose();
    _category.dispose();
    _setImmersive(false);
    super.dispose();
  }

  void _setImmersive(bool enabled) {
    try {
      SystemChrome.setEnabledSystemUIMode(
        enabled ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    } catch (_) {
      // Platform without system UI channels keeps the default chrome.
    }
  }

  int get _elapsedSeconds =>
      (_totalSeconds - _remainingSeconds).clamp(0, _totalSeconds);

  void _selectMinutes(int minutes) {
    if (_started) return;
    final safe = FocusTimer.clampMinutes(
      minutes,
      min: FocusTimer.minWorkMinutes,
      max: FocusTimer.maxWorkMinutes,
    );
    setState(() {
      _totalSeconds = safe * 60;
      _remainingSeconds = _totalSeconds;
    });
  }

  void _start() {
    if (_running) return;
    if (_remainingSeconds <= 0) {
      _remainingSeconds = _totalSeconds;
    }
    final now = DateTime.now();
    _started = true;
    _running = true;
    _deadline = now.add(Duration(seconds: _remainingSeconds));
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    setState(() {});
  }

  void _pause() {
    if (!_running) return;
    _timer?.cancel();
    _timer = null;
    final remaining = _deadline?.difference(DateTime.now()).inSeconds;
    if (remaining != null && remaining >= 0) {
      _remainingSeconds = remaining;
    }
    _deadline = null;
    _running = false;
    setState(() {});
  }

  void _tick() {
    final deadline = _deadline;
    if (deadline == null) return;
    final remaining = deadline.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      _timer?.cancel();
      _timer = null;
      _deadline = null;
      _running = false;
      _remainingSeconds = 0;
      if (mounted) setState(() {});
      _finishAndSave();
      return;
    }
    if (mounted) setState(() => _remainingSeconds = remaining);
  }

  Future<void> _finishAndSave() async {
    if (_saving) return;
    final elapsed = _elapsedSeconds;
    final minutes = FocusTimer.elapsedMinutes(elapsed);
    if (minutes <= 0) {
      if (mounted) Navigator.pop(context, false);
      return;
    }
    setState(() => _saving = true);
    _timer?.cancel();
    _timer = null;
    final now = DateTime.now();
    final title = _title.text.trim().isEmpty
        ? 'Sessão de foco'
        : _title.text.trim();
    try {
      await runGamificationAction(
        context,
        ref,
        () async {
          await ref
              .read(repositoryProvider)
              .saveExecution(
                title: title,
                category: _category.text.trim(),
                durationMinutes: minutes,
                startedAt: now.subtract(Duration(seconds: elapsed)),
                endedAt: now,
                source: 'pomodoro',
                referenceDate: now,
              );
        },
        today: now,
        message: 'Sessão de foco registrada.',
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _running = false;
      });
      showOrvaError(context, error);
    }
  }

  Future<void> _close() async {
    if (_elapsedSeconds <= 0) {
      Navigator.pop(context, false);
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Sair do modo foco?'),
        content: Text(
          'Você já focou ${FocusTimer.format(_elapsedSeconds)}. '
          'O tempo só é registrado se você salvar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, 'continue'),
            child: const Text('Continuar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, 'discard'),
            child: const Text('Sair sem registrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, 'save'),
            child: const Text('Registrar e sair'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'save') {
      await _finishAndSave();
    } else if (choice == 'discard') {
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedMinutes = _totalSeconds ~/ 60;
    return Scaffold(
      backgroundColor: _focusSurface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Sair do modo foco',
                    onPressed: _saving ? null : _close,
                    icon: const Icon(Icons.close_rounded, color: _focusText),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.center_focus_strong_rounded,
                          size: 15,
                          color: OrvaColors.terracotta,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Modo foco',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: _focusText),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Text(
                        FocusTimer.format(_remainingSeconds),
                        style: orvaMonoStyle(
                          fontSize: 68,
                          fontWeight: FontWeight.w700,
                          color: _focusText,
                          letterSpacing: -2,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _running
                            ? 'Mantenha o foco. O tempo continua se você pausar.'
                            : _started && _elapsedSeconds > 0
                            ? 'Pausado em ${FocusTimer.format(_elapsedSeconds)} de foco'
                            : 'Tela limpa, só você e o próximo passo.',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: _focusMuted),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 22),
                      if (!_started) ...[
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final minutes in FocusTimer.focusPresetMinutes)
                              ChoiceChip(
                                label: Text('$minutes min'),
                                selected: selectedMinutes == minutes,
                                onSelected: (_) => _selectMinutes(minutes),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _title,
                          style: const TextStyle(color: _focusText),
                          decoration: InputDecoration(
                            labelText: 'O que você vai fazer?',
                            labelStyle: const TextStyle(color: _focusMuted),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.06),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: OrvaColors.terracotta,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _category,
                          style: const TextStyle(color: _focusText),
                          decoration: InputDecoration(
                            labelText: 'Categoria (opcional)',
                            labelStyle: const TextStyle(color: _focusMuted),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.06),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: OrvaColors.terracotta,
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        Text(
                          _title.text.trim().isEmpty
                              ? 'Sessão de foco'
                              : _title.text.trim(),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: _focusText),
                          textAlign: TextAlign.center,
                        ),
                        if (_category.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _category.text.trim(),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: _focusMuted),
                          ),
                        ],
                      ],
                      const SizedBox(height: 26),
                      if (!_started)
                        FilledButton.icon(
                          onPressed: _saving ? null : _start,
                          style: FilledButton.styleFrom(
                            backgroundColor: OrvaColors.terracotta,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(220, 52),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Iniciar foco'),
                        )
                      else
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            FilledButton.icon(
                              onPressed: _saving
                                  ? null
                                  : (_running ? _pause : _start),
                              style: FilledButton.styleFrom(
                                backgroundColor: OrvaColors.terracotta,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(150, 50),
                              ),
                              icon: Icon(
                                _running
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              label: Text(_running ? 'Pausar' : 'Continuar'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _saving || _elapsedSeconds <= 0
                                  ? null
                                  : _finishAndSave,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _focusText,
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.25),
                                ),
                                minimumSize: const Size(180, 50),
                              ),
                              icon: const Icon(Icons.check_rounded),
                              label: Text(
                                'Registrar ${FocusTimer.elapsedMinutes(_elapsedSeconds)} min',
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 16),
                      Text(
                        'O modo foco funciona enquanto esta tela está aberta. '
                        'Ao terminar, o tempo vira uma execução real.',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: _focusMuted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
