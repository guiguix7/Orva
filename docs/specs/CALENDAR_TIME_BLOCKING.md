# Feature Specification — Calendar and Time Blocking

Status: PARTIALLY IMPLEMENTED — day/week/month calendar UI, timeline, overlap lanes, conflicts, free-time metrics and optional Google Calendar events/creation are implemented (see Implementation notes). Drag/resize and immutable history are not implemented.

Priority: P1 — Urgent.

## 1. Goal

Evolve existing routine/time records into a genuine calendar without creating a duplicate scheduling database.

## 2. Existing foundations observed

- Routine blocks and weekly templates.
- Recurring obligations and date-specific exceptions.
- Meal-plan blocks when start and duration are explicit.
- Real execution records.
- Date-focused RoutinePage and daily projection.
- Existing overlap and occupied-time calculations.

Re-audit current code before implementation.

## 3. Calendar views

### Day
Vertical timeline/hour grid, current-time indicator for today, distinct planned/obligation/meal/actual records, tap-to-inspect/edit, conflict and empty states.

### Week
Seven-day grid, Monday-first by default for pt-BR, current day highlight, week navigation and quick Today action, responsive layout for small screens.

### Month
Month grid with concise activity/mission markers, date selection to open day detail, deadlines/milestones only when source data supports them. Avoid unreadable event cards.

## 4. Source facts and states

Keep these domains distinct:
- routine block = planned personal time;
- obligation occurrence = recurring commitment, possibly completed/skipped;
- meal plan = planned meal, not proof of consumption;
- execution = recorded real activity;
- checklist/mission = task state, not necessarily a time block.

Calendar uses a unified read projection retaining source ID/type. Do not copy every record into another canonical event table.

States: planned, in progress (only with real timer/state), completed, skipped/cancelled, actual execution, conflict/overlap. A block is not completed merely because its end time passed.

## 5. Interactions

MVP: create/edit/delete a block, navigate dates, open linked source module, create execution from a block where supported, display overlap/conflict.

Later: drag, resize, duplicate, batch scheduling.

Drag/resize must define snap interval, start/end validity, overnight policy, conflict behavior, and owning repository write. Show conflict feedback. Never silently move/truncate another event. Preserve source identity and history.

## 6. Recurrence and exceptions

Reuse existing recurrence semantics first. Preserve date-specific exceptions. Changing a recurring rule must not rewrite completed history. Skipping one occurrence must not disable the rule. Overrides must be reversible. Mission recurrence is separate even if central date utilities are shared.

## 7. Midnight and time zones

Support allowed overnight blocks. Split visual/aggregate segments at local midnight but retain one source occurrence identity. Do not create duplicate completion records. Calculate real local interval duration, not lexical time strings. Test same-day, overnight, invalid/zero-length, DST, leap day, month end, and timezone transitions where relevant.

## 8. Planned versus actual analytics

Separate planned duration, actual execution duration, completed records, and skipped/cancelled commitments. Do not infer execution from scheduled duration. Unlinked actual execution remains unplanned actual time.

## 9. Acceptance criteria

1. Day/week/month navigation works.
2. Supported source types render with distinct states.
3. A source record appears once per applicable view.
4. Existing templates and obligation exceptions continue to work.
5. Overlaps are visible with defined save behavior.
6. Overnight intervals render/aggregate without double count.
7. Planned and actual time remain separate.
8. Recurring-rule edits preserve completed history.
9. Small screens, text scaling, themes, keyboard, and semantics work.
10. Unit/widget/integration tests cover period and date boundaries.

## 10. Implementation notes — calendar slice

Delivered:

