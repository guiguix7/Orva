import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/executions_repository.dart';
import 'package:orva/core/database/gamification_repository.dart';
import 'package:orva/core/database/habits_repository.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/database/study_repository.dart';
import 'package:orva/core/domain/gamification.dart';
import 'package:orva/features/journey/journey_page.dart';
import 'package:orva/core/theme/orva_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    Intl.defaultLocale = 'pt_BR';
  });

  group('Gamification policy', () {
    test('level curve matches the documented boundaries', () {
      expect(Gamification.minXpForLevel(1), 0);
      expect(Gamification.minXpForLevel(2), 100);
      expect(Gamification.minXpForLevel(3), 250);
      expect(Gamification.minXpForLevel(4), 450);
      expect(Gamification.minXpForLevel(5), 700);
      expect(Gamification.minXpForLevel(10), 2700);
      expect(Gamification.minXpForLevel(12), 3850);
      expect(Gamification.minXpForLevel(20), 10450);
      expect(Gamification.minXpForLevel(30), 23200);
      expect(Gamification.xpToNextLevel(1), 100);
      expect(Gamification.xpToNextLevel(2), 150);
      expect(Gamification.xpToNextLevel(10), 550);
      expect(Gamification.levelForXp(0), 1);
      expect(Gamification.levelForXp(99), 1);
      expect(Gamification.levelForXp(100), 2);
      expect(Gamification.levelForXp(249), 2);
      expect(Gamification.levelForXp(250), 3);
      expect(Gamification.levelForXp(2700), 10);
      expect(Gamification.netXp([10, -20, 5]), 0);
    });

    test('daily source caps sum inside the repeatable cap', () {
      final maxDay = Gamification.xpRules.values
          .where((rule) => rule.sourceType != 'goal')
          .fold<int>(
            0,
            (sum, rule) => sum + rule.points * (rule.dailyCap ?? 1),
          );
      expect(maxDay, lessThanOrEqualTo(Gamification.repeatableDailyXpCap));
    });

    test('streak skips rest days and reports recoverable missed days', () {
      final activeThenRest = computeGamificationStreak(const [
        GamificationDay(date: '2026-01-05', state: 'active'),
        GamificationDay(date: '2026-01-06', state: 'rest'),
        GamificationDay(date: '2026-01-07', state: 'active'),
        GamificationDay(date: '2026-01-08', state: 'pending'),
      ], shieldsAvailable: 0);
      expect(activeThenRest.current, 2);
      expect(activeThenRest.longest, 2);
      expect(activeThenRest.pendingMissedDates, isEmpty);

      final withMissed = computeGamificationStreak(const [
        GamificationDay(date: '2026-01-05', state: 'active'),
        GamificationDay(date: '2026-01-06', state: 'missed'),
        GamificationDay(date: '2026-01-07', state: 'rest'),
        GamificationDay(date: '2026-01-08', state: 'pending'),
      ], shieldsAvailable: 1);
      expect(withMissed.current, 0);
      expect(withMissed.longest, 1);
      expect(withMissed.pendingMissedDates, ['2026-01-06']);

      final acknowledged = computeGamificationStreak(const [
        GamificationDay(date: '2026-01-05', state: 'active'),
        GamificationDay(
          date: '2026-01-06',
          state: 'missed',
          acknowledged: true,
        ),
        GamificationDay(date: '2026-01-07', state: 'pending'),
      ], shieldsAvailable: 2);
      expect(acknowledged.pendingMissedDates, isEmpty);

      final shielded = computeGamificationStreak(const [
        GamificationDay(date: '2026-01-05', state: 'active'),
        GamificationDay(date: '2026-01-06', state: 'shielded'),
        GamificationDay(date: '2026-01-07', state: 'pending'),
      ], shieldsAvailable: 0);
      expect(shielded.current, 2);
      expect(shielded.pendingMissedDates, isEmpty);
    });
  });

  group('Gamification projections', () {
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

    String key(DateTime date) => Gamification.dateKey(date);

    Future<void> addExecution(
      DateTime date, {
      String? id,
      int minutes = 30,
      String referenceType = 'custom',
    }) {
      final start = DateTime(date.year, date.month, date.day, 9);
      return repository.saveExecution(
        id: id,
        title: 'Ação real',
        referenceType: referenceType,
        startedAt: start,
        endedAt: start.add(Duration(minutes: minutes)),
        durationMinutes: minutes,
        referenceDate: date,
      );
    }

    test('XP is idempotent, capped, reversible and cannot be farmed by toggling', () async {
      var state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 0);
      expect(state.level, 1);
      expect(state.currentStreak, 0);
      expect(state.shieldsAvailable, Gamification.startingShields);
      expect(state.startedAt, key(monday));

      await repository.saveChecklist(title: 'Lista', recurrence: 'daily');
      final checklist = (await repository.getChecklists(
        includeTemplates: false,
      )).single;
      for (var i = 0; i < 6; i++) {
        await repository.addChecklistItem(
          checklistId: checklist['id'] as String,
          title: 'Item $i',
        );
      }
      await repository.execute(
        'UPDATE checklists SET created_at=? WHERE id=?',
        ['2026-01-01T00:00:00.000', checklist['id']],
      );
      await repository.execute(
        'UPDATE checklist_items SET created_at=? WHERE checklist_id=?',
        ['2026-01-01T00:00:00.000', checklist['id']],
      );
      final items = await repository.getTodayOccurrenceItems(monday);
      expect(items, hasLength(6));
      for (final item in items) {
        await repository.setOccurrenceItemCompleted(item['id'] as String, true);
      }

      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 35); // 5 items * 5 XP + 10 daily goal
      expect(state.todayActions, 5);
      expect(state.todayGoalMet, isTrue);
      expect(state.currentStreak, 1);
      final awardRows = await repository.rows(
        "SELECT COUNT(*) AS c FROM xp_ledger WHERE source_type='checklist' AND entry_kind='award'",
      );
      expect((awardRows.single['c'] as num).toInt(), 5);

      final ledgerCountBefore =
          (await repository.rows('SELECT COUNT(*) AS c FROM xp_ledger'))
                  .single['c']
              as num;
      state = await repository.loadGamificationState(today: monday);
      final ledgerCountAfter =
          (await repository.rows('SELECT COUNT(*) AS c FROM xp_ledger'))
                  .single['c']
              as num;
      expect(ledgerCountAfter, ledgerCountBefore);
      expect(state.totalXp, 35);

      final awarded = await repository.rows(
        "SELECT source_id FROM xp_ledger WHERE source_type='checklist' AND entry_kind='award' ORDER BY id LIMIT 1",
      );
      final firstId = awarded.single['source_id'] as String;
      await repository.setOccurrenceItemCompleted(firstId, false);
      state = await repository.loadGamificationState(today: monday);
      // Five actions are still eligible, so the sixth item fills the freed cap.
      expect(state.totalXp, 35);
      expect(state.todayActions, 5);
      expect(
        state.history.any((entry) => entry.isReversal && entry.points == -5),
        isTrue,
      );

      await repository.setOccurrenceItemCompleted(firstId, true);
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 35); // re-completing cannot farm XP
      expect(state.todayActions, 5);
      final firstAwards = await repository.rows(
        "SELECT COUNT(*) AS c FROM xp_ledger WHERE source_id='$firstId' AND entry_kind='award'",
      );
      expect((firstAwards.single['c'] as num).toInt(), 1);
    });

    test('execution cap is two per day and daily goal is a separate optional bonus', () async {
      await repository.setGamificationDailyGoal(2, today: monday);
      await addExecution(monday);
      var state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 20);
      expect(state.todayActions, 1);
      expect(state.todayGoalMet, isFalse);

      await addExecution(monday);
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 50); // 2 * 20 + 10 daily goal
      expect(state.todayGoalMet, isTrue);

      await addExecution(monday);
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 50);
      final count = await repository.rows(
        "SELECT COUNT(*) AS c FROM xp_ledger WHERE source_type='execution' AND entry_kind='award'",
      );
      expect((count.single['c'] as num).toInt(), 2);
    });

    test('thresholds, exclusions, correction reversals and permanent unlocks', () async {
      await repository.loadGamificationState(today: monday);
      await repository.saveStudySubject(name: 'Flutter');
      final subject = (await repository.getStudySubjects()).single;
      await repository.saveStudySession(
        subjectId: subject['id'] as String,
        sessionDate: monday,
        durationMinutes: 20,
      );
      var state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 25); // study 15 + daily goal 10
      expect(state.todayActions, 1);

      // Executions linked to study are already rewarded by study_sessions.
      await addExecution(monday, referenceType: 'study');
      // Too short for XP and not an eligible action.
      await addExecution(monday, minutes: 9);
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 25);
      expect(state.todayActions, 1);

      await repository.saveHobby(name: 'Violão');
      final hobby = (await repository.getHobbies()).single;
      await repository.execute(
        '''INSERT INTO hobby_sessions(id,hobby_id,session_date,duration_minutes,note,created_at)
           VALUES(?,?,?,?,?,?)''',
        [
          'hobby-14',
          hobby['id'],
          key(monday),
          14,
          '',
          '2026-01-05T10:00:00.000',
        ],
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 25);
      await repository.execute(
        '''INSERT INTO hobby_sessions(id,hobby_id,session_date,duration_minutes,note,created_at)
           VALUES(?,?,?,?,?,?)''',
        [
          'hobby-15',
          hobby['id'],
          key(monday),
          15,
          '',
          '2026-01-05T10:05:00.000',
        ],
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 35); // +10 hobby

      await repository.saveHabit(name: 'Água', unit: 'copos', targetValue: 5);
      final habit = (await repository.getHabits()).single;
      await repository.logHabit(
        habitId: habit['id'] as String,
        date: monday,
        quantity: 4,
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 35);
      await repository.logHabit(
        habitId: habit['id'] as String,
        date: monday,
        quantity: 5,
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 45); // +10 habit

      // Editing below the threshold reverses the study award.
      final session = (await repository.getStudySessions()).firstWhere(
        (row) => row['id'] != null,
      );
      await repository.saveStudySession(
        id: session['id'] as String,
        subjectId: subject['id'] as String,
        sessionDate: monday,
        durationMinutes: 10,
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 30);
      expect(
        state.history.any((entry) => entry.isReversal && entry.points == -15),
        isTrue,
      );
      // Restoring the duration above the threshold cannot farm the same source.
      await repository.saveStudySession(
        id: session['id'] as String,
        subjectId: subject['id'] as String,
        sessionDate: monday,
        durationMinutes: 20,
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 30);

      // Goal completion adds 50 XP and unlocks the permanent first-goal badge.
      await repository.saveGoal(title: 'Concluir curso');
      final goal = (await repository.getGoals()).single;
      await repository.setGoalStatus(goal['id'] as String, 'completed');
      await repository.execute('UPDATE goals SET updated_at=? WHERE id=?', [
        '2026-01-05T11:00:00.000',
        goal['id'],
      ]);
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 80);
      expect(state.unlockedKeys, contains('badge:primeira_meta'));

      await repository.setGoalStatus(goal['id'] as String, 'active');
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 30);
      expect(state.unlockedKeys, contains('badge:primeira_meta'));

      // Completed obligation occurrence also counts once.
      await repository.execute(
        '''INSERT INTO obligation_rules(id,name,category,start_minute,end_minute,recurrence,weekdays_json,start_date,priority,is_active,created_at,updated_at)
           VALUES(?,?,?,?,?,?,?,?,?,?,?,?)''',
        [
          'rule-1',
          'Obrigação',
          'Pessoal',
          540,
          600,
          'weekly',
          '[1]',
          '2026-01-01',
          'normal',
          1,
          '2026-01-01T00:00:00.000',
          '2026-01-01T00:00:00.000',
        ],
      );
      await repository.execute(
        '''INSERT INTO obligation_occurrences(id,rule_id,occurrence_date,name_snapshot,category_snapshot,start_minute,end_minute,ends_next_day,status,note_snapshot,created_at,updated_at)
           VALUES(?,?,?,?,?,?,?,?,?,?,?,?)''',
        [
          'occ-1',
          'rule-1',
          key(monday),
          'Obrigação',
          'Pessoal',
          540,
          600,
          0,
          'completed',
          '',
          '2026-01-05T00:00:00.000',
          '2026-01-05T00:00:00.000',
        ],
      );
      state = await repository.loadGamificationState(today: monday);
      expect(state.totalXp, 40);
      expect(state.todayActions, 3);
    });

    test('weekly rest days protect the Chama without adding days', () async {
      await repository.loadGamificationState(today: monday);
      await addExecution(monday);
      var state = await repository.loadGamificationState(today: monday);
      expect(state.currentStreak, 1);

      await repository.setGamificationActiveWeekdays(
        {1, 3, 4, 5, 6, 7}, // Tuesday is rest
        today: monday,
      );
      final wednesday = DateTime(2026, 1, 7);
      state = await repository.loadGamificationState(today: wednesday);
      expect(state.currentStreak, 1);
      expect(state.longestStreak, 1);
      expect(state.pendingRecoveryDates, isEmpty);
      expect(
        state.recentDays.firstWhere((day) => day.date == '2026-01-06').state,
        'rest',
      );

      await addExecution(wednesday);
      state = await repository.loadGamificationState(today: wednesday);
      expect(state.currentStreak, 2);
      expect(state.longestStreak, 2);
    });

    test(
      'recovery shield restores a missed day and is consumed once',
      () async {
        await repository.loadGamificationState(today: monday);
        await addExecution(monday);
        await repository.loadGamificationState(today: monday);

        final wednesday = DateTime(2026, 1, 7);
        var state = await repository.loadGamificationState(today: wednesday);
        expect(state.currentStreak, 0);
        expect(state.pendingRecoveryDates, ['2026-01-06']);
        expect(state.canUseShield, isTrue);

        state = await repository.useRecoveryShield(today: wednesday);
        expect(state.shieldsAvailable, 0);
        expect(state.currentStreak, 2);
        expect(state.pendingRecoveryDates, isEmpty);
        expect(
          state.recentDays.firstWhere((day) => day.date == '2026-01-06').state,
          'shielded',
        );

        await addExecution(wednesday);
        state = await repository.loadGamificationState(today: wednesday);
        expect(state.currentStreak, 3);
        expect(state.shieldsAvailable, 0);
      },
    );

    test('declining recovery keeps the longest streak; auto-shield applies only when safe', () async {
      await repository.loadGamificationState(today: monday);
      await addExecution(monday);
      await repository.loadGamificationState(today: monday);
      final wednesday = DateTime(2026, 1, 7);
      var state = await repository.loadGamificationState(today: wednesday);
      state = await repository.declineRecovery(today: wednesday);
      expect(state.pendingRecoveryDates, isEmpty);
      expect(state.currentStreak, 0);
      expect(state.longestStreak, 1);
      expect(
        state.recentDays.firstWhere((day) => day.date == '2026-01-06').state,
        'missed',
      );

      await addExecution(wednesday);
      state = await repository.loadGamificationState(today: wednesday);
      expect(state.currentStreak, 1);
      expect(state.longestStreak, 1);

      final otherDb = AppDatabase.forTesting(NativeDatabase.memory());
      final otherRepo = OrvaRepository(otherDb);
      try {
        await otherRepo.loadGamificationState(today: monday);
        final start = DateTime(2026, 1, 5, 9);
        await otherRepo.saveExecution(
          title: 'Ação',
          startedAt: start,
          endedAt: start.add(const Duration(minutes: 30)),
          durationMinutes: 30,
          referenceDate: monday,
        );
        await otherRepo.loadGamificationState(today: monday);
        await otherRepo.setGamificationAutoShield(true, today: monday);
        final autoState = await otherRepo.loadGamificationState(
          today: wednesday,
        );
        expect(autoState.shieldsAvailable, 0);
        expect(autoState.pendingRecoveryDates, isEmpty);
        expect(autoState.currentStreak, 2);
        expect(
          autoState.recentDays
              .firstWhere((day) => day.date == '2026-01-06')
              .state,
          'shielded',
        );
      } finally {
        await otherDb.close();
      }
    });

    test('pause preserves the streak and can be ended early', () async {
      await repository.loadGamificationState(today: monday);
      await addExecution(monday);
      var state = await repository.loadGamificationState(today: monday);
      expect(state.currentStreak, 1);

      state = await repository.startGamificationPause(3, today: monday);
      expect(state.pausedUntil, '2026-01-07');
      expect(state.currentStreak, 1);
      expect(state.todayState, 'active');

      final tuesday = DateTime(2026, 1, 6);
      state = await repository.loadGamificationState(today: tuesday);
      expect(state.todayState, 'paused');
      expect(state.currentStreak, 1);
      expect(state.pendingRecoveryDates, isEmpty);

      state = await repository.endGamificationPause(today: tuesday);
      expect(state.pausedUntil, isNull);
      expect(state.todayState, 'pending');
      expect(state.currentStreak, 1);
    });

    test(
      'seventh counted day earns a shield and unlocks milestone cosmetics',
      () async {
        await repository.loadGamificationState(today: monday);
        late GamificationState state;
        for (var i = 0; i < 7; i++) {
          final day = DateTime(2026, 1, 5 + i);
          await addExecution(day);
          state = await repository.loadGamificationState(today: day);
        }
        expect(state.currentStreak, 7);
        expect(state.longestStreak, 7);
        expect(state.shieldsAvailable, 2);
        expect(state.totalXp, 210);
        expect(state.level, 2);
        expect(
          state.unlockedKeys,
          containsAll([
            'badge:tres_dias',
            'badge:semana_acesa',
            'title:semana_acesa',
            'palette:aurora',
          ]),
        );
        expect(state.unlockDateFor('badge:tres_dias'), isNotNull);
        expect(state.unlockDateFor('palette:aurora'), isNotNull);
        expect(state.unlockDateFor('palette:floresta'), isNull);

        // Break the streak: longest and unlocks remain permanent.
        final nextMonday = DateTime(2026, 1, 12);
        final tuesday = DateTime(2026, 1, 13);
        state = await repository.loadGamificationState(today: tuesday);
        expect(state.currentStreak, 0);
        expect(state.longestStreak, 7);
        expect(state.pendingRecoveryDates, ['2026-01-12']);
        expect(state.unlockedKeys, contains('title:semana_acesa'));
        expect(state.unlockedKeys, contains('palette:aurora'));
        expect(nextMonday.weekday, DateTime.monday);

        state = await repository.setGamificationTitle(
          'title:semana_acesa',
          today: tuesday,
        );
        expect(state.displayTitle, 'Nível 2 · Semana acesa');
        await expectLater(
          repository.setGamificationTitle('title:constante', today: tuesday),
          throwsArgumentError,
        );
        await repository.setGamificationAccentPalette('aurora', today: tuesday);
        await expectLater(
          repository.setGamificationAccentPalette('floresta', today: tuesday),
          throwsStateError,
        );
        await expectLater(
          repository.setGamificationHeroStyle('entardecer', today: tuesday),
          throwsArgumentError,
        );
        await repository.setGamificationHeroStyle('classico', today: tuesday);
      },
    );

    test(
      'backup round-trips progression and v6 backups upgrade with empty tables',
      () async {
        await repository.loadGamificationState(today: monday);
        await addExecution(monday);
        await repository.saveGoal(title: 'Meta backup');
        final goal = (await repository.getGoals()).single;
        await repository.setGoalStatus(goal['id'] as String, 'completed');
        await repository.execute('UPDATE goals SET updated_at=? WHERE id=?', [
          '2026-01-05T11:00:00.000',
          goal['id'],
        ]);
        final before = await repository.loadGamificationState(today: monday);
        expect(before.unlockedKeys, contains('badge:primeira_meta'));
        final backup = await repository.exportBackup();
        expect(backup['version'], OrvaRepository.backupVersion);
        expect(backup['version'], 11);
        final data = backup['data'] as Map<String, Object?>;
        expect((data['xp_ledger'] as List), isNotEmpty);
        expect((data['gamification_unlocks'] as List), isNotEmpty);

        final restoredDb = AppDatabase.forTesting(NativeDatabase.memory());
        final restored = OrvaRepository(restoredDb);
        try {
          final decoded =
              jsonDecode(jsonEncode(backup)) as Map<String, dynamic>;
          await restored.importBackup(decoded);
          final after = await restored.loadGamificationState(today: monday);
          expect(after.totalXp, before.totalXp);
          expect(after.currentStreak, before.currentStreak);
          expect(after.unlockedKeys, contains('badge:primeira_meta'));
          expect(after.startedAt, before.startedAt);

          // Simulate a v6 backup: no gamification tables and no progression settings.
          final legacyData = Map<String, dynamic>.from(
            decoded['data'] as Map<String, dynamic>,
          );
          for (final table in const [
            'xp_ledger',
            'gamification_days',
            'gamification_shield_events',
            'gamification_unlocks',
            'missions',
            'mission_occurrences',
            'shopping_items',
            'weekly_reviews',
            'goal_milestones',
            'behaviors',
            'behavior_urges',
            'behavior_occurrences',
          ]) {
            legacyData.remove(table);
          }
          legacyData['settings'] = (legacyData['settings'] as List)
              .where(
                (row) => !((row as Map)['setting_key'] as String).startsWith(
                  'gamification_',
                ),
              )
              .toList();
          await restored.importBackup(<String, dynamic>{
            'format': 'orva_backup',
            'version': 6,
            'exportedAt': decoded['exportedAt'],
            'data': legacyData,
          });
          final fresh = await restored.loadGamificationState(today: monday);
          expect(fresh.startedAt, key(monday));
          expect(fresh.totalXp, 80);
          expect(fresh.currentStreak, 1);
          expect(fresh.unlockedKeys, contains('badge:primeira_meta'));
          expect((await restored.getGoals()).length, 1);
        } finally {
          await restoredDb.close();
        }
      },
    );

    test('upgrading a schema v6 database preserves records and adds gamification tables', () async {
      final directory = await Directory.systemTemp.createTemp(
        'orva_gamif_migration',
      );
      final file = File('${directory.path}/orva.sqlite');
      try {
        final first = AppDatabase.forTesting(NativeDatabase(file));
        final firstRepo = OrvaRepository(first);
        await firstRepo.saveNote(title: 'Nota antiga', content: 'Preservada');
        await firstRepo.saveHabit(
          name: 'Leitura',
          unit: 'páginas',
          targetValue: 1,
        );
        final habit = (await firstRepo.getHabits()).single;
        await firstRepo.logHabit(
          habitId: habit['id'] as String,
          date: monday,
          quantity: 1,
        );
        await first.customStatement('DROP TABLE gamification_unlocks');
        await first.customStatement('DROP TABLE gamification_shield_events');
        await first.customStatement('DROP TABLE gamification_days');
        await first.customStatement('DROP TABLE xp_ledger');
        await first.customStatement('DROP TABLE mission_occurrences');
        await first.customStatement('DROP TABLE missions');
        await first.customStatement('DROP TABLE shopping_items');
        await first.customStatement('DROP TABLE weekly_reviews');
        await first.customStatement('PRAGMA user_version = 6');
        await first.close();

        final second = AppDatabase.forTesting(NativeDatabase(file));
        final secondRepo = OrvaRepository(second);
        try {
          final state = await secondRepo.loadGamificationState(today: monday);
          expect(state.startedAt, key(monday));
          expect(state.totalXp, 20); // habit 10 + daily goal 10
          expect(state.currentStreak, 1);
          expect((await secondRepo.getNotes()).single['title'], 'Nota antiga');
        } finally {
          await second.close();
        }
      } finally {
        await directory.delete(recursive: true);
      }
    });
  });

  testWidgets('Journey page renders progression and changes the daily goal', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          theme: buildOrvaLightTheme(),
          home: const JourneyPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Minha jornada'), findsOneWidget);
    expect(find.text('Chama'), findsOneWidget);
    expect(find.text('Sua chama começa com um passo real.'), findsOneWidget);
    expect(find.text('Nível 1'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('2 ações'), 200);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('2 ações'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 ações'));
    await tester.pumpAndSettle();
    final stored = await OrvaRepository(database).loadGamificationState();
    expect(stored.dailyGoal, 2);

    await tester.fling(find.byType(ListView), const Offset(0, 2000), 3000);
    await tester.pumpAndSettle();
    expect(find.text('Hoje: 0 de 2 ações'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Desbloqueios'), 300);
    expect(find.text('Desbloqueios'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Paleta Aurora'), 300);
    expect(find.textContaining('Paleta Aurora'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
