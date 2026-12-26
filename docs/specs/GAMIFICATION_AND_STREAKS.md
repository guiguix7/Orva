# Feature Specification — Chama (Streak), XP, Levels and Unlockables

Status: IMPLEMENTED / VALIDATED (core v1 and deferred extras, 2026-12-26, local v3.5.0+11; features validated at v3.4.1+10). Chama, XP/levels, cosmetic unlockables, pause mode, automatic shields, schema v8, backup v8, "Minha jornada", Home chip and locked palette gating are implemented; Phase 2 extras (alternative app icons, opt-in reminders, optional widget chip), Phase 3 mission XP and action XP feedback are implemented and covered by tests; see sections 12 and 13. Full prestige/achievements remain future work.
Related: `docs/specs/MISSIONS_AND_GAMIFICATION.md` (missions, XP, achievements, prestige foundation), `docs/product/PRODUCT_VISION.md`.

## 1. Product idea

Add a game-inspired progression layer to Orva that rewards real, recorded behavior and makes consistency visible without shame, punishment, social pressure, or pay-to-win mechanics.

The layer has three parts:

1. **Chama** — a daily streak that grows when the user records at least one real action. It is gentle: rest days, earned shields, and honest recovery replace punishment.
2. **XP and levels** — experience points from completed actions feed a level curve. XP measures progression in Orva, not the user's worth or productivity.
3. **Unlockables** — cosmetic personalization (accent palettes, card styles, titles, badges, app icons) unlocks through levels and consistency. Core app features are never locked.

User-facing language is Brazilian Portuguese. Suggested names: **Chama** (streak; flame icon), **Minha jornada** (progress screen), **Desbloqueios** (cosmetics). The mechanic may be called "foguinho" in informal copy, but the interface label should stay "Chama" to match Orva's "sophisticated, not childish" tone.

## 2. Research references and what to copy or reject

| App | What works | What Orva should copy | What Orva should reject |
|---|---|---|---|
| Duolingo | Streak = consecutive days completing a lesson; one lesson is enough to extend it; daily goal was separated from the streak after high goals reduced streak retention; streak freeze gives planned slack; milestones and badges; new users start with freezes and light their own streak | One simple daily action extends the Chama; keep the daily goal separate and optional as an XP bonus; give free shields and let the user actively light/start the streak; celebrate milestones; preserve longest streak | Loss-framed reminders, streak-count inflation, leagues/leaderboards (Orva is local-first), purchase of streak protection |
| Todoist Karma | Points from completing tasks, self-set daily/weekly goals, and streaks; eight named levels 0–50,000 points; points get harder at higher levels | XP from completed actions; self-set daily goal; progressive levels with a transparent curve | Losing points for overdue tasks; rewarding task creation alone (overplanning is not execution) |
| Habitica | Full RPG: avatar, gear, pets, quests, XP, gold; strong sense of progression | Cosmetic identity and visible progression | Missed Dailies cost HP; at zero HP the user loses a level, gold, and gear. Orva must never punish misses or lose earned progress |
| Finch | Gentle self-care loop; no-punishment philosophy; free streak repair saver earned by consistency (max 2); Pause Mode preserves streak and hides goals | Auto-earned shields (max 2), pause mode (phase 2), non-shaming copy | Streak from merely opening the app; Orva must require a real recorded action |
| Streaks | Per-task schedules; non-daily tasks stay safe on days off; shows best streak and completion stats | Weekly rest days that never break the Chama; show longest streak | Rigid all-or-nothing "chain" pressure |
| Forest | One focus session grows a tree; completed sessions are clear evidence of effort | Reward only completed real records; make effort visible | Killing the tree when the user leaves; Orva must not punish discarded or interrupted attempts |

Research cautions:

- Expected tangible rewards tied to behavior can reduce intrinsic motivation, while informational feedback ("you completed this") supports competence. Unlockables must stay cosmetic and secondary; XP must never replace or alter the user's own goals.
- A broken streak can reduce return after a miss. Recovery must be the default experience: keep the longest streak visible, use neutral language, and never send "you will lose everything" messages.
- Duolingo's own change to require only one lesson per day for the streak shows that a high daily barrier weakens habit formation. Chama must need one real action only.

Primary sources:

