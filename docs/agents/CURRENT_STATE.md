# Orva — Verified Repository Snapshot

Audit baseline: main at commit 10ac505, dated 2026-12-23, plus the checklist-refresh / weekly-routine / routine-widget slice described below. Local branch `feat/gamification` (unmerged) adds the Chama/XP/level/journey slice described below at v3.3.0+8. This is a snapshot, not a guarantee that main has not changed. Re-check HEAD before implementation.

## 1. Confirmed repository facts

- Flutter / Dart application.
- Riverpod for state/dependency access.
- Drift over SQLite for local persistence.
- Drift schema version observed: 7 (v6 added `comparison_profiles`, `comparison_traits`, `comparison_checkins`; v7 added `xp_ledger`, `gamification_days`, `gamification_shield_events`, `gamification_unlocks`). JSON backup version is 7 with in-memory upgrades for v3/v4/v5/v6 backups.
- Main shell tabs: Hoje, Checklists, Metas, Mais.
- Database/repositories: lib/core/database/.
- Pure domain calculations: lib/core/domain/.
- Feature UI: lib/features/.
- CI: .github/workflows/flutter-validation.yml.
- CI executes dependency resolution, formatting, static analysis, Flutter tests, and Android debug APK build.
- Actions workflow pins Flutter 3.50.0 and the Android project uses AGP 9.1.1. The last observed CI run for the pre-fix HEAD failed the Android debug APK step; after the AGP/workflow fixes, local `flutter build apk --debug` succeeded on 2026-11-17. A new CI run has not been observed, so CI is not yet proven green. This is not physical-device evidence.
- README describes local-first/offline behavior, local SQLite, explicit JSON backup export/import, no required account, and no telemetry in the audited configuration.
- Privacy documentation says SQLite is not encrypted at rest. Do not claim otherwise.

## 2. Existing feature surfaces observed

