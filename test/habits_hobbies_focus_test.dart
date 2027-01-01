import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/habits_repository.dart';
import 'package:orva/core/database/missions_repository.dart';
import 'package:orva/core/database/obligations_repository.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/features/obligations/obligations_page.dart';
import 'package:orva/core/domain/focus_timer.dart';
import 'package:orva/core/domain/hobby_schedule.dart';
import 'package:orva/core/domain/missions.dart';
import 'package:orva/features/executions/executions_page.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  group('hobby schedule domain', () {
    test('finds the first free gap and skips busy ranges', () {
      final start = findHobbySlot(
        busy: const [
          MinuteRange(8 * 60, 9 * 60),
          MinuteRange(9 * 60 + 30, 10 * 60),
        ],
        durationMinutes: 30,
      );
      expect(start, 9 * 60);
    });

    test('merges overlapping busy ranges and returns null when full', () {
      expect(
        findHobbySlot(
          busy: const [
            MinuteRange(8 * 60, 12 * 60),
            MinuteRange(12 * 60, 22 * 60),
          ],
          durationMinutes: 30,
        ),
        isNull,
      );
      expect(
        findDailyHobbySlot(
          busyEveryDay: const [MinuteRange(8 * 60, 22 * 60)],
          durationMinutes: 30,
        ),
        0,
      );
    });
  });

  group('hobby daily routine', () {
    late AppDatabase database;
    late OrvaRepository repository;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = OrvaRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    test('automatic schedule fits every day around existing blocks', () async {
      await repository.saveRoutineBlockOnDays(
        title: 'Trabalho',
        category: 'Trabalho',
        startMinute: 8 * 60,
        endMinute: 12 * 60,
        weekdays: const [1, 2, 3, 4, 5, 6, 7],
      );
      final hobbyId = await repository.saveHobby(
        name: 'Violão',
        dailyMinutes: 30,
        autoSchedule: true,
      );
      expect(hobbyId, isNotNull);
      final blocks = await repository.getHobbyRoutineBlocks(hobbyId!);
      expect(blocks, hasLength(7));
      for (final block in blocks) {
        expect(block['start_minute'], 12 * 60);
        expect(block['end_minute'], 12 * 60 + 30);
        expect(block['hobby_id'], hobbyId);
        expect(block['block_kind'], 'weekday');
      }
      expect(blocks.map((block) => block['weekday']).toSet(), {
        1,
        2,
        3,
        4,
        5,
        6,
        7,
      });

      // The weekly summary exposes the scheduled slot for the UI.
      final summary = await repository.getWeeklyHobbyMinutes();
      final row = summary.single;
      expect(row['daily_minutes'], 30);
      expect(row['schedule_start_minute'], 12 * 60);
      expect(row['schedule_days'], 7);
    });

    test(
      'automatic schedule avoids date-specific blocks and daily obligations',
      () async {
        final now = DateTime.now();
        await repository.saveRoutineBlockOnDays(
          title: 'Trabalho',
          category: 'Trabalho',
          startMinute: 8 * 60,
          endMinute: 12 * 60,
          weekdays: const [1, 2, 3, 4, 5, 6, 7],
        );
        await repository.saveRoutineBlock(
          title: 'Compromisso pontual',
          category: 'Pessoal',
          startMinute: 12 * 60,
          endMinute: 13 * 60,
          blockKind: 'date',
          specificDate: repository.dateKey(now),
        );
        // A past date-specific block on the same weekday must not shift the
        // automatic slot: it no longer occupies future time.
        final past = now.subtract(const Duration(days: 7));
        await repository.saveRoutineBlock(
          title: 'Compromisso antigo',
          category: 'Pessoal',
          startMinute: 14 * 60,
          endMinute: 15 * 60,
          blockKind: 'date',
          specificDate: repository.dateKey(past),
        );
        await repository.saveObligationRule(
          name: 'Almoço',
          startMinute: 13 * 60,
          endMinute: 14 * 60,
          recurrence: 'daily',
          startDate: now,
        );
        final hobbyId = await repository.saveHobby(
          name: 'Leitura',
          dailyMinutes: 30,
          autoSchedule: true,
        );
        final blocks = await repository.getHobbyRoutineBlocks(hobbyId!);
        expect(blocks, hasLength(7));
        expect(blocks.every((row) => row['start_minute'] == 14 * 60), isTrue);
        expect(
          blocks.every((row) => row['end_minute'] == 14 * 60 + 30),
          isTrue,
        );
      },
    );

    test('automatic schedule reserves future date-specific blocks', () async {
      final now = DateTime.now();
      final future = now.add(const Duration(days: 1));
      await repository.saveRoutineBlock(
        title: 'Compromisso futuro',
        category: 'Pessoal',
        startMinute: 8 * 60,
        endMinute: 8 * 60 + 30,
        blockKind: 'date',
        specificDate: repository.dateKey(future),
      );
      final hobbyId = await repository.saveHobby(
        name: 'Leitura',
        dailyMinutes: 30,
        autoSchedule: true,
      );
      final blocks = await repository.getHobbyRoutineBlocks(hobbyId!);
      expect(blocks, hasLength(7));
      expect(blocks.every((row) => row['start_minute'] == 8 * 60 + 30), isTrue);
      expect(blocks.every((row) => row['end_minute'] == 9 * 60), isTrue);
    });

    test(
      'automatic schedule avoids weekly obligations on their weekdays',
      () async {
        final now = DateTime.now();
        await repository.saveObligationRule(
          name: 'Plantão de segunda',
          startMinute: 8 * 60,
          endMinute: 10 * 60,
          recurrence: 'weekly',
          weekdays: const [1],
          startDate: now,
        );
        final hobbyId = await repository.saveHobby(
          name: 'Pintura',
          dailyMinutes: 30,
          autoSchedule: true,
        );
        final blocks = await repository.getHobbyRoutineBlocks(hobbyId!);
        expect(blocks, hasLength(7));
        expect(blocks.every((row) => row['start_minute'] == 10 * 60), isTrue);
      },
    );

    test(
      'overnight obligations and date-specific blocks split at midnight',
      () async {
        final now = DateTime.now();
        await repository.saveRoutineBlock(
          title: 'Compromisso da manhã',
          category: 'Pessoal',
          startMinute: 8 * 60,
          endMinute: 12 * 60,
          blockKind: 'date',
          specificDate: repository.dateKey(now),
        );
        await repository.saveObligationRule(
          name: 'Turno noturno',
          startMinute: 12 * 60,
          endMinute: 60,
          recurrence: 'daily',
          startDate: now,
        );
        final hobbyId = await repository.saveHobby(
          name: 'Música',
          dailyMinutes: 30,
          autoSchedule: true,
        );
        final blocks = await repository.getHobbyRoutineBlocks(hobbyId!);
        expect(blocks, hasLength(7));
        expect(blocks.every((row) => row['start_minute'] == 60), isTrue);
        expect(blocks.every((row) => row['end_minute'] == 90), isTrue);
      },
    );

    test('fixed time updates existing blocks and keeps seven rows', () async {
      final hobbyId = await repository.saveHobby(
        name: 'Desenho',
        dailyMinutes: 45,
        preferredStartMinute: 19 * 60,
      );
      var blocks = await repository.getHobbyRoutineBlocks(hobbyId!);
      expect(blocks, hasLength(7));
      expect(blocks.first['start_minute'], 19 * 60);
      expect(blocks.first['end_minute'], 19 * 60 + 45);

      await repository.saveHobby(
        id: hobbyId,
        name: 'Desenho',
        dailyMinutes: 60,
        preferredStartMinute: 20 * 60,
      );
      blocks = await repository.getHobbyRoutineBlocks(hobbyId);
      expect(blocks, hasLength(7));
      expect(blocks.every((row) => row['start_minute'] == 20 * 60), isTrue);
      expect(blocks.every((row) => row['end_minute'] == 21 * 60), isTrue);

      await repository.clearHobbySchedule(hobbyId);
      expect(await repository.getHobbyRoutineBlocks(hobbyId), isEmpty);
    });

    test(
      'validation rejects invalid daily time and archive removes blocks',
      () async {
        await expectLater(
          repository.saveHobby(name: 'Xadrez', dailyMinutes: 0),
          throwsArgumentError,
        );
        final hobbyId = await repository.saveHobby(
          name: 'Xadrez',
          dailyMinutes: 30,
          preferredStartMinute: 18 * 60,
        );
        await repository.archiveHobby(hobbyId!);
        expect(await repository.getHobbyRoutineBlocks(hobbyId), isEmpty);
        expect(
          (await repository.getHobbies()).where((h) => h['id'] == hobbyId),
          isEmpty,
        );

        final otherId = await repository.saveHobby(
          name: 'Cozinhar',
          dailyMinutes: 30,
          preferredStartMinute: 18 * 60,
        );
        await repository.deleteHobby(otherId!);
        expect(await repository.getHobbyRoutineBlocks(otherId), isEmpty);
      },
    );
  });

  group('habits done toggle', () {
    late AppDatabase database;
    late OrvaRepository repository;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = OrvaRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    test('setHabitDone logs the target and undo removes the log', () async {
      await repository.saveHabit(
        name: 'Leitura',
        unit: 'páginas',
        targetValue: 20,
      );
      final habit = (await repository.getHabits()).single;
      final habitId = habit['id'] as String;
      final day = DateTime(2027, 1, 1);

      await repository.setHabitDone(
        habitId: habitId,
        date: day,
        targetValue: 20,
        done: true,
      );
      var logs = await repository.getHabitLogs(habitId, from: day, to: day);
      expect(logs.single['quantity'], 20);

      await repository.setHabitDone(
        habitId: habitId,
        date: day,
        targetValue: 20,
        done: false,
      );
      logs = await repository.getHabitLogs(habitId, from: day, to: day);
      expect(logs, isEmpty);
    });

    test('habit without target marks one unit and archives/restores', () async {
      await repository.saveHabit(
        name: 'Meditar',
        unit: 'vezes',
        activeDays: const [1, 3, 5],
      );
      final habit = (await repository.getHabits()).single;
      final habitId = habit['id'] as String;
      final day = DateTime(2027, 1, 4); // Monday
      await repository.setHabitDone(
        habitId: habitId,
        date: day,
        targetValue: null,
        done: true,
      );
      final logs = await repository.getHabitLogs(habitId, from: day, to: day);
      expect(logs.single['quantity'], 1);

      await repository.setHabitActive(habitId, false);
      expect(await repository.getHabits(), isEmpty);
      expect(
        (await repository.getHabits(includeInactive: true)).single['id'],
        habitId,
      );
      await repository.setHabitActive(habitId, true);
      expect((await repository.getHabits()).single['id'], habitId);
    });
  });

  group('mission fixed rewards', () {
    late AppDatabase database;
    late OrvaRepository repository;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = OrvaRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    test(
      'editing cadence updates open occurrence reward and keeps history',
      () async {
        final day = DateTime(2027, 1, 4);
        await repository.saveMission(
          title: 'Meta diária',
          cadence: MissionCadence.daily,
          mode: 'manual',
          today: day,
        );
        var board = await repository.loadMissionBoard(today: day);
        expect(board.single.rewardXp, 10);
        final missionId = board.single.missionId;
        await repository.saveMission(
          id: missionId,
          title: 'Meta diária',
          cadence: MissionCadence.weekly,
          mode: 'manual',
          today: day,
        );
        board = await repository.loadMissionBoard(today: day);
        expect(board.single.rewardXp, 25);
        final occurrences = await repository.getMissionOccurrences(missionId);
        expect(occurrences.single['reward_xp_snapshot'], 25);
      },
    );
  });

  group('focus timer domain', () {
    test('formats seconds and elapsed minutes', () {
      expect(FocusTimer.format(0), '00:00');
      expect(FocusTimer.format(59), '00:59');
      expect(FocusTimer.format(60), '01:00');
      expect(FocusTimer.format(3600), '01:00:00');
      expect(FocusTimer.elapsedMinutes(0), 0);
      expect(FocusTimer.elapsedMinutes(1), 1);
      expect(FocusTimer.elapsedMinutes(61), 2);
    });

    test('pomodoro cycles reach a long break every configured block', () {
      expect(
        FocusTimer.nextPhase(
          current: PomodoroPhase.work,
          completedWorkSessions: 1,
        ),
        PomodoroPhase.shortBreak,
      );
      expect(
        FocusTimer.nextPhase(
          current: PomodoroPhase.work,
          completedWorkSessions: 4,
        ),
        PomodoroPhase.longBreak,
      );
      expect(
        FocusTimer.nextPhase(
          current: PomodoroPhase.longBreak,
          completedWorkSessions: 4,
        ),
        PomodoroPhase.work,
      );
      expect(
        FocusTimer.nextPhase(
          current: PomodoroPhase.work,
          completedWorkSessions: 4,
          cyclesBeforeLongBreak: 3,
        ),
        PomodoroPhase.shortBreak,
      );
    });
  });

  group('obligations page', () {
    testWidgets('edits a legacy custom rule as weekly without crashing', (
      tester,
    ) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = OrvaRepository(database);
      final day = DateTime(2027, 1, 4);
      await repository.saveObligationRule(
        name: 'Regra antiga',
        startMinute: 9 * 60,
        endMinute: 10 * 60,
        recurrence: 'custom',
        weekdays: const [1],
        startDate: day,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(database)],
          child: MaterialApp(home: ObligationsPage(initialDate: day)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Regras'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar regra'));
      await tester.pumpAndSettle();
      expect(find.text('Dias da semana'), findsOneWidget);
      await tester.tap(find.text('Salvar regra'));
      await tester.pumpAndSettle();
      final saved = (await repository.getObligationRules(includeInactive: true))
          .single;
      expect(saved['recurrence'], 'weekly');
    });
  });

  group('executions page', () {
    late AppDatabase database;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await database.close();
    });

    testWidgets('shows stopwatch, pomodoro and focus modes', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(database)],
          child: const MaterialApp(home: ExecutionsPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cronômetro'), findsOneWidget);
      expect(find.text('Pomodoro'), findsOneWidget);
      expect(find.text('Foco'), findsOneWidget);
      expect(find.text('00:00'), findsOneWidget);

      await tester.tap(find.text('Pomodoro'));
      await tester.pumpAndSettle();
      expect(find.text('Sessão Pomodoro'), findsOneWidget);
      expect(find.text('Iniciar'), findsOneWidget);

      await tester.tap(find.text('Foco').first);
      await tester.pumpAndSettle();
      expect(find.text('Entrar em modo foco'), findsOneWidget);
    });
  });
}
