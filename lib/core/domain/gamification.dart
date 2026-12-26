import 'dart:math' as math;

/// Pure progression rules for Chama (daily streak), XP, levels and cosmetic
/// unlockables. No I/O, UI, clock or database access lives here so formulas and
/// streak transitions stay deterministic and testable.
abstract final class Gamification {
  static const int schemaVersion = 1;
  static const int maxShields = 2;
  static const int startingShields = 1;
  static const int repeatableDailyXpCap = 150;
  static const int shieldEarnEvery = 7;
  static const int defaultDailyGoal = 1;
  static const int maxDailyGoal = 5;
  static const int minSessionMinutesForXp = 10;
  static const int minStudyMinutesForXp = 15;
  static const int minHobbyMinutesForXp = 15;

  /// Parameters used by scoring/event filtering. Kept in one place so UI,
  /// repository and tests never scatter magic numbers.
  static const Map<String, XpRule> xpRules = {
    'checklist': XpRule(sourceType: 'checklist', points: 5, dailyCap: 5),
    'habit': XpRule(sourceType: 'habit', points: 10, dailyCap: 2),
    'execution': XpRule(sourceType: 'execution', points: 20, dailyCap: 2),
    'study': XpRule(sourceType: 'study', points: 15, dailyCap: 2),
    'hobby': XpRule(sourceType: 'hobby', points: 10, dailyCap: 1),
    'obligation': XpRule(sourceType: 'obligation', points: 10, dailyCap: 1),
    'goal': XpRule(sourceType: 'goal', points: 50, dailyCap: null),
    'daily_goal': XpRule(sourceType: 'daily_goal', points: 10, dailyCap: 1),
    // Mission rewards are defined per mission (5–100 XP), not by this rule.
    'mission': XpRule(sourceType: 'mission', points: 0, dailyCap: null),
  };

  static const Map<String, String> sourceLabels = {
    'checklist': 'Item de checklist',
    'habit': 'Hábito',
    'execution': 'Execução',
    'study': 'Estudo',
    'hobby': 'Hobby',
    'obligation': 'Obrigação',
    'goal': 'Meta concluída',
    'daily_goal': 'Meta diária',
    'mission': 'Missão concluída',
  };

  /// Deterministic source priority used when several actions compete for the
  /// same daily cap. Lower value wins.
  static const Map<String, int> sourcePriority = {
    'checklist': 0,
    'habit': 1,
    'execution': 2,
    'study': 3,
    'hobby': 4,
    'obligation': 5,
    'goal': 6,
    'daily_goal': 7,
    'mission': 8,
  };

  /// Streak milestones shown in Minha jornada and celebrated once each.
  static const List<int> streakMilestones = [3, 7, 14, 30, 60, 100, 365];

  static int? nextStreakMilestone(int streak) {
    for (final milestone in streakMilestones) {
      if (milestone > streak) return milestone;
    }
    return null;
  }

  /// Highest milestone already reached by the longest streak that has not yet
  /// been celebrated, or null when everything reached was seen.
  static int? pendingStreakMilestone(
    int longestStreak,
    Set<int> seen,
  ) {
    int? pending;
    for (final milestone in streakMilestones) {
      if (milestone <= longestStreak && !seen.contains(milestone)) {
        pending = milestone;
      }
    }
    return pending;
  }

  static String milestoneLabel(int days) => days == 1
      ? '1 dia'
      : '$days dias';

  static XpRule? ruleFor(String sourceType) => xpRules[sourceType];

  static String sourceLabel(String sourceType) =>
      sourceLabels[sourceType] ?? 'Ajuste de XP';

  /// Cumulative XP required to reach [level] (level >= 1).
  static int minXpForLevel(int level) {
    if (level <= 1) return 0;
    return 25 * (level - 1) * (level + 2);
  }

  /// XP needed to move from [level] to the next level.
  static int xpToNextLevel(int level) {
    final safe = math.max(1, level);
    return 100 + 50 * (safe - 1);
  }

