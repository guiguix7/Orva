import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/domain/calendar_layout.dart';
import 'package:orva/core/integrations/google_calendar.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/features/calendar/calendar_page.dart';
import 'package:orva/features/calendar/google_calendar_sheet.dart';

class _FakeGoogleCalendarGateway implements GoogleCalendarGateway {
  _FakeGoogleCalendarGateway({
    this.connected = false,
    this.events = const <GoogleCalendarEvent>[],
  });

  bool connected;
  final List<GoogleCalendarEvent> events;
  GoogleCalendarException? connectError;
  GoogleCalendarException? listError;
  GoogleCalendarException? createError;
  Completer<void>? prepareCompleter;
  int prepareCalls = 0;
  int listCalls = 0;
  int createCalls = 0;
  String? lastTitle;
  DateTime? lastStart;
  DateTime? lastEnd;

  @override
  bool get isConnected => connected;

  @override
  Future<void> prepare() async {
    prepareCalls++;
    await prepareCompleter?.future;
  }

  @override
  Future<void> connect() async {
    if (connectError != null) throw connectError!;
    connected = true;
  }

  @override
  Future<void> disconnect() async {
    connected = false;
  }

  @override
  Future<List<GoogleCalendarEvent>> listEvents(
    DateTime start,
    DateTime end,
  ) async {
    listCalls++;
    if (listError != null) throw listError!;
    return events;
  }

  @override
  Future<GoogleCalendarEvent> createEvent({
    required String title,
    required DateTime start,
    required DateTime end,
  }) async {
    createCalls++;
    lastTitle = title;
    lastStart = start;
    lastEnd = end;
    if (createError != null) throw createError!;
    return GoogleCalendarEvent(
      id: 'created-event',
      title: title,
      start: start,
      end: end,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    Intl.defaultLocale = 'pt_BR';
  });

