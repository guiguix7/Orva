/// Pure timer and Pomodoro policy. No timers, widgets, or I/O live here so
/// phase transitions and formatting stay deterministic and testable.
library;

enum PomodoroPhase { work, shortBreak, longBreak }

abstract final class FocusTimer {
  static const int defaultWorkMinutes = 25;
  static const int defaultShortBreakMinutes = 5;
  static const int defaultLongBreakMinutes = 15;
  static const int defaultCyclesBeforeLongBreak = 4;

  static const int minWorkMinutes = 1;
  static const int maxWorkMinutes = 180;
  static const int minBreakMinutes = 1;
  static const int maxBreakMinutes = 120;
  static const int minCycles = 1;
  static const int maxCycles = 8;

  static const List<int> focusPresetMinutes = [15, 25, 45, 60, 90];

  static int clampMinutes(int value, {required int min, required int max}) =>
      value.clamp(min, max);

  /// mm:ss under one hour, hh:mm:ss from one hour up.
  static String format(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) return '${hours.toString().padLeft(2, '0')}:$mm:$ss';
    return '$mm:$ss';
  }

  static int phaseSeconds(
    PomodoroPhase phase, {
    required int workMinutes,
    required int shortBreakMinutes,
    required int longBreakMinutes,
  }) => switch (phase) {
    PomodoroPhase.work => workMinutes * 60,
    PomodoroPhase.shortBreak => shortBreakMinutes * 60,
    PomodoroPhase.longBreak => longBreakMinutes * 60,
  };

  /// Phase reached after [current] finishes. A long break follows each
  /// completed block of [cyclesBeforeLongBreak] work sessions.
  static PomodoroPhase nextPhase({
    required PomodoroPhase current,
    required int completedWorkSessions,
    int cyclesBeforeLongBreak = defaultCyclesBeforeLongBreak,
  }) {
    if (current != PomodoroPhase.work) return PomodoroPhase.work;
    final cycles = cyclesBeforeLongBreak <= 0
        ? defaultCyclesBeforeLongBreak
        : cyclesBeforeLongBreak;
    return completedWorkSessions > 0 && completedWorkSessions % cycles == 0
        ? PomodoroPhase.longBreak
        : PomodoroPhase.shortBreak;
  }

  static String phaseLabel(PomodoroPhase phase) => switch (phase) {
    PomodoroPhase.work => 'Foco',
    PomodoroPhase.shortBreak => 'Pausa curta',
    PomodoroPhase.longBreak => 'Pausa longa',
  };

  /// Whole minutes spent, rounded up with a minimum of one minute, so a real
  /// short session is still recorded honestly as elapsed time.
  static int elapsedMinutes(int elapsedSeconds) {
    final safe = elapsedSeconds < 0 ? 0 : elapsedSeconds;
    if (safe == 0) return 0;
    return ((safe + 59) ~/ 60).clamp(1, 1440);
  }
}