- Duolingo Help Center, "What is a streak?": https://www.duolingo.com/help/what-is-a-streak
- Duolingo Blog, "Improving the streak" (one-lesson rule, daily goal separation): https://blog.duolingo.com/improving-the-streak
- Duolingo Blog, "The Duolingo Streak Uses Habit Research" (streak freeze / slack): https://blog.duolingo.com/how-duolingo-streak-builds-habit
- Duolingo Help Center, "What are leaderboards and leagues?": https://www.duolingo.com/help/leaderboards-and-league
- Duolingo Blog, "How to Earn Achievement Badges": https://blog.duolingo.com/achievement-badges
- Appservatory, "Duolingo gamification: the streak and onboarding explained": https://appservatory.com/case-studies/duolingo
- Todoist Help Center, "Introduction to Karma": https://www.todoist.com/help/todoist/features/introduction-to-karma-OgWkWy
- Habitica FAQ: https://habitica.com/static/faq
- Finch Help Center, "Understanding Streaks" (repairs, Pause Mode): https://help.finchcare.com/hc/en-us/articles/37780736136205-Understanding-Streaks
- Finch Help Center, "Pause Mode": https://help.finchcare.com/hc/en-us/articles/37936144770701-Pause-Mode
- Streaks app: https://streaks.app/
- ACM TOCHI, "Self-Determination Theory and HCI Games Research": https://dl.acm.org/doi/full/10.1145/3673230

## 3. Chama (daily streak)

### 3.1 Eligibility — evidence, not app opens

A local date counts as **active** when at least one eligible real action is recorded for that date:

- a checklist occurrence item is completed;
- a habit log reaches its target (target = configured target; if the habit has no target, a positive quantity);
- a finished/recorded execution of at least 10 minutes is saved (excluding executions linked to study or hobby, to avoid double reward);
- a study session of at least 15 minutes is saved;
- a hobby session of at least 15 minutes is saved;
- an obligation occurrence is marked completed;
- a goal is marked completed (one eligible action on the completion date).

Not eligible: app opens, page views, creating or editing plans, creating goals, adding tasks, recomputing totals, journal entries, mood/check-ins, weight/body records, nutrition logs, or any private note content. Journaling and sensitive records stay outside progression on purpose.

If several eligible actions happen on one day, the day still counts once for the Chama (XP caps apply separately).

### 3.2 Day states

Each local date is resolved into one state:

| State | Meaning | Counts toward streak? | Breaks streak? |
|---|---|---|---|
| `active` | At least one eligible action | Yes (+1) | No |
| `rest` | Weekly rest day configured before that day started | No | No |
| `shielded` | Missed active day covered by a shield on user confirmation | Yes (as a protected active day) | No |
| `paused` | Day inside a user-started pause window (phase 2) | No | No |
| `missed` | Active day without eligible action and without protection | No | Yes, unless recovered |

### 3.3 Rules

- **Start:** the first eligible action creates the streak at 1. A swipe or explicit tap is not required, but the first celebration invites the user to "acender" the Chama. No flame is shown as lost before the user ever starts.
- **Current streak:** number of counted days in the current continuous run. Rest days, paused days, and days before the streak started are skipped, not counted. A shielded day counts as an active day.
- **Today:** on an active day with no action yet, show the current count and a neutral prompt ("Um passo hoje mantém sua chama"). Today never counts as missed until the local day ends. At local midnight, an unresolved active day counts as recoverable, not yet broken; the next open resolves recovery.
- **Weekly rest days:** user picks days of the week that do not require an action (at least one active day must remain; default all seven active). Rest days are configured prospectively: changing them does not rewrite past days.
- **Shields (escudos):**
  - Start with 1 shield.
  - Earn 1 more when the current streak reaches each multiple of 7 (7, 14, 21, ...), capped at 2 held shields. At the cap, the earned shield is not banked.
  - A shield covers exactly one missed active day. On recovery, only offer shields if the held count covers all missed active days since the last active day; otherwise the streak restarts and the shields are kept for the future.
  - Apply a shield only after user confirmation (or an explicit "proteger automaticamente" setting, off by default). The recovery prompt is gentle: "Faltou 1 dia. Você tem um escudo. Quer usar para manter sua chama?" with "Usar escudo" and "Recomeçar".
  - Do not consume a shield when it cannot save the streak.
