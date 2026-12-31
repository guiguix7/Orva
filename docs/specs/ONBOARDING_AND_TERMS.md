# Feature Specification — Onboarding, Initial Profile and Legal Acceptance

Status: IMPLEMENTED / VALIDATED — released as `v4.2.0` (version `4.2.0+15`, main commit `3468255`). Schema remains v8 and backup format remains v8.

## 1. Product model

Before using Orva, a new user sees a short guided tour, an optional first-run questionnaire and the Terms of Use/Privacy Policy with a required acceptance checkbox. An existing user who already has local data but has not accepted the current terms version sees only the terms gate. No server, account or telemetry is involved.

## 2. Access gate

`lib/core/domain/onboarding.dart` defines `orvaTermsVersion = '1.0'`, `orvaTermsUpdatedAt = '31/12/2026'`, the settings keys and `OnboardingAccess { onboarding, termsOnly, ready }`.

`OrvaRepository.getOnboardingGate()`:

- `terms_accepted_version == orvaTermsVersion` → `ready`.
- Otherwise, `onboarding_completed == '1'` or `hasExistingUserData()` → `termsOnly`.
- Otherwise → `onboarding` (full flow).

`hasExistingUserData()` checks every backup table except `settings` for any row, non-empty profile settings, or a non-empty `user_name`. Fresh test databases are empty, so they receive the full flow.

`OrvaApp` renders the gate before lock/MainShell:

- `onboarding` → `OnboardingFlow(mode: full)`.
- `termsOnly` → `OnboardingFlow(mode: termsOnly)`.
- `ready` → existing lock/MainShell path.

Widget bootstrap, route handling and lifecycle background sync (`_reconcileProgression`, `_widgetSync.refresh`) run only when the gate is `ready`, so no progression, widget or route work runs before acceptance.

## 3. Full onboarding flow (7 pages)

1–5. Tour pages with a place badge, title, body and bullets:

1. Boas-vindas / Hoje (command center, records, honest progress).
2. Agenda (time blocking, week/month, Google optional).
3. Checklists e Metas.
4. Rotina, Estudos, Perfil e Mais (where features live).
5. Privacidade, backup e bloqueio (local-first, no telemetry).

The tour can be skipped with "Pular tour". Page 6 is the questionnaire. Page 7 is the terms page.

### Questionnaire (all fields optional)

- **Nome:** "Como você quer ser chamado?", up to 80 characters; saved in `user_name` and `profile_name`.
- **Idade:** integer 1–120; saved in `profile_age_years`.
- **Peso:** kg, comma or dot decimal, >0 and ≤1000; saved as one local `weight_entries` row with note `Informado no início do app`.
- **Gênero:** options from `orvaGenderOptions` (`lib/core/domain/profile_options.dart`), shared with Perfil.
- **Cor do app:** only the five free palettes; selecting a palette updates a local preview. Locked palettes are not offered.

Invalid values show inline validation and block advancing. `Perfil` shows "Idade informada no início: X anos" when no birth date is set.

## 4. Terms page

- Opens the bundled **Termos de Uso** and **Política de Privacidade** (`lib/features/onboarding/legal_documents.dart`) in `LegalDocumentPage`. Documents are readable offline and also linked from `Mais → Sobre o Orva`.
- Required checkbox: "Li e aceito os Termos de Uso e a Política de Privacidade." with the version/date subtitle.
- "Aceitar e começar" stays disabled until the checkbox is marked.
- `termsOnly` mode shows "Antes de continuar", explains that local data already exists, offers the same documents/checkbox, and does not show the questionnaire or touch records.
- `completeOnboarding()` and `acceptTerms()` are transactional and validate input (name length, age range, weight range, known gender, free palette, non-empty terms version). `completeOnboarding()` writes `terms_accepted_version` and `onboarding_completed = '1'`; `acceptTerms()` writes only those two flags.
- After success the gate, accent and user-name providers are invalidated, the selected accent is applied, and widget bootstrap runs.

## 5. Storage and backup

No schema migration or backup format change:

- `settings`: `terms_accepted_version`, `onboarding_completed`, `user_name`, `profile_name`, `profile_age_years`, `profile_gender`, `accent_palette`.
- `weight_entries`: optional first weight record.
- `settings` already belongs to the v8 backup; `PRIVACY.md` and the in-app policy describe the local storage and export behavior.

## 6. Layout, motion and accessibility

- Uses `OrvaMotion.resolve` for page transitions and respects reduce-motion.
- Bottom actions stack vertically on narrow widths (`maxWidth < 360`) and render in a row on wider screens; terms-only mode uses a full-width primary action.
- `PopScope` moves back one onboarding page before leaving; buttons have semantic labels; the 5-step tour fits 320px-wide screens without overflow (covered by test).

## 7. Out of scope

- No account, cloud sync, remote terms acceptance, telemetry, analytics or age verification.
- No schema/backup version bump and no new protected tables.
- No editing of the accepted legal version in the UI; a future material change must increment `orvaTermsVersion` to require a new acceptance.

## 8. Validation evidence

- `dart format --output=none --set-exit-if-changed` PASS for changed Dart files.
- `flutter analyze --no-pub`: 0 errors/warnings (73 pre-existing informational diagnostics).
- `flutter test --no-pub`: 178 tests passed, including `test/onboarding_test.dart` (6 repository/gate/backup cases + 5 widget cases) and existing About page tests.
- `flutter build apk --debug --no-pub`: PASS.
- `flutter build web --release --base-href /Orva/ --no-pub`: PASS.
- Emulator QA (Android API 37, `Medium_Phone_API_37.0`): upgrade over 4.1.0+14 data showed only the terms gate, accepted, preserved existing data and opened Home; fresh install after `pm clear` showed the tour, questionnaire, terms gate, applied Ana/Feminino/32 anos/68.5 kg/Oceano, opened Home and persisted across relaunch; About and Perfil displayed the saved data and legal document links; no Flutter/FATAL exception in logcat.
- Release `v4.2.0`: asset `Orva-4.2.0.apk`, GitHub release <https://github.com/guiguix7/Orva/releases/tag/v4.2.0>; CI validation run `52886972695` and Deploy web/PWA run `52886972524` succeeded; the release APK installed and rendered Home on the API 37 emulator.
- Not verified: physical device, iOS/macOS/Linux/Windows native builds, live Google OAuth/Calendar API, screen-reader (TalkBack/VoiceOver) manual pass.
