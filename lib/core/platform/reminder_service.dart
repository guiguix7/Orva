import '../database/gamification_repository.dart';
import '../database/orva_repository.dart';
import '../domain/gamification.dart';
import '../domain/reminder_schedule.dart';
import '../logging/orva_diagnostics.dart';
import 'reminder_bridge.dart';

/// Keeps the native opt-in reminder aligned with the latest gamification state:
/// next eligible active day/time, skipping active, rest and paused days.
abstract final class OrvaReminderService {
  static Future<void> sync({
    required OrvaRepository repo,
    GamificationState? state,
    DateTime? now,
  }) async {
    if (!OrvaReminderBridge.isSupported) return;
    try {
      if (!await OrvaReminderBridge.hasPermission()) {
        await OrvaReminderBridge.cancel();
        return;
      }
      final current = state ?? await repo.loadGamificationState(today: now);
      if (!current.reminderEnabled) {
        await OrvaReminderBridge.cancel();
        return;
      }
      final localNow = now ?? DateTime.now();
      final pausedUntil = current.pausedUntil == null
          ? null
          : Gamification.parseDateKey(current.pausedUntil!);
      final next = nextReminderDateTime(
        now: localNow,
        minute: current.reminderMinute,
        activeWeekdays: current.activeWeekdays,
        pausedUntil: pausedUntil,
        todayActive: current.todayState == 'active',
      );
      if (next == null) {
        await OrvaReminderBridge.cancel();
        return;
      }
      await OrvaReminderBridge.schedule(
        next,
        minute: current.reminderMinute,
        activeWeekdays: current.activeWeekdays,
        pausedUntil: current.pausedUntil,
      );
    } catch (error, stackTrace) {
      OrvaDiagnostics.instance.recordException(
        error,
        stackTrace,
        category: 'reminders',
        module: 'gamification',
        severity: DiagnosticSeverity.warning,
      );
    }
  }
}
