import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orva/core/database/app_database.dart';
import 'package:orva/core/database/orva_repository.dart';
import 'package:orva/core/database/shopping_repository.dart';

void main() {
  late AppDatabase database;
  late OrvaRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = OrvaRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('shopping items persist, validate, toggle and clear', () async {
    await expectLater(
      repository.saveShoppingItem(title: '  '),
      throwsArgumentError,
    );
    final id = await repository.saveShoppingItem(
      title: 'Arroz',
      quantity: '2 kg',
    );
    await repository.saveShoppingItem(title: 'Feijão');
    var items = await repository.getShoppingItems();
    expect(items.map((item) => item['title']), ['Arroz', 'Feijão']);
    expect(items.first['quantity'], '2 kg');
    expect(items.first['is_done'], 0);

    await repository.setShoppingItemDone(id, true);
    items = await repository.getShoppingItems();
    expect(items.firstWhere((item) => item['id'] == id)['is_done'], 1);
    expect(items.last['title'], 'Arroz');

    await repository.saveShoppingItem(id: id, title: 'Arroz', quantity: '5 kg');
    items = await repository.getShoppingItems();
    final updated = items.firstWhere((item) => item['id'] == id);
    expect(updated['quantity'], '5 kg');
    expect(updated['is_done'], 1);

    await repository.clearDoneShoppingItems();
    items = await repository.getShoppingItems();
    expect(items.map((item) => item['title']), ['Feijão']);

    await repository.deleteShoppingItem(items.single['id'] as String);
    expect(await repository.getShoppingItems(), isEmpty);
  });

  test('backup v9 round-trips shopping items and v8 upgrades empty', () async {
    await repository.saveShoppingItem(title: 'Café', quantity: '1 pacote');
    final backup = await repository.exportBackup();
    expect(backup['version'], 11);
    final data = backup['data'] as Map<String, Object?>;
    expect(data['shopping_items'] as List, hasLength(1));

    final restoredDb = AppDatabase.forTesting(NativeDatabase.memory());
    final restored = OrvaRepository(restoredDb);
    try {
      await restored.importBackup(
        jsonDecode(jsonEncode(backup)) as Map<String, dynamic>,
      );
      final restoredItems = await restored.getShoppingItems();
      expect(restoredItems.single['title'], 'Café');

      final decoded = jsonDecode(jsonEncode(backup)) as Map<String, dynamic>;
      final legacyData =
          Map<String, dynamic>.from(decoded['data'] as Map<String, dynamic>)
            ..remove('shopping_items')
            ..remove('weekly_reviews')
            ..remove('goal_milestones')
            ..remove('behaviors')
            ..remove('behavior_urges')
            ..remove('behavior_occurrences');
      await restored.importBackup(<String, dynamic>{
        'format': 'orva_backup',
        'version': 8,
        'exportedAt': decoded['exportedAt'],
        'data': legacyData,
      });
      expect(await restored.getShoppingItems(), isEmpty);
    } finally {
      await restoredDb.close();
    }
  });

  test('schema v8 database upgrades and keeps existing rows', () async {
    final directory = await Directory.systemTemp.createTemp('orva_shopping');
    final file = File('${directory.path}/orva.sqlite');
    try {
      final first = AppDatabase.forTesting(NativeDatabase(file));
      final firstRepository = OrvaRepository(first);
      await firstRepository.saveNote(
        title: 'Nota antiga',
        content: 'Preservada',
      );
      await first.customStatement('DROP TABLE shopping_items');
      await first.customStatement('DROP TABLE weekly_reviews');
      await first.customStatement('PRAGMA user_version = 8');
      await first.close();

      final second = AppDatabase.forTesting(NativeDatabase(file));
      final secondRepository = OrvaRepository(second);
      try {
        expect(
          (await secondRepository.getNotes()).single['title'],
          'Nota antiga',
        );
        expect(await secondRepository.getShoppingItems(), isEmpty);
        await secondRepository.saveShoppingItem(title: 'Leite');
        expect(
          (await secondRepository.getShoppingItems()).single['title'],
          'Leite',
        );
      } finally {
        await second.close();
      }
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
