<p align="center">
  <img src="docs/assets/orva-logo.png" alt="Orva" width="380">
</p>

<p align="center">
  <strong>Private-by-default personal growth, grounded in real records.</strong><br>
  Plan your time. Track what actually happened. See honest progress — all on your device.
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.13%2B-0175C2?logo=dart&logoColor=white">
  <img alt="Android" src="https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white">
  <img alt="Local-first" src="https://img.shields.io/badge/local--first-offline-2F5D57">
  <a href="https://github.com/guiguix7/Orva/actions/workflows/flutter-validation.yml"><img alt="Flutter validation" src="https://github.com/guiguix7/Orva/actions/workflows/flutter-validation.yml/badge.svg?branch=main"></a>
</p>

## What is Orva?

Orva is a local-first personal growth system built with Flutter. It connects daily
planning, real activity records, goals, habits, hobbies, studies, notes and a
behavioral self-comparison into one quiet command center.

It is **not** a social network, a medical authority or a productivity scoreboard.
The product follows a few non-negotiable principles:

- **Evidence before appearance.** Every metric comes from a real record or is
  clearly marked as manual input.
- **Planned time is not completed time.** Execution requires an actual record.
- **One source of truth.** A fact is stored once and projected where it is needed.
- **Local-first and private.** Core flows work offline and require no account.
- **Honest empty states.** Missing data is unknown, not failure.
- **User agency.** No shame, no diagnosis, no compulsive tracking.

## Screenshots

| Home | Calendar | Android widget |
|:---:|:---:|:---:|
| <img src="docs/assets/home.png" width="260" alt="Orva home"> | <img src="docs/assets/calendar.png" width="260" alt="Orva calendar"> | <img src="docs/assets/widget.png" width="260" alt="Orva widget"> |

## Features

| Area | What it does |
|---|---|
| **Home** | Daily command center: planned vs. executed time, 24h ribbon, next activity, day timeline, priorities, day-allocation chart, weekly hobbies, habit consistency, goals and study evidence. |
| **Calendar & time blocking** | Day, week and month views over routine blocks, obligations, meals, real executions and optional Google Calendar events. Overlap detection, overnight intervals and free-time calculation. |
| **Google Calendar (optional)** | Connect your own Google account to show events from the primary calendar in day, week and month views and create events on a selected day. Uses the free Google Calendar API Standard Tier; no backend, subscription or billing account. |
| **Weekly routine** | `Mais → Rotina semanal`: write weekday blocks once and they repeat every week, with templates, editing, deletion and an optional example routine from the empty state. |
| **Checklists** | One-off lists, daily/specific-weekday recurrence and reusable templates; per-occurrence completion and history. The tab refreshes when you return to it. |
| **Habits** | Quantitative habits with custom units, active weekdays and a rolling 7-day consistency view. Habits 2.0 adds build/reduce type, weekly target, pause and a monthly calendar history derived from real logs. |
| **Goals** | Progress history, categories, deadlines, parent goals, completion, reopening and archiving. Intelligent goals add priority, milestones and automatic progress linked to habits, studies, checklists or missions. |
| **Hobbies** | Weekly targets and real session records, with weekly totals on Home. |
| **Studies** | Subjects, topics, sessions and reviews, feeding study evidence on Home. |
| **Nutrition** | Food catalogue, planned meals and recorded consumption. |
| **Notes & journal** | Local notes with tags and search; one journal entry per date with optional mood. |
| **Weekly review** | `Mais → Revisão semanal`: Monday-first report from real records (planned vs executed time, habits, studies, missions, checklists, active days, goals, category distribution), previous-week comparison, evidence-based suggestions and a saved three-question reflection. |
| **Shopping list** | Single local shopping list with optional quantity, done checkbox, delete and clear-bought action. |
| **Alter egos** | Fixed Beto-vs-Alfredo comparison with explicit periods, weighted traits, manual check-ins and habit/study-derived evidence. |
| **Android widgets** | Nine launcher widgets (Today, Tasks, Progress, Beto vs. Alfredo, Goals, Habits, Studies, Agenda, Routine) rendered from a sanitized, versioned snapshot. |
| **Missions & progression** | Manual and record-integrated missions, local XP ledger, levels, Chama streaks, cosmetic unlockables and optional local reminders. Includes reusable mission templates using the same mission engine. |
| **Behaviors (private)** | `Mais → Comportamentos`: private tracking for behaviors you want to reduce, limit or avoid, with separate urges and occurrences, frequency/trigger analysis and no XP, Chama, widget or notification exposure. |
| **Backup & lock** | Versioned JSON export/import inside a transaction, local PIN/biometric lock and sanitized diagnostics. |
| **About Orva** | `Mais → Sobre o Orva`: current version, expandable release notes, automatic web-update explanation, GitHub repository link, web/PWA link, legal documents (Termos de Uso and Política de Privacidade) and credits (developed by Guilherme Andraz), with entrance and expand animations that respect reduce-motion settings. On Android, `Atualizações do Orva` checks the latest GitHub release and can download the APK and open the system installer without leaving the app. |
| **Onboarding & terms** | First launch presents a 5-step guided tour of the main areas, an optional questionnaire (display name, age, weight, gender and one of the five free accent colors) and the Terms of Use/Privacy Policy with a required acceptance checkbox before the app unlocks. Existing users without acceptance see only the terms gate, without touching their records. Legal documents can be reopened anytime from `Mais → Sobre o Orva`. |

