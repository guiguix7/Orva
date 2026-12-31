import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/domain/onboarding.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/features/onboarding/legal_document_page.dart';
import 'package:orva/features/onboarding/onboarding_page.dart';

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

  group('Onboarding repository', () {
    test(
      'fresh database requires onboarding and existing data requires terms',
      () async {
        expect(
          (await repository.getOnboardingGate()).access,
          OnboardingAccess.onboarding,
        );

        await repository.saveGoal(title: 'Meta existente');
        expect(
          (await repository.getOnboardingGate()).access,
          OnboardingAccess.termsOnly,
        );
      },
    );

    test(
      'completeOnboarding saves profile, weight, palette and acceptance',
      () async {
        await repository.completeOnboarding(
          name: '  Ana  ',
          ageYears: 32,
          weightKg: 68.5,
          gender: 'Feminino',
          accentPaletteId: 'oceano',
          termsVersion: orvaTermsVersion,
        );

        expect(await repository.getSetting('user_name'), 'Ana');
        final profile = await repository.getProfile();
        expect(profile['profile_name'], 'Ana');
        expect(profile['profile_age_years'], '32');
        expect(profile['profile_gender'], 'Feminino');
        final weights = await repository.getWeightEntries();
        expect(weights.length, 1);
        expect((weights.single['weight_kg'] as num).toDouble(), 68.5);
        expect(await repository.getSetting('accent_palette'), 'oceano');
        expect(
          (await repository.getOnboardingGate()).access,
          OnboardingAccess.ready,
        );
      },
    );

    test('completeOnboarding accepts skipped optional fields', () async {
      await repository.completeOnboarding(
        name: '',
        ageYears: null,
        weightKg: null,
        gender: null,
        accentPaletteId: 'esmeralda',
        termsVersion: orvaTermsVersion,
      );

      final profile = await repository.getProfile();
      expect(profile['profile_name'], '');
      expect(profile['profile_age_years'], '');
      expect(profile['profile_gender'], '');
      expect(await repository.getWeightEntries(), isEmpty);
      expect(
        (await repository.getOnboardingGate()).access,
        OnboardingAccess.ready,
      );
    });

    test(
      'completeOnboarding rejects invalid input without partial writes',
      () async {
        await expectLater(
          repository.completeOnboarding(
            name: 'Ana',
            ageYears: 0,
            weightKg: null,
            gender: null,
            accentPaletteId: 'esmeralda',
            termsVersion: orvaTermsVersion,
          ),
          throwsArgumentError,
        );
        await expectLater(
          repository.completeOnboarding(
            name: 'Ana',
            ageYears: 30,
            weightKg: double.nan,
            gender: null,
            accentPaletteId: 'esmeralda',
            termsVersion: orvaTermsVersion,
          ),
          throwsArgumentError,
        );
        await expectLater(
          repository.completeOnboarding(
            name: 'Ana',
            ageYears: 30,
            weightKg: 70,
            gender: 'Outro valor',
            accentPaletteId: 'esmeralda',
            termsVersion: orvaTermsVersion,
          ),
          throwsArgumentError,
        );
        await expectLater(
          repository.completeOnboarding(
            name: 'Ana',
            ageYears: 30,
            weightKg: 70,
            gender: 'Feminino',
            accentPaletteId: 'aurora',
            termsVersion: orvaTermsVersion,
          ),
          throwsArgumentError,
        );

        expect(await repository.getSetting('user_name'), isNull);
        expect(await repository.getSetting(termsAcceptedSettingKey), isNull);
        expect(await repository.getWeightEntries(), isEmpty);
        expect(
          (await repository.getOnboardingGate()).access,
          OnboardingAccess.onboarding,
        );
      },
    );

    test('acceptTerms gates existing data without changing records', () async {
      await repository.saveGoal(title: 'Meta antiga');
      await repository.saveRoutineBlock(
        title: 'Trabalho',
        category: 'Trabalho',
        startMinute: 9 * 60,
        endMinute: 10 * 60,
        blockKind: 'weekday',
        weekday: 1,
      );

      await repository.acceptTerms(termsVersion: orvaTermsVersion);

      expect(await repository.getSetting('profile_name'), isNull);
      expect((await repository.getGoals()).single['title'], 'Meta antiga');
      expect((await repository.getRoutineBlocks()).length, 1);
      expect(
        (await repository.getOnboardingGate()).access,
        OnboardingAccess.ready,
      );
    });

    test('backup includes onboarding acceptance and profile age', () async {
      await repository.completeOnboarding(
        name: 'Ana',
        ageYears: 32,
        weightKg: 68.5,
        gender: 'Feminino',
        accentPaletteId: 'terracota',
        termsVersion: orvaTermsVersion,
      );

      final backup = await repository.exportBackup();
      final data = backup['data'] as Map<String, Object?>;
      final settings = (data['settings'] as List).cast<Map<String, Object?>>();
      final keys = settings.map((row) => row['setting_key']).toSet();
      expect(keys, contains(termsAcceptedSettingKey));
      expect(keys, contains(onboardingCompletedSettingKey));
      expect(keys, contains('profile_age_years'));
    });
  });

  group('Onboarding flow', () {
    testWidgets(
      'full flow skips tour, saves questionnaire and requires terms',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var completed = false;

        await tester.pumpWidget(
          app(
            OnboardingFlow(
              mode: OnboardingFlowMode.full,
              onCompleted: () => completed = true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Bem-vindo ao Orva'), findsOneWidget);
        expect(find.text('Passo 1 de 7'), findsOneWidget);

        await tester.tap(find.text('Pular tour'));
        await tester.pumpAndSettle();
        expect(find.text('Conte um pouco sobre você'), findsOneWidget);
        expect(find.text('Passo 6 de 7'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField).at(0), 'Ana');
        await tester.enterText(find.byType(TextFormField).at(1), '32');
        await tester.enterText(find.byType(TextFormField).at(2), '68,5');
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Feminino').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Oceano'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Oceano'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();
        expect(find.text('Termos e privacidade'), findsOneWidget);
        expect(find.text('Aceitar e começar'), findsOneWidget);

        final acceptButton = find.widgetWithText(
          FilledButton,
          'Aceitar e começar',
        );
        expect(tester.widget<FilledButton>(acceptButton).onPressed, isNull);

        await tester.ensureVisible(find.byType(Checkbox));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(acceptButton).onPressed, isNotNull);

        await tester.tap(acceptButton);
        await tester.pumpAndSettle();

        expect(completed, isTrue);
        expect(await repository.getSetting('user_name'), 'Ana');
        expect((await repository.getProfile())['profile_age_years'], '32');
        expect((await repository.getWeightEntries()).single['weight_kg'], 68.5);
        expect(await repository.getSetting('profile_gender'), 'Feminino');
        expect(await repository.getSetting('accent_palette'), 'oceano');
        expect(
          (await repository.getOnboardingGate()).access,
          OnboardingAccess.ready,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('questionnaire validates age before advancing', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        app(const OnboardingFlow(mode: OnboardingFlowMode.full)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pular tour'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(1), '0');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Informe uma idade entre 1 e 120 anos.'),
        findsOneWidget,
      );
      expect(find.text('Conte um pouco sobre você'), findsOneWidget);
      expect(await repository.getSetting(termsAcceptedSettingKey), isNull);
    });

    testWidgets('terms page opens both legal documents', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        app(const OnboardingFlow(mode: OnboardingFlowMode.termsOnly)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Antes de continuar'), findsOneWidget);
      expect(
        find.text('Seus dados já estão neste dispositivo'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Termos de Uso'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Termos de Uso'));
      await tester.pumpAndSettle();
      expect(find.byType(LegalDocumentPage), findsOneWidget);
      expect(find.text('1. Aceitação'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Política de Privacidade'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Política de Privacidade'));
      await tester.pumpAndSettle();
      expect(find.byType(LegalDocumentPage), findsOneWidget);
      expect(find.text('1. Resumo'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('4. Dados sensíveis'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('4. Dados sensíveis'), findsOneWidget);
      expect(find.text('Dados sensíveis'), findsNothing);
    });

    testWidgets('terms-only gate accepts without touching existing records', (
      tester,
    ) async {
      await repository.saveGoal(title: 'Meta preservada');
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var completed = false;

      await tester.pumpWidget(
        app(
          OnboardingFlow(
            mode: OnboardingFlowMode.termsOnly,
            onCompleted: () => completed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final acceptButton = find.widgetWithText(
        FilledButton,
        'Aceitar e começar',
      );
      expect(tester.widget<FilledButton>(acceptButton).onPressed, isNull);
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(acceptButton).onPressed, isNotNull);
      await tester.tap(acceptButton);
      await tester.pumpAndSettle();

      expect(completed, isTrue);
      expect((await repository.getGoals()).single['title'], 'Meta preservada');
      expect(
        (await repository.getOnboardingGate()).access,
        OnboardingAccess.ready,
      );
    });

    testWidgets('onboarding fits a narrow phone without overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        app(const OnboardingFlow(mode: OnboardingFlowMode.full)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Pular tour'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Aceitar e começar'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
