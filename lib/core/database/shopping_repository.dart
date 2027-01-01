import 'orva_repository.dart';

/// Persistence for the single local shopping list (schema v9).
extension ShoppingRepository on OrvaRepository {
  Future<List<Map<String, Object?>>> getShoppingItems() => rows('''
        SELECT * FROM shopping_items
        ORDER BY is_done ASC, created_at ASC, id ASC
      ''');

  Future<String> saveShoppingItem({
    String? id,
    required String title,
    String quantity = '',
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Informe o nome do item.');
    }
    final now = timestamp();
    final itemId = id ?? newId();
    if (id == null) {
      await execute(
        'INSERT INTO shopping_items(id,title,quantity,is_done,created_at,updated_at) '
        'VALUES(?,?,?,0,?,?)',
        [itemId, cleanTitle, quantity.trim(), now, now],
      );
    } else {
      await execute(
        'UPDATE shopping_items SET title=?,quantity=?,updated_at=? WHERE id=?',
        [cleanTitle, quantity.trim(), now, id],
      );
    }
    return itemId;
  }

  Future<void> setShoppingItemDone(String id, bool done) => execute(
    'UPDATE shopping_items SET is_done=?,updated_at=? WHERE id=?',
    [done ? 1 : 0, timestamp(), id],
  );

  Future<void> deleteShoppingItem(String id) =>
      execute('DELETE FROM shopping_items WHERE id=?', [id]);

  Future<void> clearDoneShoppingItems() =>
      execute('DELETE FROM shopping_items WHERE is_done=1');
}
