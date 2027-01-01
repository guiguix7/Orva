import 'package:drift/drift.dart';

import '../domain/gamification.dart';
import '../domain/missions.dart';
import 'gamification_repository.dart';
import 'orva_repository.dart';

final _missionDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

String _missionStartKey(Map<String, Object?> mission, String todayKey) {
  final start = mission['start_date'] as String?;
  if (start != null && _missionDatePattern.hasMatch(start)) return start;
  final created = (mission['created_at'] as String?)?.trim() ?? '';
  if (created.length >= 10) {
    final key = created.substring(0, 10);
    // A creation timestamp after "today" only happens with clock changes or
    // injected test dates; it must not hide the current occurrence.
    if (_missionDatePattern.hasMatch(key) && key.compareTo(todayKey) <= 0) {
      return key;
    }
  }
  return todayKey;
}

Future<List<Map<String, Object?>>> _missionRows(
  OrvaRepository repo,
  String sql, [
  List<Object?> args = const [],
]) {
  return repo.rows(sql, [
    for (final arg in args) Variable<String>('${arg ?? ''}'),
  ]);
}

/// Missions: manual or record-derived objectives with stable periods, durable
/// occurrence snapshots and idempotent XP via the shared ledger.
extension MissionsRepository on OrvaRepository {
  /// Runs inside `reconcileGamification`'s transaction. Creates stable
  /// occurrences at most once per mission/period, recomputes integrated
  /// progress (including old periods since progression started) and returns
  /// every completed occurrence for XP evaluation.
  Future<List<Map<String, Object?>>> prepareMissionCompletions({
    required String todayKey,
    required String startedAt,
  }) async {
    final today = Gamification.parseDateKey(todayKey);
    final missions = await _missionRows(
      this,
      'SELECT * FROM missions WHERE is_archived = 0',
    );
    for (final mission in missions) {
      final id = mission['id'] as String;
      final cadence = mission['cadence'] as String;
      final mode = mission['mode'] as String;
      final rawStart = mission['start_date'] as String?;
      final rawEnd = mission['end_date'] as String?;
      final missionStart =
          rawStart != null && _missionDatePattern.hasMatch(rawStart)
          ? rawStart
          : _missionStartKey(mission, todayKey);
      // Missions never create history before progression started.
      final effectiveStart = missionStart.compareTo(startedAt) < 0
          ? startedAt
          : missionStart;
      final missionEnd = rawEnd != null && _missionDatePattern.hasMatch(rawEnd)
          ? rawEnd
          : null;
      final lastAllowed =
          missionEnd != null && missionEnd.compareTo(todayKey) < 0
          ? missionEnd
          : todayKey;
      if (effectiveStart.compareTo(todayKey) > 0 ||
          effectiveStart.compareTo(lastAllowed) > 0) {
        continue;
      }
      final existingRows = await _missionRows(
        this,
        'SELECT * FROM mission_occurrences WHERE mission_id = ?',
        [id],
      );
      final existingByPeriod = {
        for (final row in existingRows) row['period_key'] as String: row,
      };
      if (mode != 'integrated') {
        // Manual missions keep one current-period occurrence: completion is a
        // user action and old manual periods do not auto-complete.
        if (missionEnd != null && todayKey.compareTo(missionEnd) > 0) {
          continue;
        }
        final period = missionPeriodFor(cadence, today);
        if (existingByPeriod.containsKey(period.key)) continue;
        await _insertMissionOccurrence(
          mission,
          period,
          progress: 0,
          completed: false,
          completedDate: null,
        );
        continue;
      }
      final periods = missionPeriodsBetween(
        cadence,
        effectiveStart,
        lastAllowed,
      );
      for (final period in periods) {
        final existing = existingByPeriod[period.key];
        final isCurrent =
            period.start.compareTo(todayKey) <= 0 &&
            period.end.compareTo(todayKey) >= 0;
        if (existing == null) {
          // New occurrences count records from the mission start (clamped to
          // progression start) and never count future-dated records.
          final rangeStart = period.start.compareTo(effectiveStart) < 0
              ? effectiveStart
              : period.start;
          final rangeEnd = period.end.compareTo(todayKey) > 0
              ? todayKey
              : period.end;
          final threshold = (mission['threshold'] as num).toDouble();
          final progress = await _missionProgress(
            criteria: mission['criteria_type'] as String?,
            sourceType: mission['source_type'] as String?,
            sourceId: mission['source_id'] as String?,
            start: rangeStart,
            end: rangeEnd,
          );
          final completed = progress >= threshold;
          await _insertMissionOccurrence(
            mission,
            period,
            progress: progress,
            completed: completed,
            completedDate: completed
                ? (isCurrent ? todayKey : period.end)
                : null,
          );
          continue;
        }
        // Only integrated snapshots are recalculated; manual history stays.
        if (existing['mode_snapshot'] != 'integrated') continue;
        final storedStart = existing['period_start'] as String;
        final storedEnd = existing['period_end'] as String;
        final rangeStart = storedStart.compareTo(startedAt) < 0
            ? startedAt
            : storedStart;
        final rangeEnd = storedEnd.compareTo(todayKey) > 0
            ? todayKey
            : storedEnd;
        final progress = await _missionProgress(
          criteria: existing['criteria_type_snapshot'] as String?,
          sourceType: existing['source_type_snapshot'] as String?,
          sourceId: existing['source_id_snapshot'] as String?,
          start: rangeStart,
          end: rangeEnd,
        );
        final threshold = (existing['threshold_snapshot'] as num).toDouble();
        final wasCompleted = existing['status'] == 'completed';
        if (progress >= threshold && !wasCompleted) {
          final completedDate = isCurrent ? todayKey : storedEnd;
          await execute(
            '''UPDATE mission_occurrences
               SET progress = ?, status = 'completed', completed_source = 'integrated',
                   completed_at = ?, completed_date = ?, updated_at = ?
               WHERE id = ?''',
            [progress, timestamp(), completedDate, timestamp(), existing['id']],
          );
        } else if (progress < threshold && wasCompleted) {
          // Correction policy: an occurrence returns to open and the reward is
          // reversed by the ledger reconciliation; nothing is erased.
          await execute(
            '''UPDATE mission_occurrences
               SET progress = ?, status = 'open', completed_source = NULL,
                   completed_at = NULL, completed_date = NULL, updated_at = ?
               WHERE id = ?''',
            [progress, timestamp(), existing['id']],
          );
        } else if ((existing['progress'] as num?)?.toDouble() != progress) {
          await execute(
            'UPDATE mission_occurrences SET progress = ?, updated_at = ? WHERE id = ?',
            [progress, timestamp(), existing['id']],
          );
        }
      }
    }
    final completed = await _missionRows(this, '''
      SELECT id, reward_xp_snapshot, completed_date
      FROM mission_occurrences
      WHERE status = 'completed' AND completed_date IS NOT NULL
      ORDER BY completed_date, id
    ''');
    return completed.map(Map<String, Object?>.from).toList();
  }

