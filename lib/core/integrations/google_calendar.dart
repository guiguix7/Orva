import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;

import '../database/orva_repository.dart';
import '../domain/calendar_layout.dart';

/// Scope limited to viewing and editing events. It does not grant access to
/// calendar settings, sharing or deletion of whole calendars.
const String googleCalendarScope =
    'https://www.googleapis.com/auth/calendar.events';

/// Local setting that stores an optional OAuth web client ID override.
const String googleCalendarClientIdSetting = 'google_calendar_client_id';

/// Category label used to color and identify Google events in the calendar.
const String googleCalendarCategory = 'Google Agenda';

/// Public OAuth 2.0 Web client ID from the existing Orva Firebase project
/// (`orva-8a92b`). OAuth client IDs are public identifiers, not secrets. It can
/// be overridden locally in the app or with `--dart-define=GOOGLE_OAUTH_CLIENT_ID`.
const String defaultGoogleCalendarClientId =
    '273385324967-s31rj96m8qjc6rbg9qbt0t2nk900fchs.apps.googleusercontent.com';

String resolveGoogleCalendarClientId(String? override) {
  final local = override?.trim() ?? '';
  if (local.isNotEmpty) return local;
  const buildValue = String.fromEnvironment('GOOGLE_OAUTH_CLIENT_ID');
  if (buildValue.trim().isNotEmpty) return buildValue.trim();
  return defaultGoogleCalendarClientId;
}

/// Read-only event read from the user's primary Google Calendar. Events are
/// kept in memory for the visible range and never copied into the local
/// database, so Google Calendar remains the single source of truth.
final class GoogleCalendarEvent {
  const GoogleCalendarEvent({
    required this.id,
    required this.title,
    this.start,
    this.end,
    this.startDate,
    this.endDate,
  });

  final String id;
  final String title;

  /// Local start/end for timed events.
  final DateTime? start;
  final DateTime? end;

  /// Local dates for all-day events. [endDate] is exclusive, following the
  /// Google Calendar API convention.
  final DateTime? startDate;
  final DateTime? endDate;

  bool get isAllDay => startDate != null && endDate != null;

  static GoogleCalendarEvent? fromApi(calendar.Event event) {
    final id = event.id?.trim();
    if (id == null || id.isEmpty || event.status == 'cancelled') return null;
    final rawTitle = event.summary?.trim();
    final title = rawTitle == null || rawTitle.isEmpty
        ? 'Sem título'
        : rawTitle;

    final rawStartDate = event.start?.date;
    if (rawStartDate != null) {
      final startDay = DateTime(
        rawStartDate.year,
        rawStartDate.month,
        rawStartDate.day,
      );
      final rawEndDate = event.end?.date;
      final endDay = rawEndDate == null
          ? startDay.add(const Duration(days: 1))
          : DateTime(rawEndDate.year, rawEndDate.month, rawEndDate.day);
      return GoogleCalendarEvent(
        id: id,
        title: title,
        startDate: startDay,
        endDate: endDay.isAfter(startDay)
            ? endDay
            : startDay.add(const Duration(days: 1)),
      );
    }

    final rawStart = event.start?.dateTime;
    final rawEnd = event.end?.dateTime;
    if (rawStart == null || rawEnd == null) return null;
    final start = rawStart.toLocal();
    final end = rawEnd.toLocal();
    if (!end.isAfter(start)) return null;
    return GoogleCalendarEvent(id: id, title: title, start: start, end: end);
  }
}

int _compareEntriesByStart(CalendarEntry a, CalendarEntry b) {
  final byStart = a.startMinute.compareTo(b.startMinute);
  if (byStart != 0) return byStart;
  return a.endMinute.compareTo(b.endMinute);
}