- **Break:** when the streak breaks, reset current to 0 (or 1 on the next eligible action), keep `longest_streak`, and show: "Sua chama recomeçou. Sua maior sequência foi 12 dias." No penalty, no XP loss, no removed unlocks. XP earned on real actions stays.
- **Pause mode (phase 2):** user chooses a pause window (1–30 days). While paused, no action is required, the Chama is shown as paused, the streak count does not increase, and days are not counted as missed. Can end early. No hard yearly limit; local-only app, no competition. Does not award XP or shields.
- **Milestones:** 3, 7, 14, 30, 60, 100, 365 counted days. Celebrate once per milestone with a small, dismissible message and badge/title unlock. No repeated pressure. Longest streak is always visible in "Minha jornada".
- **Day boundary and timezone:** use the user's local calendar date through the centralized date helper already used by Orva. Do not use UTC day boundaries. A record counts for its stored `reference_date` / `session_date` / `log_date` / `occurrence_date` (existing local-date fields). Retroactive records are allowed by the app's normal flows and count on their evidence date; caps and unique keys prevent duplicate farming. Changing the device clock must not grant extra actions because rewards derive from source records, not clock ticks.
- **Home surface:** compact chip near the Home greeting/hero with flame icon + current count (or "Chama" before first action). Tapping opens "Minha jornada". The Seu Dia hero remains the visual priority. No streak data in widgets in phase 1.

### 3.4 Copy (pt-BR)

- Not started: "Sua chama começa com um passo real."
- Active day pending: "Um passo hoje mantém sua chama."
- Active day done: "Chama acesa hoje."
- Rest day: "Hoje é dia de descanso. Sua chama fica protegida."
- Paused: "Chama pausada até 28/12. Aproveite o descanso."
- Recovery with shield: "Faltou 1 dia. Você tem 1 escudo. Quer usar para manter sua chama?"
- Broken: "Sua chama recomeçou. Sua maior sequência foi 12 dias. Isso continua seu."
- Level up: "Nível 5 · Constância. Você desbloqueou a paleta Floresta."
- Unlock preview: "Disponível no nível 5" / "Conquiste 7 dias de chama".

Avoid: "última chance", "você vai perder tudo", "não abandone", "falhou", "preguiçoso", countdowns of doom, red failure marks, and notifications blaming the user.

## 4. XP and levels

### 4.1 XP sources and caps

XP is stored as an append-only ledger with idempotent source keys. It is separate from the Beto/Alfredo score. XP is never spent; unlockables are direct rewards and do not use a paid or virtual currency.

| Source | XP | Per-source daily cap | Streak eligible |
|---|---:|---:|---|
| Checklist occurrence item completed | 5 | 5 items (25 XP) | Yes |
| Habit reaches daily target | 10 | 2 habits (20 XP) | Yes |
| Execution saved/completed, >= 10 min, not linked to study/hobby | 20 | 2 executions (40 XP) | Yes |
| Study session >= 15 min | 15 | 2 sessions (30 XP) | Yes |
| Hobby session >= 15 min | 10 | 1 session (10 XP) | Yes |
| Obligation occurrence completed | 10 | 1 obligation (10 XP) | Yes |
| Daily goal met (chosen number of eligible actions) | 10 | 1 (10 XP) | No (bonus only) |
| Goal marked completed | 50 | One-time per goal, outside repeatable cap | Yes |

- Overall repeatable daily cap: 150 XP (the per-source caps sum to at most 145 XP/day with the daily-goal bonus, so the overall cap is a guardrail for future sources). One-time goal completion is recorded separately.
- **Daily goal:** user chooses 1–5 eligible actions (default 1), stored with the progression settings. It is an optional bonus and never required to keep the Chama. Count awarded action events on that date (not XP). Show progress as "2 de 3 ações hoje".
- No XP for app opens, page views, creating plans/tasks/goals, edits, recalculations, journaling, health/body/nutrition data, or duplicate repeats. No negative XP for missed days.
- If the daily XP cap is reached: "Você já registrou bastante hoje. O limite diário de XP foi atingido; seus registros continuam salvos." Stop awarding until the next local day; real records are still saved.

### 4.2 Level curve

Level is computed by one tested policy function. Cumulative XP needed to reach level L (L >= 1):

`minXp(L) = 25 × (L - 1) × (L + 2)`

XP needed to go from L to L + 1: `100 + 50 × (L - 1)`.

| Level | Cumulative XP | XP to next |
|---:|---:|---:|
| 1 | 0 | 100 |
| 2 | 100 | 150 |
| 3 | 250 | 200 |
| 4 | 450 | 250 |
| 5 | 700 | 300 |
| 6 | 1,000 | 350 |
| 7 | 1,350 | 400 |
| 8 | 1,750 | 450 |
| 9 | 2,200 | 500 |
| 10 | 2,700 | 550 |
| 12 | 3,850 | 650 |
| 15 | 5,950 | 800 |
| 20 | 10,450 | 1,050 |
| 30 | 23,200 | 1,550 |

At a typical 25–60 XP/day, level 5 arrives in roughly 2–4 weeks and level 10 in roughly 2–4 months. The curve must stay in domain code, not UI constants. Display level, current XP, XP to next level, and an explainable XP history (date, source label, points, adjustment reason); never copy note content into the ledger.