  static int levelForXp(int totalXp) {
    if (totalXp <= 0) return 1;
    var level = 1;
    while (minXpForLevel(level + 1) <= totalXp) {
      level++;
    }
    return level;
  }

  static int clampDailyGoal(int value) => value.clamp(1, maxDailyGoal);

  static String dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  static DateTime parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) throw FormatException('Invalid local date: $key');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static String addDays(String key, int days) {
    final date = parseDateKey(key);
    return dateKey(DateTime(date.year, date.month, date.day + days));
  }

  static List<String> dateRange(String fromKey, String toKey) {
    final result = <String>[];
    var current = fromKey;
    while (current.compareTo(toKey) <= 0) {
      result.add(current);
      current = addDays(current, 1);
    }
    return result;
  }

  /// Whether [totalXp] should be negative after corrupt input; XP never goes
  /// below zero.
  static int netXp(Iterable<int> entries) {
    var total = 0;
    for (final value in entries) {
      total += value;
    }
    return math.max(0, total);
  }

  // ---------------------------------------------------------------------------
  // Cosmetic catalog
  // ---------------------------------------------------------------------------

  static const String freeHeroStyle = 'classico';
  static const String freeCelebrationStyle = 'sutil';

  static const List<UnlockableItem> catalog = [
    UnlockableItem(
      key: 'palette:aurora',
      kind: UnlockKind.palette,
      id: 'aurora',
      label: 'Paleta Aurora',
      description: 'Nova cor de destaque para o app.',
      requirement: UnlockRequirement.level,
      threshold: 2,
    ),
    UnlockableItem(
      key: 'title:ritmo_proprio',
      kind: UnlockKind.title,
      id: 'ritmo_proprio',
      label: 'Ritmo próprio',
      description: 'Título opcional exibido em Minha jornada.',
      requirement: UnlockRequirement.level,
      threshold: 3,
    ),
    UnlockableItem(
      key: 'hero:entardecer',
      kind: UnlockKind.heroStyle,
      id: 'entardecer',
      label: 'Seu Dia · Entardecer',
      description: 'Fundo quente para o card Seu Dia.',
      requirement: UnlockRequirement.level,
      threshold: 4,
    ),
    UnlockableItem(
      key: 'palette:floresta',
      kind: UnlockKind.palette,
      id: 'floresta',
      label: 'Paleta Floresta',
      description: 'Nova cor de destaque para o app.',
      requirement: UnlockRequirement.level,
      threshold: 5,
    ),
    UnlockableItem(
      key: 'celebration:faisca',
      kind: UnlockKind.celebrationStyle,
      id: 'faisca',
      label: 'Celebração Faísca',
      description: 'Detalhe discreto nas celebrações de progresso.',
      requirement: UnlockRequirement.level,
      threshold: 6,
    ),
    UnlockableItem(
      key: 'title:constante',
      kind: UnlockKind.title,
      id: 'constante',
      label: 'Constante',
      description: 'Título opcional exibido em Minha jornada.',
      requirement: UnlockRequirement.level,
      threshold: 7,
    ),
    UnlockableItem(
      key: 'palette:grafite',
      kind: UnlockKind.palette,
      id: 'grafite',
      label: 'Paleta Grafite',
      description: 'Nova cor de destaque para o app.',
      requirement: UnlockRequirement.level,
      threshold: 8,
    ),
    UnlockableItem(
      key: 'hero:ceu_noturno',
      kind: UnlockKind.heroStyle,
      id: 'ceu_noturno',
      label: 'Seu Dia · Céu noturno',
      description: 'Fundo azul profundo para o card Seu Dia.',
      requirement: UnlockRequirement.level,
      threshold: 10,
    ),
    UnlockableItem(
      key: 'icon:chama',
      kind: UnlockKind.icon,
      id: 'chama',
      label: 'Ícone Chama',
      description: 'Ícone alternativo do app com a Chama.',
      requirement: UnlockRequirement.level,
      threshold: 15,
    ),
    UnlockableItem(
      key: 'icon:sol',
      kind: UnlockKind.icon,
      id: 'sol',
      label: 'Ícone Sol',
      description: 'Ícone alternativo dourado do app.',
      requirement: UnlockRequirement.streak,
      threshold: 100,
    ),
    UnlockableItem(
      key: 'title:direcao_firme',
      kind: UnlockKind.title,
      id: 'direcao_firme',
      label: 'Direção firme',
      description: 'Título opcional exibido em Minha jornada.',
      requirement: UnlockRequirement.level,
      threshold: 12,
    ),
    UnlockableItem(
      key: 'badge:tres_dias',
      kind: UnlockKind.badge,
      id: 'tres_dias',
      label: 'Três dias',
      description: 'Primeiro marco da Chama.',
      requirement: UnlockRequirement.streak,
      threshold: 3,
    ),
    UnlockableItem(
      key: 'badge:semana_acesa',
      kind: UnlockKind.badge,
      id: 'semana_acesa',
      label: 'Semana acesa',
      description: 'Sete dias de constância.',
      requirement: UnlockRequirement.streak,
      threshold: 7,
    ),
    UnlockableItem(
      key: 'title:semana_acesa',
      kind: UnlockKind.title,
      id: 'semana_acesa',
      label: 'Semana acesa',
      description: 'Título opcional exibido em Minha jornada.',
      requirement: UnlockRequirement.streak,
      threshold: 7,
    ),
    UnlockableItem(
      key: 'palette:pessego',
      kind: UnlockKind.palette,
      id: 'pessego',
      label: 'Paleta Pêssego',
      description: 'Nova cor de destaque para o app.',
      requirement: UnlockRequirement.streak,
      threshold: 14,
    ),
    UnlockableItem(
      key: 'badge:mes_constancia',
      kind: UnlockKind.badge,
      id: 'mes_constancia',
      label: 'Mês de constância',
      description: 'Trinta dias de constância.',
      requirement: UnlockRequirement.streak,
      threshold: 30,
    ),
    UnlockableItem(
      key: 'title:mes_constancia',
      kind: UnlockKind.title,
      id: 'mes_constancia',
      label: 'Mês de constância',
      description: 'Título opcional exibido em Minha jornada.',
      requirement: UnlockRequirement.streak,
      threshold: 30,
    ),
    UnlockableItem(
      key: 'badge:cem_dias',
      kind: UnlockKind.badge,
      id: 'cem_dias',
      label: 'Cem dias',
      description: 'Cem dias de constância.',
      requirement: UnlockRequirement.streak,
      threshold: 100,
    ),
    UnlockableItem(
      key: 'title:cem_dias',
      kind: UnlockKind.title,
      id: 'cem_dias',
      label: 'Cem dias',
      description: 'Título opcional exibido em Minha jornada.',
      requirement: UnlockRequirement.streak,
      threshold: 100,
    ),
    UnlockableItem(
      key: 'badge:um_ano_chama',
      kind: UnlockKind.badge,
      id: 'um_ano_chama',
      label: 'Um ano de chama',
      description: 'Um ano inteiro de constância.',
      requirement: UnlockRequirement.streak,
      threshold: 365,
    ),
    UnlockableItem(
      key: 'title:um_ano_chama',
      kind: UnlockKind.title,
      id: 'um_ano_chama',
      label: 'Um ano de chama',
      description: 'Título opcional exibido em Minha jornada.',
      requirement: UnlockRequirement.streak,
      threshold: 365,
    ),
    UnlockableItem(
      key: 'badge:primeira_meta',
      kind: UnlockKind.badge,
      id: 'primeira_meta',
      label: 'Primeira meta',
      description: 'Sua primeira meta concluída.',
      requirement: UnlockRequirement.firstGoal,
      threshold: 1,
    ),
  ];

  static UnlockableItem? itemByKey(String? key) {
    if (key == null || key.isEmpty) return null;
    for (final item in catalog) {
      if (item.key == key) return item;
    }
    return null;
  }

  static UnlockableItem? paletteItemForId(String? paletteId) {
    if (paletteId == null) return null;
    for (final item in catalog) {
      if (item.kind == UnlockKind.palette && item.id == paletteId) return item;
    }
    return null;
  }

  static UnlockableItem? heroItemForId(String? styleId) {
    if (styleId == null) return null;
    for (final item in catalog) {
      if (item.kind == UnlockKind.heroStyle && item.id == styleId) return item;
    }
    return null;
  }

  static UnlockableItem? celebrationItemForId(String? styleId) {
    if (styleId == null) return null;
    for (final item in catalog) {
      if (item.kind == UnlockKind.celebrationStyle && item.id == styleId) {
        return item;
      }
    }
    return null;
  }

  static UnlockableItem? iconItemForId(String? iconId) {
    if (iconId == null) return null;
    for (final item in catalog) {
      if (item.kind == UnlockKind.icon && item.id == iconId) return item;
    }
    return null;
  }

  static const String freeIconId = 'classico';

  static bool isFreeIcon(String id) => id == freeIconId;

  static const Map<String, String> appIconLabels = {
    'classico': 'Clássico',
    'chama': 'Ícone Chama',
    'sol': 'Ícone Sol',
  };

  static bool isFreePalette(String id) => const {
    'esmeralda',
    'terracota',
    'ouro',
    'oceano',
    'ameixa',
  }.contains(id);

  static bool isFreeHeroStyle(String id) => id == freeHeroStyle;

  static bool isFreeCelebrationStyle(String id) => id == freeCelebrationStyle;

  static String requirementLabel(UnlockableItem item) {
    return switch (item.requirement) {
      UnlockRequirement.level => 'Nível ${item.threshold}',
      UnlockRequirement.streak => '${item.threshold} dias de chama',
      UnlockRequirement.firstGoal => 'Conclua uma meta',
    };
  }

}

