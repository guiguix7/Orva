import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/core/theme/orva_tokens.dart';
import 'package:orva/features/home/home_widgets.dart';

void main() {
  tearDown(OrvaColors.resetAccent);

  test('accent palette applies and falls back to the default', () {
    expect(OrvaAccentPalette.values.length, 9);
    expect(OrvaAccentPalette.byId('aurora').label, 'Aurora');
    expect(OrvaAccentPalette.byId('pessego').label, 'Pêssego');
    OrvaColors.applyAccent('oceano');
    expect(OrvaColors.accent.id, 'oceano');
    expect(OrvaColors.primary, OrvaAccentPalette.byId('oceano').primary);
    OrvaColors.applyAccent('unknown');
    expect(OrvaColors.accent.id, OrvaAccentPalette.defaultId);
    expect(OrvaColors.primary, const Color(0xFF2F5D57));
  });

  test('quick action preference parses valid ids and ignores garbage', () {
    expect(
      parseHomeQuickActions('["task","google","task","bogus"]'),
      [HomeQuickAction.task, HomeQuickAction.google],
    );
    expect(parseHomeQuickActions('not json'), defaultHomeQuickActions);
    expect(parseHomeQuickActions('[]'), defaultHomeQuickActions);
    expect(parseHomeQuickActions(null), defaultHomeQuickActions);
  });

  test('category colors stay distinct and readable on the dark ribbon', () {
    expect(
      OrvaCategoryPalette.onDark('Estudos'),
      isNot(OrvaCategoryPalette.onDark('Trabalho')),
    );
    expect(
      OrvaCategoryPalette.onDark('Estudos'),
      isNot(OrvaCategoryPalette.onDark('Lazer')),
    );
    for (final category in const [
      'Estudos',
      'Trabalho',
      'Exercício',
      'Lazer',
      'Alimentação',
      'Rotina',
      'Sem categoria',
    ]) {
      final color = OrvaCategoryPalette.onDark(category);
      expect(color.computeLuminance(), greaterThan(0.25), reason: category);
    }
  });
}
