import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/gamification_repository.dart';
import '../../core/database/orva_repository.dart';
import '../../core/domain/gamification.dart';
import '../../core/domain/gamification_feedback.dart';
import '../../core/platform/reminder_service.dart';

/// Runs one real action, reconciles progression and shows the compact XP
/// feedback in a single snackbar (rapid actions replace the previous one).
Future<GamificationFeedback?> runGamificationAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action, {
  DateTime? today,
  GamificationState? before,
  String? message,
}) async {
  final repo = ref.read(repositoryProvider);
  GamificationState? previous = before;
  if (previous == null) {
    try {
      previous = await repo.loadGamificationState(today: today);
    } catch (_) {
      previous = null;
    }
  }
  await action();
  GamificationState? after;
  try {
    after = await repo.loadGamificationState(today: today);
  } catch (_) {
    after = null;
  }
  GamificationFeedback? feedback;
  if (previous != null && after != null) {
    feedback = GamificationFeedback.between(previous, after);
  }
  if (after != null) {
    await OrvaReminderService.sync(repo: repo, state: after, now: today);
  }
  if (!context.mounted) return feedback;
  final text = feedback != null && !feedback.isEmpty
      ? feedback.message
      : (message ?? '');
  if (text.isNotEmpty) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) {
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );
    }
  }
  return feedback;
}
