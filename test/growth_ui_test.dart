import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/behaviors_repository.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/database/shopping_repository.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/features/behaviors/behaviors_page.dart';
import 'package:orva/features/goals/goals_page.dart';
import 'package:orva/features/habits/habits_page.dart';
import 'package:orva/features/shopping/shopping_page.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  Future<AppDatabase> pumpPage(WidgetTester tester, Widget page) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(theme: buildOrvaLightTheme(), home: page),
      ),
    );
    await tester.pumpAndSettle();
    return database;
  }

  testWidgets('goal editor quick save does not use disposed controllers', (
    tester,
  ) async {
    final database = await pumpPage(tester, const GoalsPage());
    await tester.tap(find.text('Nova meta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Meta QA');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final save = find.text('Salvar meta');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final goals = await OrvaRepository(database).getGoals();
    expect(goals.single['title'], 'Meta QA');
  });

  testWidgets('shopping item dialog closes without disposed controllers', (
    tester,
  ) async {
    final database = await pumpPage(tester, const ShoppingPage());
    await tester.tap(find.byTooltip('Adicionar item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Café');
    await tester.enterText(find.byType(TextField).at(1), '2');
    await tester.tap(find.widgetWithText(FilledButton, 'Adicionar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final items = await OrvaRepository(database).getShoppingItems();
    expect(items.single['title'], 'Café');
  });

  testWidgets('habit and behavior dialogs render without overflow', (
    tester,
  ) async {
    final database = await pumpPage(tester, const HabitsPage());
    await tester.tap(find.text('Novo hábito'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          theme: buildOrvaLightTheme(),
          home: const BehaviorsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Novo comportamento'));
    await tester.pumpAndSettle();
    expect(find.text('Frequência por semana'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, 'Celular');
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final repo = OrvaRepository(database);
    final behavior = (await repo.getBehaviors()).single;
    await tester.tap(find.text('Ocorrência'));
    await tester.pumpAndSettle();
    expect(find.text('Quantidade (opcional)'), findsOneWidget);
    expect(find.text('Minutos (opcional)'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final occurrences = await repo.getBehaviorOccurrences(
      behavior['id'] as String,
    );
    expect(occurrences, hasLength(1));
  });
}