### 4.3 Source lifecycle and corrections

- Each award has a unique key: `source_type + source_id` (for habits, `habit_id + log_date`; for checklist items, occurrence item ID; for sessions/executions/obligations/goals, entity ID).
- A source earns at most once. Toggling a checklist item off and on again does not award twice.
- If an awarded source is later deleted, uncompleted, or drops below its threshold (habit quantity lowered, session edited under 15 min, checklist unchecked), append a compensating reversal entry if one does not already exist, then rebuild the day and streak projection. History shows "Ajuste: registro desfeito (-10 XP)" and never silently rewrites past rows.
- Deletion of a source is soft for progression purposes: the reversal remains so re-adding the exact same source ID cannot duplicate XP. New source IDs can earn normally.
- XP total is the sum of awards and reversals (minimum 0). Level is recomputed from net XP. An unlock or badge already granted stays permanently unlocked; level display may adjust down after a correction.
- Editing a source without changing eligibility (title, note) does not change XP. Eligibility changes do. Editing a recurring rule does not retroactively change past occurrences that already snapshot their state.
- Missions later use the same ledger and unique-key model with bounded rewards defined on the mission.

## 5. Unlockables (cosmetic only)

Principles:

- All core features, privacy controls, exports, widgets, and the five existing accent palettes (Esmeralda, Terracota, Ouro, Oceano, Ameixa) remain free and unchanged. Nothing existing is taken away.
- Unlocks are deterministic, visible in a catalog with exact criteria, permanent once earned, and purely cosmetic. No loot boxes, no random drops, no currency, no ads, no purchases, no subscriptions, no limited-time FOMO.
- Every locked item shows its requirement and a preview; every unlocked item works offline. Unlocks never affect XP, streak rules, analytics, widgets' required data, or privacy.
- Unlocks are stored locally and included in backup export/import. No public profile or sharing by default.

Proposed catalog (thresholds and names are product decisions to tune):

| Unlock | Type | Requirement | Notes |
|---|---|---|---|
| Aurora | Accent palette | Level 2 | New palette, light/dark variants with contrast tests |
| Ritmo próprio | Profile title | Level 3 | Local display title |
| Entardecer | Seu Dia hero style | Level 4 | Subtle background variant; ribbon/legend keep AA contrast |
| Floresta | Accent palette | Level 5 | New palette |
| Faísca | Celebration style | Level 6 | Subtle level-up/milestone treatment; respects reduce-motion |
| Constante | Profile title | Level 7 | Local display title |
| Grafite | Accent palette | Level 8 | New palette |
| Céu noturno | Seu Dia hero style | Level 10 | Subtle background variant |
| Direção firme | Profile title | Level 12 | Local display title |
| Chama | Alternative app icon | Level 15 | Android first (phase 2) |
| Três dias | Streak badge | 3-day Chama | First milestone keepsake |
| Semana acesa | Badge + title | 7-day Chama | Also teaches shield earning |
| Pêssego | Accent palette | 14-day Chama | New palette |
| Mês de constância | Badge + title | 30-day Chama | |
| Cem dias | Badge + title | 100-day Chama | |
| Sol | Alternative app icon | 100-day Chama | Android first (phase 2) |
| Um ano de chama | Badge + title | 365-day Chama | |
| Primeira meta | Badge | First goal completed | One-time |

"Títulos" are optional local display labels shown in "Minha jornada" (not a new social profile). Default identity remains "Nível N". Level titles in the catalog are not moral ranks; copy must not imply the user is better than others.

## 6. Screens and integration

### 6.1 Home

- Small Chama chip near the greeting or above the Seu Dia hero: flame icon + count (or "Chama" when not started) with semantics label "Chama: 7 dias". Tapping opens "Minha jornada".
- Do not add streak pressure to the Seu Dia card or the daily ribbon.
- Widgets unchanged in phase 1. If a Chama/Nível widget chip is added later, it is opt-in, shows only safe integers/static labels, and respects the locked-app protected snapshot.

### 6.2 "Minha jornada" screen

Accessible from the Home chip and a tile in "Mais":

1. **Chama card:** current and longest streak; week strip with active/rest/shielded/missed/paused states (icon + text, not color alone); next milestone; "Dias de descanso" settings; shield count; recovery action when available; pause control (phase 2).
2. **Nível card:** level, title, progress bar to next level, total XP, "como ganhar XP" explanation, recent XP history.
3. **Conquistas:** badges with deterministic criteria and unlock dates.
4. **Desbloqueios:** tabs/sections for Cores, Estilos do Seu Dia, Títulos, Selos, Ícones; locked items show requirement, unlocked items show "Usar" / "Em uso".
5. **Privacidade:** short local-only note; no social ranking.

