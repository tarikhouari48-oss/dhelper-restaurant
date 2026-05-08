import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/order_model.dart';
import '../../../core/services/restaurant_service.dart';

final _ordersStreamProvider = StreamProvider<List<RestaurantOrder>>((ref) {
  return ref.watch(restaurantServiceProvider).watchOrders();
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ordersAsync = ref.watch(_ordersStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/logo.png', height: 38),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'D-helper',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFF6A00),
                    height: 1.1,
                  ),
                ),
                const Text(
                  'Restaurant',
                  style: TextStyle(fontSize: 11, color: Colors.grey, height: 1.1),
                ),
              ],
            ),
          ],
        ),
      ),
      body: ordersAsync.when(
        data: (orders) {
          final pending = orders.where((o) => o.status == OrderStatus.pending).length;
          final preparing = orders.where((o) => o.status == OrderStatus.preparing).length;
          final ready = orders.where((o) => o.status == OrderStatus.ready).length;
          final revenue = orders
              .where((o) => o.status == OrderStatus.delivered)
              .fold(0.0, (s, o) => s + o.total);
          final delivered  = orders.where((o) => o.status == OrderStatus.delivered).length;
          final cancelled  = orders.where((o) => o.status == OrderStatus.rejected).length;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Stats row 1
              Row(
                children: [
                  _StatCard(label: 'Pendientes', value: '$pending',   color: Colors.orange,               icon: Icons.hourglass_empty),
                  const SizedBox(width: 12),
                  _StatCard(label: 'Preparando', value: '$preparing', color: Colors.blue,                 icon: Icons.soup_kitchen_outlined),
                  const SizedBox(width: 12),
                  _StatCard(label: 'Listos',     value: '$ready',     color: const Color(0xFF10B981),     icon: Icons.check_circle_outline),
                ],
              ),
              const SizedBox(height: 12),
              // Stats row 2
              Row(
                children: [
                  _StatCard(
                    label: 'Ingresos',
                    value: '${revenue.toStringAsFixed(2)}€',
                    color: theme.colorScheme.primary,
                    icon: Icons.euro_outlined,
                  ),
                  const SizedBox(width: 12),
                  _StatCard(
                    label: 'Entregados',
                    value: '$delivered',
                    color: const Color(0xFF10B981),
                    icon: Icons.delivery_dining_outlined,
                  ),
                  const SizedBox(width: 12),
                  _StatCard(
                    label: 'Cancelados',
                    value: '$cancelled',
                    color: Colors.red,
                    icon: Icons.cancel_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // Quick actions
              Text('Acciones rápidas', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ActionCard(
                      icon: Icons.restaurant_outlined,
                      label: 'Cocina',
                      color: Colors.blue,
                      onTap: () => context.go('/kitchen'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionCard(
                      icon: Icons.add_circle_outline,
                      label: 'Nuevo pedido',
                      color: const Color(0xFFFF6A00),
                      onTap: () => context.go('/new-order'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionCard(
                      icon: Icons.phone_in_talk_outlined,
                      label: 'Llamada AI',
                      color: Colors.purple,
                      onTap: () => context.go('/calls'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // Recent orders
              Text('Pedidos recientes', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if (orders.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('No orders yet', style: TextStyle(color: Colors.grey)),
                  ),
                )
              else
                ...orders.take(5).map((o) => _OrderTile(order: o)),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _StatCard({required this.label, required this.value, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 4),
              Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: color)),
              Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 8),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  final RestaurantOrder order;
  const _OrderTile({required this.order});

  Color _statusColor(OrderStatus s) => switch (s) {
        OrderStatus.pending => Colors.orange,
        OrderStatus.accepted => Colors.amber,
        OrderStatus.preparing => Colors.blue,
        OrderStatus.ready => const Color(0xFF10B981),
        OrderStatus.pickedUp => Colors.teal,
        OrderStatus.delivered => Colors.grey,
        OrderStatus.rejected => Colors.red,
      };

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(order.status);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: order.fromAiCall
            ? const CircleAvatar(
                backgroundColor: Colors.purple,
                child: Icon(Icons.smart_toy_outlined, color: Colors.white, size: 18),
              )
            : CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(Icons.receipt_outlined, color: color, size: 18),
              ),
        title: Text(order.customerName, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${order.items.length} artículos • ${order.total.toStringAsFixed(2)}€'),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            order.status.name,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