> Android launcher widgets, alternative launcher icons and local reminders are
> Android-only. Web, iPhone, macOS, Linux and Windows run the same local-first
> core (planner, checklists, goals, habits, calendar, studies, nutrition,
> missions/XP and backup). Cloud sync and AI-assisted features are not currently
> shipped; remaining work and known limitations are tracked in
> [`docs/product/ROADMAP.md`](docs/product/ROADMAP.md) and the
> [verified repository snapshot](docs/agents/CURRENT_STATE.md).

## Tech stack

| Layer | Choice |
|---|---|
| UI | Flutter, Material 3, custom Orva theme and design tokens |
| State | Riverpod (`flutter_riverpod`) |
| Persistence | Drift over local SQLite, explicit schema and migrations |
| Dates | `intl` with `pt_BR` locale |
| Backup | `file_picker`, `cross_file`, `share_plus` |
| Security | `local_auth` for biometrics; local PIN flow |
| Optional cloud | Firebase Core/Auth and Google Sign-In + Google Calendar API REST v3, initialized opportunistically and only connected with explicit opt-in |
| Platform | Android (primary, with MethodChannel launcher widgets, app icons and reminders), iOS, macOS, Linux, Windows and Flutter web/PWA from one Dart/Flutter codebase |
| Web database | Drift over SQLite compiled to WebAssembly (`web/sqlite3.wasm` and `web/drift_worker.js`), stored in the browser |

No code generation is required: the Drift schema and migrations live in
`lib/core/database/app_database.dart`, currently at schema **v11**. Backups use
format **v11** (47 tables) and include in-memory compatibility upgrades for v3–v10 exports.

## Requirements

- **Flutter SDK** with Dart **3.13.5 or newer** (`environment.sdk: ^3.13.5`).
- **Android SDK** with an emulator or device. The app uses `minSdk 24`
  (Android 7.0), `targetSdk 36` and **Java 17**.
- For iOS/macOS builds: a Mac with Xcode and CocoaPods/Swift Package Manager
  (Flutter 3.47 uses Swift Package Manager); builds must run on macOS.
- For Linux builds: a Linux host with `clang`, `cmake`, `ninja-build`,
  `pkg-config`, `libgtk-3-dev` and `liblzma-dev`.
- For native Windows builds: Visual Studio with the **Desktop development with
  C++** workload and Windows **Developer Mode** (needed for plugin symlinks).
- Optional: a local Firebase configuration if you want to exercise the optional
  authentication scaffolding. The app still starts without it.

Check your environment:

```bash
flutter doctor
```

## Getting started

```bash
git clone https://github.com/guiguix7/Orva.git
cd Orva

flutter pub get
flutter analyze
flutter test

# Run on a connected device or emulator
flutter run
```

