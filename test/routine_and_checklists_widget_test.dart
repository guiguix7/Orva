import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/features/checklists/checklists_page.dart';
import 'package:orva/features/routine/weekly_routine_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late OrvaRepository repository;

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    Intl.defaultLocale = 'pt_BR';
  });

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = OrvaRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  Widget app(Widget home) => ProviderScope(
    overrides: [databaseProvider.overrideWithValue(database)],
    child: MaterialApp(theme: buildOrvaLightTheme(), home: home),
  );

  testWidgets('Checklists tab reloads when the refresh signal changes', (
    tester,
  ) async {
    await tester.pumpWidget(app(const ChecklistsPage()));
    await tester.pumpAndSettle();
    expect(find.text('Checklist novo'), findsNothing);

    await repository.saveChecklist(
      title: 'Checklist novo',
      recurrence: 'daily',
    );

    await tester.pumpWidget(app(const ChecklistsPage(refreshSignal: 1)));
    await tester.pumpAndSettle();
    expect(find.text('Checklist novo'), findsOneWidget);
  });

  testWidgets('weekly routine lists recurring weekday blocks', (tester) async {
    await repository.saveRoutineBlock(
      title: 'Academia',
      category: 'Saúde',
      startMinute: 7 * 60,
      endMinute: 8 * 60,
      blockKind: 'weekday',
      weekday: 1,
    );

    await tester.pumpWidget(app(const WeeklyRoutinePage()));
    await tester.pumpAndSettle();

    expect(find.text('Rotina semanal'), findsOneWidget);
    expect(find.text('Segunda-feira'), findsOneWidget);
    expect(find.text('Academia'), findsOneWidget);
    expect(find.textContaining('toda semana'), findsWidgets);
  });

  test(
    'sample weekly routine is seeded once and preserves user data',
    () async {
      await repository.createSampleWeeklyRoutine();
      final blocks = await repository.getRoutineBlocks();
      expect(blocks, isNotEmpty);
      expect(blocks.every((block) => block['block_kind'] == 'weekday'), isTrue);
      expect(blocks.where((block) => block['weekday'] == 3), isNotEmpty);

      await expectLater(
        repository.createSampleWeeklyRoutine(),
        throwsStateError,
      );
      expect((await repository.getRoutineBlocks()).length, blocks.length);
    },
  );

  testWidgets('weekly routine can create the example from the empty state', (
    tester,
  ) async {
    await tester.pumpWidget(app(const WeeklyRoutinePage()));
    await tester.pumpAndSettle();
    expect(find.text('Criar rotina de exemplo'), findsOneWidget);

    await tester.tap(find.text('Criar rotina de exemplo'));
    await tester.pumpAndSettle();

    expect(find.text('Caminhada e alongamento'), findsWidgets);
    expect(find.text('Criar rotina de exemplo'), findsNothing);
  });
}
