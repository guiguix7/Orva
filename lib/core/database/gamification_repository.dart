import 'dart:convert';

import '../domain/gamification.dart';
import 'missions_repository.dart';
import 'orva_repository.dart';

const _startedKey = 'gamification_started_at';
const _weekdaysKey = 'gamification_active_weekdays';
const _shieldsKey = 'gamification_shields';
const _dailyGoalKey = 'gamification_daily_goal';
const _autoShieldKey = 'gamification_auto_shield';
const _pauseStartKey = 'gamification_pause_start';
const _pauseUntilKey = 'gamification_paused_until';
const _titleKey = 'gamification_title';
const _heroStyleKey = 'gamification_hero_style';
const _celebrationKey = 'gamification_celebration';
const _milestonesSeenKey = 'gamification_milestones_seen';
const _appIconKey = 'gamification_app_icon';
const _reminderEnabledKey = 'gamification_reminder_enabled';
const _reminderMinuteKey = 'gamification_reminder_minute';
const defaultReminderMinute = 9 * 60;

final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

class _SourceEvent {
  const _SourceEvent({
    required this.sourceType,
    required this.sourceId,
    required this.date,
    this.points,
  });

  final String sourceType;
  final String sourceId;
  final String date;

  /// Overrides the catalog points (used by missions with per-mission rewards).
  final int? points;

  String get key => '$sourceType|$sourceId';
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

String _todayKey(DateTime? today) =>
    Gamification.dateKey(_dateOnly(today ?? DateTime.now()));

/// Projects authoritative Orva records into the durable XP ledger, day states,
/// shields and cosmetic unlocks. Every operation is idempotent and safe to run
/// on app start, resume, page load or after corrections.
extension GamificationRepository on OrvaRepository {
  Future<GamificationState> loadGamificationState({DateTime? today}) async {
    await reconcileGamification(today: today);
    return _buildGamificationState(today);
  }