Build an Android APK:

```bash
flutter build apk --debug     # development
flutter build apk --release   # release APK
```

Build and run on the other platforms (use the matching host OS):

```bash
# Web / PWA (build outputs to build/web; serve over HTTP, not file://)
flutter run -d chrome
flutter build web --release

# iOS (on macOS with Xcode)
flutter build ios --release --no-codesign

# macOS (on a Mac)
flutter run -d macos
flutter build macos --release

# Linux (on a Linux host)
flutter run -d linux
flutter build linux --release

# Windows (needs Visual Studio C++ workload + Developer Mode)
flutter run -d windows
flutter build windows --release
```

No single machine can build every target: iOS/macOS need Xcode on macOS, Linux
needs a Linux toolchain, and Windows needs Visual Studio. The web build works
on any host with Flutter and Chrome.

### Platform behavior

- The local-first core (SQLite via Drift, all planning/record pages, missions,
  XP and JSON backup) works on Android, iOS, web, macOS, Linux and Windows.
- Android-only native features (nine launcher widgets, alternative app icon
  aliases and local reminders) are hidden or explained in the UI on other
  platforms; they do not block the core app.
- PIN lock works everywhere. Biometric unlock depends on `local_auth` platform
  support and enrolled biometrics (Android, iOS, macOS, Windows); web and Linux
  fall back to the PIN.
- Google Calendar is optional and needs `google_sign_in` support plus OAuth
  configuration for the platform/host; failure shows a message and never blocks
  local features.
- On desktop and web, backup export opens a save dialog (or downloads
  `orva-backup.json` on web); Android and iOS use the system share sheet.

To open the local web build with one click, run the launcher or create a
desktop shortcut named **Orva** (starts the local server when needed and opens
the browser):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\orva_windows.ps1
powershell -ExecutionPolicy Bypass -File scripts\create_orva_shortcut.ps1
```

Run the integration flow (create, read and delete a note):

```bash
flutter test integration_test/app_flow_test.dart
```

All commands are run from the repository root. Current releases are published on the
[GitHub Releases page](https://github.com/guiguix7/Orva/releases). The web/PWA build is
published automatically at <https://guiguix7.github.io/Orva/> on every push to `main` by
[`.github/workflows/deploy-web.yml`](.github/workflows/deploy-web.yml), which builds with
`--base-href /Orva/` and deploys through GitHub Pages Actions. Use it in a browser,
including on iPhone via Safari (Compartilhar → Adicionar à Tela de Início). If an older
version appears after an update, reload the page once to refresh the PWA service worker.

### Google Calendar (optional, free)

Calendar → Google Agenda icon opens the optional integration. It reads events
from the user's primary Google Calendar and creates events on the chosen day
using the REST v3 API with the narrow `calendar.events` scope. No backend,
subscription, paid SDK or Google Cloud Billing account is required.

- **Cost:** Google Workspace APIs run on the **Standard Tier**, enabled by
default at no cost for Cloud projects; usage on this tier never produces charges
on a Google Cloud bill and no credit card is required. Limits are 10,000
requests/minute per project and 600 requests/minute per user per project; excess
requests are throttled, not billed. OAuth consent configuration is free. A
publicly distributed app requesting the sensitive `calendar.events` scope may
need Google's free verification; while the consent screen is in **Testing** mode,
only listed test users (up to 100) can connect and their authorizations expire
after 7 days. The user can reconnect from the app when that happens.
- **Sources:**
  [Google Calendar API quotas](https://developers.google.com/workspace/calendar/api/guides/quotas),
  [Workspace API usage tiers](https://developers.google.com/workspace/guides/quota-usage-tiers),
  [Calendar API scopes](https://developers.google.com/workspace/calendar/api/auth),
  [OAuth app audience](https://support.google.com/cloud/answer/15549945).
- **Default credentials:** the app ships a public Web OAuth client ID from the
existing Orva Firebase project (`orva-8a92b`). OAuth client IDs are public
identifiers, not secrets. It can be replaced at runtime in
`Google Agenda → Configuração avançada` or at build time with
`--dart-define=GOOGLE_OAUTH_CLIENT_ID=...`.
- **One-time Google Cloud setup (free):**
  1. Enable the Google Calendar API in the project:
     <https://console.cloud.google.com/apis/library/calendar-json.googleapis.com?project=orva-8a92b>.
  2. In Google Auth Platform → Clients (or APIs & Services → Credentials), open
     the Web OAuth client
     (`273385324967-s31rj96m8qjc6rbg9qbt0t2nk900fchs.apps.googleusercontent.com`),
     and add `http://localhost:8080` and `http://127.0.0.1:8080` (no trailing
     slash) to the authorized JavaScript origins used by the local web build.
     Alternatively, create your own Web client and paste its ID in
     Configuração avançada.
  3. If Google Auth Platform asks to configure the OAuth consent screen, choose
     **External**, fill in app name and support email, and under **Audience**
     add your own Google account as a test user (free; up to 100 test users in
     Testing mode). While the project stays in Testing mode, Google shows an
     "app isn't verified" warning: tap **Avançado → Acessar projeto (não seguro)**
     to continue with the test account.
  4. For Android debug builds, add the signing SHA-1 fingerprint to an Android
     OAuth client for `com.appguilherme.orva` in the same project.
