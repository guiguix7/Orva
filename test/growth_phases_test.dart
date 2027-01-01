import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/behaviors_repository.dart';
import 'package:orva/core/database/gamification_repository.dart';
import 'package:orva/core/database/goals_extra_repository.dart';
import 'package:orva/core/database/habits_repository.dart';
import 'package:orva/core/database/missions_repository.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/domain/behavior_analytics.dart';
import 'package:orva/core/domain/goal_progress.dart';
import 'package:orva/core/domain/habit_progress.dart';
import 'package:orva/core/domain/mission_templates.dart';

void main() {
  late AppDatabase db;
  late OrvaRepository repository;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repository = OrvaRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'habit progress supports kind, weekly target, pause and calendar',
    () async {
      await repository.saveHabit(
        name: 'Ler',
        unit: 'min',
        targetValue: 20,
        activeDays: const [1, 3, 5],
        kind: 'reduction',
        weeklyTarget: 3,
        startDate: '2026-01-05',
      );
      final id = (await repository.getHabits()).single['id'] as String;
      var habit = (await repository.getHabits()).single;
      expect(habit['habit_kind'], 'reduction');
      expect(habit['weekly_target'], 3);
      expect(habit['start_date'], '2026-01-05');
      expect(habit['is_paused'], 0);

      await repository.setHabitPaused(id, true);
      habit = (await repository.getHabits()).single;
      expect(habit['is_paused'], 1);

      await expectLater(
        repository.saveHabit(name: 'X', unit: 'vezes', kind: 'other'),
        throwsArgumentError,
      );
      await expectLater(
        repository.saveHabit(name: 'X', unit: 'vezes', weeklyTarget: 0),
        throwsArgumentError,
      );

      final logs = <String, double>{
        '2026-01-05': 20,
        '2026-01-07': 5,
        '2026-01-12': 20,
      };
      final history = buildHabitMonthHistory(
        activeWeekdays: const {1, 3, 5},
        startDate: DateTime(2026, 1, 5),
        paused: true,
        month: DateTime(2026, 1, 1),
        today: DateTime(2026, 1, 14),
        logsByDate: logs,
        target: 20,
      );
      expect(history.completed, 2);
      expect(history.eligible, 5);
      expect(history.days[4], HabitDayStatus.completed); // Jan 5
      expect(history.days[6], HabitDayStatus.notCompleted); // Jan 7
      expect(history.days[1], HabitDayStatus.notScheduled); // before start
      expect(history.days[5], HabitDayStatus.notScheduled); // unscheduled day
      expect(history.days[13], HabitDayStatus.notCompleted); // today
      expect(history.days[15], HabitDayStatus.future);

      expect(
        habitWeeklyCompleted(
          date: DateTime(2026, 1, 12),
          activeWeekdays: const {1, 3, 5},
          startDate: DateTime(2026, 1, 5),
          logsByDate: logs,
          target: 20,
        ),
        1,
      );
    },
  );

  test(
    'linked goal progress comes from records with history and milestones',
    () async {
      await repository.saveHabit(name: 'Estudar', unit: 'min', targetValue: 25);
      final habitId = (await repository.getHabits()).single['id'] as String;
      await repository.logHabit(
        habitId: habitId,
        quantity: 30,
        date: DateTime(2026, 1, 5),
      );
      await repository.logHabit(
        habitId: habitId,
        quantity: 20,
        date: DateTime(2026, 1, 6),
      );

      await repository.saveGoal(
        title: 'Estudar 100 minutos',
        linkSource: 'habit',
        linkSourceId: habitId,
        linkTarget: 100,
        priority: 'high',
        startDate: '2026-01-01',
        deadline: '2026-01-31',
      );
      final goal = (await repository.getGoals()).single;
      expect(goal['progress_mode'], 'linked');
      expect(goal['priority'], 'high');

      await repository.refreshLinkedGoalProgress();
      var updated = (await repository.getGoals()).single;
      expect(updated['progress_value'], closeTo(50, 0.01));
      var history = await repository.getGoalHistory(goal['id'] as String);
      expect(history.first['note'], 'Calculado automaticamente');

      await repository.refreshLinkedGoalProgress();
      history = await repository.getGoalHistory(goal['id'] as String);
      expect(
        history
            .where((row) => row['note'] == 'Calculado automaticamente')
            .length,
        1,
      );

      await repository.saveGoalMilestone(
        goalId: goal['id'] as String,
        title: 'Primeira etapa',
      );
      var milestones = await repository.getGoalMilestones(goal['id'] as String);
      expect(milestones.single['title'], 'Primeira etapa');
      expect(milestones.single['is_done'], 0);
      await repository.setGoalMilestoneDone(
        milestones.single['id'] as String,
        true,
      );
      milestones = await repository.getGoalMilestones(goal['id'] as String);
      expect(milestones.single['is_done'], 1);
      expect(milestones.single['completed_at'], isNotNull);
      await repository.deleteGoalMilestone(milestones.single['id'] as String);
      expect(await repository.getGoalMilestones(goal['id'] as String), isEmpty);

      await repository.saveGoal(title: 'Meta manual', progress: 10);
      final manual = (await repository.getGoals()).firstWhere(
        (row) => row['title'] == 'Meta manual',
      );
      expect(manual['progress_mode'], 'manual');
      expect(manual['priority'], 'normal');
      expect(manual['link_source'], isNull);

      await expectLater(
        repository.saveGoal(
          title: 'Vínculo inválido',
          linkSource: 'habit',
          linkTarget: 0,
        ),
        throwsArgumentError,
      );
      expect(linkedGoalProgress(recorded: 120, target: 100), 100);
      expect(shouldRefreshGoalProgress(manual), isFalse);
    },
  );

  test('behaviors keep urges and occurrences separate and private', () async {
    final gamificationBefore = await repository.loadGamificationState();
    final behaviorId = await repository.saveBehavior(
      name: 'Redes sociais à noite',
      behaviorType: 'reduce',
      baselineFrequency: 7,
      targetFrequency: 2,
      motivation: 'Dormir melhor',
      replacementStrategy: 'Ler 10 páginas',
    );
    final now = DateTime.now();
    await repository.saveBehaviorOccurrence(
      behaviorId: behaviorId,
      occurredAt: now.subtract(const Duration(days: 2)),
      quantity: 1,
      durationMinutes: 30,
      trigger: 'Estresse',
    );
    await repository.saveBehaviorOccurrence(
      behaviorId: behaviorId,
      occurredAt: now,
      context: 'Cama',
      trigger: 'Estresse',
    );
    await repository.saveBehaviorUrge(
      behaviorId: behaviorId,
      occurredAt: now,
      intensity: 4,
      trigger: 'Tédio',
      emotion: 'Ansiedade',
      acted: true,
    );
    await expectLater(
      repository.saveBehaviorUrge(behaviorId: behaviorId, intensity: 6),
      throwsArgumentError,
    );

    final occurrences = await repository.getBehaviorOccurrences(behaviorId);
    final urges = await repository.getBehaviorUrges(behaviorId);
    expect(occurrences, hasLength(2));
    expect(urges, hasLength(1));
    final analytics = buildBehaviorAnalytics(
      occurrences: occurrences,
      urges: urges,
      now: now,
      baselineFrequency: 7,
      targetFrequency: 2,
    );
    expect(analytics.totalOccurrences, 2);
    expect(analytics.last7Occurrences, 2);
    expect(analytics.longestIntervalDays, 2);
    expect(analytics.topTriggers.first.key, 'Estresse');
    expect(analytics.urgeCount, 1);
    expect(analytics.actedUrgeCount, 1);
    expect(analytics.averageUrgeIntensity, 4);
    expect(analytics.meetsTarget, isTrue);
    expect(analytics.weeklyChangeFromBaseline, lessThan(0));

    final gamificationAfter = await repository.loadGamificationState();
    expect(gamificationAfter.totalXp, gamificationBefore.totalXp);
    expect(gamificationAfter.currentStreak, gamificationBefore.currentStreak);

    await repository.setBehaviorStatus(behaviorId, 'paused');
    expect((await repository.getBehaviors()).single['status'], 'paused');
    await repository.deleteBehavior(behaviorId);
    expect(await repository.getBehaviors(includeArchived: true), isEmpty);
    expect(await repository.getBehaviorOccurrences(behaviorId), isEmpty);
    expect(await repository.getBehaviorUrges(behaviorId), isEmpty);
    expect(await repository.rows('SELECT * FROM behavior_urges'), isEmpty);
  });

  test('backup v11 round-trips growth data and upgrades v10 rows', () async {
    final monday = DateTime(2026, 1, 5, 9);
    await repository.saveHabit(
      name: 'Caminhar',
      unit: 'min',
      targetValue: 20,
      activeDays: const [1, 3, 5],
      kind: 'reduction',
      weeklyTarget: 4,
      startDate: '2026-01-05',
      paused: true,
    );
    final habitId = (await repository.getHabits()).single['id'] as String;
    await repository.logHabit(habitId: habitId, quantity: 20, date: monday);
    await repository.saveGoal(
      title: 'Meta vinculada',
      linkSource: 'habit',
      linkSourceId: habitId,
      linkTarget: 40,
      priority: 'high',
      startDate: '2026-01-01',
      deadline: '2026-01-31',
    );
    final goal = (await repository.getGoals()).single;
    await repository.saveGoalMilestone(
      goalId: goal['id'] as String,
      title: 'Etapa um',
    );
    final behaviorId = await repository.saveBehavior(
      name: 'Café em excesso',
      behaviorType: 'limit',
      baselineFrequency: 4,
      targetFrequency: 2,
    );
    await repository.saveBehaviorOccurrence(
      behaviorId: behaviorId,
      occurredAt: monday,
      quantity: 2,
      trigger: 'Manhã',
    );
    await repository.saveBehaviorUrge(
      behaviorId: behaviorId,
      occurredAt: monday,
      intensity: 3,
      trigger: 'Cansaço',
      acted: false,
    );

    final backup = await repository.exportBackup();
    expect(backup['version'], 11);
    final data = backup['data'] as Map<String, Object?>;
    for (final table in const [
      'goal_milestones',
      'behaviors',
      'behavior_urges',
      'behavior_occurrences',
    ]) {
      expect(data[table] as List, isNotEmpty, reason: table);
    }

    final restoredDb = AppDatabase.forTesting(NativeDatabase.memory());
    final restored = OrvaRepository(restoredDb);
    try {
      await restored.importBackup(
        jsonDecode(jsonEncode(backup)) as Map<String, dynamic>,
      );
      final habit = (await restored.getHabits()).single;
      expect(habit['habit_kind'], 'reduction');
      expect(habit['weekly_target'], 4);
      expect(habit['is_paused'], 1);
      expect((await restored.getBehaviors()).single['name'], 'Café em excesso');
      expect(
        await restored.getGoalMilestones(goal['id'] as String),
        hasLength(1),
      );

      final decoded = jsonDecode(jsonEncode(backup)) as Map<String, dynamic>;
      final legacyData = Map<String, dynamic>.from(
        decoded['data'] as Map<String, dynamic>,
      );
      for (final table in const [
        'goal_milestones',
        'behaviors',
        'behavior_urges',
        'behavior_occurrences',
      ]) {
        legacyData.remove(table);
      }
      for (final row in legacyData['habits'] as List) {
        final map = row as Map<String, dynamic>;
        map.remove('habit_kind');
        map.remove('weekly_target');
        map.remove('start_date');
        map.remove('is_paused');
      }
      for (final row in legacyData['goals'] as List) {
        final map = row as Map<String, dynamic>;
        map.remove('link_source');
        map.remove('link_source_id');
        map.remove('link_target');
        map.remove('priority');
      }
      await restored.importBackup(<String, dynamic>{
        'format': 'orva_backup',
        'version': 10,
        'exportedAt': decoded['exportedAt'],
        'data': legacyData,
      });
      final legacyHabit = (await restored.getHabits()).single;
      expect(legacyHabit['habit_kind'], 'positive');
      expect(legacyHabit['weekly_target'], isNull);
      expect(legacyHabit['is_paused'], 0);
      final legacyGoal = (await restored.getGoals()).single;
      expect(legacyGoal['priority'], 'normal');
      expect(legacyGoal['link_source'], isNull);
      expect(await restored.getBehaviors(includeArchived: true), isEmpty);
    } finally {
      await restoredDb.close();
    }
  });

  test('mission templates create missions with the existing engine', () async {
    await repository.saveHabit(name: 'Leitura', unit: 'min', targetValue: 15);
    final habitId = (await repository.getHabits()).single['id'] as String;
    final today = DateTime(2026, 1, 5);
    for (final template in missionTemplates) {
      expect(
        const {'daily', 'weekly'},
        contains(template.cadence),
        reason: template.id,
      );
      expect(
        const {'manual', 'integrated'},
        contains(template.mode),
        reason: template.id,
      );
      await repository.saveMission(
        title: template.title,
        description: template.description,
        cadence: template.cadence,
        mode: template.mode,
        criteriaType: template.criteriaType,
        sourceType: template.sourceType,
        sourceId: template.requiresHabit ? habitId : null,
        threshold: template.threshold,
        startDate: repository.dateKey(today),
        endDate: repository.dateKey(
          DateTime(
            today.year,
            today.month,
            today.day + template.defaultDays - 1,
          ),
        ),
        today: today,
      );
    }
    final board = await repository.loadMissionBoard(today: today);
    expect(board, hasLength(missionTemplates.length));
    expect(board.every((item) => item.rewardXp > 0), isTrue);
  });
}