### 6.3 Settings

- "Personalização" accent selector shows the five free palettes as today and new locked palettes below with lock + criterion ("Nível 5"). Selecting a locked palette shows its requirement, not an error.
- Title selector and Seu Dia style selector live in "Personalização" or "Minha jornada"; defaults remain the current look.
- New settings: daily goal (1–5), active/rest weekdays (at least one active day), auto-shield toggle (default off), pause (phase 2), optional reminder (phase 2, default off). All local.

### 6.4 Feedback and celebrations

- After a real action: no blocking modal. Update the chip and show a compact snackbar only on meaningful events ("+5 XP", "Chama acesa", "Nível 2 alcançado"). Batch rapid actions; show at most one level-up card.
- Milestones and unlocks are informational ("Você desbloqueou..."), dismissible, and respect reduce-motion. No slot-machine effects, no sound by default.
- Rest days and pauses are positive, neutral states, never shown as failure.

## 7. Data model and architecture (proposed)

Additive Drift schema v7, preserving all existing tables and data. Final table/column names are implementation decisions, but semantics must match:

- **`xp_ledger`** (append-only): entry ID, source type, source ID, source local date, points (positive/negative), entry kind (`award` / `reversal`), reverses entry ID nullable, reason code, created_at. Unique award key per `(source_type, source_id)`; unique reversal key per reversed entry. No note or title content.
- **`gamification_days`** (projection keyed by local date): eligible action count, XP earned, daily goal met, resolved day state (`active`, `rest`, `shielded`, `paused`, `missed`), counted for streak, updates include `shield` use link if any. Rebuilt deterministically by reconciliation; past user decisions (rest/pause/shield) are persisted so later settings edits do not rewrite history.
- **`gamification_unlocks`**: `unlock_key` primary key, unlocked_at, source type/id (level, streak day, goal). One row per permanent unlock/badge.
- **Settings** (existing `settings` table or a small dedicated row): `daily_goal`, `active_weekdays_json`, `shields_available`, `paused_until` (phase 2), `auto_shield`, `gamification_started_at`, `longest_streak` (or derived), optional `show_streak_chip` if needed.

Domain and data flow:

- `lib/core/domain/gamification_policy.dart` (name TBD): pure constants and functions for XP table/caps, level curve, eligibility rules, streak resolution, unlock criteria, copy keys. Fully unit-tested; no Flutter or Drift imports.
- A repository/service projects source records into the ledger and day/unlock projections. It runs transactionally after relevant source mutations and on app start/resume for rollover/catch-up. All operations are idempotent; retries and widget refreshes never duplicate XP.
- Source integration points: checklist item toggle, habit log save, execution save/delete, study session save/delete, hobby session save/delete, obligation status change, goal completion/reopen/delete. Use existing repositories/records; do not create a second activity store.
- Reconciliation order is deterministic (fixed source priority, then creation time/ID) so per-day caps are reproducible. Recompute affected local dates only; full rebuild must also be safe.
- Local date helpers are centralized; no timezone/DST conversion to UTC dates. No network calls, accounts, telemetry, or Firebase dependency for this feature.
- Backup export/import adds the new tables to the payload with version validation; import preserves unlocks, XP ledger, streak decisions, and settings. Migration path: fresh install and upgrade from schema v6; tests for both plus rollback/transaction behavior.
- Do not store titles/notes/categories/journal/health/nutrition data in progression tables. Unlock catalog is static code.

## 8. Anti-farming, honesty, and health constraints

- Reward only completed real records with a unique source key and per-source daily caps; no app-open XP, no plan-creation XP, no duplicate completion rewards.
- Never punish misses with XP loss, streak-shield purchase, health loss, removed unlocks, or public demotion. Longest streak and earned unlocks are permanent keepsakes.
- Rest days and pause mode are first-class, easy to find, and non-judgmental. No "streak at risk" countdown notifications.
- Do not encourage excessive volume: XP caps stop rewarding a longer day, and copy never frames more actions as better. The goal is consistency, not overwork or compulsive tracking.
- Journal, mood, body/weight, nutrition, and finance records never feed streak, XP, unlocks, or widgets. The feature must not make sensitive logging a requirement for rewards.
- No social comparison, leaderboard, friend streak, public profile, ads, or purchase in v1. Sharing/export is deliberate and local.
- Streak count and XP are shown as progress in Orva, with plain-language explanation, not as a measure of human value.

## 9. Acceptance criteria for implementation

