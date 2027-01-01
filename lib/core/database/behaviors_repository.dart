import 'package:drift/drift.dart';

import 'orva_repository.dart';

/// Private behavior-change records. These tables are local-only and are never
/// read by widgets, notifications, logs, XP or Chama calculations.
extension BehaviorsRepository on OrvaRepository {
  Future<List<Map<String, Object?>>> getBehaviors({
    bool includeArchived = false,
  }) => rows('''
        SELECT * FROM behaviors
        ${includeArchived ? '' : "WHERE status != 'archived'"}
        ORDER BY CASE status WHEN 'active' THEN 0 WHEN 'paused' THEN 1 ELSE 2 END,
                 created_at DESC
      ''');

  Future<String> saveBehavior({
    String? id,
    required String name,
    String description = '',
    String behaviorType = 'reduce',
    double? baselineFrequency,
    double? targetFrequency,
    String? startDate,
    String motivation = '',
    String replacementStrategy = '',
    String status = 'active',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty)
      throw ArgumentError('Informe o nome do comportamento.');
    if (!const {'reduce', 'limit', 'avoid'}.contains(behaviorType)) {
      throw ArgumentError('Tipo de comportamento inválido.');
    }
    if (!const {'active', 'paused', 'archived'}.contains(status)) {
      throw ArgumentError('Status do comportamento inválido.');
    }
    for (final value in [baselineFrequency, targetFrequency]) {
      if (value != null && (!value.isFinite || value < 0)) {
        throw ArgumentError('A frequência deve ser um número não negativo.');
      }
    }
    final cleanStart =
        startDate != null &&
            RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(startDate.trim())
        ? startDate.trim()
        : null;
    final now = timestamp();
    final behaviorId = id ?? newId();
    if (id == null) {
      await execute(
        '''INSERT INTO behaviors(
          id, name, description, behavior_type, baseline_frequency,
          target_frequency, start_date, motivation, replacement_strategy,
          status, created_at, updated_at
        ) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)''',
        [
          behaviorId,
          cleanName,
          description.trim(),
          behaviorType,
          baselineFrequency,
          targetFrequency,
          cleanStart,
          motivation.trim(),
          replacementStrategy.trim(),
          status,
          now,
          now,
        ],
      );
    } else {
      final existing = await rows('SELECT id FROM behaviors WHERE id=?', [
        Variable.withString(id),
      ]);
      if (existing.isEmpty)
        throw ArgumentError('Comportamento não encontrado.');
      await execute(
        '''UPDATE behaviors SET
          name=?, description=?, behavior_type=?, baseline_frequency=?,
          target_frequency=?, start_date=?, motivation=?, replacement_strategy=?,
          status=?, updated_at=?
        WHERE id=?''',
        [
          cleanName,
          description.trim(),
          behaviorType,
          baselineFrequency,
          targetFrequency,
          cleanStart,
          motivation.trim(),
          replacementStrategy.trim(),
          status,
          now,
          id,
        ],
      );
    }
    return behaviorId;
  }

  Future<void> setBehaviorStatus(String id, String status) {
    if (!const {'active', 'paused', 'archived'}.contains(status)) {
      throw ArgumentError('Status do comportamento inválido.');
    }
    return execute('UPDATE behaviors SET status=?, updated_at=? WHERE id=?', [
      status,
      timestamp(),
      id,
    ]);
  }

  /// Deletes the behavior and all its private urge/occurrence records.
  Future<void> deleteBehavior(String id) => db.transaction(() async {
    await execute('DELETE FROM behavior_urges WHERE behavior_id=?', [id]);
    await execute('DELETE FROM behavior_occurrences WHERE behavior_id=?', [id]);
    await execute('DELETE FROM behaviors WHERE id=?', [id]);
  });

  Future<void> saveBehaviorUrge({
    required String behaviorId,
    DateTime? occurredAt,
    required int intensity,
    String trigger = '',
    String emotion = '',
    bool acted = false,
    String note = '',
  }) async {
    if (intensity < 1 || intensity > 5) {
      throw ArgumentError('A intensidade deve estar entre 1 e 5.');
    }
    await _requireBehavior(behaviorId);
    await execute(
      '''INSERT INTO behavior_urges(
        id, behavior_id, occurred_at, intensity, trigger_text, emotion, acted, note, created_at
      ) VALUES(?,?,?,?,?,?,?,?,?)''',
      [
        newId(),
        behaviorId,
        (occurredAt ?? DateTime.now()).toIso8601String(),
        intensity,
        trigger.trim(),
        emotion.trim(),
        acted ? 1 : 0,
        note.trim(),
        timestamp(),
      ],
    );
  }

  Future<void> saveBehaviorOccurrence({
    required String behaviorId,
    DateTime? occurredAt,
    double? quantity,
    int? durationMinutes,
    String context = '',
    String trigger = '',
    String note = '',
  }) async {
    if (quantity != null && (!quantity.isFinite || quantity <= 0)) {
      throw ArgumentError('A quantidade deve ser maior que zero.');
    }
    if (durationMinutes != null && durationMinutes <= 0) {
      throw ArgumentError('A duração deve ser maior que zero.');
    }
    await _requireBehavior(behaviorId);
    await execute(
      '''INSERT INTO behavior_occurrences(
        id, behavior_id, occurred_at, quantity, duration_minutes,
        context_text, trigger_text, note, created_at
      ) VALUES(?,?,?,?,?,?,?,?,?)''',
      [
        newId(),
        behaviorId,
        (occurredAt ?? DateTime.now()).toIso8601String(),
        quantity,
        durationMinutes,
        context.trim(),
        trigger.trim(),
        note.trim(),
        timestamp(),
      ],
    );
  }

  Future<void> _requireBehavior(String behaviorId) async {
    final existing = await rows('SELECT id FROM behaviors WHERE id=?', [
      Variable.withString(behaviorId),
    ]);
    if (existing.isEmpty) throw ArgumentError('Comportamento não encontrado.');
  }

  Future<List<Map<String, Object?>>> getBehaviorUrges(String behaviorId) =>
      rows(
        'SELECT * FROM behavior_urges WHERE behavior_id=? ORDER BY occurred_at DESC',
        [Variable.withString(behaviorId)],
      );

  Future<List<Map<String, Object?>>> getBehaviorOccurrences(
    String behaviorId,
  ) => rows(
    'SELECT * FROM behavior_occurrences WHERE behavior_id=? ORDER BY occurred_at DESC',
    [Variable.withString(behaviorId)],
  );
}