- **Session behavior:** the panel pre-initializes Google Sign-In when it opens
and disables **Conectar** until preparation finishes, so the click opens the
Google popup inside the user gesture without a blocking wait. The access token
is kept only in memory; after reloading the web page, restarting the app or when
the ~1 hour token expires, tap **Conectar Google Agenda** again. Google events
are fetched only for the visible period, split at local midnight, never copied
into SQLite and never shown in Android widgets. Disconnecting clears the session
and revokes cached tokens.

### Personalization and shortcuts

- **First-run color:** the onboarding questionnaire offers the five free palettes and applies the chosen accent immediately after the terms are accepted. Other palettes stay locked behind progression.
- **Accent palettes:** Settings → Aparência offers five local accents
  (Esmeralda, Terracota, Ouro, Oceano and Ameixa) applied to buttons, charts,
  calendar highlights and brand surfaces. Theme mode stays independent (light,
  dark, system or automatic by time); nothing leaves the device.
- **Home quick actions:** Home → customize icon lets the user show, hide and
  reorder the quick action bar (Bloco, Tarefa, Registro, Hábito, Agenda and the
  optional Google shortcut). The order is stored in the local `home_quick_actions`
  setting.
- **Android launcher shortcuts:** long-press the Orva icon to open **Novo bloco**,
  **Nova tarefa**, **Agenda** or **Google Agenda** directly. Shortcuts reuse the
  same validated in-app routes as the home-screen widgets.
- **Category colors:** planned time uses one semantic color per category across
  the Seu Dia ribbon, its legend, the day-allocation chart, the timeline and the
  calendar. On the dark hero surface the ribbon uses brighter tones so segments
  are not camouflaged.

## Project structure

```text
lib/
├── main.dart                 # bootstrap, locale, optional Firebase, error zone
├── app.dart                  # shell, navigation and widget sync lifecycle
├── core/
│   ├── database/             # Drift schema, migrations and repositories
│   ├── domain/               # pure calculations (home, calendar, comparison…)
│   ├── platform/             # widget bridge and snapshot synchronization
│   ├── security/             # local lock and access control
│   ├── theme/                # colors, typography, spacing and motion tokens
│   ├── widgets/              # shared Orva UI components
│   └── logging/              # local, sanitized diagnostics
├── features/
│   ├── home/                 # command center and quick actions
│   ├── calendar/ routine/    # time blocking, weekly routine, templates
│   ├── checklists/           # lists, occurrences and history
│   ├── goals/ habits/ hobbies/
│   ├── studies/ nutrition/
│   ├── notes/ journal/ quotes/
│   ├── comparison/           # Beto vs. Alfredo
│   ├── executions/ countdowns/
│   ├── obligations/          # recurring obligations and exceptions
│   ├── onboarding/           # first-run tour, questionnaire, legal docs and gate
│   ├── about/                # About Orva and legal document links
│   └── settings/ profile/ security/
android/                      # Android host, widgets, layouts and resources
ios/                          # iOS Runner, Xcode project and Orva icons
macos/                        # macOS Runner, sandbox entitlements and Orva icons
linux/                        # Linux GTK runner (APPLICATION_ID com.appguilherme.orva)
web/                          # PWA shell, manifest, icons and SQLite wasm
windows/                      # Windows desktop runner and resources
scripts/                      # Windows launcher and desktop-shortcut helper
test/                         # unit and widget tests
integration_test/             # on-device flow tests
docs/                         # product, architecture, specs and assets
assets/branding/              # vector logo and mark
```

