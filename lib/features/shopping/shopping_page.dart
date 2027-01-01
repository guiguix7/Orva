import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/orva_repository.dart';
import '../../core/database/shopping_repository.dart';
import '../../core/widgets/orva_widgets.dart';

class ShoppingPage extends ConsumerStatefulWidget {
  const ShoppingPage({super.key});
  @override
  ConsumerState<ShoppingPage> createState() => _ShoppingPageState();
}

class _ShoppingPageState extends ConsumerState<ShoppingPage> {
  bool _loading = true;
  List<Map<String, Object?>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await ref.read(repositoryProvider).getShoppingItems();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _loading = false);
        showOrvaError(context, error);
      }
    }
  }

  Future<void> _add() async {
    final title = TextEditingController();
    final quantity = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => DialogDisposer(
        onDispose: () {
          title.dispose();
          quantity.dispose();
        },
        child: AlertDialog(
          title: const Text('Novo item'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Item *'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: quantity,
                decoration: const InputDecoration(
                  labelText: 'Quantidade',
                  hintText: 'Ex.: 2 kg, 1 caixa',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    try {
      if (ok == true) {
        await ref
            .read(repositoryProvider)
            .saveShoppingItem(title: title.text, quantity: quantity.text);
        await _load();
      }
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  Future<void> _clearDone() async {
    final ok = await confirmAction(
      context,
      title: 'Limpar comprados?',
      message: 'Os itens marcados serão removidos da lista.',
      actionLabel: 'Limpar',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(repositoryProvider).clearDoneShoppingItems();
      await _load();
    } catch (error) {
      if (mounted) showOrvaError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDone = _items.any((item) => item['is_done'] == 1);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lista de compras'),
        actions: [
          if (hasDone)
            IconButton(
              tooltip: 'Limpar comprados',
              icon: const Icon(Icons.cleaning_services_outlined),
              onPressed: _clearDone,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Adicionar item',
        onPressed: _add,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
          ? OrvaEmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Lista vazia',
              message: 'Adicione itens para lembrar o que comprar.',
              actionLabel: 'Adicionar',
              onAction: _add,
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                final id = item['id'] as String;
                final done = item['is_done'] == 1;
                final quantity = (item['quantity'] as String? ?? '').trim();
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Checkbox(
                      value: done,
                      onChanged: (value) async {
                        try {
                          await ref
                              .read(repositoryProvider)
                              .setShoppingItemDone(id, value ?? false);
                          await _load();
                        } catch (error) {
                          if (context.mounted) showOrvaError(context, error);
                        }
                      },
                    ),
                    title: Text(
                      item['title'] as String,
                      style: done
                          ? const TextStyle(
                              decoration: TextDecoration.lineThrough,
                            )
                          : null,
                    ),
                    subtitle: quantity.isEmpty ? null : Text(quantity),
                    trailing: IconButton(
                      tooltip: 'Excluir item',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        try {
                          await ref
                              .read(repositoryProvider)
                              .deleteShoppingItem(id);
                          await _load();
                        } catch (error) {
                          if (context.mounted) showOrvaError(context, error);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
