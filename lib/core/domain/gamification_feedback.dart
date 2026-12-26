import 'gamification.dart';

/// Pure, compact summary of what changed in progression after one real action.
/// It never reveals sensitive data and only reports positive progress so an
/// undo/correction does not produce a shaming message.
class GamificationFeedback {
  const GamificationFeedback({
    required this.xpGained,
    required this.previousLevel,
    required this.newLevel,
    required this.chamaLit,
    required this.newUnlocks,
  });

  final int xpGained;
  final int previousLevel;
  final int newLevel;
  final bool chamaLit;
  final List<UnlockableItem> newUnlocks;

  bool get isEmpty =>
      xpGained <= 0 &&
      newLevel <= previousLevel &&
      !chamaLit &&
      newUnlocks.isEmpty;

  static GamificationFeedback between(
    GamificationState before,
    GamificationState after,
  ) {
    final unlockedNow = after.unlockedKeys.difference(before.unlockedKeys);
    return GamificationFeedback(
      xpGained: after.totalXp - before.totalXp,
      previousLevel: before.level,
      newLevel: after.level,
      chamaLit: before.todayState != 'active' && after.todayState == 'active',
      newUnlocks: [
        for (final item in Gamification.catalog)
          if (unlockedNow.contains(item.key)) item,
      ],
    );
  }

  /// Compact copy for the post-action snackbar, e.g.
  /// `+5 XP · Chama acesa · Nível 2 alcançado`.
  String get message {
    final parts = <String>[];
    if (xpGained > 0) parts.add('+$xpGained XP');
    if (chamaLit) parts.add('Chama acesa');
    if (newLevel > previousLevel) parts.add('Nível $newLevel alcançado');
    if (newUnlocks.isNotEmpty) {
      parts.add('Novo desbloqueio: ${newUnlocks.first.label}');
    }
    return parts.join(' · ');
  }
}
