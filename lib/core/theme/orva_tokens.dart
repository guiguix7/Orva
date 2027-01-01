import 'package:flutter/material.dart';

import 'orva_theme.dart';

/// Spacing scale used by the redesigned surfaces. Values follow a 4pt grid so
/// vertical rhythm stays predictable across screens.
abstract final class OrvaSpace {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

abstract final class OrvaRadius {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double pill = 999;
}

abstract final class OrvaMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration base = Duration(milliseconds: 220);

  /// Honours the platform "reduce motion" preference.
  static Duration resolve(BuildContext context, Duration duration) =>
      MediaQuery.maybeDisableAnimationsOf(context) == true
      ? Duration.zero
      : duration;
}

/// Semantic colors for time-blocking categories. Colors are assigned by meaning
/// first (work, study, training...) and by a stable hash only as a fallback, so
/// a category keeps its identity between days and views.
abstract final class OrvaCategoryPalette {
  static List<Color> get _fallback => [
    OrvaColors.information,
    OrvaColors.primary,
    OrvaColors.terracotta,
    OrvaColors.mustard,
    const Color(0xFF7A9B76),
    const Color(0xFF8B6B9E),
  ];

  /// Bright, high-contrast variants used on dark brand surfaces (the Seu Dia
  /// ribbon and calendar highlights), where the regular palette disappears.
  static const List<Color> _onDarkFallback = [
    Color(0xFF8FC7E8),
    Color(0xFF7ED3C7),
    Color(0xFFF0A585),
    Color(0xFFF2D07B),
    Color(0xFFA8D49B),
    Color(0xFFC3ABDD),
  ];

  static String _key(String category) {
    final normalized = category.trim().toLowerCase();
    return normalized
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ç', 'c');
  }

  static Color _base(String category) {
    final key = _key(category);
    return switch (key) {
      _ when key.contains('trabalho') || key.contains('estagio') =>
        OrvaColors.information,
      _
          when key.contains('exerc') ||
              key.contains('treino') ||
              key.contains('academia') =>
        OrvaColors.success,
      _
          when key.contains('estud') ||
              key.contains('aula') ||
              key.contains('faculdade') ||
              key.contains('escola') =>
        OrvaColors.primary,
      _
          when key.contains('lazer') ||
              key.contains('hobby') ||
              key.contains('descanso') =>
        OrvaColors.terracotta,
      _ when key.contains('aliment') || key.contains('refei') =>
        OrvaColors.mustard,
      _ when key.contains('obriga') => const Color(0xFF8B6B9E),
      _ when key.contains('rotina') => const Color(0xFF7A9B76),
      _ when key.contains('google') => OrvaColors.information,
      '' => OrvaColors.tertiaryText,
      _ => _fallback[key.hashCode.abs() % _fallback.length],
    };
  }

  static Color of(BuildContext context, String category) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = _base(category);
    return isDark
        ? Color.alphaBlend(Colors.black.withValues(alpha: 0.18), color)
        : color;
  }

  /// Category color for use on dark surfaces such as the Home hero card.
  /// Colors stay vivid instead of being darkened, so segments remain distinct.
  static Color onDark(String category) {
    final key = _key(category);
    return switch (key) {
      _ when key.contains('trabalho') || key.contains('estagio') => const Color(
        0xFF86BCEA,
      ),
      _
          when key.contains('exerc') ||
              key.contains('treino') ||
              key.contains('academia') =>
        const Color(0xFF7ED39A),
      _
          when key.contains('estud') ||
              key.contains('aula') ||
              key.contains('faculdade') ||
              key.contains('escola') =>
        const Color(0xFF6FD0C4),
      _
          when key.contains('lazer') ||
              key.contains('hobby') ||
              key.contains('descanso') =>
        const Color(0xFFEE9B7A),
      _ when key.contains('aliment') || key.contains('refei') => const Color(
        0xFFF3CD74,
      ),
      _ when key.contains('obriga') => const Color(0xFFBDA5DC),
      _ when key.contains('rotina') => const Color(0xFFA9CE9B),
      _ when key.contains('google') => const Color(0xFF8DC2EE),
      '' => const Color(0xFFB9B4AC),
      _ => _onDarkFallback[key.hashCode.abs() % _onDarkFallback.length],
    };
  }

  static Color soft(BuildContext context, Color color) => color.withValues(
    alpha: Theme.of(context).brightness == Brightness.dark ? 0.22 : 0.13,
  );
}
