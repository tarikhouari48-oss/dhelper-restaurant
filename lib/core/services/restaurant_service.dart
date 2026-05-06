import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../models/order_model.dart';
import '../models/menu_item_model.dart';

const _dbUrl = 'https://d-helper-f1331-default-rtdb.firebaseio.com';

final restaurantServiceProvider =
    Provider<RestaurantService>((ref) => RestaurantService());

class RestaurantService {
  final _client = http.Client();

  // ── Orders (Firebase REST API) ────────────────────────────────────────────

  Stream<List<RestaurantOrder>> watchOrders() async* {
    while (true) {
      try {
        final res = await _client
            .get(Uri.parse('$_dbUrl/orders.json'))
            .timeout(const Duration(seconds: 10));
        if (res.statusCode == 200 && res.body != 'null') {
          final map = Map<String, dynamic>.from(
              jsonDecode(res.body) as Map);
          final orders = map.entries.map((e) {
            final m = Map<String, dynamic>.from(e.value as Map);
            if (m['id'] == null || (m['id'] as String).isEmpty) {
              m['id'] = e.key;
            }
            return RestaurantOrder.fromMap(m);
          }).where((o) =>
              o.status != OrderStatus.delivered &&
              o.status != OrderStatus.rejected).toList();
          orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          yield orders;
        } else {
          yield [];
        }
      } catch (_) {
        yield [];
      }
      await Future.delayed(const Duration(seconds: 3));
    }
  }

  Future<RestaurantOrder> createOrder(RestaurantOrder order) async {
    final res = await _client.post(
      Uri.parse('$_dbUrl/orders.json'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(order.toMap()),
    );
    final key = (jsonDecode(res.body) as Map)['name'] as String;
    final withId = order.copyWith(id: key);
    await _client.patch(
      Uri.parse('$_dbUrl/orders/$key.json'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id': key}),
    );
    return withId;
  }

  Future<void> updateOrderStatus(String id, OrderStatus status) async {
    await _client.patch(
      Uri.parse('$_dbUrl/orders/$id.json'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'status': status.name}),
    );
  }

  // ── Menu (Firebase REST) ──────────────────────────────────────────────────

  static const _defaultMenu = [
    ('m1',  'Durum Pollo',      6.50, 'Durum'),
    ('m2',  'Durum Carne',      6.50, 'Durum'),
    ('m3',  'Durum Mixto',      7.00, 'Durum'),
    ('m4',  'Kebab Plato Pollo',8.00, 'Kebab'),
    ('m5',  'Kebab Plato Carne',8.00, 'Kebab'),
    ('m6',  'Kebab Plato Mixto',8.50, 'Kebab'),
    ('m7',  'Burger Pollo',     7.50, 'Burger'),
    ('m8',  'Burger Carne',     7.50, 'Burger'),
    ('m9',  'Burger Doble',     9.00, 'Burger'),
    ('m10', 'Patatas Fritas',   2.50, 'Extras'),
    ('m11', 'Patatas + Salsa',  3.00, 'Extras'),
    ('m12', 'Ensalada',         2.00, 'Extras'),
    ('m13', 'Coca-Cola',        1.50, 'Bebidas'),
    ('m14', 'Agua',             1.00, 'Bebidas'),
    ('m15', 'Fanta',            1.50, 'Bebidas'),
  ];

  List<MenuItem> _cachedMenu = [];

  Stream<List<MenuItem>> watchMenu() async* {
    while (true) {
      try {
        final res = await _client
            .get(Uri.parse('$_dbUrl/menu.json'))
            .timeout(const Duration(seconds: 10));
        if (res.statusCode == 200 && res.body != 'null') {
          final map = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
          _cachedMenu = map.entries.map((e) {
            final m = Map<String, dynamic>.from(e.value as Map);
            return MenuItem(
              id: e.key,
              name: m['name']?.toString() ?? '',
              price: (m['price'] as num?)?.toDouble() ?? 0,
              category: m['category']?.toString() ?? 'Otros',
              isAvailable: m['isAvailable'] as bool? ?? true,
            );
          }).toList();
          _cachedMenu.sort((a, b) => a.category.compareTo(b.category));
          yield List.unmodifiable(_cachedMenu);
        } else {
          await _seedMenu();
        }
      } catch (_) {
        if (_cachedMenu.isNotEmpty) yield List.unmodifiable(_cachedMenu);
      }
      await Future.delayed(const Duration(seconds: 3));
    }
  }

  Future<void> _seedMenu() async {
    for (final (id, name, price, cat) in _defaultMenu) {
      await _client.patch(
        Uri.parse('$_dbUrl/menu/$id.json'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'name': name, 'price': price, 'category': cat, 'isAvailable': true}),
      );
    }
  }

  Future<void> toggleMenuItemAvailability(String id) async {
    final item = _cachedMenu.firstWhere((m) => m.id == id, orElse: () => throw Exception());
    await _client.patch(
      Uri.parse('$_dbUrl/menu/$id.json'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'isAvailable': !item.isAvailable}),
    );
  }

  Future<void> addMenuItem(MenuItem item) async {
    final id = 'm${DateTime.now().millisecondsSinceEpoch}';
    await _client.patch(
      Uri.parse('$_dbUrl/menu/$id.json'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': item.name,
        'price': item.price,
        'category': item.category.isEmpty ? 'Otros' : item.category,
        'isAvailable': true,
      }),
    );
  }

  Future<void> deleteMenuItem(String id) async {
    await _client.delete(Uri.parse('$_dbUrl/menu/$id.json'));
  }

  List<MenuItem> get currentMenu => List.unmodifiable(_cachedMenu);
}