CalendarEntry _googleEntry({
  required GoogleCalendarEvent event,
  required DateTime day,
  required int startMinute,
  required int endMinute,
  String? status,
}) => CalendarEntry(
  id: 'google:${event.id}:${localDateKey(day)}:$startMinute',
  kind: CalendarEntryKind.googleEvent,
  title: event.title,
  category: googleCalendarCategory,
  startMinute: startMinute,
  endMinute: endMinute,
  status: status,
  sourceId: event.id,
);

/// Splits Google events into per-day calendar segments. Timed events crossing
/// midnight become separate visual segments without duplicating the source
/// event; all-day events cover 00:00-24:00 and their end date is exclusive.
List<CalendarEntry> googleEventsToCalendarEntries(
  Iterable<GoogleCalendarEvent> events,
  DateTime day,
) {
  final dayStart = DateTime(day.year, day.month, day.day);
  final dayEnd = DateTime(day.year, day.month, day.day + 1);
  final entries = <CalendarEntry>[];

  for (final event in events) {
    if (event.id.isEmpty) continue;
    if (event.isAllDay) {
      final start = event.startDate!;
      final end = event.endDate!;
      final startDay = DateTime(start.year, start.month, start.day);
      final endDay = DateTime(end.year, end.month, end.day);
      if (dayStart.isBefore(startDay) || !dayStart.isBefore(endDay)) continue;
      entries.add(
        _googleEntry(
          event: event,
          day: dayStart,
          startMinute: 0,
          endMinute: 1440,
          status: 'all_day',
        ),
      );
      continue;
    }

    final start = event.start;
    final end = event.end;
    if (start == null || end == null || !end.isAfter(start)) continue;
    final segmentStart = start.isAfter(dayStart) ? start : dayStart;
    final segmentEnd = end.isBefore(dayEnd) ? end : dayEnd;
    if (!segmentEnd.isAfter(segmentStart)) continue;

    final startMinute = segmentStart.isAfter(dayStart)
        ? (segmentStart.hour * 60 + segmentStart.minute).clamp(0, 1439)
        : 0;
    var endMinute = segmentEnd.isBefore(dayEnd)
        ? (segmentEnd.hour * 60 + segmentEnd.minute).clamp(1, 1440)
        : 1440;
    if (endMinute <= startMinute) endMinute = (startMinute + 1).clamp(1, 1440);
    entries.add(
      _googleEntry(
        event: event,
        day: dayStart,
        startMinute: startMinute,
        endMinute: endMinute,
      ),
    );
  }

  entries.sort(_compareEntriesByStart);
  return entries;
}

class GoogleCalendarException implements Exception {
  const GoogleCalendarException(this.message, {this.setupRequired = false});

  final String message;
  final bool setupRequired;

  @override
  String toString() => 'GoogleCalendarException: $message';
}

/// Contract used by the calendar UI. Tests inject a fake gateway without
/// touching OAuth or the network.
abstract interface class GoogleCalendarGateway {
  bool get isConnected;

  /// Initializes the sign-in client before the user taps Connect so the web
  /// OAuth popup can open inside the click gesture without a blocking wait.
  Future<void> prepare();

  Future<void> connect();

  Future<void> disconnect();

  Future<List<GoogleCalendarEvent>> listEvents(DateTime start, DateTime end);

  Future<GoogleCalendarEvent> createEvent({
    required String title,
    required DateTime start,
    required DateTime end,
  });
}

/// Google Calendar integration backed by OAuth through `google_sign_in` and the
/// REST v3 Calendar API. No backend, subscription or paid service is involved.
/// The access token is kept only in memory for the current app session.
class GoogleCalendarService implements GoogleCalendarGateway {
  GoogleCalendarService(this._repository);

  final OrvaRepository _repository;
  GoogleSignInClientAuthorization? _authorization;
  String? _initializedClientId;
  bool _clientIdMismatch = false;
  Future<void>? _initialization;

  @override
  bool get isConnected => _authorization != null;

  Future<String> resolveClientId() async {
    final override = await _repository.getSetting(
      googleCalendarClientIdSetting,
    );
    return resolveGoogleCalendarClientId(override);
  }

