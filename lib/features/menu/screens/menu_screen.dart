import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/menu_item_model.dart';
import '../../../core/services/restaurant_service.dart';

const _orange = Color(0xFFFF6A00);

final _menuProvider = StreamProvider<List<MenuItem>>((ref) {
  return ref.watch(restaurantServiceProvider).watchMenu();
});

class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  String _selectedCat = 'Todos';

  @override
  Widget build(BuildContext context) {
    final menuAsync = ref.watch(_menuProvider);
    final svc = ref.read(restaurantServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Menú'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _showAddDialog(context, svc),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Añadir'),
              style: FilledButton.styleFrom(
                backgroundColor: _orange,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
            ),
          ),
        ],
      ),
      body: menuAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.menu_book_outlined, size: 56, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Menú vacío', style: TextStyle(color: Colors.grey, fontSize: 16)),
                ],
              ),
            );
          }

          final cats = ['Todos', ...items.map((i) => i.category).toSet().toList()..sort()];
          final activeCat = cats.contains(_selectedCat) ? _selectedCat : 'Todos';

          final filtered = activeCat == 'Todos'
              ? items
              : items.where((i) => i.category == _selectedCat).toList();

          final available = filtered.where((i) => i.isAvailable).length;

          return Column(
            children: [
              // ── Category chips ────────────────────────────────────
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  itemCount: cats.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = cats[i];
                    final selected = cat == activeCat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedCat = cat),
                      selectedColor: _orange,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : null,
                        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                      ),
                    );
                  },
                ),
              ),

              // ── Count bar ─────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Row(
                  children: [
                    Text(
                      '${filtered.length} artículos',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const Spacer(),
                    Text(
                      '$available disponibles',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),


              // ── List ──────────────────────────────────────────────
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) => _ItemTile(
                    item: filtered[i],
                    onToggle: () => svc.toggleMenuItemAvailability(filtered[i].id),
                    onDelete: () => _confirmDelete(context, svc, filtered[i]),
                    onEdit: () => _showEditDialog(context, svc, filtered[i]),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDelete(BuildContext context, RestaurantService svc, MenuItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar artículo'),
        content: Text('¿Eliminar "${item.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () { svc.deleteMenuItem(item.id); Navigator.pop(ctx); },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  void _showAddDialog(BuildContext context, RestaurantService svc) {
    _showItemDialog(context, svc, null);
  }

  void _showEditDialog(BuildContext context, RestaurantService svc, MenuItem item) {
    _showItemDialog(context, svc, item);
  }

  void _showItemDialog(BuildContext context, RestaurantService svc, MenuItem? existing) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
        text: existing != null ? existing.price.toStringAsFixed(2) : '');
    final catCtrl = TextEditingController(text: existing?.category ?? 'Platos');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Añadir artículo' : 'Editar artículo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                prefixIcon: Icon(Icons.fastfood_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Precio (€)',
                      prefixIcon: Icon(Icons.euro),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: catCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Categoría',
                      prefixIcon: Icon(Icons.category_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _orange),
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final price = double.tryParse(priceCtrl.text.replaceAll(',', '.')) ?? 0;
              final cat = catCtrl.text.trim().isEmpty ? 'Otros' : catCtrl.text.trim();
              if (existing != null) {
                svc.deleteMenuItem(existing.id);
              }
              svc.addMenuItem(MenuItem(id: '', name: name, price: price, category: cat));
              Navigator.pop(ctx);
            },
            child: Text(existing == null ? 'Añadir' : 'Guardar'),
          ),
        ],
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  final MenuItem item;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  const _ItemTile({
    required this.item,
    required this.onToggle,
    required this.onDelete,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final available = item.isAvailable;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: available
            ? _orange.withAlpha(12)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: available ? _orange.withAlpha(60) : Colors.transparent,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: available ? _orange.withAlpha(20) : Colors.grey.withAlpha(20),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.fastfood_outlined,
            color: available ? _orange : Colors.grey,
            size: 20,
          ),
        ),
        title: Text(
          item.name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: available ? null : Colors.grey,
          ),
        ),
        subtitle: Text(
          '${item.price.toStringAsFixed(2)}€  ·  ${item.category}',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: available,
              onChanged: (_) => onToggle(),
              activeColor: _orange,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.grey),
              onPressed: onEdit,
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
              onPressed: onDelete,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