class XpRule {
  const XpRule({
    required this.sourceType,
    required this.points,
    required this.dailyCap,
  });

  final String sourceType;
  final int points;
  final int? dailyCap;
}

enum UnlockKind { palette, title, heroStyle, celebrationStyle, badge, icon }

enum UnlockRequirement { level, streak, firstGoal }

class UnlockableItem {
  const UnlockableItem({
    required this.key,
    required this.kind,
    required this.id,
    required this.label,
    required this.description,
    required this.requirement,
    required this.threshold,
  });

  final String key;
  final UnlockKind kind;
  final String id;
  final String label;
  final String description;
  final UnlockRequirement requirement;
  final int threshold;
}

/// Resolved state of one local date used by streak calculations.
class GamificationDay {
  const GamificationDay({
    required this.date,
    required this.state,
    this.acknowledged = false,
  });

  final String date;

  /// active, rest, shielded, paused, missed or pending (today only).
  final String state;
  final bool acknowledged;
}

class GamificationStreak {
  const GamificationStreak({
    required this.current,
    required this.longest,
    required this.pendingMissedDates,
    required this.countedPositions,
  });

  final int current;
  final int longest;

  /// Unacknowledged missed days since the last counted day. Empty when there
  /// is no recoverable gap or when a previous miss was already acknowledged.
  final List<String> pendingMissedDates;

