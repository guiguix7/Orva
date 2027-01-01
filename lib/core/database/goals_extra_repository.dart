import 'package:drift/drift.dart';

import '../domain/goal_progress.dart';
import 'orva_repository.dart';

/// Milestones and automatic linked progress for intelligent goals.
extension GoalsExtraRepository on OrvaRepository {
  Future<List<Map<String, Object?>>> getGoalMilestones(String goalId) => rows(
    '''SELECT * FROM goal_milestones WHERE goal_id=?
       ORDER BY order_index, created_at, id''',
    [Variable.withString(goalId)],
  );

  Future<void> saveGoalMilestone({
    String? id,
    required String goalId,
    required String title,
    int? orderIndex,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError('Informe a etapa da meta.');
    final goal = await rows('SELECT id FROM goals WHERE id = ?', [
      Variable.withString(goalId),
    ]);
    if (goal.isEmpty) throw ArgumentError('Meta não encontrada.');
    final now = timestamp();
    if (id == null) {
      var position = orderIndex;
      if (position == null) {
        final max = await rows(
          'SELECT COALESCE(MAX(order_index), -1) AS max_index FROM goal_milestones WHERE goal_id = ?',
          [Variable.withString(goalId)],
        );
        position = ((max.first['max_index'] as num?)?.toInt() ?? -1) + 1;
      }
      await execute(
        '''INSERT INTO goal_milestones(
          id, goal_id, title, order_index, is_done, completed_at, created_at, updated_at
        ) VALUES(?,?,?,?,0,NULL,?,?)''',
        [newId(), goalId, cleanTitle, position, now, now],
      );
    } else {
      await execute(
        'UPDATE goal_milestones SET title=?, updated_at=? WHERE id=? AND goal_id=?',
        [cleanTitle, now, id, goalId],
      );
    }
  }

  Future<void> setGoalMilestoneDone(String id, bool done) async {
    final existing = await rows(
      'SELECT goal_id, is_done FROM goal_milestones WHERE id = ?',
      [Variable.withString(id)],
    );
    if (existing.isEmpty) throw ArgumentError('Etapa não encontrada.');
    final now = timestamp();
    await execute(
      'UPDATE goal_milestones SET is_done=?, completed_at=?, updated_at=? WHERE id=?',
      [done ? 1 : 0, done ? now : null, now, id],
    );
  }

  Future<void> deleteGoalMilestone(String id) =>
      execute('DELETE FROM goal_milestones WHERE id=?', [id]);

  /// Recomputes progress for every linked active/completed goal from source
  /// records, writing a history row only when the percentage changes.
  Future<void> refreshLinkedGoalProgress() async {
    final goals = await rows(
      "SELECT * FROM goals WHERE link_source IS NOT NULL AND status != 'archived'",
    );
    for (final goal in goals) {
      if (!shouldRefreshGoalProgress(goal)) continue;
      final id = goal['id'] as String;
      final source = goal['link_source'] as String;
      final sourceId = goal['link_source_id'] as String?;
      final target = (goal['link_target'] as num).toDouble();
      final start = (goal['start_date'] as String?)?.trim() ?? '';
      final deadline = (goal['deadline'] as String?)?.trim() ?? '';
      final recorded = await _recordedTotal(
        source: source,
        sourceId: sourceId,
        start: start,
        deadline: deadline,
      );
      final progress = linkedGoalProgress(recorded: recorded, target: target);
      final previous = (goal['progress_value'] as num?)?.toDouble() ?? 0;
      if ((previous - progress).abs() < 0.05) continue;
      final now = timestamp();
      await db.transaction(() async {
        await execute(
          'UPDATE goals SET progress_value=?, updated_at=? WHERE id=?',
          [progress, now, id],
        );
        await execute(
          'INSERT INTO goal_progress_history(id,goal_id,progress_value,note,recorded_at) VALUES(?,?,?,?,?)',
          [newId(), id, progress, 'Calculado automaticamente', now],
        );
      });
    }
  }

  Future<double> _recordedTotal({
    required String source,
    required String? sourceId,
    required String start,
    required String deadline,
  }) async {
    final from = start.isEmpty ? '0000-01-01' : start;
    final to = deadline.isEmpty ? '9999-12-31' : deadline;
    switch (source) {
      case 'habit':
        final where = ['log_date >= ?', 'log_date <= ?', 'quantity > 0'];
        final args = <Variable<Object>>[
          Variable.withString(from),
          Variable.withString(to),
        ];
        if (sourceId != null && sourceId.isNotEmpty) {
          where.add('habit_id = ?');
          args.add(Variable.withString(sourceId));
        }
        final result = await rows(
          'SELECT COALESCE(SUM(quantity),0) AS total FROM habit_logs WHERE ${where.join(' AND ')}',
          args,
        );
        return _total(result);
      case 'study':
        final where = ['session_date >= ?', 'session_date <= ?'];
        final args = <Variable<Object>>[
          Variable.withString(from),
          Variable.withString(to),
        ];
        if (sourceId != null && sourceId.isNotEmpty) {
          where.add('subject_id = ?');
          args.add(Variable.withString(sourceId));
        }
        final result = await rows(
          'SELECT COALESCE(SUM(duration_minutes),0) AS total FROM study_sessions WHERE ${where.join(' AND ')}',
          args,
        );
        return _total(result);
      case 'checklist':
        final result = await rows(
          '''SELECT COUNT(*) AS total
             FROM checklist_occurrence_items oi
             JOIN checklist_occurrences o ON o.id = oi.occurrence_id
             WHERE oi.completed = 1 AND o.reference_date >= ? AND o.reference_date <= ?''',
          [Variable.withString(from), Variable.withString(to)],
        );
        return _total(result);
      case 'mission':
        final where = [
          "status = 'completed'",
          'completed_date IS NOT NULL',
          'completed_date >= ?',
          'completed_date <= ?',
        ];
        final args = <Variable<Object>>[
          Variable.withString(from),
          Variable.withString(to),
        ];
        if (sourceId != null && sourceId.isNotEmpty) {
          where.add('mission_id = ?');
          args.add(Variable.withString(sourceId));
        }
        final result = await rows(
          'SELECT COUNT(*) AS total FROM mission_occurrences WHERE ${where.join(' AND ')}',
          args,
        );
        return _total(result);
      default:
        return 0;
    }
  }

  double _total(List<Map<String, Object?>> rows) {
    if (rows.isEmpty) return 0;
    final value = rows.first['total'];
    return value is num ? value.toDouble() : 0;
  }
}
