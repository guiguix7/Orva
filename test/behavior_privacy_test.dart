import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/behaviors_repository.dart';
import 'package:orva/core/database/gamification_repository.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/domain/comparison_scoring.dart';
import 'package:orva/core/domain/home_overview.dart';
import 'package:orva/core/domain/widget_snapshot.dart';
import 'package:orva/core/logging/orva_diagnostics.dart';
import 'package:orva/core/platform/reminder_service.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/features/behaviors/behaviors_page.dart';

const _sentinel = 'SEGREDO_COMPORTAMENTO_PRIVADO';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  Future<void> seedBehavior(OrvaRepository repository) async {
    final id = await repository.saveBehavior(
      name: '$_sentinel nome',
      description: '$_sentinel descrição',
      behaviorType: 'reduce',
      baselineFrequency: 5,
      targetFrequency: 2,
      motivation: '$_sentinel motivo',
      replacementStrategy: '$_sentinel estratégia',
    );
    await repository.saveBehaviorUrge(
      behaviorId: id,
      occurredAt: DateTime(2026, 1, 5, 21),
      intensity: 4,
      trigger: '$_sentinel gatilho',
      emotion: '$_sentinel emoção',
      note: '$_sentinel nota da vontade',
    );
    await repository.saveBehaviorOccurrence(
      behaviorId: id,
      occurredAt: DateTime(2026, 1, 5, 22),
      context: '$_sentinel contexto',
      trigger: '$_sentinel gatilho',
      note: '$_sentinel nota da ocorrência',
    );
  }

  Future<String> snapshotJson(OrvaRepository repository, DateTime now) async {
    final goals = await repository.getGoals(status: 'active');
    final report = buildHabitReport(
      habits: const [],
      logsByHabit: const {},
      windowStart: DateTime(2026, 1, 1),
      today: DateTime(2026, 1, 5),
    );
    final snapshot = buildWidgetSnapshot(
      now: now,
      locked: false,
      overview: HomeOverview.build(entries: const [], now: now),
      checklist: ChecklistDigest.empty,
      checklistItems: const [],
      goals: goals,
      study: const StudyDigest(
        minutes: 0,
        sessions: 0,
        reviews: 0,
        studyDays: 0,
      ),
      habits: report,
      comparison: summarizeComparison(const []),
      betoName: 'Beto',
      alfredoName: 'Alfredo',
    );
    return jsonEncode(snapshot.toJson());
  }

  test('behavior records never change the widget snapshot', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final repository = OrvaRepository(db);
    addTearDown(db.close);
    final now = DateTime(2026, 1, 5, 9, 30);
    final before = await snapshotJson(repository, now);

    await seedBehavior(repository);
    final after = await snapshotJson(repository, now);

    expect(after, before);
    expect(after.toLowerCase(), isNot(contains('segredo_comportamento')));
    expect(after.toLowerCase(), isNot(contains('behavior')));

    final locked = buildWidgetSnapshot(
      now: now,
      locked: true,
      overview: HomeOverview.build(entries: const [], now: now),
      checklist: ChecklistDigest.empty,
      checklistItems: const [],
      goals: const [],
      study: const StudyDigest(
        minutes: 0,
        sessions: 0,
        reviews: 0,
        studyDays: 0,
      ),
      habits: buildHabitReport(
        habits: const [],
        logsByHabit: const {},
        windowStart: DateTime(2026, 1, 1),
        today: DateTime(2026, 1, 5),
      ),
      comparison: summarizeComparison(const []),
      betoName: 'Beto',
      alfredoName: 'Alfredo',
    );
    expect(
      jsonEncode(locked.toJson()).toLowerCase(),
      isNot(contains('segredo')),
    );
  });

  test(
    'reminder schedule payload carries only time policy, not behaviors',
    () async {
      const channel = MethodChannel('com.appguilherme.orva/reminders');
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return true;
          });
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final repository = OrvaRepository(db);
      addTearDown(db.close);
      await seedBehavior(repository);
      final today = DateTime(2026, 1, 5);
      await repository.setGamificationReminderEnabled(true, today: today);
      await repository.setGamificationReminderMinute(9 * 60, today: today);
      final state = await repository.loadGamificationState(today: today);

      await OrvaReminderService.sync(
        repo: repository,
        state: state,
        now: DateTime(2026, 1, 5, 8),
      );

      final schedule = calls.singleWhere((call) => call.method == 'schedule');
      final args = Map<String, Object?>.from(schedule.arguments as Map);
      expect(args.keys.toSet(), {
        'triggerAtMillis',
        'minute',
        'activeWeekdays',
        'pausedUntil',
      });
      expect(jsonEncode(args).toLowerCase(), isNot(contains('segredo')));
      expect(jsonEncode(args).toLowerCase(), isNot(contains('behavior')));
    },
  );

  test('exception logging omits behavior details even if present', () {
    final diagnostics = OrvaDiagnostics.instance;
    diagnostics.clear();
    addTearDown(diagnostics.clear);
    diagnostics.recordException(
      ArgumentError.value('$_sentinel detalhe', 'comportamento'),
      StackTrace.current,
      category: 'ui-operation',
      module: 'presentation',
    );
    final exported = diagnostics.exportText();
    expect(exported, contains('ArgumentError'));
    expect(exported, isNot(contains(_sentinel)));
    expect(exported.toLowerCase(), isNot(contains('segredo')));
  });

  testWidgets('behavior page keeps user text out of diagnostics and logs', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final diagnostics = OrvaDiagnostics.instance;
    diagnostics.clear();
    addTearDown(diagnostics.clear);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await seedBehavior(OrvaRepository(database));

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
    expect(find.textContaining(_sentinel), findsWidgets);
    expect(diagnostics.events, isEmpty);

    await tester.tap(find.text('Novo comportamento'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome *'),
      '$_sentinel novo',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Frequência inicial'),
      '-2',
    );
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(
      find.text('Não foi possível concluir esta ação. Tente novamente.'),
      findsOneWidget,
    );
    final exported = diagnostics.exportText();
    expect(exported, contains('ArgumentError'));
    expect(exported, isNot(contains(_sentinel)));
    expect(exported.toLowerCase(), isNot(contains('segredo')));
    expect(
      exported,
      contains('detalhes omitidos para proteger dados pessoais'),
    );
  });

  test('widget and reminder surfaces do not reference behavior data', () {
    final files = [
      'lib/core/domain/widget_snapshot.dart',
      'lib/core/platform/widget_sync.dart',
      'lib/core/platform/reminder_service.dart',
      'lib/core/platform/reminder_bridge.dart',
      'lib/core/platform/widget_bridge.dart',
      'android/app/src/main/kotlin/com/appguilherme/orva/MainActivity.kt',
    ];
    for (final path in files) {
      final content = File(path).readAsStringSync().toLowerCase();
      expect(
        content,
        isNot(contains('behavior')),
        reason: '$path must not read behavior records',
      );
      expect(
        content,
        isNot(contains('comportamento privado')),
        reason: '$path must not mention private behavior names',
      );
    }
  });
}
