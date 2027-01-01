# Feature Specification — Weekly Personal Review

Status: IMPLEMENTED / NOT VALIDATED on device. Phase 1 slice delivered with unit,
repository, backup and migration tests; emulator visual QA was not run.

Priority: HIGH (Phase 1 of the personal growth expansion).

## Goal

Turn the records Orva already owns into a weekly understanding loop: an
objective Monday-to-Sunday report, honest comparison with the previous week,
evidence-based suggestions, optional guided reflection and shortcuts to adjust
the next week. The review never writes routine, habit, goal or mission records
on its own.

## Window and cutoff

- Weeks are Monday-first local calendar weeks. A Sunday belongs to the week that
  started on the previous Monday.
- The current week is labelled `Em andamento` and its facts only include days
  from Monday through today (cutoff). Future planned blocks are not counted as
  a shortfall.
- Previous week facts always cover the complete previous Monday-Sunday week.
- If the previous week has no records at all, the UI shows "Sem dados
  suficientes" instead of comparing against zero.

## Metric definitions

| Metric | Source | Numerator / value | Denominator | Exclusions |
|---|---|---|---|---|
| Planned minutes | `routine_blocks`, obligations, `meal_plans` via the calendar projection | Union of planned minutes per day, summed over days | — | Overlaps counted once per day |
| Executed minutes | `executions`, `study_sessions`, `hobby_sessions` | Executions not linked to study/hobby plus real study and hobby sessions | — | Planned blocks are never executed time |
| Habit consistency | `habits`, `habit_logs` | Days reaching the daily target (or any positive quantity without a target) | Eligible scheduled days from the habit creation date through the cutoff | Unscheduled days, days before habit creation |
| Study | `study_sessions` | Sessions count and summed minutes | — | — |
| Missions | `mission_occurrences` | Completed on `completed_date` in window; due on `period_end` in window | Due occurrences | — |
| Checklists | `checklist_occurrence_items`, `checklist_occurrences` | Completed items | Total items in occurrences dated in the window | — |
| Active days | executions, study/hobby sessions, positive habit logs, completed checklist items | Distinct local dates with any real record | — | App opens |
| Completed goals | `goals` | Status `completed` with `updated_at` inside the week | — | — |
| Distribution | executions by category plus study/hobby sessions | Executed minutes per category | — | — |
| Routine overlap | weekday `routine_blocks` | Sum of durations minus union per weekday | — | — |

All definitions are also shown in the review screen under "Como calculamos
estes números".

## Suggestions

Suggestions are pure functions of current facts and three-week habit trends:

- execution gap: planned >= 60 min, coverage < 75% and gap >= 60 min;
- routine overlap: at least 30 overlapped minutes in weekday routine blocks;
- habit decline: consistency strictly drops across the last three weeks with
  at least 2 eligible days per week and a drop of at least 15 points;
- unreached habit: zero completed days across three weeks with at least 2
  eligible days per week and at least one eligible day overall.

Each suggestion shows its evidence, opens the relevant module when applied and
can be dismissed for that week. Dismissals are stored in the existing
`settings` table (`weekly_review_dismissed_<weekStart>`), never in activity
records.

## Guided reflection

Three optional questions: what went well, what got in the way, what to improve
next week. Answers are stored in `weekly_reviews` (one row per `week_start`)
with `created_at` and `updated_at`. The table is schema v10, backup v10 and
never duplicated in widgets, notifications or logs.

## Privacy and gamification

- Objective metrics are recomputed from source records every time; no cache and
  no reward is created by viewing or saving a review.
- Reflection text is private: it is not logged, not sent to widgets and not
  included in error messages.
- Saving a review does not grant XP and does not change Chama.

## Acceptance criteria and evidence

- Week/date boundaries, year boundary and cutoff: covered in
  `test/weekly_review_test.dart`.
- Overlap helper and suggestion rules: covered in domain tests.
- Repository metrics from seeded records and previous-week comparison: covered.
- Reflection trimming, update and deletion: covered.
- Dismissals per week: covered.
- Backup v10 round-trip and v9 upgrade with empty weekly table: covered.
- Schema v9 to v10 migration keeps existing rows: covered.
- Widget test covers empty state, reflection entry and save: covered.
- Not validated in this slice: emulator visual QA, TalkBack, release/web builds.