- `lib/features/calendar/` replaces the old routine page as the single scheduling surface. `Mais → Calendário e tempo` and the Home shortcuts open it.
- Day view: 24h timeline with hour gutter, positioned blocks, overlap lanes (side by side, never hiding each other), a live "now" line for today, tap on empty space to create a block at that time, and tap on a block for a details sheet (edit / duplicate / delete / open source).
- Week view: wide screens get a seven-column time grid with a shared axis; phones get seven readable day rows with a proportional activity strip, totals and conflict count instead of compressed columns.
- Month view: Monday-first six-week grid, discreet activity dots, today/selected states, and a selected-day preview that opens the day view.
- Sources stay separate and are labelled: routine blocks (editable, planned), obligations and meal plans (read-only, planned commitments), executions (read-only, real spent time) and Google Calendar events (read-only here, planned commitments loaded live from the primary Google calendar). Planned time never counts as executed and executions never consume free-time slots.
- Google Calendar is optional and opt-in through Calendar → Google Agenda icon. `lib/core/integrations/google_calendar.dart` uses `google_sign_in` 7.x with the REST v3 Calendar API and the narrow `https://www.googleapis.com/auth/calendar.events` scope. No backend or paid service is used. `lib/features/calendar/google_calendar_sheet.dart` handles connect/disconnect, the optional OAuth client ID override, and creating a timed event on a chosen day. Timed events crossing midnight split at local midnight without duplicating the source; all-day events use 00:00-24:00 and treat the Google end date as exclusive. Google events are fetched for the visible day/week/month range, merged only in memory, never written to SQLite, backups or widgets, and shown with category `Google Agenda`. Errors show a friendly banner while local calendar data stays usable. Access tokens live only in memory, so reconnecting is required after reload/expiry. Month counts add Google event segments to the local counts.
- OAuth setup is free: Google Calendar API Standard Tier has no billing account requirement and never produces charges; requests are throttled at the published limits. Testing-mode OAuth consent screens are capped at 100 test users and test authorizations expire after 7 days, so reconnect is supported. Public distribution with the sensitive `calendar.events` scope may require Google's free verification.
- Popup gesture rule (web): opening the Google Agenda panel starts `prepare()` in the background and keeps **Conectar** disabled with `Preparando Google…` until `GoogleSignIn.initialize` finishes. `connect()` then skips initialization and reaches `authorizeScopes` without an awaited storage read, keeping the OAuth popup inside the click gesture. Saving a different OAuth client ID re-runs preparation and shows the restart message when the active client cannot change in-session.
- Summary strip: planned (union, no double counting), free time, executed time when evidence exists, and conflict count.
- `routine_editor.dart` holds the shared block editor and templates dialog; the editor accepts an initial start time, block kind and weekday so the timeline or weekly routine page can create blocks at the tapped context. Recurring blocks can now be saved on several weekdays at once (weekday chips, "Seg a Sex" and "Todos os dias" shortcuts) through the atomic `OrvaRepository.saveRoutineBlockOnDays`; each selected weekday remains its own `routine_blocks` row, so schema, backups, templates and widgets stay unchanged. Date-specific blocks keep the "Somente nesta data" option with a hint pointing to weekly repetition.
- The main shell now exposes **Agenda** as a bottom-bar tab alongside Hoje, Checklists, Metas and Mais; the embedded calendar reloads when the tab is entered. `CalendarPage` keeps its AppBar, view selector and FAB when embedded.
- `lib/features/routine/weekly_routine_page.dart` (`Mais → Rotina semanal`) is the dedicated weekly routine surface: a summary card (blocks, weekly minutes, active days), seven weekday cards over the same `routine_blocks` weekday rows, add/edit/delete per day, templates access, and widget snapshot refresh after changes. A block written once repeats every week; week-view creation defaults to a weekday block. When no weekday block exists, an explicit "Criar rotina de exemplo" action inserts a clearly sample weekday routine in one transaction (`OrvaRepository.createSampleWeeklyRoutine`); it never overwrites existing routine data and is not automatic.

Projection rules:

- The calendar reads through `CalendarRepository`; it never writes schedule data and owns no tables. No migration was required.
- Overlaps are reported, not silently rejected, matching the existing routine behavior.

Known gaps:

- Drag-and-drop move/resize is not implemented; edits go through the block editor dialog.
- Multi-day recurring blocks are saved as independent weekday rows; editing one day later changes that row, and there is no grouped bulk-edit of all days of an existing multi-day activity yet. No recurring-event editing from the timeline beyond weekday/date block kinds.
- Week/month activity counts include routine blocks, executions and (when connected) Google Calendar event segments; obligations are generated per day and are excluded from the month projection for cost.
- Google Calendar returns read-only external events; editing or deleting them must be done in Google Calendar. All calendars other than `primary` are not listed in this slice, and all-day event creation is not offered in the form (timed events only). Live OAuth against Google is pending project API/origin configuration; mapping, UI and error handling are covered by `test/google_calendar_test.dart` with a fake gateway.
- Error handling: 401/expired authorization clears the in-memory token and asks to reconnect; 403 API-disabled, insufficient-scope and quota responses get specific messages. The calendar error banner keeps local data visible and offers **Tentar novamente**, which re-runs the Google range load. The panel explains that Testing-mode projects show Google's "app isn't verified" warning and how to continue with a listed test user. Access tokens stay in memory only.
- Calendar visuals were verified in Chromium at phone width; wide-window capture in this environment is affected by a Flutter Web DPR sizing artifact (see handoff).

Loading and navigation validation (2026-12-31): `test/calendar_repository_test.dart` covers atomic multi-day weekday saves and unselected-day isolation; `test/routine_and_checklists_widget_test.dart` covers saving Seg–Sex from the routine editor, Goals tab refresh signal and the startup skeleton. Emulator QA on API 37 verified the Agenda bottom tab and a Monday–Friday `Trabalho` block rendered in week view. Full suite: 163 tests passed.

Validation: `test/calendar_layout_test.dart` (lanes, gaps, totals, conflicts, week/month grids), `test/calendar_repository_test.dart` (merged read model, single source per record, day/week/month loading), `test/calendar_widget_test.dart` (no overflow at 390 and 1440) and `test/google_calendar_test.dart` (API mapping, all-day/overnight splitting, read-only entries, client ID precedence, connect/create sheet, Google events in the calendar, read-only details and graceful failure while local data stays visible).