  Future<void> reconcileGamification({DateTime? today}) async {
    final todayDate = _dateOnly(today ?? DateTime.now());
    final todayKey = Gamification.dateKey(todayDate);
    await db.transaction(() async {
      var startedAt = await getSetting(_startedKey);
      if (startedAt == null || !_datePattern.hasMatch(startedAt)) {
        startedAt = todayKey;
        await setSetting(_startedKey, startedAt);
      }
      final startKey = startedAt;
      var shieldsRaw = await getSetting(_shieldsKey);
      var shields =
          int.tryParse(shieldsRaw ?? '') ?? Gamification.startingShields;
      shields = shields.clamp(0, Gamification.maxShields);
      if (shieldsRaw == null) {
        await setSetting(_shieldsKey, shields.toString());
      } else if (shieldsRaw != shields.toString()) {
        await setSetting(_shieldsKey, shields.toString());
      }

      final activeWeekdays = await _readActiveWeekdays();
      final autoShield = (await getSetting(_autoShieldKey)) == '1';
      final dailyGoal = Gamification.clampDailyGoal(
        int.tryParse(await getSetting(_dailyGoalKey) ?? '') ??
            Gamification.defaultDailyGoal,
      );
      var pauseStart = await getSetting(_pauseStartKey);
      var pauseUntil = await getSetting(_pauseUntilKey);
      if (pauseStart != null &&
          (!_datePattern.hasMatch(pauseStart) ||
              pauseUntil == null ||
              !_datePattern.hasMatch(pauseUntil) ||
              pauseUntil.compareTo(pauseStart) < 0)) {
        await execute('DELETE FROM settings WHERE setting_key IN (?, ?)', [
          _pauseStartKey,
          _pauseUntilKey,
        ]);
        pauseStart = null;
        pauseUntil = null;
      }

      Future<void> writeSetting(String key, String value) async {
        await setSetting(key, value);
      }

      // 0. Create/update mission occurrences before scoring XP so newly
      // completed missions (including old integrated periods) are awarded in
      // the same reconciliation.
      final missionCompletions = await prepareMissionCompletions(
        todayKey: todayKey,
        startedAt: startKey,
      );

      // 1. Collect authoritative eligible sources by their local evidence date.
      final events = await _sourceEvents(
        startedAt: startKey,
        todayKey: todayKey,
      );
      for (final row in missionCompletions) {
        final date = row['completed_date'] as String?;
        if (date == null ||
            !_datePattern.hasMatch(date) ||
            date.compareTo(startKey) < 0 ||
            date.compareTo(todayKey) > 0) {
          continue;
        }
        events.add(
          _SourceEvent(
            sourceType: 'mission',
            sourceId: row['id'] as String,
            date: date,
            points: (row['reward_xp_snapshot'] as num).toInt(),
          ),
        );
      }
      final eligibleByKey = <String, _SourceEvent>{
        for (final event in events) event.key: event,
      };

      final ledger = await rows(
        'SELECT * FROM xp_ledger ORDER BY created_at, id',
      );
      final ledgerRows = ledger
          .map((row) => Map<String, Object?>.from(row))
          .toList();
      final reversedIds = <String>{
        for (final row in ledgerRows)
          if (row['entry_kind'] == 'reversal' &&
              row['reverses_entry_id'] is String)
            row['reverses_entry_id'] as String,
      };
      final awardByKey = <String, Map<String, Object?>>{};
      final activeAwards = <Map<String, Object?>>[];
      for (final row in ledgerRows) {
        if (row['entry_kind'] != 'award') continue;
        final key = '${row['source_type']}|${row['source_id']}';
        awardByKey[key] = row;
        if (!reversedIds.contains(row['id'])) activeAwards.add(row);
      }

      Future<void> insertAward({
        required String sourceType,
        required String sourceId,
        required String sourceDate,
        required int points,
      }) async {
        final entry = <String, Object?>{
          'id': newId(),
          'source_type': sourceType,
          'source_id': sourceId,
          'source_date': sourceDate,
          'points': points,
          'entry_kind': 'award',
          'reverses_entry_id': null,
          'reason_code': sourceType,
          'created_at': timestamp(),
        };
        await execute(
          'INSERT INTO xp_ledger(id,source_type,source_id,source_date,points,entry_kind,reverses_entry_id,reason_code,created_at) VALUES(?,?,?,?,?,?,?,?,?)',
          [
            entry['id'],
            sourceType,
            sourceId,
            sourceDate,
            points,
            'award',
            null,
            sourceType,
            entry['created_at'],
          ],
        );
        ledgerRows.add(entry);
        activeAwards.add(entry);
        awardByKey['$sourceType|$sourceId'] = entry;
      }

      Future<void> insertReversal(Map<String, Object?> award) async {
        if (reversedIds.contains(award['id'])) return;
        final awardId = award['id'] as String;
        final points = -(award['points'] as num).toInt();
        final entry = <String, Object?>{
          'id': newId(),
          'source_type': award['source_type'],
          'source_id': award['source_id'],
          'source_date': award['source_date'],
          'points': points,
          'entry_kind': 'reversal',
          'reverses_entry_id': awardId,
          'reason_code': 'adjustment',
          'created_at': timestamp(),
        };
        await execute(
          'INSERT INTO xp_ledger(id,source_type,source_id,source_date,points,entry_kind,reverses_entry_id,reason_code,created_at) VALUES(?,?,?,?,?,?,?,?,?)',
          [
            entry['id'],
            entry['source_type'],
            entry['source_id'],
            entry['source_date'],
            points,
            'reversal',
            awardId,
            'adjustment',
            entry['created_at'],
          ],
        );
        ledgerRows.add(entry);
        reversedIds.add(awardId);
        activeAwards.removeWhere((row) => row['id'] == awardId);
      }

      // 2. Reverse awards whose evidence disappeared or became ineligible.
      for (final award in List<Map<String, Object?>>.from(activeAwards)) {
        if (award['source_type'] == 'daily_goal') continue;
        final key = '${award['source_type']}|${award['source_id']}';
        final event = eligibleByKey[key];
        if (event == null) {
          await insertReversal(award);
          continue;
        }
        if (award['source_date'] != event.date) {
          await execute('UPDATE xp_ledger SET source_date=? WHERE id=?', [
            event.date,
            award['id'],
          ]);
          award['source_date'] = event.date;
        }
      }

      bool canAward(String sourceType, String date, int points) {
        final rule = Gamification.ruleFor(sourceType);
        if (rule == null) return false;
        if (sourceType == 'goal' || sourceType == 'mission') return true;
        final cap = rule.dailyCap;
        if (cap != null) {
          final count = activeAwards
              .where(
                (row) =>
                    row['source_type'] == sourceType &&
                    row['source_date'] == date,
              )
              .length;
          if (count >= cap) return false;
        }
        final dayXp = activeAwards
            .where(
              (row) =>
                  row['source_date'] == date &&
                  row['source_type'] != 'goal' &&
                  row['source_type'] != 'mission',
            )
            .fold<int>(0, (sum, row) => sum + (row['points'] as num).toInt());
        return dayXp + points <= Gamification.repeatableDailyXpCap;
      }

      // 3. Award new eligible sources deterministically.
      final candidates =
          events.where((event) => !awardByKey.containsKey(event.key)).toList()
            ..sort((a, b) {
              final byDate = a.date.compareTo(b.date);
              if (byDate != 0) return byDate;
              final priorityA = Gamification.sourcePriority[a.sourceType] ?? 99;
              final priorityB = Gamification.sourcePriority[b.sourceType] ?? 99;
              if (priorityA != priorityB) return priorityA.compareTo(priorityB);
              return a.sourceId.compareTo(b.sourceId);
            });
      for (final event in candidates) {
        final rule = Gamification.ruleFor(event.sourceType);
        if (rule == null) continue;
        final points = event.points ?? rule.points;
        if (points <= 0) continue;
        if (!canAward(event.sourceType, event.date, points)) continue;
        await insertAward(
          sourceType: event.sourceType,
          sourceId: event.sourceId,
          sourceDate: event.date,
          points: points,
        );
      }

      int activeActionCount(String date) => activeAwards
          .where(
            (row) =>
                row['source_date'] == date &&
                row['source_type'] != 'daily_goal' &&
                row['source_type'] != 'mission',
          )
          .length;

      // 4. Daily goal bonus is evaluated separately from the Chama and once/day.
      if (startKey.compareTo(todayKey) <= 0) {
        for (final date in Gamification.dateRange(startKey, todayKey)) {
          final key = 'daily_goal|$date';
          final existing = awardByKey[key];
          final isActive =
              existing != null && !reversedIds.contains(existing['id']);
          final met = activeActionCount(date) >= dailyGoal;
          if (met) {
            if (existing == null && canAward('daily_goal', date, 10)) {
              await insertAward(
                sourceType: 'daily_goal',
                sourceId: date,
                sourceDate: date,
                points: Gamification.xpRules['daily_goal']!.points,
              );
            }
          } else if (isActive) {
            await insertReversal(existing);
          }
        }
      }

      final actionsByDate = <String, int>{};
      for (final row in activeAwards) {
        if (row['source_type'] == 'daily_goal' ||
            row['source_type'] == 'mission') {
          continue;
        }
        final date = row['source_date'] as String;
        actionsByDate[date] = (actionsByDate[date] ?? 0) + 1;
      }

      // 5. Resolve past days once, keeping prospective rest/pause/shield choices.
      final storedDays = <String, Map<String, Object?>>{
        for (final row in await rows('SELECT * FROM gamification_days'))
          row['local_date'] as String: Map<String, Object?>.from(row),
      };
      DateTime todayDateValue = Gamification.parseDateKey(todayKey);
      final yesterdayKey = Gamification.addDays(todayKey, -1);
      bool inPauseWindow(String date) =>
          pauseStart != null &&
          pauseUntil != null &&
          date.compareTo(pauseStart) >= 0 &&
          date.compareTo(pauseUntil) <= 0;

      if (startKey.compareTo(yesterdayKey) <= 0) {
        for (final date in Gamification.dateRange(startKey, yesterdayKey)) {
          final existing = storedDays[date];
          final hasAction = (actionsByDate[date] ?? 0) > 0;
          String state;
          int acknowledged = 0;
          if (existing != null) {
            acknowledged = (existing['acknowledged'] as num?)?.toInt() ?? 0;
            final previous = existing['state'] as String? ?? 'missed';
            if (previous == 'rest' ||
                previous == 'shielded' ||
                previous == 'paused') {
              state = previous;
            } else {
              state = hasAction ? 'active' : 'missed';
            }
          } else {
            if (hasAction) {
              state = 'active';
            } else if (inPauseWindow(date)) {
              state = 'paused';
            } else if (!activeWeekdays.contains(
              Gamification.parseDateKey(date).weekday,
            )) {
              state = 'rest';
            } else {
              state = 'missed';
            }
          }
          if (existing == null || existing['state'] != state) {
            await execute(
              '''INSERT INTO gamification_days(local_date,state,acknowledged,updated_at)
                 VALUES(?,?,?,?)
                 ON CONFLICT(local_date) DO UPDATE SET state=excluded.state, updated_at=excluded.updated_at''',
              [date, state, acknowledged, timestamp()],
            );
            storedDays[date] = {
              'local_date': date,
              'state': state,
              'acknowledged': acknowledged,
            };
          }
        }
      }

      final todayPaused = inPauseWindow(todayKey);
      final todayHasAction = (actionsByDate[todayKey] ?? 0) > 0;
      final String todayState;
      if (todayHasAction) {
        todayState = 'active';
      } else if (todayPaused) {
        todayState = 'paused';
      } else if (!activeWeekdays.contains(todayDateValue.weekday)) {
        todayState = 'rest';
      } else {
        todayState = 'pending';
      }

      List<GamificationDay> sequence() {
        final days = <GamificationDay>[];
        if (startKey.compareTo(yesterdayKey) <= 0) {
          for (final date in Gamification.dateRange(startKey, yesterdayKey)) {
            final row = storedDays[date];
            final state = row?['state'] as String? ?? 'missed';
            days.add(
              GamificationDay(
                date: date,
                state: state,
                acknowledged:
                    ((row?['acknowledged'] as num?)?.toInt() ?? 0) == 1,
              ),
            );
          }
        }
        days.add(GamificationDay(date: todayKey, state: todayState));
        return days;
      }

      var streak = computeGamificationStreak(
        sequence(),
        shieldsAvailable: shields,
      );

      // Optional automatic shield use only when it can fully save the streak.
      if (autoShield &&
          streak.pendingMissedDates.isNotEmpty &&
          shields >= streak.pendingMissedDates.length) {
        for (final date in streak.pendingMissedDates) {
          await execute(
            "UPDATE gamification_days SET state='shielded', acknowledged=1, updated_at=? WHERE local_date=?",
            [timestamp(), date],
          );
          final row = storedDays[date];
          if (row != null) {
            row['state'] = 'shielded';
            row['acknowledged'] = 1;
          }
        }
        shields -= streak.pendingMissedDates.length;
        await writeSetting(_shieldsKey, shields.toString());
        streak = computeGamificationStreak(
          sequence(),
          shieldsAvailable: shields,
        );
      }

      // 6. Shield earning: every 7th counted day in a run, max 2 held.
      final shieldEvents = <String>{
        for (final row in await rows(
          'SELECT event_date FROM gamification_shield_events',
        ))
          row['event_date'] as String,
      };
      final positions = streak.countedPositions.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
      for (final entry in positions) {
        if (entry.value % Gamification.shieldEarnEvery != 0) continue;
        if (shieldEvents.contains(entry.key)) continue;
        final grant = shields < Gamification.maxShields ? 1 : 0;
        await execute(
          'INSERT OR IGNORE INTO gamification_shield_events(event_date,position,granted,created_at) VALUES(?,?,?,?)',
          [entry.key, entry.value, grant, timestamp()],
        );
        shieldEvents.add(entry.key);
        if (grant == 1) {
          shields++;
          await writeSetting(_shieldsKey, shields.toString());
        }
      }

      // 7. Expired pause windows are cleared after resolving their past days.
      if (pauseUntil != null && todayKey.compareTo(pauseUntil) > 0) {
        await execute('DELETE FROM settings WHERE setting_key IN (?, ?)', [
          _pauseStartKey,
          _pauseUntilKey,
        ]);
        pauseStart = null;
        pauseUntil = null;
      }

      // 8. Permanent cosmetic unlocks. Criteria are deterministic and audited.
      final totalXp = Gamification.netXp(
        ledgerRows.map((row) => (row['points'] as num).toInt()),
      );
      final level = Gamification.levelForXp(totalXp);
      String? firstGoalAward;
      for (final row in ledgerRows) {
        if (row['source_type'] == 'goal' && row['entry_kind'] == 'award') {
          firstGoalAward = row['source_id'] as String?;
          break;
        }
      }
      final existingUnlocks = <String>{
        for (final row in await rows(
          'SELECT unlock_key FROM gamification_unlocks',
        ))
          row['unlock_key'] as String,
      };
      for (final item in Gamification.catalog) {
        if (existingUnlocks.contains(item.key)) continue;
        final met = switch (item.requirement) {
          UnlockRequirement.level => level >= item.threshold,
          UnlockRequirement.streak => streak.longest >= item.threshold,
          UnlockRequirement.firstGoal => firstGoalAward != null,
        };
        if (!met) continue;
        final sourceId = item.requirement == UnlockRequirement.firstGoal
            ? (firstGoalAward ?? 'goal')
            : item.threshold.toString();
        await execute(
          'INSERT OR IGNORE INTO gamification_unlocks(unlock_key,unlocked_at,source_type,source_id) VALUES(?,?,?,?)',
          [item.key, timestamp(), item.requirement.name, sourceId],
        );
      }
    });
  }

