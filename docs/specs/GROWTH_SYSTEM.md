# Growth system — Habits 2.0, intelligent goals, behaviors and mission templates

Schema/backup v11 (47 tables). All data is local-first; no backend, telemetry or
logging of personal records. Existing v3–v10 backups upgrade in memory; rows
from older backups receive v11 defaults (`habit_kind = positive`,
`priority = normal`, empty links).

## Habits 2.0

- New optional fields: `habit_kind` (`positive` | `reduction`), `weekly_target`
  (non-negative integer target per week), `start_date` (`yyyy-MM-dd`) and
  `is_paused`.
- Progress remains derived from `habit_logs`. `buildHabitMonthHistory` marks
  each day as completed (reached daily target), scheduled but not completed,
  not scheduled, or future. Days before `start_date` and future days are never
  counted as missed; pausing preserves history and does not penalize.
- Weekly progress counts target-reaching days inside the Monday-first week.
  Unscheduled days are ignored.
- UI: editor fields for type, weekly target and pause; card labels; "Histórico
  do mês" calendar dialog. Quick registration stays available from Home and
  from the habit menu.

## Intelligent goals

- New optional fields in `goals`: `priority` (`low` | `normal` | `high`),
  `link_source` (`habit` | `study` | `checklist` | `mission`),
  `link_source_id` (optional specific source, or all sources when empty) and
  `link_target` (> 0). A linked goal uses `progress_mode = linked`.
- `refreshLinkedGoalProgress` recalculates linked active/completed goals from
  real source records inside the goal date window:
  - `habit`: sum of `habit_logs.quantity`;
  - `study`: sum of `study_sessions.duration_minutes` (optionally by subject);
  - `checklist`: completed `checklist_occurrence_items`;
  - `mission`: completed `mission_occurrences`.
- Progress is clamped to 0–100 and persisted; history rows written by the
  automatic calculation use the note `Calculado automaticamente`, so they stay
  distinguishable from manual updates. Manual goals keep manual progress.
- Goals page refreshes linked progress on load and exposes priority/link badge.
- Milestones live in `goal_milestones` (ordered, done flag and completion time)
  and are managed in `Metas → ⋮ → Etapas`. Milestones organize the path; they
  do not change XP rules.

## Behaviors (private by design)

Privacy review is part of this spec; no behavior data is exposed outside the
module.

- Tables: `behaviors`, `behavior_urges`, `behavior_occurrences`.
  Behavior definition: name, description, `behavior_type` (`reduce` | `limit` |
  `avoid`), baseline and target frequency (per week, optional), start date,
  motivation, replacement strategy and status (`active` | `paused` |
  `archived`).
- Urges (wants) and occurrences are stored separately:
  `behavior_urges` (intensity 1–5, trigger, emotion, acted flag, note) and
  `behavior_occurrences` (optional quantity/minutes, context, trigger, note).
- Analytics (`buildBehaviorAnalytics`) compute total, 7-day and 30-day
  occurrence counts, longest gap between occurrences, top triggers, most
  frequent weekday and hour, urge count, acted urges, average urge intensity,
  change versus baseline frequency and whether the last 7 days met the target.
  Progress is frequency-based, not dependent on a perfect streak.
- UI: `Mais → Comportamentos`: create/edit, pause, resume, archive, permanent
  delete (removes urges and occurrences), log want/occurrence separately, and
  detail sheet with analytics.
- **Privacy boundaries:** behavior records are never read by XP, Chama,
  levels, unlockables, widgets, notifications, reminders or logs, and never
  trigger gamification feedback. `test/behavior_privacy_test.dart` verifies
  that adding behavior records does not change the widget snapshot, that the
  reminder channel payload only carries time policy, that UI error logging
  omits exception details, and that widget/reminder surfaces do not reference
  behavior data. They remain local. The database is not
  encrypted at rest; the UI states this and offers permanent deletion per
  behavior. Normal local backup export includes these tables because they are
  user data; the backup file itself is unencrypted and its storage is the
  user's responsibility.

## Mission templates

- `lib/core/domain/mission_templates.dart` provides reusable templates
  (7-day challenge, 30-day habit, study consistency, reading, reducing
  distractions, morning routine, organization).
- Starting a template calls the existing `saveMission` engine with the current
  cadence/mode/criteria/XP rules and a computed date window. Habit-based
  templates require selecting an existing active habit.
- UI: `Missões` app bar → "Modelos de missão", with duration and habit
  selection. Templates never create a separate progression system. Home
  integration of templates is not added in this slice.
