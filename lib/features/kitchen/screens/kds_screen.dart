import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/order_model.dart';
import '../../../core/services/restaurant_service.dart';
import '../../../core/services/sound_service.dart';

const _autoReadyMinutes = 10;

final _kdsOrdersProvider = StreamProvider<List<RestaurantOrder>>((ref) {
  return ref.watch(restaurantServiceProvider).watchOrders();
});

class KdsScreen extends ConsumerStatefulWidget {
  const KdsScreen({super.key});

  @override
  ConsumerState<KdsScreen> createState() => _KdsScreenState();
}

class _KdsScreenState extends ConsumerState<KdsScreen> {
  int _prevPendingCount = 0;
  Timer? _alertTimer;
  // orderId → auto-ready timer
  final Map<String, Timer> _autoReadyTimers = {};

  void _startAlert() {
    _alertTimer?.cancel();
    SoundService.playNewOrder();
    _alertTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      SoundService.playNewOrder();
    });
  }

  void _stopAlert() {
    _alertTimer?.cancel();
    _alertTimer = null;
  }

  void _scheduleAutoReady(RestaurantOrder order) {
    if (_autoReadyTimers.containsKey(order.id)) return;
    final elapsed = DateTime.now().difference(order.createdAt);
    final remaining = Duration(minutes: _autoReadyMinutes) - elapsed;
    if (remaining.isNegative) {
      _markReady(order);
      return;
    }
    _autoReadyTimers[order.id] = Timer(remaining, () {
      _autoReadyTimers.remove(order.id);
      _markReady(order);
    });
  }

  void _markReady(RestaurantOrder order) {
    final svc = ref.read(restaurantServiceProvider);
    svc.updateOrderStatus(order.id, OrderStatus.ready);
    SoundService.playReady();
  }

  void _cancelAutoReady(String orderId) {
    _autoReadyTimers[orderId]?.cancel();
    _autoReadyTimers.remove(orderId);
  }

  @override
  void dispose() {
    _alertTimer?.cancel();
    for (final t in _autoReadyTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(_kdsOrdersProvider);

    ref.listen(_kdsOrdersProvider, (_, next) {
      final orders = next.valueOrNull ?? [];
      final svc = ref.read(restaurantServiceProvider);

      // Auto-set pending orders to preparing
      for (final o in orders) {
        if (o.status == OrderStatus.pending) {
          svc.updateOrderStatus(o.id, OrderStatus.preparing);
        }
      }

      // Sound alert for new orders
      final count = orders.where((o) =>
          o.status == OrderStatus.pending || o.status == OrderStatus.preparing).length;
      if (count > _prevPendingCount) _startAlert();
      if (count == 0) _stopAlert();
      _prevPendingCount = count;

      // Schedule auto-ready timers for preparing orders
      final preparing = orders.where((o) => o.status == OrderStatus.preparing);
      for (final o in preparing) {
        _scheduleAutoReady(o);
      }

      // Cancel timers for orders that are already ready/delivered
      final activeIds = orders.map((o) => o.id).toSet();
      final toCancel = _autoReadyTimers.keys
          .where((id) => !activeIds.contains(id))
          .toList();
      for (final id in toCancel) {
        _cancelAutoReady(id);
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Kitchen Display')),
      body: ordersAsync.when(
        data: (orders) {
          final active = orders
              .where((o) =>
                  o.status == OrderStatus.pending ||
                  o.status == OrderStatus.preparing)
              .toList();
          if (active.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 64, color: Color(0xFF10B981)),
                  SizedBox(height: 16),
                  Text('Todo al día!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('Sin pedidos pendientes', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: active.length,
            itemBuilder: (context, i) => _KdsCard(
              order: active[i],
              ref: ref,
              onReady: () {
                _cancelAutoReady(active[i].id);
                _markReady(active[i]);
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }
}

class _KdsCard extends StatelessWidget {
  final RestaurantOrder order;
  final WidgetRef ref;
  final VoidCallback onReady;

  const _KdsCard({required this.order, required this.ref, required this.onReady});

  String _elapsed() {
    final diff = DateTime.now().difference(order.createdAt);
    if (diff.inMinutes < 1) return '< 1 min';
    return '${diff.inMinutes} min';
  }

  int _remainingSeconds() {
    final elapsed = DateTime.now().difference(order.createdAt);
    final remaining = const Duration(minutes: _autoReadyMinutes) - elapsed;
    return remaining.isNegative ? 0 : remaining.inSeconds;
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _remainingSeconds();
    final isUrgent = remaining < 120;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'EN PREPARACIÓN',
                    style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
                if (order.fromAiCall) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.smart_toy_outlined, size: 16, color: Colors.purple),
                  const SizedBox(width: 4),
                  const Text('AI', style: TextStyle(color: Colors.purple, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(_elapsed(),
                        style: const TextStyle(color: Colors.grey, fontSize: 12)),
                    Text(
                      'auto: ${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontSize: 11,
                        color: isUrgent ? Colors.red : Colors.grey,
                        fontWeight: isUrgent ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(order.customerName,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            Text(order.deliveryAddress,
                style: const TextStyle(color: Colors.grey, fontSize: 13)),
            const Divider(height: 20),
            ...order.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6A00).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${item.quantity}x',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFFFF6A00)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(item.name, style: const TextStyle(fontSize: 14)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onReady,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Marcar Listo'),
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