1. Chama counts a local date active only with at least one eligible source record; rest days, shields, pauses, and breaks follow section 3.
2. Shield rules: starter shield, earn at multiples of 7 (max 2), confirm use, never consumed if it cannot save the streak.
3. XP ledger is idempotent for create/retry/recompute; only real eligible sources award XP; caps and levels match the central policy.
4. Unchecking/deleting/editing a source below threshold appends one reversal and recomputes day/streak/level; no duplicate awards on re-completion.
5. Level curve boundary tests (levels 1, 2, 3, 10, 20, 30) and daily goal bonus (1–5 actions) pass.
6. Unlocks are deterministic, criteria are visible, unlocked items persist across streak breaks and XP corrections, and existing five palettes remain free.
7. "Minha jornada" shows Chama, Nível, conquistas, and desbloqueios with empty, pending, rest, recovery, broken, and level-up states; pt-BR copy; accessible semantics and reduce-motion.
8. Personalização shows locked palettes with criteria and applies unlocked palettes; light/dark contrast tested.
9. Schema v7 migration (fresh install + upgrade from v6), backup export/import, and restore preserve XP/streak/unlocks; no existing data loss.
10. No network/account dependency; no journal/health/nutrition content in progression tables, logs, or widgets.
11. Widgets and existing features remain unchanged and working; no widget snapshot schema change in phase 1.
12. Tests cover: source eligibility, caps, idempotency, reversal, streak with rest days, shield earning/use/rejection, longest streak, unlock grants, level curve, migration/backup.

## 10. Phased delivery

- **Phase 1 (MVP):** Chama v1 (active days, weekly rest days, starter shield + earned shields, recovery prompt, longest streak, milestones), XP ledger/levels/daily goal for core sources and goal completion, "Minha jornada" screen, Home chip, cosmetic unlocks: Aurora (L2), Ritmo próprio (L3), Entardecer (L4), Floresta (L5), Faísca (L6), Constante (L7), Grafite (L8), Céu noturno (L10), Direção firme (L12), streak badges/titles at 3/7/14/30/100/365, Pêssego (14 days), Primeira meta; locked palette/title/style settings; schema v7 + migration + backup/tests. No pause mode, app icons, widgets, notifications, or social.
- **Phase 2:** Pause mode; alternative Android app icons (Chama at L15, Sol at 100 days); opt-in reminders with non-shaming copy; optional safe Chama chip in supported widgets; more cosmetic styles; celebration polish and accessibility review.
- **Phase 3:** Integrate missions into the same ledger (bounded rewards per mission), achievements/prestige titles; no leaderboards by default.

## 11. Open product decisions (recommended values in this spec)

