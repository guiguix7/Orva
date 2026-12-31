# Privacy

## Summary

Orva is designed to be private by default. Personal data stays on the device unless the user explicitly exports or shares a backup.

## Data collection

- No account is required.
- No telemetry or analytics is collected.
- No notes, journal entries, goals, habits or personal records are sent to external services.
- Firebase initialization is optional and local-first; the app works without network access.

## Onboarding, profile and legal acceptance

- The optional first-run questionnaire stores the display name, age, gender and chosen free accent color as local settings; when a weight is provided, it creates one local weight record with the note "Informado no início do app".
- The accepted Terms of Use version and onboarding completion flag are stored in local settings. Acceptance happens entirely on the device, requires no account and makes no network request.
- These settings and records are included in user-exported backups and are not sent to external services.
- The Terms of Use and Privacy Policy are bundled with the app and can be read offline from the onboarding screen and from **Mais → Sobre o Orva**.

## Data storage

- All application data is stored in a local SQLite database on the device.
- Backups are created only when the user chooses to export them.
- Backup files may contain personal data; store and share them carefully.

## Sensitive data

- Journal and note content should be treated as private data on the device.
- Weight and health-related records are stored locally.
- The database is not encrypted at rest; device-level protection (PIN, biometrics, device encryption) is recommended.

## Widgets and notifications

- Android widgets display only non-sensitive summaries (counts, progress, countdowns).
- No journal text, private notes, health data or weight is shown in widgets.
- With the lock enabled, widgets show generic counters and require unlock for actions that change data.

## Google Calendar (optional)

- The integration is disabled by default and only starts when the user taps
  **Conectar Google Agenda** in Calendar and grants Google OAuth consent.
- Orva requests the `https://www.googleapis.com/auth/calendar.events` scope to
  read events from the user's primary Google Calendar for the visible calendar
  period and to create events only when the user submits the creation form.
- The OAuth access token is kept in memory for the current app session. It is
  not written to SQLite, backups, logs or widgets. An optional OAuth client ID
  override is stored locally as a plain setting (client IDs are public).
- Google Calendar events are fetched live and remain owned by Google. They are
  not copied into the local database or included in Android widget snapshots;
  local-first features continue to work without connecting Google.
- The user can tap **Desconectar** to clear the session and revoke cached
  tokens, or revoke access from their Google Account permissions page. Google's
  own Privacy Policy applies to data stored in Google Calendar.

## User control

- Users can export and import backups at any time.
- Users can enable or disable the PIN lock and biometrics.
- Users can edit profile fields and weight records in **Perfil**, change the accent palette in **Configurações** and review the legal documents at any time in **Mais → Sobre o Orva**.
- Deleting records requires confirmation for destructive actions.

## Contact

For privacy questions, contact the project owner.