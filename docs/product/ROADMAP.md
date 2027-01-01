# Orva Product Roadmap

Last reviewed: 2026-12-26.

This roadmap distinguishes shipped capability from unfinished hardening. The
priority order below preserves the product owner's stated urgency; engineering
dependencies may be addressed earlier without silently changing product
priority.

## Priority definitions

- P0 — Extremely urgent.
- P1 — Urgent / very urgent / partially urgent.
- P2 — Low urgency.
- P3 — Not urgent; future modules.
- P4 — Exploratory future capability.

## Delivery status on main

| Priority | Capability | Current delivery | Remaining work |
|---|---|---|---|
| P0 | Beto vs Alfredo comparisons | MVP implemented: fixed pair, configurable presentation/traits, manual check-ins and habit/study-derived evidence | Immutable closed-period snapshots and per-trait evidence history |
| P1 | Android home-screen widgets | Nine widgets implemented over a versioned, sanitized snapshot | Complete populated-state, resize, reboot, lock-state and tap-destination QA for every widget |
| P1 | Calendar and time blocking | Day/week/month views over routine blocks, obligations, meal plans, executions and optional Google Calendar events | Drag-and-drop move/resize, immutable history and full live OAuth/API verification |
| P1 | Consistency and progress analytics | Home includes evidence-based daily/weekly summaries and a rolling seven-day activity chart; weekly review (schema v10) adds documented metric definitions, previous-week comparison, real distribution by category and evidence-based suggestions | Historical weekly/monthly trends beyond the weekly review, monthly reports and additional chart coverage |
| P1 | Recurring missions/checklists | Manual and record-integrated recurring missions with occurrence history and idempotent XP awards | Reconcile older integrated periods and expand regression coverage around corrections and boundaries |
| P2 | XP and levels | Local XP ledger, levels, Chama, rest/pause controls, shields, unlockables, badges and action feedback | Full achievements/prestige and boot-time reminder rescheduling |
| P3 | Vice / unwanted behavior tracking | Not implemented | Keep private, non-diagnostic and user-defined |
| P3 | Workout tracking | Not implemented | Exercise sessions, sets/reps/load and history |
| P3 | Finance tracking | Not implemented | Income, expenses, budgets and goals; treat as highly sensitive data |
| P4 | Ollama integration | Not implemented | Optional local AI with explicit data-access boundaries |

## Delivery phases

### Phase 0 — Agent and domain foundation
**Established.** Repository-wide agent instructions, feature specifications, contribution guidance, quality gates and the shared activity/progress contract are present. Continue auditing the actual schema, migrations, backups, tests and CI before each implementation.

### Phase 1 — Beto vs Alfredo MVP (P0)
**MVP delivered.** The fixed character pair, configurable traits, evidence inputs and weighted comparison exist. Next: immutable period snapshots, reproducible historical results and per-trait evidence history.

### Phase 2 — Android widgets (P1)
**Implemented; QA remains in progress.** Nine native launcher widgets consume the sanitized app snapshot. Finish device checks for resize, reboot, lock mode, stale data, populated states and tap destinations across all widgets.

### Phase 3 — Calendar and time blocking (P1)
**Core views delivered.** Day/week/month views project existing routine, obligation, meal and execution records. Improve drag-and-drop, resize, immutable history and time-zone/date-boundary tests. Google Calendar is optional and must remain opt-in; live OAuth/API configuration still requires external verification.

### Phase 4 — Consistency and progress analytics (P1)
**Partially delivered.** Home has a rolling seven-day activity view and daily summaries. The weekly personal review now provides documented metric definitions (planned vs executed time, habits, studies, missions, checklists, active days, goals, category distribution, routine overlap), Monday-first windows with current-week cutoff, previous-week comparison with insufficient-data handling, evidence-based suggestions and a stored guided reflection (`docs/specs/WEEKLY_REVIEW.md`). Remaining: monthly reports, longer historical trend charts and wider chart coverage. Preserve explicit insufficient-data states.

### Phase 5 — Missions (P1)
**Core domain delivered.** Manual and record-derived recurring missions, occurrence snapshots and idempotent awards exist. Close the remaining historical-period reconciliation and correction/deletion gaps without duplicating checklist or activity sources.

### Phase 6 — XP, levels, achievements and prestige (P2)
**Core progression delivered.** XP ledger, levels, Chama, rest flexibility, shields, cosmetic unlockables and feedback exist. Continue with full achievements/prestige and reliable reminder rescheduling; never reward plans, app opens or sensitive data.

### Phase 7 — Future modules (P3/P4)
Vice tracking, workouts, finance and optional Ollama remain future work. Each requires its own product scope, privacy review, data model and acceptance criteria before implementation.


### Growth expansion phases 2–5 (schema v11)
**Implemented in validation slice.** Habits 2.0 (type, weekly target, pause, monthly calendar), intelligent goals (priority, milestones, automatic progress from linked records), private behaviors module with separate urges/occurrences and frequency analytics, and reusable mission templates over the existing mission engine. See `docs/specs/GROWTH_SYSTEM.md` for privacy boundaries (behavior data excluded from XP/Chama/widgets/notifications/logs). Remaining: device/emulator QA and any future Home integration for templates.

## Dependencies

- Comparison, missions, XP, analytics and widgets consume common activity records. Shared logic is a technical dependency, not a new product priority.
- Widgets depend on stable read models and refresh triggers.
- Calendar depends on correct recurrence, exceptions and date/time calculations.
- Analytics depends on metric definitions and reliable history before chart design.
- XP depends on deduplicated qualifying actions and a correction policy.
- Ollama depends on secure local data access, explicit scopes and consent.

## Scope discipline

Do not implement every phase in one change. Keep each phase independently
reviewable and shippable. Lower-priority features may receive only the minimum
architecture accommodation needed by higher-priority work.

Every delivery must preserve local-first behavior, data integrity, backup
compatibility, privacy boundaries and honest reporting of validation evidence.