  /// Position of each counted day inside its current/previous run (date -> n).
  final Map<String, int> countedPositions;
}

/// Computes current/longest streak, recoverable missed days and positions of
/// counted days. [days] must be chronological local dates ending with today.
/// Today may be `pending`; it never breaks the streak before the day ends.
GamificationStreak computeGamificationStreak(
  List<GamificationDay> days, {
  required int shieldsAvailable,
}) {
  var current = 0;
  var longest = 0;
  var run = 0;
  final pending = <String>[];
  var blockedPending = false;
  final positions = <String, int>{};

  if (days.isNotEmpty) {
    for (final day in days) {
      switch (day.state) {
        case 'active':
        case 'shielded':
          run++;
          positions[day.date] = run;
          if (run > longest) longest = run;
        case 'missed':
          run = 0;
        case 'rest':
        case 'paused':
        case 'pending':
          break;
      }
    }
    current = run;
  }

  if (days.isEmpty) {
    return const GamificationStreak(
      current: 0,
      longest: 0,
      pendingMissedDates: [],
      countedPositions: {},
    );
  }

  // Trailing gap since the last counted day, ignoring scheduled rest/pause.
  for (var i = days.length - 2; i >= 0; i--) {
    final day = days[i];
    if (day.state == 'active' || day.state == 'shielded') break;
    if (day.state == 'rest' || day.state == 'paused') continue;
    if (day.state == 'missed') {
      if (day.acknowledged) blockedPending = true;
      pending.insert(0, day.date);
    }
  }
  final recoverable = !blockedPending && pending.isNotEmpty;
  return GamificationStreak(
    current: current,
    longest: longest,
    pendingMissedDates: recoverable ? pending : const [],
    countedPositions: positions,
  );
}