  @override
  Future<void> prepare() async {
    await _ensureInitialized();
    final clientId = await resolveClientId();
    if (_initializedClientId != clientId) {
      _clientIdMismatch = true;
      throw const GoogleCalendarException(
        'O ID do cliente OAuth mudou. Feche e abra o app novamente para aplicar.',
      );
    }
    _clientIdMismatch = false;
  }

  Future<void> _ensureInitialized() {
    if (_initializedClientId != null) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    final clientId = await resolveClientId();
    try {
      if (kIsWeb) {
        await GoogleSignIn.instance.initialize(clientId: clientId);
      } else {
        await GoogleSignIn.instance.initialize(
          clientId: clientId,
          serverClientId: clientId,
        );
      }
      _initializedClientId = clientId;
      _clientIdMismatch = false;
    } on GoogleSignInException catch (error) {
      throw _mapSignInException(error);
    } catch (_) {
      throw const GoogleCalendarException(
        'Não foi possível configurar o Google Agenda neste dispositivo.',
      );
    }
  }

  @override
  Future<void> connect() async {
    if (_clientIdMismatch) {
      throw const GoogleCalendarException(
        'O ID do cliente OAuth mudou. Feche e abra o app novamente para aplicar.',
      );
    }
    // When the panel pre-initialized the client, do not await anything before
    // authorizeScopes on the web so the popup stays inside the click gesture.
    if (_initializedClientId == null) {
      await _ensureInitialized();
    }
    try {
      GoogleSignInAccount? account;
      // On the web, authentication uses the GIS token flow directly and
      // `authenticate()` is not supported. On mobile, sign in first so the
      // authorization request is attached to that account.
      if (!kIsWeb) {
        account = await GoogleSignIn.instance.authenticate(
          scopeHint: const [googleCalendarScope],
        );
      }
      final client =
          account?.authorizationClient ??
          GoogleSignIn.instance.authorizationClient;
      final authorization = await client.authorizeScopes(const [
        googleCalendarScope,
      ]);
      _authorization = authorization;
    } on GoogleSignInException catch (error) {
      throw _mapSignInException(error);
    } on GoogleCalendarException {
      rethrow;
    } catch (_) {
      throw const GoogleCalendarException(
        'Não foi possível conectar ao Google Agenda. Tente novamente.',
      );
    }
  }

  @override
  Future<void> disconnect() async {
    _authorization = null;
    if (_initializedClientId == null) return;
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {
      // Local state is already cleared; revocation failure is not fatal.
    }
  }

  @override
  Future<List<GoogleCalendarEvent>> listEvents(
    DateTime start,
    DateTime end,
  ) async {
    if (_authorization == null || !end.isAfter(start)) {
      return const <GoogleCalendarEvent>[];
    }
    final rangeStart = start.toUtc();
    final rangeEnd = end.toUtc();
    final events = <GoogleCalendarEvent>[];
    String? pageToken;
    for (var page = 0; page < 10; page++) {
      final response = await _withApi(
        (api) => api.events.list(
          'primary',
          timeMin: rangeStart,
          timeMax: rangeEnd,
          singleEvents: true,
          orderBy: 'startTime',
          maxResults: 250,
          pageToken: pageToken,
        ),
      );
      for (final item in response.items ?? const <calendar.Event>[]) {
        final event = GoogleCalendarEvent.fromApi(item);
        if (event != null) events.add(event);
      }
      pageToken = response.nextPageToken;
      if (pageToken == null || pageToken.isEmpty) break;
    }
    return events;
  }