  group('Google Calendar mapping', () {
    test('maps a timed event to a read-only calendar entry', () {
      final event = GoogleCalendarEvent(
        id: 'evt-1',
        title: 'Dentista',
        start: DateTime(2026, 12, 23, 10),
        end: DateTime(2026, 12, 23, 11, 30),
      );

      final entries = googleEventsToCalendarEntries([
        event,
      ], DateTime(2026, 12, 23));

      expect(entries, hasLength(1));
      final entry = entries.single;
      expect(entry.kind, CalendarEntryKind.googleEvent);
      expect(entry.isGoogleEvent, isTrue);
      expect(entry.isEditable, isFalse);
      expect(entry.title, 'Dentista');
      expect(entry.category, googleCalendarCategory);
      expect(entry.sourceId, 'evt-1');
      expect(entry.startMinute, 10 * 60);
      expect(entry.endMinute, 11 * 60 + 30);
    });

    test('splits an overnight event without duplicating the source', () {
      final event = GoogleCalendarEvent(
        id: 'night',
        title: 'Viagem',
        start: DateTime(2026, 12, 23, 23),
        end: DateTime(2026, 12, 24, 1, 30),
      );

      final firstDay = googleEventsToCalendarEntries([
        event,
      ], DateTime(2026, 12, 23));
      final secondDay = googleEventsToCalendarEntries([
        event,
      ], DateTime(2026, 12, 24));
      final otherDay = googleEventsToCalendarEntries([
        event,
      ], DateTime(2026, 12, 25));

      expect(firstDay.single.startMinute, 23 * 60);
      expect(firstDay.single.endMinute, 1440);
      expect(firstDay.single.sourceId, 'night');
      expect(secondDay.single.startMinute, 0);
      expect(secondDay.single.endMinute, 90);
      expect(secondDay.single.sourceId, 'night');
      expect(otherDay, isEmpty);
    });

    test('treats all-day end dates as exclusive', () {
      final event = GoogleCalendarEvent(
        id: 'holiday',
        title: 'Férias',
        startDate: DateTime(2026, 12, 23),
        endDate: DateTime(2026, 12, 26),
      );

      expect(
        googleEventsToCalendarEntries([event], DateTime(2026, 12, 22)),
        isEmpty,
      );
      for (final day in [23, 24, 25]) {
        final entries = googleEventsToCalendarEntries([
          event,
        ], DateTime(2026, 12, day));
        expect(entries.single.startMinute, 0);
        expect(entries.single.endMinute, 1440);
        expect(entries.single.status, 'all_day');
      }
      expect(
        googleEventsToCalendarEntries([event], DateTime(2026, 12, 26)),
        isEmpty,
      );
    });

    test('parses API events and ignores cancelled or invalid ones', () {
      final timed = calendar.Event(
        id: 'api-1',
        summary: 'Reunião',
        start: calendar.EventDateTime(dateTime: DateTime.utc(2026, 12, 23, 13)),
        end: calendar.EventDateTime(dateTime: DateTime.utc(2026, 12, 23, 14)),
      );
      final allDay = calendar.Event(
        id: 'api-2',
        summary: 'Feriado',
        start: calendar.EventDateTime(date: DateTime(2026, 12, 25)),
        end: calendar.EventDateTime(date: DateTime(2026, 12, 26)),
      );
      final cancelled = calendar.Event(
        id: 'api-3',
        status: 'cancelled',
        summary: 'Cancelado',
        start: calendar.EventDateTime(dateTime: DateTime.utc(2026, 12, 23, 13)),
        end: calendar.EventDateTime(dateTime: DateTime.utc(2026, 12, 23, 14)),
      );
      final invalid = calendar.Event(
        id: 'api-4',
        summary: 'Inválido',
        start: calendar.EventDateTime(dateTime: DateTime.utc(2026, 12, 23, 14)),
        end: calendar.EventDateTime(dateTime: DateTime.utc(2026, 12, 23, 13)),
      );

      final parsedTimed = GoogleCalendarEvent.fromApi(timed)!;
      expect(parsedTimed.title, 'Reunião');
      expect(parsedTimed.start, DateTime.utc(2026, 12, 23, 13).toLocal());
      expect(parsedTimed.end, DateTime.utc(2026, 12, 23, 14).toLocal());

      final parsedAllDay = GoogleCalendarEvent.fromApi(allDay)!;
      expect(parsedAllDay.isAllDay, isTrue);
      expect(parsedAllDay.startDate, DateTime(2026, 12, 25));
      expect(parsedAllDay.endDate, DateTime(2026, 12, 26));

      expect(GoogleCalendarEvent.fromApi(cancelled), isNull);
      expect(GoogleCalendarEvent.fromApi(invalid), isNull);
    });

    test('Google events count as planned time and conflicts', () {
      final entries = <CalendarEntry>[
        CalendarEntry(
          id: 'block',
          kind: CalendarEntryKind.plannedBlock,
          title: 'Trabalho',
          category: 'Trabalho',
          startMinute: 8 * 60,
          endMinute: 9 * 60,
        ),
        ...googleEventsToCalendarEntries([
          GoogleCalendarEvent(
            id: 'g',
            title: 'Call',
            start: DateTime(2026, 12, 23, 8, 30),
            end: DateTime(2026, 12, 23, 10),
          ),
        ], DateTime(2026, 12, 23)),
      ];
      final summary = DaySummary.of(entries);
      expect(summary.planned, 120);
      expect(summary.conflicts, 1);
    });

    test('resolves the OAuth client ID with override precedence', () {
      expect(
        resolveGoogleCalendarClientId(null),
        defaultGoogleCalendarClientId,
      );
      expect(
        resolveGoogleCalendarClientId('   '),
        defaultGoogleCalendarClientId,
      );
      expect(
        resolveGoogleCalendarClientId(
          '  custom-id.apps.googleusercontent.com  ',
        ),
        'custom-id.apps.googleusercontent.com',
      );
    });
  });

  group('GoogleCalendarService configuration', () {
    late AppDatabase database;
    late OrvaRepository repository;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = OrvaRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    test('reads the optional local client ID override', () async {
      final service = GoogleCalendarService(repository);
      expect(await service.resolveClientId(), defaultGoogleCalendarClientId);
      expect(service.isConnected, isFalse);

      await repository.setSetting(
        googleCalendarClientIdSetting,
        '  local-client-id  ',
      );
      expect(await service.resolveClientId(), 'local-client-id');
    });
  });

