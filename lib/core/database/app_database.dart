import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

/// Drift is used as the database connection/migration layer. The schema is
/// defined explicitly in SQL so migrations are reviewable and do not rely on
/// generated files being present in a fresh checkout.
final class AppDatabase extends GeneratedDatabase {
  AppDatabase()
    : super(
        driftDatabase(
          name: 'orva',
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.js'),
          ),
        ),
      );

  /// Isolated in-memory executor for repository and migration tests.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 11;

  /// Adds a column only when it is absent. This keeps v11 upgrades safe even
  /// when intermediate states already contain the column.
  Future<void> _addColumnIfMissing(
    ({String table, String column, String sql}) column,
  ) async {
    final info = await customSelect('PRAGMA table_info(${column.table})').get();
    if (info.isEmpty) return;
    final exists = info.any((row) => row.data['name'] == column.column);
    if (!exists) await customStatement(column.sql);
  }

  @override
  Iterable<TableInfo<Table, Object>> get allTables =>
      const <TableInfo<Table, Object>>[];

  @override
  Iterable<DatabaseSchemaEntity> get allSchemaEntities =>
      const <DatabaseSchemaEntity>[];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      for (final statement in _schema) {
        await customStatement(statement);
      }
      for (final column in _growthAlterColumns) {
        await _addColumnIfMissing(column);
      }
    },
    onUpgrade: (_, from, to) async {
      if (from < 2) {
        for (final statement in _routineTemplateSchema) {
          await customStatement(statement);
        }
      }
      if (from < 3) {
        for (final statement in _weightEntrySchema) {
          await customStatement(statement);
        }
      }
      if (from < 4) {
        for (final schema in [
          _studySchema,
          _nutritionSchema,
          _obligationSchema,
        ]) {
          for (final statement in schema) {
            await customStatement(statement);
          }
        }
      }
      if (from < 6) {
        for (final statement in _comparisonSchema) {
          await customStatement(statement);
        }
      }
      if (from < 5) {
        for (final schema in [
          _executionSchema,
          _habitSchema,
          _countdownSchema,
        ]) {
          for (final statement in schema) {
            await customStatement(statement);
          }
        }
      }
      if (from < 7) {
        for (final statement in _gamificationSchema) {
          await customStatement(statement);
        }
      }
      if (from < 8) {
        for (final statement in _missionsSchema) {
          await customStatement(statement);
        }
      }
      if (from < 9) {
        for (final statement in _shoppingSchema) {
          await customStatement(statement);
        }
      }
      if (from < 10) {
        for (final statement in _weeklyReviewSchema) {
          await customStatement(statement);
        }
      }
      if (from < 11) {
        for (final column in _growthAlterColumns) {
          await _addColumnIfMissing(column);
        }
        for (final statement in _growthSchema) {
          await customStatement(statement);
        }
      }
    },
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static const List<String> _schema = [
    '''CREATE TABLE categories (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL COLLATE NOCASE,
      scope TEXT NOT NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(scope, name)
    )''',
    'CREATE INDEX categories_scope_idx ON categories(scope, name COLLATE NOCASE)',
    '''CREATE TABLE goals (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      period TEXT NOT NULL DEFAULT 'open',
      category TEXT,
      start_date TEXT,
      deadline TEXT,
      metric_name TEXT,
      target_value REAL,
      unit TEXT,
      progress_value REAL NOT NULL DEFAULT 0,
      progress_mode TEXT NOT NULL DEFAULT 'manual',
      link_source TEXT,
      link_source_id TEXT,
      link_target REAL,
      priority TEXT NOT NULL DEFAULT 'normal',
      parent_id TEXT REFERENCES goals(id) ON DELETE SET NULL DEFERRABLE INITIALLY DEFERRED,
      status TEXT NOT NULL DEFAULT 'active',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(progress_value >= 0 AND progress_value <= 100)
    )''',
    'CREATE INDEX goals_status_idx ON goals(status, updated_at DESC)',
    '''CREATE TABLE goal_progress_history (
      id TEXT PRIMARY KEY NOT NULL,
      goal_id TEXT NOT NULL REFERENCES goals(id) ON DELETE RESTRICT,
      progress_value REAL NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      recorded_at TEXT NOT NULL
    )''',
    '''CREATE TABLE checklists (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      recurrence TEXT NOT NULL DEFAULT 'once',
      weekdays_json TEXT NOT NULL DEFAULT '[]',
      scheduled_date TEXT,
      start_date TEXT,
      end_date TEXT,
      is_template INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    'CREATE INDEX checklists_active_idx ON checklists(is_active, recurrence)',
    '''CREATE TABLE checklist_items (
      id TEXT PRIMARY KEY NOT NULL,
      checklist_id TEXT NOT NULL REFERENCES checklists(id) ON DELETE RESTRICT,
      title TEXT NOT NULL,
      order_index INTEGER NOT NULL DEFAULT 0,
      goal_id TEXT REFERENCES goals(id) ON DELETE SET NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    'CREATE INDEX checklist_items_checklist_idx ON checklist_items(checklist_id, is_active, order_index)',
    '''CREATE TABLE checklist_occurrences (
      id TEXT PRIMARY KEY NOT NULL,
      checklist_id TEXT NOT NULL REFERENCES checklists(id) ON DELETE RESTRICT,
      reference_date TEXT NOT NULL,
      created_at TEXT NOT NULL,
      UNIQUE(checklist_id, reference_date)
    )''',
    'CREATE INDEX checklist_occurrences_date_idx ON checklist_occurrences(reference_date)',
    '''CREATE TABLE checklist_occurrence_items (
      id TEXT PRIMARY KEY NOT NULL,
      occurrence_id TEXT NOT NULL REFERENCES checklist_occurrences(id) ON DELETE CASCADE,
      checklist_item_id TEXT REFERENCES checklist_items(id) ON DELETE SET NULL,
      title_snapshot TEXT NOT NULL,
      order_snapshot INTEGER NOT NULL DEFAULT 0,
      completed INTEGER NOT NULL DEFAULT 0,
      completed_at TEXT,
      UNIQUE(occurrence_id, checklist_item_id)
    )''',
    '''CREATE TABLE routine_blocks (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT '',
      start_minute INTEGER NOT NULL,
      end_minute INTEGER NOT NULL,
      block_kind TEXT NOT NULL DEFAULT 'weekday',
      weekday INTEGER,
      specific_date TEXT,
      template_name TEXT,
      goal_id TEXT REFERENCES goals(id) ON DELETE SET NULL,
      hobby_id TEXT REFERENCES hobbies(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(start_minute >= 0 AND start_minute < 1440),
      CHECK(end_minute > start_minute AND end_minute <= 1440)
    )''',
    'CREATE INDEX routine_blocks_weekday_idx ON routine_blocks(block_kind, weekday, start_minute)',
    'CREATE INDEX routine_blocks_date_idx ON routine_blocks(specific_date, start_minute)',
    '''CREATE TABLE hobbies (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      category TEXT,
      weekly_target_minutes INTEGER,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(weekly_target_minutes IS NULL OR weekly_target_minutes >= 0)
    )''',
    'CREATE INDEX hobbies_active_idx ON hobbies(is_active, name)',
    '''CREATE TABLE hobby_sessions (
      id TEXT PRIMARY KEY NOT NULL,
      hobby_id TEXT NOT NULL REFERENCES hobbies(id) ON DELETE RESTRICT,
      session_date TEXT NOT NULL,
      duration_minutes INTEGER NOT NULL,
      start_minute INTEGER,
      end_minute INTEGER,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      CHECK(duration_minutes > 0),
      CHECK(start_minute IS NULL OR (start_minute >= 0 AND start_minute < 1440)),
      CHECK(end_minute IS NULL OR (end_minute >= 0 AND end_minute <= 1440))
    )''',
    'CREATE INDEX hobby_sessions_date_idx ON hobby_sessions(session_date DESC, hobby_id)',
    '''CREATE TABLE notes (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL DEFAULT '',
      content TEXT NOT NULL DEFAULT '',
      tags_json TEXT NOT NULL DEFAULT '[]',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    'CREATE INDEX notes_updated_idx ON notes(updated_at DESC)',
    '''CREATE TABLE journal_entries (
      id TEXT PRIMARY KEY NOT NULL,
      entry_date TEXT NOT NULL UNIQUE,
      content TEXT NOT NULL DEFAULT '',
      mood TEXT,
      tags_json TEXT NOT NULL DEFAULT '[]',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    'CREATE INDEX journal_entries_date_idx ON journal_entries(entry_date DESC)',
    '''CREATE TABLE settings (
      setting_key TEXT PRIMARY KEY NOT NULL,
      setting_value TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    ..._routineTemplateSchema,
    ..._weightEntrySchema,
    ..._studySchema,
    ..._nutritionSchema,
    ..._obligationSchema,
    ..._executionSchema,
    ..._habitSchema,
    ..._countdownSchema,
    ..._comparisonSchema,
    ..._gamificationSchema,
    ..._missionsSchema,
    ..._shoppingSchema,
    ..._weeklyReviewSchema,
    ..._growthSchema,
  ];

  /// Datado histórico de peso. Cada registro é um ponto no tempo; medições
  /// anteriores nunca são sobrescritas ao registrar um novo peso (ver
  /// OrvaRepository.saveWeightEntry).
  static const List<String> _weightEntrySchema = [
    '''CREATE TABLE weight_entries (
      id TEXT PRIMARY KEY NOT NULL,
      measured_at TEXT NOT NULL,
      weight_kg REAL NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      CHECK(weight_kg > 0)
    )''',
    'CREATE INDEX weight_entries_date_idx ON weight_entries(measured_at DESC)',
  ];

  static const List<String> _routineTemplateSchema = [
    '''CREATE TABLE routine_templates (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL COLLATE NOCASE UNIQUE,
      description TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    'CREATE INDEX routine_templates_name_idx ON routine_templates(name COLLATE NOCASE)',
    '''CREATE TABLE routine_template_blocks (
      id TEXT PRIMARY KEY NOT NULL,
      template_id TEXT NOT NULL REFERENCES routine_templates(id) ON DELETE CASCADE,
      title TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT '',
      start_minute INTEGER NOT NULL,
      end_minute INTEGER NOT NULL,
      weekday INTEGER NOT NULL,
      goal_id TEXT REFERENCES goals(id) ON DELETE SET NULL,
      hobby_id TEXT REFERENCES hobbies(id) ON DELETE SET NULL,
      order_index INTEGER NOT NULL DEFAULT 0,
      CHECK(start_minute >= 0 AND start_minute < 1440),
      CHECK(end_minute > start_minute AND end_minute <= 1440),
      CHECK(weekday >= 1 AND weekday <= 7)
    )''',
    'CREATE INDEX routine_template_blocks_idx ON routine_template_blocks(template_id, weekday, start_minute)',
  ];

  /// Local study subjects, hierarchical topics, real sessions and reviews.
  static const List<String> _studySchema = [
    '''CREATE TABLE study_subjects (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL COLLATE NOCASE UNIQUE,
      description TEXT NOT NULL DEFAULT '',
      color_value INTEGER,
      goal_id TEXT REFERENCES goals(id) ON DELETE SET NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    'CREATE INDEX study_subjects_active_idx ON study_subjects(is_active, name COLLATE NOCASE)',
    '''CREATE TABLE study_topics (
      id TEXT PRIMARY KEY NOT NULL,
      subject_id TEXT NOT NULL REFERENCES study_subjects(id) ON DELETE RESTRICT,
      parent_topic_id TEXT REFERENCES study_topics(id) ON DELETE SET NULL,
      name TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      status TEXT NOT NULL DEFAULT 'not_started',
      order_index INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(status IN ('not_started','in_progress','completed'))
    )''',
    'CREATE INDEX study_topics_subject_idx ON study_topics(subject_id, parent_topic_id, order_index)',
    '''CREATE TABLE study_sessions (
      id TEXT PRIMARY KEY NOT NULL,
      subject_id TEXT NOT NULL REFERENCES study_subjects(id) ON DELETE RESTRICT,
      topic_id TEXT REFERENCES study_topics(id) ON DELETE SET NULL,
      goal_id TEXT REFERENCES goals(id) ON DELETE SET NULL,
      session_date TEXT NOT NULL,
      start_minute INTEGER,
      duration_minutes INTEGER NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(duration_minutes > 0),
      CHECK(start_minute IS NULL OR (start_minute >= 0 AND start_minute < 1440))
    )''',
    'CREATE INDEX study_sessions_date_idx ON study_sessions(session_date DESC, subject_id)',
    '''CREATE TABLE study_reviews (
      id TEXT PRIMARY KEY NOT NULL,
      subject_id TEXT NOT NULL REFERENCES study_subjects(id) ON DELETE RESTRICT,
      topic_id TEXT REFERENCES study_topics(id) ON DELETE SET NULL,
      reviewed_at TEXT NOT NULL,
      review_kind TEXT NOT NULL DEFAULT 'review',
      confidence INTEGER,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      CHECK(confidence IS NULL OR (confidence >= 1 AND confidence <= 5))
    )''',
    'CREATE INDEX study_reviews_date_idx ON study_reviews(reviewed_at DESC, subject_id)',
  ];

  /// Food catalog, reusable planned meals and independent consumption logs.
  /// Nutrition columns are NULL when unknown; they are never estimated silently.
  static const List<String> _nutritionSchema = [
    '''CREATE TABLE foods (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL COLLATE NOCASE,
      brand TEXT,
      reference_amount REAL NOT NULL DEFAULT 100,
      reference_unit TEXT NOT NULL DEFAULT 'g',
      calories REAL,
      protein_g REAL,
      carbohydrates_g REAL,
      fat_g REAL,
      fibre_g REAL,
      nutrition_source TEXT NOT NULL DEFAULT 'manual',
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(reference_amount > 0),
      CHECK(calories IS NULL OR calories >= 0),
      CHECK(protein_g IS NULL OR protein_g >= 0),
      CHECK(carbohydrates_g IS NULL OR carbohydrates_g >= 0),
      CHECK(fat_g IS NULL OR fat_g >= 0),
      CHECK(fibre_g IS NULL OR fibre_g >= 0)
    )''',
    'CREATE INDEX foods_name_idx ON foods(name COLLATE NOCASE)',
    '''CREATE TABLE meal_plans (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL,
      meal_type TEXT NOT NULL DEFAULT 'custom',
      recurrence TEXT NOT NULL DEFAULT 'once',
      planned_date TEXT,
      weekdays_json TEXT NOT NULL DEFAULT '[]',
      start_date TEXT,
      end_date TEXT,
      planned_minute INTEGER,
      duration_minutes INTEGER,
      note TEXT NOT NULL DEFAULT '',
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(planned_minute IS NULL OR (planned_minute >= 0 AND planned_minute < 1440)),
      CHECK(duration_minutes IS NULL OR (duration_minutes > 0 AND duration_minutes <= 1440)),
      CHECK(duration_minutes IS NULL OR planned_minute IS NULL OR planned_minute + duration_minutes <= 1440),
      CHECK(recurrence IN ('once','daily','weekly','custom'))
    )''',
    'CREATE INDEX meal_plans_date_idx ON meal_plans(is_active, planned_date, recurrence)',
    '''CREATE TABLE meal_plan_items (
      id TEXT PRIMARY KEY NOT NULL,
      meal_plan_id TEXT NOT NULL REFERENCES meal_plans(id) ON DELETE CASCADE,
      food_id TEXT REFERENCES foods(id) ON DELETE SET NULL,
      food_name_snapshot TEXT NOT NULL,
      quantity REAL NOT NULL,
      unit TEXT NOT NULL,
      calories REAL,
      protein_g REAL,
      carbohydrates_g REAL,
      fat_g REAL,
      fibre_g REAL,
      order_index INTEGER NOT NULL DEFAULT 0,
      CHECK(quantity > 0)
    )''',
    'CREATE INDEX meal_plan_items_plan_idx ON meal_plan_items(meal_plan_id, order_index)',
    '''CREATE TABLE food_consumptions (
      id TEXT PRIMARY KEY NOT NULL,
      consumed_date TEXT NOT NULL,
      consumed_minute INTEGER,
      meal_type TEXT NOT NULL DEFAULT 'custom',
      title TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(consumed_minute IS NULL OR (consumed_minute >= 0 AND consumed_minute < 1440))
    )''',
    'CREATE INDEX food_consumptions_date_idx ON food_consumptions(consumed_date DESC, consumed_minute)',
    '''CREATE TABLE food_consumption_items (
      id TEXT PRIMARY KEY NOT NULL,
      consumption_id TEXT NOT NULL REFERENCES food_consumptions(id) ON DELETE CASCADE,
      food_id TEXT REFERENCES foods(id) ON DELETE SET NULL,
      food_name_snapshot TEXT NOT NULL,
      quantity REAL NOT NULL,
      unit TEXT NOT NULL,
      calories REAL,
      protein_g REAL,
      carbohydrates_g REAL,
      fat_g REAL,
      fibre_g REAL,
      order_index INTEGER NOT NULL DEFAULT 0,
      CHECK(quantity > 0)
    )''',
    'CREATE INDEX food_consumption_items_parent_idx ON food_consumption_items(consumption_id, order_index)',
  ];

  /// Rules are independent of dated occurrences. Each occurrence snapshots
  /// the obligation details so edits to a rule do not rewrite recorded history.
  static const List<String> _obligationSchema = [
    '''CREATE TABLE obligation_rules (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT 'Pessoal',
      start_minute INTEGER NOT NULL,
      end_minute INTEGER NOT NULL,
      recurrence TEXT NOT NULL DEFAULT 'weekly',
      weekdays_json TEXT NOT NULL DEFAULT '[]',
      start_date TEXT NOT NULL,
      end_date TEXT,
      priority TEXT NOT NULL DEFAULT 'normal',
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(start_minute >= 0 AND start_minute < 1440),
      CHECK(end_minute >= 0 AND end_minute < 1440),
      CHECK(start_minute != end_minute),
      CHECK(recurrence IN ('once','daily','weekly','custom')),
      CHECK(priority IN ('low','normal','high'))
    )''',
    'CREATE INDEX obligation_rules_active_idx ON obligation_rules(is_active, start_date, end_date)',
    '''CREATE TABLE obligation_exceptions (
      id TEXT PRIMARY KEY NOT NULL,
      rule_id TEXT NOT NULL REFERENCES obligation_rules(id) ON DELETE RESTRICT,
      occurrence_date TEXT NOT NULL,
      action TEXT NOT NULL,
      override_name TEXT,
      override_category TEXT,
      override_start_minute INTEGER,
      override_end_minute INTEGER,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(rule_id, occurrence_date),
      CHECK(action IN ('skip','override')),
      CHECK(override_start_minute IS NULL OR (override_start_minute >= 0 AND override_start_minute < 1440)),
      CHECK(override_end_minute IS NULL OR (override_end_minute >= 0 AND override_end_minute < 1440))
    )''',
    'CREATE INDEX obligation_exceptions_date_idx ON obligation_exceptions(occurrence_date)',
    '''CREATE TABLE obligation_occurrences (
      id TEXT PRIMARY KEY NOT NULL,
      rule_id TEXT NOT NULL REFERENCES obligation_rules(id) ON DELETE RESTRICT,
      occurrence_date TEXT NOT NULL,
      name_snapshot TEXT NOT NULL,
      category_snapshot TEXT NOT NULL,
      start_minute INTEGER NOT NULL,
      end_minute INTEGER NOT NULL,
      ends_next_day INTEGER NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'planned',
      note_snapshot TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(rule_id, occurrence_date),
      CHECK(start_minute >= 0 AND start_minute < 1440),
      CHECK(end_minute >= 0 AND end_minute < 1440),
      CHECK(start_minute != end_minute),
      CHECK(ends_next_day IN (0,1)),
      CHECK(status IN ('planned','completed','skipped'))
    )''',
    'CREATE INDEX obligation_occurrences_date_idx ON obligation_occurrences(occurrence_date, status)',
  ];

  /// Real executions of planned or ad-hoc activities. A row here means time
  /// was actually spent; planned blocks remain distinct (planejado != realizado).
  static const List<String> _executionSchema = [
    '''CREATE TABLE executions (
      id TEXT PRIMARY KEY NOT NULL,
      reference_type TEXT NOT NULL DEFAULT 'custom',
      reference_id TEXT,
      category TEXT NOT NULL DEFAULT '',
      title TEXT NOT NULL,
      started_at TEXT NOT NULL,
      ended_at TEXT,
      duration_minutes INTEGER NOT NULL,
      source TEXT NOT NULL DEFAULT 'manual',
      reference_date TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      CHECK(duration_minutes > 0),
      CHECK(reference_type IN ('routine_block','obligation','hobby','study','habit','custom'))
    )''',
    'CREATE INDEX executions_date_idx ON executions(reference_date, started_at)',
    'CREATE INDEX executions_category_idx ON executions(category, reference_date)',
  ];

  /// Quantitative habits with a unit and optional daily target.
  static const List<String> _habitSchema = [
    '''CREATE TABLE habits (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      unit TEXT NOT NULL DEFAULT 'vezes',
      target_value REAL,
      category TEXT NOT NULL DEFAULT '',
      active_days_json TEXT NOT NULL DEFAULT '[]',
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(target_value IS NULL OR target_value > 0)
    )''',
    'CREATE INDEX habits_active_idx ON habits(is_active, name COLLATE NOCASE)',
    '''CREATE TABLE habit_logs (
      id TEXT PRIMARY KEY NOT NULL,
      habit_id TEXT NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
      log_date TEXT NOT NULL,
      quantity REAL NOT NULL DEFAULT 0,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(habit_id, log_date),
      CHECK(quantity >= 0)
    )''',
    'CREATE INDEX habit_logs_date_idx ON habit_logs(log_date, habit_id)',
  ];

  /// Important dates and countdowns. Past dates are kept for history.
  static const List<String> _countdownSchema = [
    '''CREATE TABLE countdowns (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL,
      target_date TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT '',
      description TEXT NOT NULL DEFAULT '',
      is_archived INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    'CREATE INDEX countdowns_date_idx ON countdowns(is_archived, target_date)',
  ];

  /// Fixed Beto/Alfredo presentation plus editable, measurable trait rules.
  /// Check-ins are the only evidence this module stores; record-based traits
  /// read habit logs and study sessions instead of duplicating them.
  static const List<String> _comparisonSchema = [
    '''CREATE TABLE comparison_profiles (
      role TEXT PRIMARY KEY NOT NULL,
      display_name TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      updated_at TEXT NOT NULL,
      CHECK(role IN ('beto','alfredo'))
    )''',
    '''CREATE TABLE comparison_traits (
      id TEXT PRIMARY KEY NOT NULL,
      label TEXT NOT NULL,
      explanation TEXT NOT NULL DEFAULT '',
      target_character TEXT NOT NULL,
      measurement_type TEXT NOT NULL,
      source_id TEXT,
      threshold REAL NOT NULL,
      unit TEXT NOT NULL DEFAULT '',
      weight REAL NOT NULL DEFAULT 1,
      window_days INTEGER NOT NULL DEFAULT 0,
      is_sensitive INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(target_character IN ('beto','alfredo')),
      CHECK(measurement_type IN ('manual','habit_quantity','study_minutes')),
      CHECK(threshold > 0),
      CHECK(weight > 0),
      CHECK(window_days >= 0 AND window_days <= 365),
      CHECK(is_sensitive IN (0,1)),
      CHECK(is_active IN (0,1))
    )''',
    'CREATE INDEX comparison_traits_active_idx ON comparison_traits(is_active, created_at)',
    '''CREATE TABLE comparison_checkins (
      id TEXT PRIMARY KEY NOT NULL,
      trait_id TEXT NOT NULL REFERENCES comparison_traits(id) ON DELETE CASCADE,
      checkin_date TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(trait_id, checkin_date)
    )''',
    'CREATE INDEX comparison_checkins_date_idx ON comparison_checkins(checkin_date, trait_id)',
  ];

  /// Chama, XP ledger and cosmetic unlocks (v7). The ledger is append-only:
  /// awards and reversals carry unique idempotency keys and no note/title text.
  static const List<String> _gamificationSchema = [
    '''CREATE TABLE xp_ledger (
      id TEXT PRIMARY KEY NOT NULL,
      source_type TEXT NOT NULL,
      source_id TEXT NOT NULL,
      source_date TEXT NOT NULL,
      points INTEGER NOT NULL,
      entry_kind TEXT NOT NULL,
      reverses_entry_id TEXT,
      reason_code TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      CHECK(points != 0),
      CHECK(entry_kind IN ('award','reversal'))
    )''',
    "CREATE UNIQUE INDEX xp_ledger_award_key ON xp_ledger(source_type, source_id) WHERE entry_kind = 'award'",
    "CREATE UNIQUE INDEX xp_ledger_reversal_key ON xp_ledger(reverses_entry_id) WHERE entry_kind = 'reversal'",
    'CREATE INDEX xp_ledger_date_idx ON xp_ledger(source_date, source_type)',
    '''CREATE TABLE gamification_days (
      local_date TEXT PRIMARY KEY NOT NULL,
      state TEXT NOT NULL,
      acknowledged INTEGER NOT NULL DEFAULT 0,
      updated_at TEXT NOT NULL,
      CHECK(state IN ('active','rest','shielded','paused','missed')),
      CHECK(acknowledged IN (0,1))
    )''',
    '''CREATE TABLE gamification_shield_events (
      event_date TEXT PRIMARY KEY NOT NULL,
      position INTEGER NOT NULL,
      granted INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      CHECK(position > 0),
      CHECK(granted IN (0,1))
    )''',
    '''CREATE TABLE gamification_unlocks (
      unlock_key TEXT PRIMARY KEY NOT NULL,
      unlocked_at TEXT NOT NULL,
      source_type TEXT NOT NULL,
      source_id TEXT NOT NULL
    )''',
  ];

  /// Missions and their stable per-period occurrences (v8). Occurrences keep
  /// a snapshot of the mission rule so edits/archive preserve history.
  static const List<String> _missionsSchema = [
    '''CREATE TABLE missions (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      cadence TEXT NOT NULL,
      mode TEXT NOT NULL,
      criteria_type TEXT,
      source_type TEXT,
      source_id TEXT,
      threshold REAL NOT NULL DEFAULT 1,
      reward_xp INTEGER NOT NULL DEFAULT 20,
      start_date TEXT,
      end_date TEXT,
      is_archived INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(cadence IN ('daily','weekly','monthly','yearly')),
      CHECK(mode IN ('manual','integrated')),
      CHECK(threshold > 0),
      CHECK(reward_xp >= 5 AND reward_xp <= 100),
      CHECK(is_archived IN (0,1))
    )''',
    'CREATE INDEX missions_active_idx ON missions(is_archived, created_at)',
    '''CREATE TABLE mission_occurrences (
      id TEXT PRIMARY KEY NOT NULL,
      mission_id TEXT NOT NULL REFERENCES missions(id) ON DELETE CASCADE,
      period_key TEXT NOT NULL,
      period_start TEXT NOT NULL,
      period_end TEXT NOT NULL,
      title_snapshot TEXT NOT NULL,
      mode_snapshot TEXT NOT NULL,
      criteria_type_snapshot TEXT,
      source_type_snapshot TEXT,
      source_id_snapshot TEXT,
      threshold_snapshot REAL NOT NULL DEFAULT 1,
      reward_xp_snapshot INTEGER NOT NULL,
      progress REAL NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'open',
      completed_source TEXT,
      completed_at TEXT,
      completed_date TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(mission_id, period_key),
      CHECK(status IN ('open','completed')),
      CHECK(completed_source IS NULL OR completed_source IN ('manual','integrated'))
    )''',
    'CREATE INDEX mission_occurrences_period_idx ON mission_occurrences(period_start, period_end)',
  ];

  /// Single shopping list (v9). Items are private notes: no logging or sharing.
  static const List<String> _shoppingSchema = [
    '''CREATE TABLE shopping_items (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL,
      quantity TEXT NOT NULL DEFAULT '',
      is_done INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(is_done IN (0,1))
    )''',
    'CREATE INDEX shopping_items_done_idx ON shopping_items(is_done, created_at)',
  ];

  /// Guided weekly reflections (v10). Objective report metrics are computed
  /// from existing source records and never stored here.
  static const List<String> _weeklyReviewSchema = [
    '''CREATE TABLE weekly_reviews (
      week_start TEXT PRIMARY KEY NOT NULL,
      went_well TEXT NOT NULL DEFAULT '',
      blocker TEXT NOT NULL DEFAULT '',
      to_improve TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
  ];

  /// v11 growth batch: habit scheduling/type columns, goal links/priority and
  /// milestones, plus the private behavior-change module.
  static const List<({String table, String column, String sql})>
  _growthAlterColumns = [
    (
      table: 'habits',
      column: 'habit_kind',
      sql: "ALTER TABLE habits ADD COLUMN habit_kind TEXT NOT NULL DEFAULT 'positive'",
    ),
    (
      table: 'habits',
      column: 'weekly_target',
      sql: 'ALTER TABLE habits ADD COLUMN weekly_target INTEGER',
    ),
    (
      table: 'habits',
      column: 'start_date',
      sql: 'ALTER TABLE habits ADD COLUMN start_date TEXT',
    ),
    (
      table: 'habits',
      column: 'is_paused',
      sql: 'ALTER TABLE habits ADD COLUMN is_paused INTEGER NOT NULL DEFAULT 0',
    ),
    (
      table: 'goals',
      column: 'link_source',
      sql: 'ALTER TABLE goals ADD COLUMN link_source TEXT',
    ),
    (
      table: 'goals',
      column: 'link_source_id',
      sql: 'ALTER TABLE goals ADD COLUMN link_source_id TEXT',
    ),
    (
      table: 'goals',
      column: 'link_target',
      sql: 'ALTER TABLE goals ADD COLUMN link_target REAL',
    ),
    (
      table: 'goals',
      column: 'priority',
      sql: "ALTER TABLE goals ADD COLUMN priority TEXT NOT NULL DEFAULT 'normal'",
    ),
  ];

  static const List<String> _growthSchema = [
    '''CREATE TABLE IF NOT EXISTS goal_milestones (
      id TEXT PRIMARY KEY NOT NULL,
      goal_id TEXT NOT NULL REFERENCES goals(id) ON DELETE CASCADE,
      title TEXT NOT NULL,
      order_index INTEGER NOT NULL DEFAULT 0,
      is_done INTEGER NOT NULL DEFAULT 0,
      completed_at TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(is_done IN (0,1))
    )''',
    'CREATE INDEX IF NOT EXISTS goal_milestones_goal_idx ON goal_milestones(goal_id, order_index)',
    '''CREATE TABLE IF NOT EXISTS behaviors (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      behavior_type TEXT NOT NULL DEFAULT 'reduce',
      baseline_frequency REAL,
      target_frequency REAL,
      start_date TEXT,
      motivation TEXT NOT NULL DEFAULT '',
      replacement_strategy TEXT NOT NULL DEFAULT '',
      status TEXT NOT NULL DEFAULT 'active',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK(behavior_type IN ('reduce','limit','avoid')),
      CHECK(status IN ('active','paused','archived')),
      CHECK(baseline_frequency IS NULL OR baseline_frequency >= 0),
      CHECK(target_frequency IS NULL OR target_frequency >= 0)
    )''',
    'CREATE INDEX IF NOT EXISTS behaviors_status_idx ON behaviors(status, created_at)',
    '''CREATE TABLE IF NOT EXISTS behavior_urges (
      id TEXT PRIMARY KEY NOT NULL,
      behavior_id TEXT NOT NULL REFERENCES behaviors(id) ON DELETE CASCADE,
      occurred_at TEXT NOT NULL,
      intensity INTEGER NOT NULL,
      trigger_text TEXT NOT NULL DEFAULT '',
      emotion TEXT NOT NULL DEFAULT '',
      acted INTEGER NOT NULL DEFAULT 0,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      CHECK(intensity >= 1 AND intensity <= 5),
      CHECK(acted IN (0,1))
    )''',
    'CREATE INDEX IF NOT EXISTS behavior_urges_behavior_idx ON behavior_urges(behavior_id, occurred_at DESC)',
    '''CREATE TABLE IF NOT EXISTS behavior_occurrences (
      id TEXT PRIMARY KEY NOT NULL,
      behavior_id TEXT NOT NULL REFERENCES behaviors(id) ON DELETE CASCADE,
      occurred_at TEXT NOT NULL,
      quantity REAL,
      duration_minutes INTEGER,
      context_text TEXT NOT NULL DEFAULT '',
      trigger_text TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      CHECK(quantity IS NULL OR quantity > 0),
      CHECK(duration_minutes IS NULL OR duration_minutes > 0)
    )''',
    'CREATE INDEX IF NOT EXISTS behavior_occurrences_behavior_idx ON behavior_occurrences(behavior_id, occurred_at DESC)',
  ];
}