  @override
  Future<GoogleCalendarEvent> createEvent({
    required String title,
    required DateTime start,
    required DateTime end,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const GoogleCalendarException('Informe um título para o evento.');
    }
    if (!end.isAfter(start)) {
      throw const GoogleCalendarException(
        'O horário final deve ser depois do inicial.',
      );
    }
    final created = await _withApi(
      (api) => api.events.insert(
        calendar.Event(
          summary: cleanTitle,
          start: calendar.EventDateTime(dateTime: start.toUtc()),
          end: calendar.EventDateTime(dateTime: end.toUtc()),
        ),
        'primary',
      ),
    );
    final mapped = GoogleCalendarEvent.fromApi(created);
    return mapped ??
        GoogleCalendarEvent(
          id: created.id ?? 'google-created',
          title: cleanTitle,
          start: start,
          end: end,
        );
  }

  Future<T> _withApi<T>(
    Future<T> Function(calendar.CalendarApi api) call,
  ) async {
    final authorization = _authorization;
    if (authorization == null) {
      throw const GoogleCalendarException(
        'Conecte o Google Agenda para continuar.',
      );
    }
    final client = authorization.authClient(
      scopes: const [googleCalendarScope],
    );
    final api = calendar.CalendarApi(client);
    try {
      return await call(api);
    } on calendar.DetailedApiRequestError catch (error) {
      final description = '${error.message ?? ''} ${error.jsonResponse ?? ''}'
          .toLowerCase();
      if (error.status == 401 ||
          (error.status == 403 &&
              (description.contains('invalid credentials') ||
                  description.contains('autherror')))) {
        _authorization = null;
        throw const GoogleCalendarException(
          'A autorização do Google Agenda expirou. Conecte novamente.',
        );
      }
      if (error.status == 403 &&
          (description.contains('accessnotconfigured') ||
              description.contains('service_disabled') ||
              description.contains('has not been used') ||
              description.contains('is disabled') ||
              description.contains('permission denied on the service'))) {
        throw const GoogleCalendarException(
          'A Google Calendar API não está ativada no projeto do Google Cloud. Ative a API gratuitamente (sem faturamento) em console.cloud.google.com/apis/library/calendar-json.googleapis.com e toque em Tentar novamente.',
          setupRequired: true,
        );
      }
      if (error.status == 403 && description.contains('scope')) {
        throw const GoogleCalendarException(
          'A conta Google não concedeu permissão para ver e criar eventos. Conecte novamente e aceite a permissão do Google Agenda.',
          setupRequired: true,
        );
      }
      if (error.status == 403 || error.status == 429) {
        if (description.contains('quota') ||
            description.contains('ratelimit') ||
            description.contains('too many requests')) {
          throw const GoogleCalendarException(
            'O Google Agenda limitou as solicitações. Tente novamente em instantes.',
          );
        }
      }
      throw const GoogleCalendarException(
        'O Google Agenda recusou a solicitação. Tente novamente em instantes.',
      );
    } catch (error) {
      if (error is GoogleCalendarException) rethrow;
      throw const GoogleCalendarException(
        'Não foi possível falar com o Google Agenda agora. Verifique a conexão e tente novamente.',
      );
    }
  }

  GoogleCalendarException _mapSignInException(GoogleSignInException error) {
    switch (error.code) {
      case GoogleSignInExceptionCode.canceled:
        return const GoogleCalendarException('Conexão com o Google cancelada.');
      case GoogleSignInExceptionCode.interrupted:
      case GoogleSignInExceptionCode.uiUnavailable:
        return const GoogleCalendarException(
          'Não foi possível abrir a janela de conexão do Google. Tente novamente.',
        );
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return const GoogleCalendarException(
          'A configuração do Google está incompleta. Confira o ID do cliente OAuth e as origens autorizadas.',
          setupRequired: true,
        );
      default:
        final description = (error.description ?? '').toLowerCase();
        if (description.contains('origin')) {
          return const GoogleCalendarException(
            'Esta origem não está autorizada no cliente OAuth do Google. Adicione a origem nas configurações do Google Cloud.',
            setupRequired: true,
          );
        }
        return const GoogleCalendarException(
          'Não foi possível conectar ao Google Agenda. Tente novamente.',
        );
    }
  }
}
