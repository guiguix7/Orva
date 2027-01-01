import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/executions_repository.dart';
import 'package:orva/core/database/habits_repository.dart';
import 'package:orva/core/database/missions_repository.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/database/study_repository.dart';
import 'package:orva/core/database/weekly_review_repository.dart';
import 'package:orva/core/domain/weekly_review.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/features/review/weekly_review_page.dart';

void main() {
  group('weekly review domain', () {
    test('week boundaries use Monday-first local dates', () {
      expect(weeklyDateKey(weekStartFor(DateTime(2027, 1, 6))), '2027-01-04');
      expect(weeklyDateKey(weekEndFor(DateTime(2027, 1, 6))), '2027-01-10');
      // Sunday still belongs to the week that started on the previous Monday.
      expect(weeklyDateKey(weekStartFor(DateTime(2027, 1, 10))), '2027-01-04');
      expect(weeklyDateKey(weekStartFor(DateTime(2027, 1, 4))), '2027-01-04');
      // Year boundary week.
      expect(weeklyDateKey(weekStartFor(DateTime(2027, 1, 1))), '2026-12-28');
      expect(weeklyDateKey(weekEndFor(DateTime(2027, 1, 1))), '2027-01-03');
    });

    test('overlap excess counts only duplicated minutes', () {
      expect(overlapExcessMinutes([(480, 600)]), 0);
      expect(overlapExcessMinutes([(480, 600), (600, 720)]), 0);
      expect(overlapExcessMinutes([(480, 600), (540, 660)]), 60);
      expect(overlapExcessMinutes([(480, 700), (500, 600), (650, 720)]), 150);
      expect(overlapExcessMinutes([(600, 600)]), 0);
    });

    test('report builds evidence-based suggestions without inventing data', () {
      const current = WeekFacts(
        weekStart: '2027-01-04',
        weekEnd: '2027-01-10',
        plannedMinutes: 600,
        executedMinutes: 120,
        habitEligibleDays: 6,
        habitCompletedDays: 3,
        studySessions: 0,
        studyMinutes: 0,
        missionCompleted: 0,
        missionDue: 0,
        missionDueCompleted: 0,
        checklistCompleted: 0,
        checklistTotal: 0,
        activeDays: 2,
        goalsCompleted: 0,
        executedByCategory: {},
        routineOverlapMinutes: 45,
      );
      const previous = WeekFacts(
        weekStart: '2026-12-28',
        weekEnd: '2027-01-03',
        plannedMinutes: 0,
        executedMinutes: 0,
        habitEligibleDays: 0,
        habitCompletedDays: 0,
        studySessions: 0,
        studyMinutes: 0,
        missionCompleted: 0,
        missionDue: 0,
        missionDueCompleted: 0,
        checklistCompleted: 0,
        checklistTotal: 0,
        activeDays: 0,
        goalsCompleted: 0,
        executedByCategory: {},
        routineOverlapMinutes: 0,
      );
      final report = buildWeeklyReviewReport(
        current: current,
        previous: previous,
        isCurrentWeek: false,
        habitTrends: const [
          HabitTrend(
            habitId: 'h1',
            name: 'Leitura',
            consistencies: [0.8, 0.5, 0.2],
            eligibleDays: [5, 4, 5],
          ),
          HabitTrend(
            habitId: 'h2',
            name: 'Água',
            consistencies: [0, 0, 0],
            eligibleDays: [3, 3, 3],
          ),
          HabitTrend(
            habitId: 'h3',
            name: 'Sem oportunidade',
            consistencies: [null, 0.5, null],
            eligibleDays: [0, 2, 0],
          ),
        ],
      );
      expect(report.hasEvidence, isTrue);
      expect(report.hasPrevious, isFalse);
      expect(report.current.executionCoverage, 0.2);
      expect(report.current.habitConsistency, 0.5);
      final ids = report.suggestions.map((s) => s.id).toList();
      expect(ids, contains('execution_gap'));
      expect(ids, contains('routine_overlap'));
      expect(ids, contains('habit_decline_h1'));
      expect(ids, contains('habit_unmet_h2'));
      expect(ids, isNot(contains('habit_decline_h3')));
      expect(ids, isNot(contains('habit_unmet_h3')));
      final gap = report.suggestions.firstWhere((s) => s.id == 'execution_gap');
      expect(gap.evidence, contains('20%'));
    });

    test('formatting helpers are readable and never divide by zero', () {
      expect(formatReviewDuration(0), '0min');
      expect(formatReviewDuration(45), '45min');
      expect(formatReviewDuration(120), '2h');
      expect(formatReviewDuration(135), '2h 15min');
      expect(formatReviewPercent(0.78), '78%');
    });
  });

  group('weekly review repository', () {
    late AppDatabase database;
    late OrvaRepository repository;
    final monday = DateTime(2027, 1, 4);
    final wednesday = DateTime(2027, 1, 6, 12);

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = OrvaRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    Future<WeeklyReviewReport> seedAndLoad() async {
      await repository.saveRoutineBlock(
        title: 'Trabalho',
        category: 'Trabalho',
        startMinute: 8 * 60,
        endMinute: 10 * 60,
        blockKind: 'weekday',
        weekday: 1,
      );
      await repository.saveExecution(
        title: 'Corrida',
        category: 'Saúde',
        startedAt: DateTime(2027, 1, 4, 8),
        durationMinutes: 30,
        referenceDate: DateTime(2027, 1, 4),
      );
      await repository.saveHabit(
        name: 'Leitura',
        unit: 'páginas',
        targetValue: 1,
      );
      final habitId = (await repository.getHabits()).single['id'] as String;
      await repository.execute('UPDATE habits SET created_at=? WHERE id=?', [
        '2027-01-04T08:00:00.000',
        habitId,
      ]);
      await repository.logHabit(
        habitId: habitId,
        date: DateTime(2027, 1, 4),
        quantity: 1,
      );
      await repository.logHabit(
        habitId: habitId,
        date: DateTime(2027, 1, 5),
        quantity: 1,
      );
      await repository.saveStudySubject(name: 'Inglês');
      final subject = (await repository.getStudySubjects()).first;
      await repository.saveStudySession(
        subjectId: subject['id'] as String,
        sessionDate: DateTime(2027, 1, 5),
        durationMinutes: 45,
      );
      await repository.saveMission(
        title: 'Missão diária',
        cadence: 'daily',
        mode: 'manual',
        today: monday,
      );
      final board = await repository.loadMissionBoard(today: monday);
      await repository.completeMissionManually(
        board.single.occurrenceId!,
        today: monday,
      );
      await repository.saveChecklist(
        title: 'Rotina',
        recurrence: 'once',
        scheduledDate: '2027-01-04',
      );
      final checklist = (await repository.getChecklists()).single;
      await repository.addChecklistItem(
        checklistId: checklist['id'] as String,
        title: 'Item único',
      );
      final items = await repository.getTodayOccurrenceItems(monday);
      await repository.setOccurrenceItemCompleted(
        items.single['id'] as String,
        true,
      );
      await repository.saveGoal(title: 'Meta semanal');
      final goal = (await repository.getGoals()).single;
      await repository.setGoalStatus(goal['id'] as String, 'completed');
      await repository.execute('UPDATE goals SET updated_at=? WHERE id=?', [
        '2027-01-05T10:00:00.000',
        goal['id'],
      ]);
      return repository.loadWeeklyReviewReport(
        weekStart: monday,
        now: wednesday,
      );
    }

    test('report derives metrics from existing records with cutoff', () async {
      final report = await seedAndLoad();
      expect(report.isCurrentWeek, isTrue);
      expect(report.weekStart, '2027-01-04');
      expect(report.weekEnd, '2027-01-10');
      final facts = report.current;
      expect(facts.plannedMinutes, 120);
      expect(facts.executedMinutes, 75);
      expect(facts.studySessions, 1);
      expect(facts.studyMinutes, 45);
      // Habits are eligible Monday through the Wednesday cutoff (3 days).
      expect(facts.habitEligibleDays, 3);
      expect(facts.habitCompletedDays, 2);
      expect(facts.missionCompleted, 1);
      expect(facts.missionDue, 1);
      expect(facts.missionDueCompleted, 1);
      expect(facts.checklistTotal, 1);
      expect(facts.checklistCompleted, 1);
      expect(facts.activeDays, 2);
      expect(facts.goalsCompleted, 1);
      expect(facts.executedByCategory['Saúde'], 30);
      expect(facts.executedByCategory['Estudos'], 45);
      // The recurring Monday block is planned time in the previous week too,
      // but no execution was recorded there yet.
      expect(report.hasPrevious, isTrue);
      expect(report.previous!.plannedMinutes, 120);
      expect(report.previous!.executedMinutes, 0);

      // A previous-week record enables comparisons without changing the window.
      await repository.saveExecution(
        title: 'Caminhada',
        category: 'Saúde',
        startedAt: DateTime(2027, 1, 1, 9),
        durationMinutes: 20,
        referenceDate: DateTime(2027, 1, 1),
      );
      final compared = await repository.loadWeeklyReviewReport(
        weekStart: monday,
        now: wednesday,
      );
      expect(compared.hasPrevious, isTrue);
      expect(compared.previous!.executedMinutes, 20);
      expect(compared.previous!.weekStart, '2026-12-28');
      expect(compared.current.executedMinutes, 75);
    });

    test('reflection is optional, trimmed, updated and removable', () async {
      expect(await repository.getWeeklyReviewReflection(monday), isNull);
      await repository.saveWeeklyReviewReflection(
        weekStart: monday,
        wentWell: '  Corri duas vezes  ',
        blocker: '',
        toImprove: 'Dormir mais cedo',
      );
      var saved = await repository.getWeeklyReviewReflection(
        DateTime(2027, 1, 8),
      );
      expect(saved!['went_well'], 'Corri duas vezes');
      expect(saved['week_start'], '2027-01-04');
      await repository.saveWeeklyReviewReflection(
        weekStart: monday,
        wentWell: 'Corri três vezes',
        blocker: 'Reuniões à noite',
        toImprove: '',
      );
      saved = await repository.getWeeklyReviewReflection(monday);
      expect(saved!['went_well'], 'Corri três vezes');
      expect(saved['blocker'], 'Reuniões à noite');
      await repository.deleteWeeklyReviewReflection(monday);
      expect(await repository.getWeeklyReviewReflection(monday), isNull);
    });

    test(
      'dismissed suggestions persist per week without touching data',
      () async {
        expect(await repository.getDismissedWeeklySuggestions(monday), isEmpty);
        await repository.dismissWeeklySuggestion(monday, 'execution_gap');
        await repository.dismissWeeklySuggestion(monday, 'routine_overlap');
        expect(await repository.getDismissedWeeklySuggestions(monday), {
          'execution_gap',
          'routine_overlap',
        });
        final previousWeek = DateTime(2026, 12, 28);
        expect(
          await repository.getDismissedWeeklySuggestions(previousWeek),
          isEmpty,
        );
        expect(await repository.getWeeklyReviewReflection(monday), isNull);
      },
    );

    test('backup v10 round-trips reflections and v9 upgrades empty', () async {
      await repository.saveWeeklyReviewReflection(
        weekStart: monday,
        wentWell: 'Semana boa',
        blocker: 'Pouco sono',
        toImprove: 'Planejar melhor',
      );
      final backup = await repository.exportBackup();
      expect(backup['version'], 11);
      final data = backup['data'] as Map<String, Object?>;
      expect(data['weekly_reviews'] as List, hasLength(1));

      final restoredDb = AppDatabase.forTesting(NativeDatabase.memory());
      final restored = OrvaRepository(restoredDb);
      try {
        await restored.importBackup(
          jsonDecode(jsonEncode(backup)) as Map<String, dynamic>,
        );
        final reflection = await restored.getWeeklyReviewReflection(monday);
        expect(reflection!['went_well'], 'Semana boa');

        final decoded = jsonDecode(jsonEncode(backup)) as Map<String, dynamic>;
        final legacyData =
            Map<String, dynamic>.from(decoded['data'] as Map<String, dynamic>)
              ..remove('weekly_reviews')
              ..remove('goal_milestones')
              ..remove('behaviors')
              ..remove('behavior_urges')
              ..remove('behavior_occurrences');
        await restored.importBackup(<String, dynamic>{
          'format': 'orva_backup',
          'version': 9,
          'exportedAt': decoded['exportedAt'],
          'data': legacyData,
        });
        expect(await restored.getWeeklyReviewReflection(monday), isNull);
      } finally {
        await restoredDb.close();
      }
    });

    test('schema v9 database upgrades and keeps existing rows', () async {
      final directory = await Directory.systemTemp.createTemp('orva_review');
      final file = File('${directory.path}/orva.sqlite');
      try {
        final first = AppDatabase.forTesting(NativeDatabase(file));
        final firstRepository = OrvaRepository(first);
        await firstRepository.saveNote(
          title: 'Nota antiga',
          content: 'Preservada',
        );
        await first.customStatement('DROP TABLE weekly_reviews');
        await first.customStatement('PRAGMA user_version = 9');
        await first.close();

        final second = AppDatabase.forTesting(NativeDatabase(file));
        final secondRepository = OrvaRepository(second);
        try {
          expect(
            (await secondRepository.getNotes()).single['title'],
            'Nota antiga',
          );
          await secondRepository.saveWeeklyReviewReflection(
            weekStart: monday,
            wentWell: 'Funcionou',
            blocker: '',
            toImprove: '',
          );
          expect(
            (await secondRepository.getWeeklyReviewReflection(
              monday,
            ))!['went_well'],
            'Funcionou',
          );
        } finally {
          await second.close();
        }
      } finally {
        await directory.delete(recursive: true);
      }
    });
  });

  testWidgets('weekly review page shows empty state and saves reflection', (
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
          home: const WeeklyReviewPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Ainda não há registros reais nesta semana'),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'O que funcionou bem nesta semana?'),
      'Estudei todos os dias',
    );
    await tester.tap(find.text('Salvar revisão'));
    await tester.pumpAndSettle();
    expect(find.text('Revisão salva.'), findsOneWidget);
    final repo = OrvaRepository(database);
    final saved = await repo.getWeeklyReviewReflection(
      weekStartFor(DateTime.now()),
    );
    expect(saved!['went_well'], 'Estudei todos os dias');
  });
}