  Future<void> _insertMissionOccurrence(
    Map<String, Object?> mission,
    MissionPeriod period, {
    required double progress,
    required bool completed,
    required String? completedDate,
  }) async {
    final mode = mission['mode'] as String;
    final threshold = (mission['threshold'] as num).toDouble();
    final reward = (mission['reward_xp'] as num).toInt();
    final now = timestamp();
    await execute(
      '''INSERT OR IGNORE INTO mission_occurrences(
        id, mission_id, period_key, period_start, period_end,
        title_snapshot, mode_snapshot, criteria_type_snapshot,
        source_type_snapshot, source_id_snapshot, threshold_snapshot,
        reward_xp_snapshot, progress, status, completed_source,
        completed_at, completed_date, created_at, updated_at
      ) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        newId(),
        mission['id'],
        period.key,
        period.start,
        period.end,
        mission['title'],
        mode,
        mission['criteria_type'],
        mission['source_type'],
        mission['source_id'],
        threshold,
        reward,
        progress,
        completed ? 'completed' : 'open',
        completed ? 'integrated' : null,
        completed ? now : null,
        completedDate,
        now,
        now,
      ],
    );
  }

  Future<double> _missionProgress({
    required String? criteria,
    required String? sourceType,
    required String? sourceId,
    required String start,
    required String end,
  }) async {
    if (criteria == null || sourceType == null) return 0;
    switch (criteria) {
      case MissionCriteria.sessions:
      case MissionCriteria.minutes:
      case MissionCriteria.activeDays:
        final table = switch (sourceType) {
          MissionCriteria.study => 'study_sessions',
          MissionCriteria.hobby => 'hobby_sessions',
          MissionCriteria.execution => 'executions',
          MissionCriteria.checklist => 'checklist_occurrences',
          MissionCriteria.habit => 'habit_logs',
          _ => null,
        };
        if (table == null) return 0;
        if (sourceType == MissionCriteria.checklist) {
          if (criteria != MissionCriteria.activeDays) return 0;
          final result = await _missionRows(
            this,
            '''
            SELECT COUNT(DISTINCT o.reference_date) AS total
            FROM checklist_occurrence_items oi
            JOIN checklist_occurrences o ON o.id = oi.occurrence_id
            WHERE oi.completed = 1 AND o.reference_date >= ? AND o.reference_date <= ?
          ''',
            [start, end],
          );
          return _num(result, 'total');
        }
        if (sourceType == MissionCriteria.habit) {
          if (criteria == MissionCriteria.activeDays) {
            // Eligible habit days require reaching the habit target, matching
            // the Chama eligibility rule; a partial log is not a full day.
            final args = <Object?>[start, end];
            var where =
                'hl.log_date >= ? AND hl.log_date <= ? '
                'AND hl.quantity > 0 '
                'AND (h.target_value IS NULL OR hl.quantity >= h.target_value)';
            if (sourceId != null && sourceId.isNotEmpty) {
              where += ' AND hl.habit_id = ?';
              args.add(sourceId);
            }
            final result = await _missionRows(
              this,
              'SELECT COUNT(DISTINCT hl.log_date) AS total '
              'FROM habit_logs hl JOIN habits h ON h.id = hl.habit_id '
              'WHERE $where',
              args,
            );
            return _num(result, 'total');
          }
          final where = StringBuffer(
            'log_date >= ? AND log_date <= ? AND quantity > 0',
          );
          final args = <Object?>[start, end];
          if (sourceId != null && sourceId.isNotEmpty) {
            where.write(' AND habit_id = ?');
            args.add(sourceId);
          }
          if (criteria == MissionCriteria.sessions) {
            final result = await _missionRows(
              this,
              'SELECT COUNT(*) AS total FROM habit_logs WHERE $where',
              args,
            );
            return _num(result, 'total');
          }
          final result = await _missionRows(
            this,
            'SELECT COALESCE(SUM(quantity), 0) AS total FROM habit_logs WHERE $where',
            args,
          );
          return _num(result, 'total');
        }
        final dateColumn = switch (sourceType) {
          MissionCriteria.study || MissionCriteria.hobby => 'session_date',
          _ => 'reference_date',
        };
        final extra = sourceType == MissionCriteria.execution
            ? " AND reference_type NOT IN ('study','hobby')"
            : '';
        final where = '$dateColumn >= ? AND $dateColumn <= ?$extra';
        final args = <Object?>[start, end];
        if (criteria == MissionCriteria.sessions) {
          final result = await _missionRows(
            this,
            'SELECT COUNT(*) AS total FROM $table WHERE $where',
            args,
          );
          return _num(result, 'total');
        }
        if (criteria == MissionCriteria.minutes) {
          final result = await _missionRows(
            this,
            'SELECT COALESCE(SUM(duration_minutes), 0) AS total FROM $table WHERE $where',
            args,
          );
          return _num(result, 'total');
        }
        final result = await _missionRows(
          this,
          'SELECT COUNT(DISTINCT $dateColumn) AS total FROM $table WHERE $where',
          args,
        );
        return _num(result, 'total');
      case MissionCriteria.checklistItems:
        final result = await _missionRows(
          this,
          '''
          SELECT COUNT(*) AS total
          FROM checklist_occurrence_items oi
          JOIN checklist_occurrences o ON o.id = oi.occurrence_id
          WHERE oi.completed = 1 AND o.reference_date >= ? AND o.reference_date <= ?
        ''',
          [start, end],
        );
        return _num(result, 'total');
      case MissionCriteria.habitQuantity:
        final args = <Object?>[start, end];
        var where = 'log_date >= ? AND log_date <= ? AND quantity > 0';
        if (sourceType == MissionCriteria.habit &&
            sourceId != null &&
            sourceId.isNotEmpty) {
          where += ' AND habit_id = ?';
          args.add(sourceId);
        }
        final result = await _missionRows(
          this,
          'SELECT COALESCE(SUM(quantity), 0) AS total FROM habit_logs WHERE $where',
          args,
        );
        return _num(result, 'total');
      default:
        return 0;
    }
  }

  double _num(List<Map<String, Object?>> rows, String key) {
    if (rows.isEmpty) return 0;
    final value = rows.first[key];
    return value is num ? value.toDouble() : 0;
  }

  Future<List<MissionBoardItem>> loadMissionBoard({DateTime? today}) async {
    await reconcileGamification(today: today);
    final now = today ?? DateTime.now();
    final todayKey = Gamification.dateKey(now);
    final missions = await _missionRows(
      this,
      'SELECT * FROM missions ORDER BY is_archived ASC, created_at DESC',
    );
    final result = <MissionBoardItem>[];
    for (final mission in missions) {
      final id = mission['id'] as String;
      final cadence = mission['cadence'] as String;
      final period = missionPeriodFor(cadence, now);
      final occurrences = await _missionRows(
        this,
        'SELECT * FROM mission_occurrences WHERE mission_id = ? AND period_key = ?',
        [id, period.key],
      );
      final occurrence = occurrences.isEmpty ? null : occurrences.first;
      final startDate = mission['start_date'] as String?;
      final endDate = mission['end_date'] as String?;
      final activeNow =
          (startDate == null || todayKey.compareTo(startDate) >= 0) &&
          (endDate == null || todayKey.compareTo(endDate) <= 0);
      result.add(
        MissionBoardItem(
          missionId: id,
          title: mission['title'] as String,
          description: (mission['description'] as String?) ?? '',
          cadence: cadence,
          mode: mission['mode'] as String,
          criteriaType: mission['criteria_type'] as String?,
          sourceType: mission['source_type'] as String?,
          sourceId: mission['source_id'] as String?,
          threshold: (mission['threshold'] as num?)?.toDouble() ?? 1,
          rewardXp: MissionRewards.xpFor(cadence),
          archived: (mission['is_archived'] as num?)?.toInt() == 1,
          startDate: startDate,
          endDate: endDate,
          occurrenceId: activeNow ? (occurrence?['id'] as String?) : null,
          periodKey: activeNow ? period.key : null,
          periodStart: activeNow ? period.start : null,
          periodEnd: activeNow ? period.end : null,
          progress: (occurrence?['progress'] as num?)?.toDouble() ?? 0,
          completed: occurrence?['status'] == 'completed',
          completedSource: occurrence?['completed_source'] as String?,
          completedAt: occurrence?['completed_at'] as String?,
        ),
      );
    }
    return result;
  }

  Future<List<Map<String, Object?>>> getMissionOccurrences(
    String missionId,
  ) async {
    return _missionRows(
      this,
      '''SELECT * FROM mission_occurrences
         WHERE mission_id = ?
         ORDER BY period_start DESC, created_at DESC''',
      [missionId],
    );
  }

  Future<void> saveMission({
    String? id,
    required String title,
    String description = '',
    required String cadence,
    required String mode,
    String? criteriaType,
    String? sourceType,
    String? sourceId,
    double threshold = 1,
    String? startDate,
    String? endDate,
    DateTime? today,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty)
      throw ArgumentError('Informe um título para a missão.');
    if (!MissionCadence.all.contains(cadence)) {
      throw ArgumentError('Cadência de missão inválida.');
    }
    if (mode != 'manual' && mode != 'integrated') {
      throw ArgumentError('Modo de missão inválido.');
    }
    // Rewards are fixed by cadence and never chosen by the user.
    final rewardXp = MissionRewards.xpFor(cadence);
    String? cleanCriteria;
    String? cleanSource;
    String? cleanSourceId;
    var cleanThreshold = threshold;
    if (mode == 'integrated') {
      if (criteriaType == null || !MissionCriteria.all.contains(criteriaType)) {
        throw ArgumentError('Escolha um critério para a missão integrada.');
      }
      final allowed = MissionCriteria.sourcesFor(criteriaType);
      if (sourceType == null || !allowed.contains(sourceType)) {
        throw ArgumentError('Escolha uma fonte compatível com o critério.');
      }
      if (threshold <= 0) {
        throw ArgumentError('O limiar deve ser maior que zero.');
      }
      cleanCriteria = criteriaType;
      cleanSource = sourceType;
      cleanSourceId = sourceType == MissionCriteria.habit ? sourceId : null;
      if (sourceType == MissionCriteria.habit &&
          (cleanSourceId == null || cleanSourceId.isEmpty)) {
        throw ArgumentError('Escolha o hábito desta missão.');
      }
      if (cleanSourceId != null) {
        final habit = await _missionRows(
          this,
          'SELECT id FROM habits WHERE id = ?',
          [cleanSourceId],
        );
        if (habit.isEmpty) throw ArgumentError('Hábito não encontrado.');
      }
    } else {
      cleanThreshold = 1;
    }
    final cleanStart =
        startDate != null && _missionDatePattern.hasMatch(startDate)
        ? startDate
        : null;
    final cleanEnd = endDate != null && _missionDatePattern.hasMatch(endDate)
        ? endDate
        : null;
    if (cleanStart != null &&
        cleanEnd != null &&
        cleanEnd.compareTo(cleanStart) < 0) {
      throw ArgumentError('A data final deve ser depois do início.');
    }
    final now = timestamp();
    if (id == null) {
      await execute(
        '''INSERT INTO missions(
          id, title, description, cadence, mode, criteria_type, source_type,
          source_id, threshold, reward_xp, start_date, end_date, is_archived,
          created_at, updated_at
        ) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,0,?,?)''',
        [
          newId(),
          cleanTitle,
          description.trim(),
          cadence,
          mode,
          cleanCriteria,
          cleanSource,
          cleanSourceId,
          cleanThreshold,
          rewardXp,
          cleanStart,
          cleanEnd,
          now,
          now,
        ],
      );
    } else {
      final existing = await _missionRows(
        this,
        'SELECT id FROM missions WHERE id = ?',
        [id],
      );
      if (existing.isEmpty) throw ArgumentError('Missão não encontrada.');
      await execute(
        '''UPDATE missions SET
          title=?, description=?, cadence=?, mode=?, criteria_type=?,
          source_type=?, source_id=?, threshold=?, reward_xp=?, start_date=?,
          end_date=?, updated_at=?
        WHERE id=?''',
        [
          cleanTitle,
          description.trim(),
          cadence,
          mode,
          cleanCriteria,
          cleanSource,
          cleanSourceId,
          cleanThreshold,
          rewardXp,
          cleanStart,
          cleanEnd,
          now,
          id,
        ],
      );
      // Only open occurrences of the current period follow the new version;
      // completed/historical occurrences keep their snapshots.
      final todayKey = Gamification.dateKey(today ?? DateTime.now());
      await execute(
        '''UPDATE mission_occurrences SET
          title_snapshot=?, mode_snapshot=?, criteria_type_snapshot=?,
          source_type_snapshot=?, source_id_snapshot=?, threshold_snapshot=?,
          reward_xp_snapshot=?, updated_at=?
        WHERE mission_id=? AND status='open'
          AND period_start <= ? AND period_end >= ?''',
        [
          cleanTitle,
          mode,
          cleanCriteria,
          cleanSource,
          cleanSourceId,
          cleanThreshold,
          rewardXp,
          now,
          id,
          todayKey,
          todayKey,
        ],
      );
    }
    await reconcileGamification(today: today);
  }

  Future<void> setMissionArchived(
    String id,
    bool archived, {
    DateTime? today,
  }) async {
    await execute(
      'UPDATE missions SET is_archived=?, updated_at=? WHERE id=?',
      [archived ? 1 : 0, timestamp(), id],
    );
    await reconcileGamification(today: today);
  }

  Future<void> completeMissionManually(
    String occurrenceId, {
    DateTime? today,
  }) async {
    final now = today ?? DateTime.now();
    final todayKey = Gamification.dateKey(now);
    final rowsFound = await _missionRows(
      this,
      'SELECT * FROM mission_occurrences WHERE id = ?',
      [occurrenceId],
    );
    if (rowsFound.isEmpty)
      throw ArgumentError('Ocorrência de missão não encontrada.');
    final occurrence = rowsFound.first;
    if (occurrence['mode_snapshot'] != 'manual') {
      throw ArgumentError('Missões integradas usam os registros do app.');
    }
    if (occurrence['status'] != 'completed') {
      await execute(
        '''UPDATE mission_occurrences
           SET status='completed', completed_source='manual',
               completed_at=?, completed_date=?, progress=threshold_snapshot,
               updated_at=?
           WHERE id=?''',
        [timestamp(), todayKey, timestamp(), occurrenceId],
      );
    }
    await reconcileGamification(today: today);
  }

  Future<void> reopenMissionOccurrence(
    String occurrenceId, {
    DateTime? today,
  }) async {
    final rowsFound = await _missionRows(
      this,
      'SELECT * FROM mission_occurrences WHERE id = ?',
      [occurrenceId],
    );
    if (rowsFound.isEmpty)
      throw ArgumentError('Ocorrência de missão não encontrada.');
    if (rowsFound.first['mode_snapshot'] != 'manual') {
      throw ArgumentError(
        'Missões integradas são recalculadas pelos registros.',
      );
    }
    await execute(
      '''UPDATE mission_occurrences
         SET status='open', completed_source=NULL, completed_at=NULL,
             completed_date=NULL, progress=0, updated_at=?
         WHERE id=?''',
      [timestamp(), occurrenceId],
    );
    await reconcileGamification(today: today);
  }
}