  Future<List<_SourceEvent>> _sourceEvents({
    required String startedAt,
    required String todayKey,
  }) async {
    final events = <_SourceEvent>[];
    bool inRange(Object? date) =>
        date is String &&
        _datePattern.hasMatch(date) &&
        date.compareTo(startedAt) >= 0 &&
        date.compareTo(todayKey) <= 0;

    // Checklist occurrence items: one real completed snapshot per item.
    final checklistRows = await rows('''
      SELECT oi.id AS source_id, o.reference_date AS source_date
      FROM checklist_occurrence_items oi
      JOIN checklist_occurrences o ON o.id = oi.occurrence_id
      WHERE oi.completed = 1
    ''');
    for (final row in checklistRows) {
      if (!inRange(row['source_date'])) continue;
      events.add(
        _SourceEvent(
          sourceType: 'checklist',
          sourceId: row['source_id'] as String,
          date: row['source_date'] as String,
        ),
      );
    }

    // Habits only count when the daily target is reached.
    final habitRows = await rows('''
      SELECT hl.habit_id AS habit_id, hl.log_date AS log_date
      FROM habit_logs hl
      JOIN habits h ON h.id = hl.habit_id
      WHERE hl.quantity > 0
        AND (h.target_value IS NULL OR hl.quantity >= h.target_value)
    ''');
    for (final row in habitRows) {
      final date = row['log_date'];
      if (!inRange(date)) continue;
      final habitId = row['habit_id'] as String;
      events.add(
        _SourceEvent(
          sourceType: 'habit',
          sourceId: '$habitId:${date as String}',
          date: date,
        ),
      );
    }

    // Executions linked to study/hobby are excluded to avoid double reward.
    final executionRows = await rows('''
      SELECT id, reference_date
      FROM executions
      WHERE duration_minutes >= ${Gamification.minSessionMinutesForXp}
        AND reference_type NOT IN ('study', 'hobby')
    ''');
    for (final row in executionRows) {
      if (!inRange(row['reference_date'])) continue;
      events.add(
        _SourceEvent(
          sourceType: 'execution',
          sourceId: row['id'] as String,
          date: row['reference_date'] as String,
        ),
      );
    }

    final studyRows = await rows('''
      SELECT id, session_date
      FROM study_sessions
      WHERE duration_minutes >= ${Gamification.minStudyMinutesForXp}
    ''');
    for (final row in studyRows) {
      if (!inRange(row['session_date'])) continue;
      events.add(
        _SourceEvent(
          sourceType: 'study',
          sourceId: row['id'] as String,
          date: row['session_date'] as String,
        ),
      );
    }

    final hobbyRows = await rows('''
      SELECT id, session_date
      FROM hobby_sessions
      WHERE duration_minutes >= ${Gamification.minHobbyMinutesForXp}
    ''');
    for (final row in hobbyRows) {
      if (!inRange(row['session_date'])) continue;
      events.add(
        _SourceEvent(
          sourceType: 'hobby',
          sourceId: row['id'] as String,
          date: row['session_date'] as String,
        ),
      );
    }

    final obligationRows = await rows('''
      SELECT id, occurrence_date
      FROM obligation_occurrences
      WHERE status = 'completed'
    ''');
    for (final row in obligationRows) {
      if (!inRange(row['occurrence_date'])) continue;
      events.add(
        _SourceEvent(
          sourceType: 'obligation',
          sourceId: row['id'] as String,
          date: row['occurrence_date'] as String,
        ),
      );
    }

    final goalRows = await rows('''
      SELECT id, updated_at
      FROM goals
      WHERE status = 'completed'
    ''');
    for (final row in goalRows) {
      final raw = (row['updated_at'] as String?)?.trim() ?? '';
      final date = raw.length >= 10 ? raw.substring(0, 10) : '';
      if (!inRange(date)) continue;
      events.add(
        _SourceEvent(
          sourceType: 'goal',
          sourceId: row['id'] as String,
          date: date,
        ),
      );
    }
    return events;
  }