| Area | Evidence | Interpretation |
|---|---|---|
| Home | lib/features/home/home_page.dart, home_widgets.dart, lib/core/domain/home_overview.dart, lib/core/domain/home_dashboard.dart | Command center: planned vs executed time with a 24h ribbon, day-allocation donut chart, live/next activity, compact timeline with now marker, checklist and obligation priorities, weekly hobbies with session counts and targets, rolling 7-day habit consistency, goals, study evidence, Beto-vs-Alfredo coverage and a rolling seven-day activity chart. Executions, study sessions and hobby sessions are separate sources; executions linked to study/hobby reference types are excluded from the chart total. Summary sections can be hidden through the local `home_hidden_sections` setting. The Seu Dia ribbon uses bright `OrvaCategoryPalette.onDark` colors on the dark hero, adds a category legend, and matches the day-allocation chart colors (one semantic color per category); the ribbon painter repaints when segments/colors change. Quick actions (Bloco, Tarefa, Registro, Hábito, Agenda and optional Google) can be hidden/reordered in "Personalizar início" and persist in `home_quick_actions`. Pure dashboard and overview calculations have unit tests; widget tests cover 390/430/768/1440, dark, empty, large-text and preference states; browser QA evidence in screenshots/home-qa/. |
| Personalization and launcher shortcuts | lib/core/theme/orva_theme.dart, lib/features/settings/settings_page.dart, android/app/src/main/res/xml/shortcuts.xml, MainActivity.kt | Nine persisted accent palettes: the original five (Esmeralda default, Terracota, Ouro, Oceano, Ameixa) remain free; Aurora (level 2), Floresta (level 5), Grafite (level 8) and Pêssego (14-day Chama) are cosmetic unlocks validated by Settings and Minha jornada. Light/dark/system/automatic theme modes remain independent. Android static shortcuts on the launcher icon: Novo bloco, Nova tarefa, Agenda and Google Agenda, mapped by MainActivity explicit actions to the same route pipeline as widgets (`new_block`, `new_task`, `agenda`, `google`); returning from these destinations refreshes Home/main tabs. |
| Progression (Chama, XP, levels and unlockables) | lib/core/domain/gamification.dart, lib/core/database/gamification_repository.dart, lib/features/journey/journey_page.dart, lib/features/home/home_widgets.dart | Local v3.3.0+8. Append-only `xp_ledger` with idempotent award keys and compensating reversals projected deterministically from real records (checklist occurrence items, habits at target, executions ≥ 10 min excluding study/hobby, study sessions ≥ 15 min, hobby sessions ≥ 15 min, completed obligations, completed goals; no app opens, plans, edits or sensitive data). Daily caps per source plus 150 XP repeatable cap; separate optional 1–5 action daily goal bonus; level curve `25 × (L−1) × (L+2)`. Chama counts consecutive counted local days; weekly rest days and pause windows are prospective and non-punitive; shields start at 1, earn on every 7th counted day (max 2), require confirmation unless auto-shield is enabled, and only apply when covering the whole gap; longest streak and unlocks are permanent; explicit recovery decline acknowledges missed days. Home shows a compact Chama/Nível chip; "Minha jornada" (Home chip and Mais) shows Chama with 7-day strip, recovery card, level/XP history, Chama settings, unlockables (palettes, titles, Seu Dia styles, celebration) and badges. Progression starts on first reconciliation date; earlier records are not retroactively rewarded. Android alternative app icons, opt-in reminders, widget chips and missions integration are NOT implemented. |
| Checklists | lib/features/checklists/ and repository | Existing checklist/occurrence system; investigate reuse before creating missions. The main shell now passes a navigation refresh signal so the tab reloads when the user returns to it instead of showing stale items. |
| Goals | lib/features/goals/goals_page.dart | CRUD/status/history; inspected editor uses manual progress. |
| Calendar | lib/features/calendar/, calendar_repository.dart, lib/core/domain/calendar_layout.dart | Day timeline, week and month views over routine blocks, obligations, meal plans and executions. Block editor and weekly templates live in lib/features/routine/routine_editor.dart. `Mais → Rotina semanal` (lib/features/routine/weekly_routine_page.dart) edits recurring weekday blocks once with a summary card, animated day cards and an optional transactional example routine (`createSampleWeeklyRoutine`) when empty; the calendar app bar also links there. Week view creates weekday-recurring blocks by default. Optional Google Calendar integration (`lib/core/integrations/google_calendar.dart`, `lib/features/calendar/google_calendar_sheet.dart`): explicit opt-in OAuth with `calendar.events`, Google events shown read-only in day/week/month views, and creation of timed events on a selected day; tokens stay in memory and Google events are never copied into SQLite or widgets. |
| Obligations | lib/core/database/obligations_repository.dart | Recurrence, date exceptions, occurrences, overnight-aware blocks. |
| Studies | lib/features/studies/study_page.dart and study_repository.dart | Subject/topic/session/review/summary methods exist; completeness requires re-audit. |
| Nutrition | lib/features/nutrition/nutrition_page.dart and nutrition_repository.dart | Food catalogue, meal plans, actual consumption, nutrition summaries, planned meal blocks. |
| Habits | lib/features/habits/habits_page.dart and habits_repository.dart | Quantitative habits and date logs. |
| Executions | lib/features/executions/executions_page.dart | Timer, pause/resume, discard/finish, manual execution. |
| Hobbies | lib/features/hobbies/ | Hobby records and sessions. |
| Notes / journal | lib/features/notes/ and lib/features/journal/ | Local notes and date-based journal. |
| Countdown | lib/features/countdowns/ | Countdown surface. |
| Alter egos | lib/features/comparison/, comparison_repository.dart, lib/core/domain/comparison_scoring.dart | Beto vs Alfredo MVP: editable traits, manual check-ins, habit/study-derived evidence, weighted score with coverage. Live projection, no snapshots yet. |
| Android widgets | android/app/src/main/kotlin/com/appguilherme/orva/widgets/, android/app/src/main/res/layout/orva_widget_*.xml, lib/core/domain/widget_snapshot.dart, lib/core/platform/widget_bridge.dart, lib/core/platform/widget_sync.dart | Nine launcher widgets: Hoje, Tarefas, Progresso, Beto vs Alfredo, Metas, Hábitos, Estudos, Agenda and Rotina do Dia (former Rotina). Rotina do Dia mirrors the Home Seu Dia card: planned vs executed time, 24h category ribbon, legend, stats and today's planned entries (routine blocks, obligations and meal plans) with category colors and live "agora" label; it adapts rows to widget height and tapping opens the calendar day (`agenda`). Flutter publishes a versioned, sanitized snapshot through a MethodChannel; native RemoteViews only render it and deep-link into the app. Protected snapshot when app lock is on. Agenda and Rotina highlight the live block with accent color plus the "agora" label; the routine summary admits when only 4 of more blocks are shown. A refresh requested while another is running is queued instead of dropped. Emulator evidence 2026-12-25 (API 37): Orva Hoje and Orva Tarefas registered on the launcher, rendered populated state, refreshed after adding a task/routine block, showed live "ACONTECENDO AGORA" state, and tapping Orva Hoje opened the app; the `agenda` widget route opened CalendarPage. Orva Rotina do Dia (v3.2.0+7) was added at 4×4, rendered the Seu Dia metrics/ribbon/legend/stats and three timeline rows from real records, refreshed on app pause and opened CalendarPage on tap. Populated visual states for the remaining six widgets, live-row state in Rotina do Dia, resize/reboot/lock states remain pending device evidence. |
| Profile | lib/features/profile/ | Local profile/body records; sensitive. |
| Security | lib/features/security/ and lib/core/security/ | PIN/biometric code exists; this is not database encryption. |
| Developer console | lib/features/settings/developer_console_page.dart | Debug diagnostics; review sanitization before adding logs. |