- Working name "Chama" vs another pt-BR label.
- Default daily goal 1 eligible action; starter shields 1; shield cap 2; earn every 7 streak days.
- Whether obligation completion and goal completion stay XP/streak eligible (both included here; removal is easy before implementation).
- Unlock thresholds and catalog names; new palette names/colors need design + contrast review.
- Whether retroactive records count toward past dates (this spec: yes, according to the source record's local date; no competition makes this acceptable and avoids punishing honest late logging).
- Decision to build only Phase 1 first.

## 12. Implementation notes (v3.3.0+8, 2026-12-25)

Implemented files:

- `lib/core/domain/gamification.dart` — pure XP/level policy, source rules and caps, catalog, streak calculation with rest/shielded/paused/missed/pending days, and snapshot DTOs.
- `lib/core/database/app_database.dart` — schema v7 adds `xp_ledger` (append-only awards/reversals with unique award and reversal indexes), `gamification_days`, `gamification_shield_events` and `gamification_unlocks`.
- `lib/core/database/gamification_repository.dart` — deterministic, idempotent reconciliation from authoritative records; manual/confirmed/automatic shield use, decline acknowledgement, daily goal, active weekdays, pause start/end, title/hero/celebration/accent validation, and snapshot projection.
- `lib/core/database/orva_repository.dart` — backup version 7 includes the four new tables and upgrades v3/v4/v5/v6 backups in memory; security settings remain excluded; validation covers the new primary keys.
- `lib/features/journey/journey_page.dart` — "Minha jornada": Chama card with 7-day strip, recovery card, level/XP card with history, Chama settings, unlockables and achievements; pt-BR copy, light/dark, semantics and no color-only states.
- `lib/features/home/home_widgets.dart`, `home_page.dart` — compact Home Chama/Nível chip and selectable Seu Dia background styles (Classic unchanged).
- `lib/core/theme/orva_theme.dart` — four new unlockable palettes (Aurora, Floresta, Grafite, Pêssego); the original five remain free.
- `lib/features/settings/settings_page.dart`, `lib/features/more/more_page.dart`, `lib/app.dart` — locked palette display/validation, "Minha jornada" entry, app-start and resume reconciliation.
- `test/gamification_test.dart` — policy, idempotency, caps, thresholds/exclusions, corrections, streak/rest/shield/pause/auto-shield, unlock persistence, backup v7/v6 upgrade, schema v6→v7 migration and JourneyPage widget test. Existing backup and palette tests were updated for v7/nine palettes.

Behavior clarifications versus the proposal:

- Progression starts on the first launch that runs reconciliation (`gamification_started_at` = that local date). Records dated before this date are not retroactively rewarded; records dated on/after it count by their evidence date, including backdated records within that range. Caps and unique keys still prevent duplicate rewards.
- Rest days and pause windows apply prospectively; past resolved days keep their stored rest/shielded/paused decision. A real action recorded on a rest/paused day still earns XP (and counts as active) so recording is never punished; a day without action in a pause window is `paused` and never a miss.
- Shield earning is recorded per counted day whose run position is a multiple of 7 (max 2 held); unearned shields at the cap are recorded as not granted and cannot be earned twice for the same day.
- Reversals negate the original award on its evidence date. Re-completing, re-crossing a threshold or re-adding the same source ID does not re-award. A day capped out can award another eligible source after a reversal frees capacity, preserving the cap.
- Goal completion uses the goal's `updated_at` local date; reopening reverses the 50 XP but the `badge:primeira_meta` unlock remains permanent once earned.
- Alternative app icons (`icon:chama` at level 15, `icon:sol` at 100 days) were intentionally left out of the active catalog because no launcher icon switching is implemented yet. Existing five palettes remain free; new locked palettes show requirements in Settings and cannot be saved without the unlock.
- Pause mode, automatic shield setting and all catalog badges/titles/palettes/hero/celebration styles listed in section 5 (except the two app icons above) are implemented. Missions, mission rewards, opt-in reminders and widget chips remain future work.

Validation evidence (2026-12-26; details in `docs/agents/CURRENT_STATE.md` section 3.4): `flutter test --no-pub` 143 passed; `flutter analyze --no-pub` 0 warnings/errors (18 pre-existing infos); `flutter build apk --debug --no-pub` PASS; API 37 emulator QA confirmed Home Chama chip updating after a completed task, Minha jornada level/XP/streak strip, persisted daily goal, locked palette criteria and blocking message in Settings. A follow-up emulator pass (19:00 local, same AVD, seeded local records) clicked the remaining flows: shield recovery with "Usar escudo" (missed day became shielded, streak 3 days, shields 1→0, snackbar "Escudo usado. Sua chama continua."); decline with "Recomeçar" (missed day acknowledged, shield kept, recovery card gone); pause start (sheet with 1/3/7/14/30 days), paused indicator on Minha jornada and Home chip, and "Retomar"; backup export produced a v7 JSON (39 tables, gamification tables included, no security keys) and import restored XP 120, both unlocks, day states, sources and settings; unlocked Aurora palette applied from Minha jornada, then selected/saved in Settings; light theme saved from Settings; large text (font scale 1.5) on Home, Minha jornada, weekday sheet and pause sheet with no overflow; weekday editing saved `[1,2,3,4,5,6]`; badges showed "Conquistado em 26/12".

Code review fixes from that pass: backup import now invalidates `accentPaletteProvider` and `quotesEnabledProvider` so the imported palette/theme apply immediately (previously the old accent stayed until restart); pause state in the Chama card and Home chip now uses `pausedUntil`, so starting a pause on a day that already had an action shows the paused state consistently; the Home chip shows pending recovery even when today already has an action; weekday and pause bottom sheets are scrollable/`isScrollControlled` for large text; pause offers a 1-day option (matches the 1–30 copy); badges show the unlock date from `gamification_unlocks` (`GamificationState.unlockDates`).

Known gaps after review (not blocking the core slice): no post-action "+XP"/level-up snackbar or milestone celebration message (acceptance item 6.4 copy), the Chama card does not show the next milestone, and the auto-shield switch was not clicked on the emulator (covered by tests). Alternative icons, reminders, widget chip and missions remain not implemented.

## 13. Implementation notes (v3.4.0+9, 2026-12-26) — deferred extras, mission XP and action feedback

Implemented files:

- `lib/core/domain/gamification_feedback.dart` and `lib/features/journey/gamification_feedback.dart` — pure `GamificationFeedback.between(before, after)` diff plus `runGamificationAction`, which shows one compact snackbar after a real action (`+N XP`, `Chama acesa`, level-up, new unlock), replaces the previous snackbar and stays silent on undo.
- `lib/core/domain/missions.dart`, `lib/core/database/missions_repository.dart`, `lib/features/missions/missions_page.dart` — mission board under "Mais → Missões": daily/weekly (Monday)/monthly/yearly occurrences with stable period keys, manual or integrated criteria (`sessions`, `minutes`, `checklist_items`, `habit_quantity`, `active_days` over study, hobby, execution, checklist and habit sources), stable snapshots, editing that refreshes only open current-period occurrences, archive that stops new occurrences and keeps history, and complete/reopen actions. Mission CRUD does not store notes or sensitive content.
- Schema v8 (`lib/core/database/app_database.dart`) adds `missions` and `mission_occurrences`; backup v8 (`lib/core/database/orva_repository.dart`) includes both tables and upgrades v3–v7 backups in memory.
- Mission XP uses the existing `xp_ledger` with `source_type='mission'`, per-mission `reward_xp_snapshot` (5–100), unique award key per occurrence and reversal on reopen/correction; mission XP is excluded from the repeatable daily cap, daily-goal action count and Chama action count. An occurrence completes at most once: after a reversal/reopen, re-completing does not award a second time.
- Milestones: catalog 3/7/14/30/60/100/365; `pendingStreakMilestone` derives the next reached-but-unseen milestone from longest streak; Home shows one dismissible celebration dialog per milestone ("Marco da Chama") and persists seen milestones in `gamification_milestones_seen`; "Minha jornada" shows "Próximo marco".
- Alternative Android icons: unlock catalog adds `icon:chama` (level 15) and `icon:sol` (100-day Chama); manifest declares `.LauncherClassic` (default), `.LauncherChama` and `.LauncherSol` aliases targeting `.MainActivity` (which keeps no LAUNCHER filter so widgets/shortcuts still resolve); `MainActivity` exposes the `app_icon` channel and applies `gamification_app_icon` on app start/resume and after backup import.
- Opt-in reminders: `POST_NOTIFICATIONS`, inexact `AlarmManager.setAndAllowWhileIdle` via `OrvaReminderScheduler` and `ReminderReceiver`, generic notification "Orva" / "Um passo real, quando fizer sentido." on channel `orva_reminders`; pure `nextReminderDateTime` skips rest, paused and already active days; settings `gamification_reminder_enabled` (default off) and `gamification_reminder_minute` (default 540 = 09:00), resynced on start/resume/action/settings/import.
- Widget Chama chip: optional `progression` object in the snapshot (`chamaDays`, `level`, `active`, `paused`, `label`) controlled by `widget_show_chama`, rendered as `widget_today_chama` in Orva Hoje; never present in the protected/locked snapshot, and the Kotlin parser ignores it when locked. Snapshot JSON version remains 1.
- Version `3.4.0+9` (`pubspec.yaml`, Settings footer).

Validation evidence (2026-12-26; details in `docs/agents/CURRENT_STATE.md` sections 3.5–3.6): `flutter test --no-pub` 158 passed; `flutter analyze --no-pub` 0 errors/warnings (21 pre-existing info-level issues); `flutter build apk --debug --no-pub` PASS. API 37 emulator QA verified mission creation/completion, compact `+15 XP` snackbar, milestone dialog, icon alias switch to `.LauncherChama`, reminder permission + scheduled 09:00 alarm, widget snapshot `progression` object and launcher chip (`Chama · 1 dia · Nível 3`), v8 backup export/import round trip, old integrated mission auto-completion (22–26/12 with four +12 XP awards and no duplicates) and boot reminder reschedule after first unlock.

Review fixes in v3.4.1+10: a pause longer than 14 days no longer cancels the reminder (`nextReminderDateTime` starts after `pausedUntil`); the reminder receiver schedules the next eligible delivery and a native `BOOT_COMPLETED` receiver re-arms the alarm after reboot (after first unlock) from native prefs; integrated missions now backfill and complete old periods from mission start (clamped to progression start and end date), reopen/reverse old completed periods on source correction and ignore future-dated records; habit `active_days` requires the habit target; mission creation-date fallback is clamped to today.

Known gaps after this pass: manual mission reopen then re-complete does not award again (unique award key remains consumed after reversal); reminders are inexact and boot reschedule happens after first unlock (not direct-boot aware); switching the launcher icon on the emulator returned the task to the launcher before reopening with the new icon; notification delivery at the scheduled time, reminder time-picker UI and mission-linked steps/goals were not observed/implemented; mission keep-forever history uses archive (no delete).