  group('Google Calendar UI', () {
    testWidgets('connects and creates an event on the selected day', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = OrvaRepository(database);
      final fake = _FakeGoogleCalendarGateway();
      var changes = 0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repository),
            googleCalendarServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: buildOrvaLightTheme(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () {
                      showGoogleCalendarSheet(
                        context,
                        selectedDate: DateTime(2026, 12, 23),
                        onChanged: () async {
                          changes++;
                        },
                      );
                    },
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(fake.prepareCalls, 1);
      expect(find.text('Não conectado'), findsOneWidget);

      await tester.tap(find.text('Conectar Google Agenda'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(fake.isConnected, isTrue);
      expect(changes, 1);
      expect(find.text('Conectado nesta sessão'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));

      await tester.enterText(find.byType(TextField), 'Dentista');
      await tester.ensureVisible(find.text('Criar evento no Google Agenda'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Criar evento no Google Agenda'));
      await tester.pumpAndSettle();

      expect(fake.createCalls, 1);
      expect(fake.lastTitle, 'Dentista');
      expect(fake.lastStart, DateTime(2026, 12, 23, 9));
      expect(fake.lastEnd, DateTime(2026, 12, 23, 10));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('prepares Google before enabling Connect', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = OrvaRepository(database);
      final completer = Completer<void>();
      final fake = _FakeGoogleCalendarGateway()..prepareCompleter = completer;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repository),
            googleCalendarServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: buildOrvaLightTheme(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () {
                      showGoogleCalendarSheet(
                        context,
                        selectedDate: DateTime(2026, 12, 23),
                        onChanged: () async {},
                      );
                    },
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(fake.prepareCalls, 1);
      expect(find.text('Preparando Google…'), findsOneWidget);
      final preparingButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Preparando Google…'),
      );
      expect(preparingButton.onPressed, isNull);

      completer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Conectar Google Agenda'), findsOneWidget);
      await tester.tap(find.text('Conectar Google Agenda'));
      await tester.pumpAndSettle();
      expect(fake.isConnected, isTrue);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('calendar shows Google events and read-only details', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = OrvaRepository(database);
      final fake = _FakeGoogleCalendarGateway(
        connected: true,
        events: [
          GoogleCalendarEvent(
            id: 'evt-1',
            title: 'Dentista',
            start: DateTime(2026, 11, 10, 10),
            end: DateTime(2026, 11, 10, 11),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repository),
            googleCalendarServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: buildOrvaLightTheme(),
            home: CalendarPage(initialDate: DateTime(2026, 11, 10)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(fake.listCalls, greaterThanOrEqualTo(1));
      expect(find.text('Dentista'), findsOneWidget);

      await tester.ensureVisible(find.text('Dentista'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dentista'));
      await tester.pumpAndSettle();
      expect(find.text('Google Agenda'), findsWidgets);
      expect(find.text('Editar'), findsNothing);
      expect(find.textContaining('somente leitura'), findsOneWidget);

      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('calendar keeps local data when Google loading fails', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = OrvaRepository(database);
      await repository.saveRoutineBlock(
        title: 'Foco local',
        category: 'Trabalho',
        startMinute: 8 * 60,
        endMinute: 9 * 60,
        blockKind: 'date',
        specificDate: repository.dateKey(DateTime(2026, 12, 23)),
      );
      final fake = _FakeGoogleCalendarGateway(connected: true)
        ..listError = const GoogleCalendarException(
          'A Google Calendar API não está ativada no projeto do Google Cloud.',
          setupRequired: true,
        );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repository),
            googleCalendarServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: buildOrvaLightTheme(),
            home: CalendarPage(initialDate: DateTime(2026, 12, 23)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Foco local'), findsWidgets);
      expect(
        find.textContaining('Google Calendar API não está ativada'),
        findsOneWidget,
      );
      final callsBeforeRetry = fake.listCalls;
      await tester.tap(find.byTooltip('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(fake.listCalls, greaterThan(callsBeforeRetry));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
