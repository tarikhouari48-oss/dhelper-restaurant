import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/order_model.dart';
import '../models/menu_item_model.dart';

final restaurantServiceProvider =
    Provider<RestaurantService>((ref) => RestaurantService());

SupabaseClient get _db => Supabase.instance.client;

class RestaurantService {

  // ── Orders ────────────────────────────────────────────────────────────────

  Stream<List<RestaurantOrder>> watchOrders() {
    return _db
        .from('orders')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((rows) => rows
            .map((r) => RestaurantOrder.fromSupabase(r))
            .where((o) =>
                o.status != OrderStatus.delivered &&
                o.status != OrderStatus.rejected)
            .toList());
  }

  Future<RestaurantOrder> createOrder(RestaurantOrder order) async {
    final row = await _db
        .from('orders')
        .insert(order.toSupabase())
        .select()
        .single();
    return RestaurantOrder.fromSupabase(row);
  }

  Future<void> updateOrderStatus(String id, OrderStatus status) async {
    await _db
        .from('orders')
        .update({'status': status.name})
        .eq('id', id);
  }

  // ── Menu ──────────────────────────────────────────────────────────────────

  static const _defaultMenu = [
    ('m1',  'Durum Pollo',       6.50, 'Durum'),
    ('m2',  'Durum Carne',       6.50, 'Durum'),
    ('m3',  'Durum Mixto',       7.00, 'Durum'),
    ('m4',  'Kebab Plato Pollo', 8.00, 'Kebab'),
    ('m5',  'Kebab Plato Carne', 8.00, 'Kebab'),
    ('m6',  'Kebab Plato Mixto', 8.50, 'Kebab'),
    ('m7',  'Burger Pollo',      7.50, 'Burger'),
    ('m8',  'Burger Carne',      7.50, 'Burger'),
    ('m9',  'Burger Doble',      9.00, 'Burger'),
    ('m10', 'Patatas Fritas',    2.50, 'Extras'),
    ('m11', 'Patatas + Salsa',   3.00, 'Extras'),
    ('m12', 'Ensalada',          2.00, 'Extras'),
    ('m13', 'Coca-Cola',         1.50, 'Bebidas'),
    ('m14', 'Agua',              1.00, 'Bebidas'),
    ('m15', 'Fanta',             1.50, 'Bebidas'),
  ];

  List<MenuItem> _cachedMenu = [];
  List<MenuItem> get currentMenu => List.unmodifiable(_cachedMenu);

  Stream<List<MenuItem>> watchMenu() {
    return _db
        .from('menu_items')
        .stream(primaryKey: ['id'])
        .order('category')
        .asyncMap((rows) async {
          if (rows.isEmpty) {
            await _seedMenu();
            return _cachedMenu;
          }
          _cachedMenu = rows.map((r) => MenuItem(
            id: r['id'] as String,
            name: r['name'] as String,
            price: (r['price'] as num).toDouble(),
            category: r['category'] as String,
            isAvailable: r['is_available'] as bool? ?? true,
          )).toList();
          return List<MenuItem>.unmodifiable(_cachedMenu);
        });
  }

  Future<void> _seedMenu() async {
    final existing = await _db.from('menu_items').select('id');
    final existingIds = (existing as List).map((r) => r['id'] as String).toSet();
    final toInsert = _defaultMenu
        .where((e) => !existingIds.contains(e.$1))
        .map((e) => {
              'id': e.$1,
              'name': e.$2,
              'price': e.$3,
              'category': e.$4,
              'is_available': true,
            })
        .toList();
    if (toInsert.isNotEmpty) {
      await _db.from('menu_items').insert(toInsert);
    }
    final rows = await _db.from('menu_items').select().order('category');
    _cachedMenu = (rows as List).map((r) => MenuItem(
      id: r['id'] as String,
      name: r['name'] as String,
      price: (r['price'] as num).toDouble(),
      category: r['category'] as String,
      isAvailable: r['is_available'] as bool? ?? true,
    )).toList();
  }

  Future<void> toggleMenuItemAvailability(String id) async {
    final item = _cachedMenu.firstWhere((m) => m.id == id);
    await _db
        .from('menu_items')
        .update({'is_available': !item.isAvailable})
        .eq('id', id);
  }

  Future<void> addMenuItem(MenuItem item) async {
    final id = 'm${DateTime.now().millisecondsSinceEpoch}';
    await _db.from('menu_items').insert({
      'id': id,
      'name': item.name,
      'price': item.price,
      'category': item.category.isEmpty ? 'Otros' : item.category,
      'is_available': true,
    });
  }

  Future<void> updateMenuItem(MenuItem item) async {
    await _db.from('menu_items').update({
      'name': item.name,
      'price': item.price,
      'category': item.category,
      'is_available': item.isAvailable,
    }).eq('id', item.id);
  }

  Future<void> deleteMenuItem(String id) async {
    await _db.from('menu_items').delete().eq('id', id);
  }

  // ── Restaurant settings ───────────────────────────────────────────────────

  Future<Map<String, String>> getRestaurantSettings() async {
    final rows = await _db
        .from('restaurant_settings')
        .select()
        .eq('id', 'restaurant');
    if ((rows as List).isEmpty) return {};
    final r = rows.first as Map<String, dynamic>;
    return {
      'name':    r['name']    as String? ?? '',
      'address': r['address'] as String? ?? '',
      'phone':   r['phone']   as String? ?? '',
      'hours':   r['hours']   as String? ?? '',
    };
  }

  Future<void> saveRestaurantSettings({
    required String name,
    required String address,
    required String phone,
    required String hours,
  }) async {
    await _db.from('restaurant_settings').upsert({
      'id': 'restaurant',
      'name': name,
      'address': address,
      'phone': phone,
      'hours': hours,
    });
  }
}
