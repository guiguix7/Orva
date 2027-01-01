import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/gamification_repository.dart';
import 'package:orva/core/database/habits_repository.dart';
import 'package:orva/core/database/missions_repository.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/domain/gamification.dart';
import 'package:orva/core/domain/gamification_feedback.dart';
import 'package:orva/core/domain/missions.dart';
import 'package:orva/core/domain/reminder_schedule.dart';

void main() {
  group('Mission cadence policy', () {
    test('daily, weekly, monthly and yearly periods use stable keys', () {
      final wednesday = DateTime(2026, 1, 7);
      final daily = missionPeriodFor(MissionCadence.daily, wednesday);
      expect(daily.key, '2026-01-07');
      expect(daily.start, '2026-01-07');
      expect(daily.end, '2026-01-07');

      final weekly = missionPeriodFor(MissionCadence.weekly, wednesday);
      expect(weekly.key, '2026-01-05');
      expect(weekly.start, '2026-01-05');
      expect(weekly.end, '2026-01-11');
      final sunday = missionPeriodFor(
        MissionCadence.weekly,
        DateTime(2026, 1, 11),
      );
      expect(sunday.key, weekly.key);

      final monthly = missionPeriodFor(
        MissionCadence.monthly,
        DateTime(2024, 2, 10),
      );
      expect(monthly.key, '2024-02');
      expect(monthly.start, '2024-02-01');
      expect(monthly.end, '2024-02-29');

      final yearly = missionPeriodFor(
        MissionCadence.yearly,
        DateTime(2026, 7, 4),
      );
      expect(yearly.key, '2026');
      expect(yearly.start, '2026-01-01');
      expect(yearly.end, '2026-12-31');

      expect(
        missionPeriodsBetween('daily', '2026-01-05', '2026-01-08'),
        hasLength(4),
      );
      expect(
        missionPeriodsBetween(
          'weekly',
          '2026-01-05',
          '2026-01-20',
        ).map((period) => period.key),
        ['2026-01-05', '2026-01-12', '2026-01-19'],
      );
      expect(
        missionPeriodsBetween(
          'monthly',
          '2026-01-15',
          '2026-03-02',
        ).map((period) => period.key),
        ['2026-01', '2026-02', '2026-03'],
      );
      expect(
        missionPeriodsBetween('daily', '2026-01-09', '2026-01-08'),
        isEmpty,
      );
    });
  });

  group('Streak milestones and reminder policy', () {
    test('next and pending milestones follow the catalog', () {
      expect(Gamification.nextStreakMilestone(0), 3);
      expect(Gamification.nextStreakMilestone(2), 3);
      expect(Gamification.nextStreakMilestone(3), 7);
      expect(Gamification.nextStreakMilestone(365), isNull);
      expect(Gamification.pendingStreakMilestone(6, {}), 3);
      expect(Gamification.pendingStreakMilestone(7, {3}), 7);
      expect(Gamification.pendingStreakMilestone(7, {3, 7}), isNull);
    });

    test('next reminder skips active, rest and paused days', () {
      final monday = DateTime(2026, 1, 5, 10, 0); // Monday
      // Today is already active: next eligible is Tuesday at 09:00.
      expect(
        nextReminderDateTime(
          now: monday,
          minute: 9 * 60,
          activeWeekdays: {1, 2, 3, 4, 5, 6, 7},
          pausedUntil: null,
          todayActive: true,
        ),
        DateTime(2026, 1, 6, 9, 0),
      );
      // Today pending and time ahead: today 11:30.
      expect(
        nextReminderDateTime(
          now: monday,
          minute: 11 * 60 + 30,
          activeWeekdays: {1, 2, 3, 4, 5, 6, 7},
          pausedUntil: null,
          todayActive: false,
        ),
        DateTime(2026, 1, 5, 11, 30),
      );
      // Rest day skipped, paused days skipped.
      expect(
        nextReminderDateTime(
          now: monday,
          minute: 11 * 60 + 30,
          activeWeekdays: {3},
          pausedUntil: DateTime(2026, 1, 6),
          todayActive: false,
        ),
        DateTime(2026, 1, 7, 11, 30),
      );
      // Only Monday active and today is already active: next Monday.
      expect(
        nextReminderDateTime(
          now: monday,
          minute: 9 * 60,
          activeWeekdays: {1},
          pausedUntil: null,
          todayActive: true,
        ),
        DateTime(2026, 1, 12, 9, 0),
      );
      expect(
        nextReminderDateTime(
          now: monday,
          minute: 9 * 60,
          activeWeekdays: const {},
          pausedUntil: null,
          todayActive: false,
        ),
        isNull,
      );
      // A pause longer than the old 14-day search window still finds the
      // first eligible day after the pause.
      expect(
        nextReminderDateTime(
          now: monday,
          minute: 9 * 60,
          activeWeekdays: {1, 3, 5},
          pausedUntil: DateTime(2026, 2, 4), // Wednesday; next active is Friday
          todayActive: true,
        ),
        DateTime(2026, 2, 6, 9, 0),
      );
    });
  });

  test('feedback is pure, compact and silent on undo', () {
    final before = _state(
      xp: 50,
      level: 1,
      todayState: 'pending',
      unlocked: const {},
    );
    final after = _state(
      xp: 55,
      level: 1,
      todayState: 'active',
      unlocked: const {'palette:aurora'},
    );
    final feedback = GamificationFeedback.between(before, after);
    expect(feedback.xpGained, 5);
    expect(feedback.chamaLit, isTrue);
    expect(
      feedback.message,
      '+5 XP · Chama acesa · Novo desbloqueio: Paleta Aurora',
    );

    final levelUp = GamificationFeedback.between(
      before,
      _state(xp: 110, level: 2, todayState: 'pending', unlocked: const {}),
    );
    expect(levelUp.message, '+60 XP · Nível 2 alcançado');

    final undone = GamificationFeedback.between(after, before);
    expect(undone.isEmpty, isTrue);
    expect(undone.message, isEmpty);
  });

  group('Mission XP and occurrences', () {
    late AppDatabase database;
    late OrvaRepository repository;
    final monday = DateTime(2026, 1, 5);

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = OrvaRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    Future<List<Map<String, Object?>>> missionAwards() => repository.rows(
      "SELECT * FROM xp_ledger WHERE source_type='mission' ORDER BY created_at",
    );

    test('manual mission completes, rewards once, reverses on reopen and keeps history', () async {
      await repository.saveMission(
        title: 'Planejar a semana',
        cadence: MissionCadence.daily,
        mode: 'manual',
        today: monday,
      );
      var board = await repository.loadMissionBoard(today: monday);
      final mission = board.single;
      expect(mission.occurrenceId, isNotNull);
      expect(mission.completed, isFalse);
      expect(mission.rewardXp, 10);

      await repository.completeMissionManually(
        mission.occurrenceId!,
        today: monday,
      );
      var state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 10);
      expect((await missionAwards()).length, 1);
      board = await repository.loadMissionBoard(today: monday);
      expect(board.single.completed, isTrue);
      expect(board.single.completedSource, 'manual');

      // Completing the same occurrence again is idempotent.
      await repository.completeMissionManually(
        mission.occurrenceId!,
        today: monday,
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 10);
      expect((await missionAwards()).length, 1);

      // Editing the mission preserves the completed occurrence snapshot.
      await repository.saveMission(
        id: mission.missionId,
        title: 'Planejar a semana com calma',
        cadence: MissionCadence.daily,
        mode: 'manual',
        today: monday,
      );
      final history = await repository.getMissionOccurrences(mission.missionId);
      expect(history.single['title_snapshot'], 'Planejar a semana');
      expect(history.single['reward_xp_snapshot'], 10);

      // Reopening records an explicit reversal instead of erasing the reward.
      await repository.reopenMissionOccurrence(
        mission.occurrenceId!,
        today: monday,
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 0);
      board = await repository.loadMissionBoard(today: monday);
      expect(board.single.completed, isFalse);
      final ledger = await repository.rows('SELECT * FROM xp_ledger');
      expect(ledger.where((row) => row['entry_kind'] == 'reversal').length, 1);

      // Archiving preserves history and stops new occurrences.
      await repository.setMissionArchived(
        mission.missionId,
        true,
        today: monday,
      );
      final archivedHistory = await repository.getMissionOccurrences(
        mission.missionId,
      );
      expect(archivedHistory.length, 1);
      final nextDay = DateTime(2026, 1, 6);
      await repository.loadMissionBoard(today: nextDay);
      expect(
        (await repository.getMissionOccurrences(mission.missionId)).length,
        1,
      );
      await repository.setMissionArchived(
        mission.missionId,
        false,
        today: nextDay,
      );
      final restoredBoard = await repository.loadMissionBoard(today: nextDay);
      expect(restoredBoard.single.occurrenceId, isNotNull);
      expect(
        (await repository.getMissionOccurrences(mission.missionId)).length,
        2,
      );
    });

    test('integrated checklist mission uses real records and reopens on correction', () async {
      await repository.saveMission(
        title: 'Uma tarefa por dia',
        cadence: MissionCadence.daily,
        mode: 'integrated',
        criteriaType: MissionCriteria.checklistItems,
        sourceType: MissionCriteria.checklist,
        threshold: 1,
        today: monday,
      );
      var board = await repository.loadMissionBoard(today: monday);
      expect(board.single.progress, 0);
      expect(board.single.completed, isFalse);

      await repository.saveChecklist(title: 'Rotina', recurrence: 'daily');
      final checklist = (await repository.getChecklists(
        includeTemplates: false,
      )).single;
      await repository.addChecklistItem(
        checklistId: checklist['id'] as String,
        title: 'Alongar',
      );
      // Use the mission day as the checklist day.
      await database.customStatement(
        'UPDATE checklists SET scheduled_date=?, recurrence=? WHERE id=?',
        ['2026-01-05', 'once', checklist['id']],
      );
      final dayItems = await repository.getTodayOccurrenceItems(monday);
      final itemId = dayItems.single['id'] as String;
      await repository.setOccurrenceItemCompleted(itemId, true);

      var state = await repository.loadGamificationState(today: monday);
      final awards = await missionAwards();
      expect(awards.length, 1);
      expect(awards.single['points'], 10);
      // Checklist 5 + daily goal 10 + mission 10.
      expect(state.totalXp, 25);
      board = await repository.loadMissionBoard(today: monday);
      expect(board.single.completed, isTrue);
      expect(board.single.completedSource, 'integrated');
      expect(board.single.progress, 1);

      // Correcting the source drops progress below the threshold and reverses XP.
      await repository.setOccurrenceItemCompleted(itemId, false);
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 0);
      board = await repository.loadMissionBoard(today: monday);
      expect(board.single.completed, isFalse);
      expect(board.single.progress, 0);
      final ledger = await repository.rows(
        "SELECT * FROM xp_ledger WHERE source_type='mission'",
      );
      expect(ledger.where((row) => row['entry_kind'] == 'reversal').length, 1);
    });

    test('integrated habit quantity mission counts real logs', () async {
      await repository.saveHabit(
        name: 'Leitura',
        unit: 'páginas',
        targetValue: 1,
      );
      final habit = (await repository.getHabits()).single;
      await repository.saveMission(
        title: 'Ler 3 páginas',
        cadence: MissionCadence.daily,
        mode: 'integrated',
        criteriaType: MissionCriteria.habitQuantity,
        sourceType: MissionCriteria.habit,
        sourceId: habit['id'] as String,
        threshold: 3,
        today: monday,
      );
      await repository.logHabit(
        habitId: habit['id'] as String,
        date: monday,
        quantity: 1,
      );
      await repository.loadGamificationState(today: monday);
      var board = await repository.loadMissionBoard(today: monday);
      expect(board.single.progress, 1);
      expect(board.single.completed, isFalse);

      await repository.logHabit(
        habitId: habit['id'] as String,
        date: monday,
        quantity: 3,
      );
      final state = await repository.loadGamificationState(today: monday);
      board = await repository.loadMissionBoard(today: monday);
      expect(board.single.progress, 3);
      expect(board.single.completed, isTrue);
      final awards = await missionAwards();
      expect(awards.single['points'], 10);
      // Habit 10 + daily goal 10 + mission 10.
      expect(state.totalXp, 30);
    });

    test('old integrated mission periods complete with idempotent XP and corrections', () async {
      final day1 = DateTime(2026, 1, 5);
      final day2 = DateTime(2026, 1, 6);
      final day3 = DateTime(2026, 1, 7);
      final day4 = DateTime(2026, 1, 8);
      await repository.loadGamificationState(today: day1);
      await repository.saveHabit(
        name: 'Leitura',
        unit: 'páginas',
        targetValue: 1,
      );
      final habit = (await repository.getHabits()).single;
      final habitId = habit['id'] as String;

      // Mission exists since Jan 5, but today is Jan 6 and nothing was logged
      // yet: Jan 6 starts open. Old code only reconciled the current period.
      await repository.saveMission(
        title: 'Ler todo dia',
        cadence: MissionCadence.daily,
        mode: 'integrated',
        criteriaType: MissionCriteria.habitQuantity,
        sourceType: MissionCriteria.habit,
        sourceId: habitId,
        threshold: 1,
        startDate: '2026-01-05',
        today: day2,
      );
      final missionId = (await repository.loadMissionBoard(today: day2))
          .single
          .missionId;
      await repository.logHabit(habitId: habitId, date: day2, quantity: 1);
      await repository.logHabit(habitId: habitId, date: day3, quantity: 1);

      // Opening the app on Jan 8 creates and completes every old eligible day.
      await repository.loadGamificationState(today: day4);
      var history = await repository.getMissionOccurrences(missionId);
      expect(history.map((row) => row['period_key']), [
        '2026-01-08',
        '2026-01-07',
        '2026-01-06',
        '2026-01-05',
      ]);
      final byKey = {
        for (final row in history) row['period_key'] as String: row,
      };
      expect(byKey['2026-01-05']!['status'], 'open');
      expect(byKey['2026-01-06']!['status'], 'completed');
      expect(byKey['2026-01-06']!['completed_date'], '2026-01-06');
      expect(byKey['2026-01-07']!['status'], 'completed');
      expect(byKey['2026-01-07']!['completed_date'], '2026-01-07');
      expect(byKey['2026-01-08']!['status'], 'open');
      var awards = await missionAwards();
      expect(awards.length, 2);
      expect(awards.every((row) => row['points'] == 10), isTrue);
      expect(
        awards.map((row) => row['source_date']),
        containsAll(['2026-01-06', '2026-01-07']),
      );
      // Re-running reconciliation does not duplicate old completions or XP.
      await repository.loadGamificationState(today: day4);
      expect((await missionAwards()).length, 2);
      expect((await repository.getMissionOccurrences(missionId)).length, 4);

      // Correcting an old period reopens its occurrence and reverses only its
      // mission reward, keeping the ledger history.
      await repository.logHabit(habitId: habitId, date: day2, quantity: 0);
      await repository.loadGamificationState(today: day4);
      history = await repository.getMissionOccurrences(missionId);
      final corrected = {
        for (final row in history) row['period_key'] as String: row,
      };
      expect(corrected['2026-01-06']!['status'], 'open');
      expect(corrected['2026-01-06']!['completed_date'], isNull);
      expect(corrected['2026-01-07']!['status'], 'completed');
      awards = await missionAwards();
      expect(awards.where((row) => row['entry_kind'] == 'award').length, 2);
      expect(awards.where((row) => row['entry_kind'] == 'reversal').length, 1);
    });

    test(
      'ended integrated mission completes periods up to its end date',
      () async {
        final day1 = DateTime(2026, 1, 5);
        final day2 = DateTime(2026, 1, 6);
        final later = DateTime(2026, 1, 8);
        await repository.loadGamificationState(today: day1);
        await repository.saveHabit(
          name: 'Leitura',
          unit: 'páginas',
          targetValue: 1,
        );
        final habitId = (await repository.getHabits()).single['id'] as String;
        await repository.saveMission(
          title: 'Leitura da semana',
          cadence: MissionCadence.daily,
          mode: 'integrated',
          criteriaType: MissionCriteria.habitQuantity,
          sourceType: MissionCriteria.habit,
          sourceId: habitId,
          threshold: 1,
          startDate: '2026-01-05',
          endDate: '2026-01-06',
          today: day1,
        );
        final missionId = (await repository.loadMissionBoard(today: day1))
            .single
            .missionId;
        await repository.logHabit(habitId: habitId, date: day1, quantity: 1);
        await repository.logHabit(habitId: habitId, date: day2, quantity: 1);

        await repository.loadGamificationState(today: later);
        final history = await repository.getMissionOccurrences(missionId);
        expect(history.map((row) => row['period_key']), [
          '2026-01-06',
          '2026-01-05',
        ]);
        expect(history.every((row) => row['status'] == 'completed'), isTrue);
        expect(
          history.every((row) => row['completed_source'] == 'integrated'),
          isTrue,
        );
        expect((await missionAwards()).length, 2);
      },
    );

    test(
      'integrated habit active days require reaching the habit target',
      () async {
        final day1 = DateTime(2026, 1, 5);
        final day2 = DateTime(2026, 1, 6);
        final day3 = DateTime(2026, 1, 7);
        await repository.loadGamificationState(today: day1);
        await repository.saveHabit(
          name: 'Leitura',
          unit: 'páginas',
          targetValue: 3,
        );
        final habitId = (await repository.getHabits()).single['id'] as String;
        await repository.saveMission(
          title: 'Dois dias de leitura',
          cadence: MissionCadence.weekly,
          mode: 'integrated',
          criteriaType: MissionCriteria.activeDays,
          sourceType: MissionCriteria.habit,
          sourceId: habitId,
          threshold: 2,
          startDate: '2026-01-05',
          today: day1,
        );
        await repository.logHabit(habitId: habitId, date: day1, quantity: 1);
        await repository.logHabit(habitId: habitId, date: day2, quantity: 3);
        var board = await repository.loadMissionBoard(today: day3);
        expect(board.single.progress, 1);
        expect(board.single.completed, isFalse);

        await repository.logHabit(habitId: habitId, date: day1, quantity: 3);
        board = await repository.loadMissionBoard(today: day3);
        expect(board.single.progress, 2);
        expect(board.single.completed, isTrue);
        expect((await missionAwards()).length, 1);
      },
    );

    test('mission rewards are fixed by cadence and integrated validation is enforced', () async {
      expect(MissionRewards.xpFor(MissionCadence.daily), 10);
      expect(MissionRewards.xpFor(MissionCadence.weekly), 25);
      expect(MissionRewards.xpFor(MissionCadence.monthly), 50);
      expect(MissionRewards.xpFor(MissionCadence.yearly), 100);
      await repository.saveMission(
        title: 'Missão semanal fixa',
        cadence: MissionCadence.weekly,
        mode: 'manual',
        today: monday,
      );
      final weeklyBoard = await repository.loadMissionBoard(today: monday);
      expect(weeklyBoard.single.rewardXp, 25);
      await expectLater(
        repository.saveMission(
          title: 'Sem critério',
          cadence: MissionCadence.daily,
          mode: 'integrated',
          today: monday,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.saveMission(
          title: 'Fonte errada',
          cadence: MissionCadence.daily,
          mode: 'integrated',
          criteriaType: MissionCriteria.sessions,
          sourceType: MissionCriteria.checklist,
          today: monday,
        ),
        throwsArgumentError,
      );
    });

    test(
      'app icon selection requires the unlock and survives reload',
      () async {
        await repository.loadGamificationState(today: monday);
        await expectLater(
          repository.setGamificationAppIcon('chama', today: monday),
          throwsArgumentError,
        );
        await repository.execute(
          '''INSERT INTO gamification_unlocks(unlock_key,unlocked_at,source_type,source_id)
           VALUES('icon:chama',?, 'level', '15')''',
          [DateTime.now().toIso8601String()],
        );
        final state = await repository.setGamificationAppIcon(
          'chama',
          today: monday,
        );
        expect(state.appIconId, 'chama');
        final again = await repository.loadGamificationState(today: monday);
        expect(again.appIconId, 'chama');
        final fallback = await repository.setGamificationAppIcon(
          'classico',
          today: monday,
        );
        expect(fallback.appIconId, 'classico');
      },
    );

    test('milestones, reminder settings and widget setting persist', () async {
      await repository.loadGamificationState(today: monday);
      var state = await repository.markGamificationMilestoneSeen(
        3,
        today: monday,
      );
      expect(state.pendingMilestone, isNull);
      state = await repository.setGamificationReminderEnabled(
        true,
        today: monday,
      );
      expect(state.reminderEnabled, isTrue);
      expect(state.reminderMinute, defaultReminderMinute);
      state = await repository.setGamificationReminderMinute(
        7 * 60 + 15,
        today: monday,
      );
      expect(state.reminderMinute, 435);
      await expectLater(
        repository.setGamificationReminderMinute(2000, today: monday),
        throwsArgumentError,
      );
    });

    test(
      'backup v8 round-trips missions and v7 backups upgrade with empty tables',
      () async {
        await repository.saveMission(
          title: 'Missão de backup',
          cadence: MissionCadence.weekly,
          mode: 'manual',
          today: monday,
        );
        final board = await repository.loadMissionBoard(today: monday);
        await repository.completeMissionManually(
          board.single.occurrenceId!,
          today: monday,
        );
        final backup = await repository.exportBackup();
        expect(backup['version'], OrvaRepository.backupVersion);
        expect(backup['version'], 11);
        final data = backup['data'] as Map<String, Object?>;
        expect((data['missions'] as List), hasLength(1));
        expect((data['mission_occurrences'] as List), hasLength(1));

        final restoredDb = AppDatabase.forTesting(NativeDatabase.memory());
        final restored = OrvaRepository(restoredDb);
        try {
          await restored.importBackup(
            jsonDecode(jsonEncode(backup)) as Map<String, dynamic>,
          );
          final restoredBoard = await restored.loadMissionBoard(today: monday);
          expect(restoredBoard.single.title, 'Missão de backup');
          expect(restoredBoard.single.completed, isTrue);
          expect(
            (await restored.loadGamificationState(today: monday)).totalXp,
            25,
          );

          // Simulate v7: no mission tables.
          final decoded =
              jsonDecode(jsonEncode(backup)) as Map<String, dynamic>;
          final legacyData =
              Map<String, dynamic>.from(decoded['data'] as Map<String, dynamic>)
                ..remove('missions')
                ..remove('mission_occurrences')
                ..remove('shopping_items')
                ..remove('weekly_reviews')
                ..remove('goal_milestones')
                ..remove('behaviors')
                ..remove('behavior_urges')
                ..remove('behavior_occurrences');
          await restored.importBackup(<String, dynamic>{
            'format': 'orva_backup',
            'version': 7,
            'exportedAt': decoded['exportedAt'],
            'data': legacyData,
          });
          expect(await restored.loadMissionBoard(today: monday), isEmpty);
        } finally {
          await restoredDb.close();
        }
      },
    );
  });
}

GamificationState _state({
  required int xp,
  required int level,
  required String todayState,
  required Set<String> unlocked,
}) {
  return GamificationState(
    totalXp: xp,
    level: level,
    xpIntoLevel: 0,
    xpForNextLevel: 100,
    currentStreak: 0,
    longestStreak: 0,
    shieldsAvailable: 0,
    dailyGoal: 1,
    todayActions: 0,
    todayState: todayState,
    autoShield: false,
    activeWeekdays: const {1, 2, 3, 4, 5, 6, 7},
    recentDays: const [],
    pendingRecoveryDates: const [],
    canUseShield: false,
    unlockedKeys: unlocked,
    unlockDates: const {},
    history: const [],
    selectedTitleKey: '',
    heroStyleId: Gamification.freeHeroStyle,
    celebrationStyleId: Gamification.freeCelebrationStyle,
    startedAt: '2026-01-05',
    pausedUntil: null,
    appIconId: Gamification.freeIconId,
    pendingMilestone: null,
    reminderEnabled: false,
    reminderMinute: defaultReminderMinute,
  );
}