  Future<Set<int>> _readActiveWeekdays() async {
    final raw = await getSetting(_weekdaysKey);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final days = decoded
              .whereType<num>()
              .map((value) => value.toInt())
              .where((value) => value >= 1 && value <= 7)
              .toSet();
          if (days.isNotEmpty) return days;
        }
      } on FormatException {
        // Malformed preference falls back to every day.
      }
    }
    return {1, 2, 3, 4, 5, 6, 7};
  }

  Future<GamificationState> _buildGamificationState(DateTime? today) async {
    final todayDate = _dateOnly(today ?? DateTime.now());
    final todayKey = Gamification.dateKey(todayDate);
    final startedAt = await getSetting(_startedKey) ?? todayKey;
    final activeWeekdays = await _readActiveWeekdays();
    final dailyGoal = Gamification.clampDailyGoal(
      int.tryParse(await getSetting(_dailyGoalKey) ?? '') ??
          Gamification.defaultDailyGoal,
    );
    final autoShield = (await getSetting(_autoShieldKey)) == '1';
    final shields =
        (int.tryParse(await getSetting(_shieldsKey) ?? '') ??
                Gamification.startingShields)
            .clamp(0, Gamification.maxShields);
    final pauseStart = await getSetting(_pauseStartKey);
    final pauseUntil = await getSetting(_pauseUntilKey);
    final pauseActive =
        pauseStart != null &&
        pauseUntil != null &&
        _datePattern.hasMatch(pauseStart) &&
        _datePattern.hasMatch(pauseUntil) &&
        todayKey.compareTo(pauseStart) >= 0 &&
        todayKey.compareTo(pauseUntil) <= 0;

    final ledger = await rows(
      'SELECT * FROM xp_ledger ORDER BY created_at DESC, id DESC',
    );
    final reversedIds = <String>{
      for (final row in ledger)
        if (row['entry_kind'] == 'reversal' &&
            row['reverses_entry_id'] is String)
          row['reverses_entry_id'] as String,
    };
    final totalXp = Gamification.netXp(
      ledger.map((row) => (row['points'] as num?)?.toInt() ?? 0),
    );
    final level = Gamification.levelForXp(totalXp);
    final actionsByDate = <String, int>{};
    for (final row in ledger) {
      if (row['entry_kind'] != 'award' ||
          row['source_type'] == 'daily_goal' ||
          row['source_type'] == 'mission' ||
          reversedIds.contains(row['id'])) {
        continue;
      }
      final date = row['source_date'] as String;
      actionsByDate[date] = (actionsByDate[date] ?? 0) + 1;
    }
    final dayRows = <String, Map<String, Object?>>{
      for (final row in await rows('SELECT * FROM gamification_days'))
        row['local_date'] as String: Map<String, Object?>.from(row),
    };
    final todayHasAction = (actionsByDate[todayKey] ?? 0) > 0;
    final String todayState;
    if (todayHasAction) {
      todayState = 'active';
    } else if (pauseActive) {
      todayState = 'paused';
    } else if (!activeWeekdays.contains(todayDate.weekday)) {
      todayState = 'rest';
    } else {
      todayState = 'pending';
    }
    final yesterdayKey = Gamification.addDays(todayKey, -1);
    final sequence = <GamificationDay>[];
    if (startedAt.compareTo(yesterdayKey) <= 0) {
      for (final date in Gamification.dateRange(startedAt, yesterdayKey)) {
        final row = dayRows[date];
        sequence.add(
          GamificationDay(
            date: date,
            state: row?['state'] as String? ?? 'missed',
            acknowledged: ((row?['acknowledged'] as num?)?.toInt() ?? 0) == 1,
          ),
        );
      }
    }
    sequence.add(GamificationDay(date: todayKey, state: todayState));
    final streak = computeGamificationStreak(
      sequence,
      shieldsAvailable: shields,
    );
    final pending = streak.pendingMissedDates;
    final canUseShield =
        pending.isNotEmpty && shields > 0 && shields >= pending.length;

    final recentDays = <GamificationDayView>[];
    for (var offset = -6; offset <= 0; offset++) {
      final date = Gamification.addDays(todayKey, offset);
      String state;
      if (date.compareTo(startedAt) < 0) {
        state = 'none';
      } else if (date == todayKey) {
        state = todayState;
      } else {
        state = dayRows[date]?['state'] as String? ?? 'none';
      }
      recentDays.add(
        GamificationDayView(
          date: date,
          state: state,
          actions: actionsByDate[date] ?? 0,
          isToday: date == todayKey,
        ),
      );
    }

    final unlocks = await rows('SELECT * FROM gamification_unlocks');
    final unlockedKeys = {
      for (final row in unlocks) row['unlock_key'] as String,
    };
    final unlockDates = {
      for (final row in unlocks)
        row['unlock_key'] as String: row['unlocked_at'] as String,
    };

    String selectedTitle = await getSetting(_titleKey) ?? '';
    final titleItem = Gamification.itemByKey(selectedTitle);
    if (titleItem == null ||
        titleItem.kind != UnlockKind.title ||
        !unlockedKeys.contains(titleItem.key)) {
      selectedTitle = '';
    }
    String heroStyle =
        await getSetting(_heroStyleKey) ?? Gamification.freeHeroStyle;
    if (!Gamification.isFreeHeroStyle(heroStyle)) {
      final item = Gamification.heroItemForId(heroStyle);
      if (item == null || !unlockedKeys.contains(item.key)) {
        heroStyle = Gamification.freeHeroStyle;
      }
    }
    String celebration =
        await getSetting(_celebrationKey) ?? Gamification.freeCelebrationStyle;
    if (!Gamification.isFreeCelebrationStyle(celebration)) {
      final item = Gamification.celebrationItemForId(celebration);
      if (item == null || !unlockedKeys.contains(item.key)) {
        celebration = Gamification.freeCelebrationStyle;
      }
    }

    final history = ledger.take(20).map((row) {
      return XpHistoryEntry(
        id: row['id'] as String,
        sourceType: row['source_type'] as String,
        sourceDate: row['source_date'] as String,
        points: (row['points'] as num).toInt(),
        isReversal: row['entry_kind'] == 'reversal',
        createdAt: row['created_at'] as String,
      );
    }).toList();

    String appIcon = await getSetting(_appIconKey) ?? Gamification.freeIconId;
    if (!Gamification.isFreeIcon(appIcon)) {
      final item = Gamification.iconItemForId(appIcon);
      if (item == null || !unlockedKeys.contains(item.key)) {
        appIcon = Gamification.freeIconId;
      }
    }
    final seenMilestones = _parseSeenMilestones(
      await getSetting(_milestonesSeenKey),
    );
    final pendingMilestone = Gamification.pendingStreakMilestone(
      streak.longest,
      seenMilestones,
    );
    final reminderEnabled = (await getSetting(_reminderEnabledKey)) == '1';
    final reminderMinute =
        (int.tryParse(await getSetting(_reminderMinuteKey) ?? '') ??
                defaultReminderMinute)
            .clamp(0, 1439);

    return GamificationState(
      totalXp: totalXp,
      level: level,
      xpIntoLevel: totalXp - Gamification.minXpForLevel(level),
      xpForNextLevel: Gamification.xpToNextLevel(level),
      currentStreak: streak.current,
      longestStreak: streak.longest,
      shieldsAvailable: shields,
      dailyGoal: dailyGoal,
      todayActions: actionsByDate[todayKey] ?? 0,
      todayState: todayState,
      autoShield: autoShield,
      activeWeekdays: activeWeekdays,
      recentDays: recentDays,
      pendingRecoveryDates: pending,
      canUseShield: canUseShield,
      unlockedKeys: unlockedKeys,
      unlockDates: unlockDates,
      history: history,
      selectedTitleKey: selectedTitle,
      heroStyleId: heroStyle,
      celebrationStyleId: celebration,
      startedAt: startedAt,
      pausedUntil: pauseActive ? pauseUntil : null,
      appIconId: appIcon,
      pendingMilestone: pendingMilestone,
      reminderEnabled: reminderEnabled,
      reminderMinute: reminderMinute,
    );
  }

  // ---------------------------------------------------------------------------
  // User actions
  // ---------------------------------------------------------------------------

  Future<GamificationState> useRecoveryShield({DateTime? today}) async {
    final state = await loadGamificationState(today: today);
    if (!state.canUseShield || state.pendingRecoveryDates.isEmpty) {
      return state;
    }
    final remaining =
        state.shieldsAvailable - state.pendingRecoveryDates.length;
    await db.transaction(() async {
      for (final date in state.pendingRecoveryDates) {
        await execute(
          "UPDATE gamification_days SET state='shielded', acknowledged=1, updated_at=? WHERE local_date=?",
          [timestamp(), date],
        );
      }
      await setSetting(
        _shieldsKey,
        remaining.clamp(0, Gamification.maxShields).toString(),
      );
    });
    return loadGamificationState(today: today);
  }

  Future<GamificationState> declineRecovery({DateTime? today}) async {
    final state = await loadGamificationState(today: today);
    if (state.pendingRecoveryDates.isEmpty) return state;
    await db.transaction(() async {
      for (final date in state.pendingRecoveryDates) {
        await execute(
          'UPDATE gamification_days SET acknowledged=1, updated_at=? WHERE local_date=?',
          [timestamp(), date],
        );
      }
    });
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationDailyGoal(
    int goal, {
    DateTime? today,
  }) async {
    if (goal < 1 || goal > Gamification.maxDailyGoal) {
      throw ArgumentError('A meta diária deve ficar entre 1 e 5 ações.');
    }
    await reconcileGamification(today: today);
    await setSetting(_dailyGoalKey, goal.toString());
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationActiveWeekdays(
    Set<int> weekdays, {
    DateTime? today,
  }) async {
    final normalized = weekdays.where((day) => day >= 1 && day <= 7).toSet();
    if (normalized.isEmpty) {
      throw ArgumentError('Escolha pelo menos um dia ativo na semana.');
    }
    // Resolve past days with the previous schedule before applying the change.
    await reconcileGamification(today: today);
    final sorted = normalized.toList()..sort();
    await setSetting(_weekdaysKey, jsonEncode(sorted));
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationAutoShield(
    bool enabled, {
    DateTime? today,
  }) async {
    await setSetting(_autoShieldKey, enabled ? '1' : '0');
    return loadGamificationState(today: today);
  }

  Future<GamificationState> startGamificationPause(
    int days, {
    DateTime? today,
  }) async {
    if (days < 1 || days > 30) {
      throw ArgumentError('Escolha uma pausa entre 1 e 30 dias.');
    }
    final todayKey = _todayKey(today);
    await reconcileGamification(today: today);
    await setSetting(_pauseStartKey, todayKey);
    await setSetting(_pauseUntilKey, Gamification.addDays(todayKey, days - 1));
    return loadGamificationState(today: today);
  }

  Future<GamificationState> endGamificationPause({DateTime? today}) async {
    // Persist past paused days before removing the window.
    await reconcileGamification(today: today);
    await execute('DELETE FROM settings WHERE setting_key IN (?, ?)', [
      _pauseStartKey,
      _pauseUntilKey,
    ]);
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationTitle(
    String? titleKey, {
    DateTime? today,
  }) async {
    final state = await loadGamificationState(today: today);
    final key = titleKey?.trim() ?? '';
    if (key.isNotEmpty) {
      final item = Gamification.itemByKey(key);
      if (item == null ||
          item.kind != UnlockKind.title ||
          !state.unlockedKeys.contains(item.key)) {
        throw ArgumentError('Este título ainda não foi desbloqueado.');
      }
    }
    await setSetting(_titleKey, key);
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationHeroStyle(
    String styleId, {
    DateTime? today,
  }) async {
    final state = await loadGamificationState(today: today);
    var normalized = styleId;
    if (!Gamification.isFreeHeroStyle(normalized)) {
      final item = Gamification.heroItemForId(normalized);
      if (item == null ||
          item.kind != UnlockKind.heroStyle ||
          !state.unlockedKeys.contains(item.key)) {
        throw ArgumentError('Este estilo ainda não foi desbloqueado.');
      }
    } else {
      normalized = Gamification.freeHeroStyle;
    }
    await setSetting(_heroStyleKey, normalized);
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationCelebrationStyle(
    String styleId, {
    DateTime? today,
  }) async {
    final state = await loadGamificationState(today: today);
    var normalized = styleId;
    if (!Gamification.isFreeCelebrationStyle(normalized)) {
      final item = Gamification.celebrationItemForId(normalized);
      if (item == null ||
          item.kind != UnlockKind.celebrationStyle ||
          !state.unlockedKeys.contains(item.key)) {
        throw ArgumentError('Este estilo ainda não foi desbloqueado.');
      }
    } else {
      normalized = Gamification.freeCelebrationStyle;
    }
    await setSetting(_celebrationKey, normalized);
    return loadGamificationState(today: today);
  }

  Set<int> _parseSeenMilestones(String? raw) {
    if (raw == null || raw.trim().isEmpty) return <int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<num>()
            .map((value) => value.toInt())
            .where(Gamification.streakMilestones.contains)
            .toSet();
      }
    } on FormatException {
      // Ignore a corrupted preference; milestones are shown again once.
    }
    return <int>{};
  }

  /// Marks every reached milestone up to [milestone] as celebrated.
  Future<GamificationState> markGamificationMilestoneSeen(
    int milestone, {
    DateTime? today,
  }) async {
    final seen = _parseSeenMilestones(await getSetting(_milestonesSeenKey))
      ..addAll(
        Gamification.streakMilestones.where((value) => value <= milestone),
      );
    final sorted = seen.toList()..sort();
    await setSetting(_milestonesSeenKey, jsonEncode(sorted));
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationAppIcon(
    String iconId, {
    DateTime? today,
  }) async {
    final state = await loadGamificationState(today: today);
    var normalized = iconId;
    if (!Gamification.isFreeIcon(normalized)) {
      final item = Gamification.iconItemForId(normalized);
      if (item == null ||
          item.kind != UnlockKind.icon ||
          !state.unlockedKeys.contains(item.key)) {
        throw ArgumentError('Este ícone ainda não foi desbloqueado.');
      }
    } else {
      normalized = Gamification.freeIconId;
    }
    await setSetting(_appIconKey, normalized);
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationReminderEnabled(
    bool enabled, {
    DateTime? today,
  }) async {
    await setSetting(_reminderEnabledKey, enabled ? '1' : '0');
    return loadGamificationState(today: today);
  }

  Future<GamificationState> setGamificationReminderMinute(
    int minute, {
    DateTime? today,
  }) async {
    if (minute < 0 || minute > 1439) {
      throw ArgumentError('Escolha um horário válido para o lembrete.');
    }
    await setSetting(_reminderMinuteKey, minute.toString());
    return loadGamificationState(today: today);
  }

  /// Validates free/locked accent palettes before persisting.
  Future<void> setGamificationAccentPalette(
    String paletteId, {
    DateTime? today,
  }) async {
    if (!Gamification.isFreePalette(paletteId)) {
      final item = Gamification.paletteItemForId(paletteId);
      if (item == null) throw ArgumentError('Paleta desconhecida.');
      final state = await loadGamificationState(today: today);
      if (!state.unlockedKeys.contains(item.key)) {
        throw StateError('Esta paleta ainda não foi desbloqueada.');
      }
    }
    await setSetting('accent_palette', paletteId);
  }
}