## Data and privacy

- Data lives in a **local SQLite database** on the device. There is no account
  requirement, cloud sync or telemetry in the core flows.
- First-run onboarding data (display name, age, weight, gender and chosen free accent color) and the accepted legal version are stored locally as normal settings/weight records and included in user-exported backups. Accepting the terms happens entirely on the device and sends nothing to a server.
- Journal, notes, health, nutrition and behavioral records are never written to
  logs, widgets or notifications.
- Google Calendar is opt-in. Only after the user connects does Orva read events
  for the visible range and send a new event when the user confirms creation.
  OAuth tokens stay in memory; Google events are not stored in SQLite, backups,
  logs or widgets. See [`PRIVACY.md`](PRIVACY.md).
- Android widgets render a **sanitized snapshot**; when the app lock is enabled,
  sensitive content is withheld.
- **SQLite is not encrypted at rest.** The PIN/biometric lock protects access to
  the app, not the database file. Do not describe it as encryption.
- Backup import validates the format/version, confirms the replacement and runs
  inside a transaction; any failure rolls back.

Read [`PRIVACY.md`](PRIVACY.md) and [`SECURITY.md`](SECURITY.md) for the full
policy and how to report a vulnerability.

## Quality and validation

```bash
dart format .
flutter analyze
flutter test
flutter build apk --debug
```

CI runs dependency resolution, a non-mutating Dart format check on changed
Dart files, static analysis, the test suite and an Android debug build
(`.github/workflows/flutter-validation.yml`). The separate
`.github/workflows/deploy-web.yml` workflow builds the web/PWA release and
deploys it to GitHub Pages on every push to `main`; GitHub Pages must use the
`GitHub Actions` source. Existing formatting debt is addressed incrementally
instead of rewriting unrelated source files in CI. Analyze must have **no
errors or warnings**; informational diagnostics are non-blocking. Native
iOS/macOS/Linux/Windows builds require their host toolchains. The workflow
badge above shows the latest validation status for `main`.

Schema changes require forward, non-destructive migrations plus tests for old
schemas, rows, constraints and backup compatibility. Widget changes require a
native build and emulator/device lifecycle checks.

## Documentation

| Document | Purpose |
|---|---|
| [`docs/product/PRODUCT_VISION.md`](docs/product/PRODUCT_VISION.md) | Product direction and principles |
| [`docs/product/ROADMAP.md`](docs/product/ROADMAP.md) | Priorities and future phases |
| [`docs/agents/CURRENT_STATE.md`](docs/agents/CURRENT_STATE.md) | Verified repository state |
| [`docs/specs/`](docs/specs/) | Feature behavior contracts |
| [`docs/quality/DEFINITION_OF_DONE.md`](docs/quality/DEFINITION_OF_DONE.md) | Acceptance gates |
| [`docs/architecture/ACTIVITY_AND_PROGRESS_ARCHITECTURE.md`](docs/architecture/ACTIVITY_AND_PROGRESS_ARCHITECTURE.md) | Activity/progress model |

## Contributing

Contributions are welcome. Read [`CONTRIBUTING.md`](CONTRIBUTING.md) before opening
an issue or pull request, and follow the [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md).

In short: keep changes small and testable, preserve user data, never weaken
privacy, and run the checks above before submitting.

## License

No open-source license has been published for this repository yet. Until one is
added, the code is available for viewing and personal evaluation only; do not
redistribute or reuse it commercially without the author's permission.