class GamificationDayView {
  const GamificationDayView({
    required this.date,
    required this.state,
    required this.actions,
    required this.isToday,
  });

  final String date;

  /// active, rest, shielded, paused, missed, pending or none (before start).
  final String state;
  final int actions;
  final bool isToday;
}

class XpHistoryEntry {
  const XpHistoryEntry({
    required this.id,
    required this.sourceType,
    required this.sourceDate,
    required this.points,
    required this.isReversal,
    required this.createdAt,
  });

  final String id;
  final String sourceType;
  final String sourceDate;
  final int points;
  final bool isReversal;
  final String createdAt;
}

class GamificationState {
  const GamificationState({
    required this.totalXp,
    required this.level,
    required this.xpIntoLevel,
    required this.xpForNextLevel,
    required this.currentStreak,
    required this.longestStreak,
    required this.shieldsAvailable,
    required this.dailyGoal,
    required this.todayActions,
    required this.todayState,
    required this.autoShield,
    required this.activeWeekdays,
    required this.recentDays,
    required this.pendingRecoveryDates,
    required this.canUseShield,
    required this.unlockedKeys,
    required this.unlockDates,
    required this.history,
    required this.selectedTitleKey,
    required this.heroStyleId,
    required this.celebrationStyleId,
    required this.startedAt,
    required this.pausedUntil,
    required this.appIconId,
    required this.pendingMilestone,
    required this.reminderEnabled,
    required this.reminderMinute,
  });

  final int totalXp;
  final int level;
  final int xpIntoLevel;
  final int xpForNextLevel;
  final int currentStreak;
  final int longestStreak;
  final int shieldsAvailable;
  final int dailyGoal;
  final int todayActions;
  final String todayState;
  final bool autoShield;
  final Set<int> activeWeekdays;
  final List<GamificationDayView> recentDays;
  final List<String> pendingRecoveryDates;
  final bool canUseShield;
  final Set<String> unlockedKeys;

  /// Permanent unlock key -> local ISO timestamp when it was first earned.
  final Map<String, String> unlockDates;
  final List<XpHistoryEntry> history;
  final String selectedTitleKey;
  final String heroStyleId;
  final String celebrationStyleId;
  final String startedAt;
  final String? pausedUntil;
  final String appIconId;

  /// Highest reached streak milestone not yet celebrated, if any.
  final int? pendingMilestone;
  final bool reminderEnabled;
  final int reminderMinute;

  bool get todayGoalMet => todayActions >= dailyGoal;
  bool hasUnlock(String key) => unlockedKeys.contains(key);
  String? unlockDateFor(String key) => unlockDates[key];

  String get displayTitle {
    final title = Gamification.itemByKey(selectedTitleKey);
    if (title == null || title.kind != UnlockKind.title) return 'Nível $level';
    return 'Nível $level · ${title.label}';
  }
}