## 3. Gaps observed in the audited tree

- The day/week/month calendar now exists. Drag-and-drop move/resize and immutable history are still missing.
- Google Calendar integration is implemented with a fake-gateway test suite, but live OAuth/API read+create calls were not completed by the agent. On 2026-12-23 the Calendar API was enabled in project `orva-8a92b` (confirmed in the Cloud Console) and the local web popup opened, but Google returned `400 origin_mismatch`; the OAuth Web client still needs the local origins. A later Cloud Console attempt failed with IAM permission errors in the browser session; the Firebase CLI account `modosucesso.on2025@gmail.com` has access to project `orva-8a92b`. On 2026-12-25 the user's screenshots showed the in-app 403 message "Google Calendar API não está ativada" and Google's "app isn't verified" consent warning; the API enablement in `orva-8a92b` and the OAuth test-user audience could not be re-checked by the agent. The calendar banner now offers **Tentar novamente** and the panel explains how to continue past the unverified-app warning in Testing mode. Error mapping distinguishes expired auth, API disabled, insufficient scope and quota. Access tokens are session-only (in memory); reconnecting is required after reload/restart/expiry. The panel pre-initializes Google Sign-In on open and enables Connect only after preparation, so the web popup starts inside the click gesture. Free tier confirmed via Google Workspace API documentation: Standard Tier, no billing account, no charges, throttled at quota limits; Testing-mode OAuth test authorizations expire after 7 days.
- Goal progress in inspected editor is manual; complete aggregation from linked records was not established.
- Android widgets are smoke-validated on an emulator and the Today widget was validated with populated data on 2026-11-17: completing a task in-app refreshed the widget to "1 de 1 tarefas" in v2.1.0. Orva Rotina do Dia was exercised with populated emulator data on 2026-12-25; resize, reboot, lock-mode rendering and populated states/tap destinations for the other six widgets remain pending.
- Android launcher icon now uses an adaptive icon (`mipmap-anydpi-v26/ic_launcher.xml` with vector foreground, #16312E background and monochrome layer). Legacy mipmap PNGs remain for Android 7.x.
- Windows desktop runner exists (`windows/`, branded title/icon) but was not built on the current machine: Flutter reported missing Visual Studio C++ workload and disabled Developer Mode symlink support. The Flutter web/PWA build (`web/`) and `flutter build web --release` work as an alternative on Windows in Chrome/Edge; web manifest and icons use the Orva brand. `scripts/orva_windows.ps1` starts or reuses a local server and opens the browser, and `scripts/create_orva_shortcut.ps1` creates an Orva desktop shortcut (created and launcher checked with `-NoOpen` on 2026-12-23).
- Beto/Alfredo comparison exists as a v1 MVP (queries + UI + tests). Missing: immutable closed-period history, per-trait evidence history view, and any XP/analytics coupling.
- A complete manual + record-derived recurring mission domain was not established. Existing checklists may be reusable but semantics must be reviewed.
- Chama, XP, levels, daily goal, pause/shields and cosmetic unlockables/badges are implemented (v3.3.0+8); see the Progression row. Still missing: mission-driven rewards, full prestige, alternative Android app icons, opt-in reminders and widget chips.
- The Home now has a tested rolling seven-day activity chart and life-area summaries. Historical analytics beyond that, category-distribution charts and period comparison remain incomplete and need metric definitions.
- Home dashboard section visibility is persisted locally; ordering is fixed and there is no generic dashboard builder.
- Ollama, vice tracking, workout tracking, and finance tracking were not found implemented.
- No physical Android-device test evidence was established by this audit.

## 3.1 Validation evidence (2026-12-23)

- `flutter analyze --no-pub`: 0 warnings/errors; pre-existing infos only.
- `flutter test`: 124 tests passed, including checklist refresh, weekly routine, example routine, routine-widget snapshot summary and 11 new Google Calendar mapping/UI/preparation/error tests.
- `flutter build apk --debug --no-pub`: PASS on 2026-12-23 after the Google Calendar integration; includes adaptive icon, the ninth Routine widget and the INTERNET permission used only by the optional integration.
- `flutter build apk --release --no-pub`: PASS on 2026-12-23 for version 3.0.0+5 (release `V3`, asset `Orva-v3.0.0.apk`, debug-key signing as in prior releases); not installed on an emulator or device in this run.
- `flutter build web --release`: PASS on 2026-12-23 after the Google Calendar integration. Chromium QA previously exercised Home, More, weekly routine (create example, delete with confirmation, block editor dialog, templates dialog and save template), persistence and widget snapshot console without errors; for this slice, Chromium opened Calendar → Google Agenda, expanded advanced configuration and observed the graceful error state when the Google popup was cancelled/unavailable. The preview browser harness also intercepts `window.open` (a plain popup test navigated the inspected tab), so the live Google popup could not be verified there. Live Google OAuth consent + Calendar API read/create calls were NOT completed (Calendar API enabled in project `orva-8a92b`; OAuth `origin_mismatch` pending Authorized JavaScript origins).
- Android widget/icon device or emulator lifecycle checks: NOT RUN on 2026-12-23; prior emulator evidence covers the eight v2.2 providers only.
- Native Windows desktop build: BLOCKED by missing Visual Studio C++ workload and disabled Developer Mode symlinks.

## 3.2 Validation evidence (2026-12-25)

- Local version bumped to `3.1.0+6` (not published).
- `flutter analyze --no-pub`: 0 warnings/errors; pre-existing infos only.
- `flutter test --no-pub`: 128 tests passed, including new `test/personalization_test.dart`, the Google Calendar retry/error cases and the Home quick-action persistence case.
- `flutter build apk --debug --no-pub`: PASS; installed over the previous debug build on the `Medium_Phone_API_37.0` emulator with app data and launcher widgets preserved.
- Emulator manual QA (API 37, debug v3.1.0+6): the Seu Dia ribbon showed distinct Lazer (orange) and Estudos (teal) segments, a category legend and the conflict warning; the day-allocation chart used matching category colors; Settings → Oceano changed the brand icon, quick actions, charts and Google sheet after saving; "Personalizar início" enabled the Google quick action and it appeared on Home; explicit actions `NEW_BLOCK`, `NEW_TASK`, `AGENDA` and `GOOGLE_AGENDA` opened the routine editor, the add-today-task dialog, CalendarPage and the Google sheet; the Orva Hoje widget showed live "ACONTECENDO AGORA / Passeio / termina 01:45 / Lazer / 0 de 1 tarefas / Planejado hoje · 2h / Atualizado agora" after pause/resume; Orva Tarefas registered and updated in the same run; the widget picker preview rendered Orva Hábitos and Orva Agenda ("agora" highlight).
- Not verified in this slice: live Google OAuth/Calendar API calls (require the user's real Google consent and Cloud Console access), populated visual states of the remaining seven widget providers, resize/reboot/lock widget states, release APK and web build.

## 3.3 Validation evidence (2026-12-25, Orva Rotina do Dia)

- Local version bumped to `3.2.0+7` (not published).
- `flutter analyze --no-pub`: 0 warnings/errors; 18 pre-existing infos.
- `flutter test --no-pub`: 129 tests passed, including `test/widget_snapshot_test.dart` covering routine rows (routine blocks, obligations and meal plans), category colors, ribbon segments, legend, planned/executed details and snapshot versioning.
- `flutter build apk --debug --no-pub`: PASS; installed on the API 37 emulator.
- Emulator manual QA (API 37, debug v3.2.0+7): Orva Rotina do Dia 4×4 appears in the widget picker and adds to the launcher; with real data it showed "SEU DIA", date, PLANEJADO 2h / "3 blocos · 8% do dia", EXECUTADO 0min / "nenhum registro hoje", the 24h ribbon, Lazer/Estudos legend, "22h livres · 1h por vir · 1 conflito" and timeline rows "00:45 Passeio · Lazer · sem registro", "09:00 Estudar · Estudos · 1h" and "09:00 EstudarEstudos · Estudos · 1h"; it showed "Atualizado agora" after app pause and tapping it opened the Calendar day view. The picker preview initially failed until an unsupported `<View>` element was replaced with a RemoteViews-safe `<TextView>`.
- Not verified in this slice: live-row highlight inside Orva Rotina do Dia on the emulator (the current clock had no live block; unit tests cover the live phase), resize below 4×4, reboot, lock-mode, and release/web builds.

## 3.4 Validation evidence (2026-12-26, Chama / XP / Minha jornada)

- Local branch `feat/gamification`, version `3.3.0+8` (not merged or published). Schema v7 and backup v7.
- `flutter test --no-pub`: 143 tests passed, including new `test/gamification_test.dart` (domain rules, caps/idempotency, reversals, thresholds, streak/rest/shield/pause/auto-shield, unlock persistence, backup v7/v6 upgrade, schema v6→v7 migration, JourneyPage widget render/interaction) and updated backup/palette/widget tests (`test/comparison_test.dart`, `test/personalization_test.dart`, `test/repository_test.dart`, `test/home_widget_test.dart`).
- `flutter analyze --no-pub`: 0 warnings/errors; 18 pre-existing info-level issues (none in the new gamification domain/repository/journey files; settings infos are pre-existing).
- `flutter build apk --debug --no-pub`: PASS (`build/app/outputs/flutter-apk/app-debug.apk`).
- Emulator manual QA (API 37, `Medium_Phone_API_37.0`, debug v3.3.0+8 installed over existing app data): Home rendered the compact Chama chip ("Chama — Sua chama começa com um passo real." + Nível 1) and the Seu Dia card; tapping the chip opened "Minha jornada" with Chama 0 dias, 7-day strip, shield 1 de 2, level 1 0/100 XP, daily goal chips, active-weekday row, auto-shield switch, pause sheet entry, unlockables and badges. Changed daily goal to "2 ações" (snackbar "Meta diária atualizada."); the choice persisted in Settings/Chama after leaving the page. Created priority "Teste chama" and checked it: Home updated to "Chama · 1 dia / Chama acesa hoje." and "1 de 1 tarefas concluídas · 100%"; Minha jornada then showed 1 dia, sábado marked feito, "Hoje: 1 de 2 ações", 1 de 2 escudos and "5 XP no total" (task +5 XP; the 2-action daily goal was not yet met, so no +10 bonus). More showed the "Minha jornada" entry with its description. Settings showed the five original free palettes, Oceano selected, and locked chips "Aurora · Nível 2", "Floresta · Nível 5", "Grafite · Nível 8", "Pêssego · 14 dias de chama"; tapping Aurora kept Oceano selected and showed "Aurora fica disponível em Nível 2." Version footer read "Orva · versão 3.3.0+8". No Flutter/SQLite crash appeared in logcat.
- Not verified on the emulator in this run: manual shield recovery dialog actions, pause start/end UI, backup export/import UI, unlocked palette selection/applying, light theme and large-text states of Minha jornada, widget chip (not implemented), alternative app icons/reminders (not implemented), missions (not implemented), release APK/web builds, physical device. These paths are covered only partially by repository/widget tests where noted; no physical-device evidence exists.

## 4. Documentation discrepancy

The older docs/MASTER_PROMPT_REQUIREMENTS.md described schema version 3 and marked study/nutrition as not started, while inspected code reports schema version 7 and contains the corresponding feature pages/repositories. The old matrix is superseded.

## 5. Required re-audit before work

1. Read current HEAD and branch.
2. Re-read pubspec.yaml and pubspec.lock.
3. Inspect AppDatabase.schemaVersion and full migration strategy.
4. Inspect relevant repositories, providers, pages, and tests.
5. Inspect recent changes and latest CI.
6. Update this document only after verifying facts against code.

## 6. Status vocabulary

- SPECIFIED / NOT IMPLEMENTED: intended behavior exists only in docs.
- PARTIALLY IMPLEMENTED: some behavior exists, but requirements are incomplete.
- IMPLEMENTED / NOT VALIDATED: code exists, required validation is pending.
- IMPLEMENTED / VALIDATED: acceptance checks have evidence.
- BLOCKED: external configuration, platform access, or product decisions prevent completion.

A file existing is not proof of a working feature. CI is not proof of every native lifecycle or device behavior.
