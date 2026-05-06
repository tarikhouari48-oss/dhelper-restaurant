import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/order_model.dart';
import '../../../core/models/menu_item_model.dart';
import '../../../core/services/restaurant_service.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/services/ticket_service.dart';

const _orange = Color(0xFFFF6A00);

class NewOrderScreen extends ConsumerStatefulWidget {
  const NewOrderScreen({super.key});

  @override
  ConsumerState<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends ConsumerState<NewOrderScreen> {
  final _nameCtrl    = TextEditingController();
  final _phoneCtrl   = TextEditingController();
  final _addressCtrl = TextEditingController();

  final Map<String, int> _selected = {};
  PaymentType _paymentType = PaymentType.cash;

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  double get _total {
    final svc = ref.read(restaurantServiceProvider);
    double sum = 0;
    for (final entry in _selected.entries) {
      if (entry.value == 0) continue;
      try {
        final item = svc.currentMenu.firstWhere((m) => m.id == entry.key);
        sum += item.price * entry.value;
      } catch (_) {}
    }
    return sum;
  }

  Future<void> _submit() async {
    final name    = _nameCtrl.text.trim();
    final phone   = _phoneCtrl.text.trim();
    final address = _addressCtrl.text.trim();

    if (name.isEmpty || phone.isEmpty || address.isEmpty) {
      setState(() => _error = 'Rellena todos los campos');
      return;
    }
    final svc = ref.read(restaurantServiceProvider);
    final items = _selected.entries
        .where((e) => e.value > 0)
        .map((e) {
          final m = svc.currentMenu.firstWhere((m) => m.id == e.key);
          return OrderItem(name: m.name, quantity: e.value, price: m.price);
        })
        .toList();

    if (items.isEmpty) {
      setState(() => _error = 'Añade al menos un artículo');
      return;
    }

    setState(() { _loading = true; _error = null; });

    final created = await svc.createOrder(RestaurantOrder(
      id: '',
      customerName: name,
      phoneNumber: phone,
      deliveryAddress: address,
      items: items,
      status: OrderStatus.pending,
      createdAt: DateTime.now(),
      paymentType: _paymentType,
    ));

    SoundService.playNewOrder();
    await TicketService().printOrderTickets(created);

    if (mounted) {
      _nameCtrl.clear();
      _phoneCtrl.clear();
      _addressCtrl.clear();
      setState(() { _selected.clear(); _loading = false; });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pedido creado'),
          backgroundColor: _orange,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final svc = ref.watch(restaurantServiceProvider);
    final menu = svc.currentMenu;

    final categories = menu.map((m) => m.category).toSet().toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nuevo Pedido'),
        actions: [
          if (_total > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '€${_total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: _orange,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Customer info ──────────────────────────────────
            _SectionHeader('CLIENTE'),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              decoration: const InputDecoration(
                labelText: 'Teléfono',
                prefixIcon: Icon(Icons.phone_outlined),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _addressCtrl,
              decoration: const InputDecoration(
                labelText: 'Dirección de entrega',
                prefixIcon: Icon(Icons.location_on_outlined),
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 20),

            // ── Payment type ───────────────────────────────────
            _SectionHeader('PAGO'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _PaymentOption(
                    icon: Icons.payments_outlined,
                    label: 'Efectivo',
                    selected: _paymentType == PaymentType.cash,
                    onTap: () => setState(() => _paymentType = PaymentType.cash),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PaymentOption(
                    icon: Icons.credit_card_outlined,
                    label: 'Tarjeta',
                    selected: _paymentType == PaymentType.card,
                    onTap: () => setState(() => _paymentType = PaymentType.card),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ── Menu items ─────────────────────────────────────
            _SectionHeader('ARTÍCULOS'),
            const SizedBox(height: 8),
            ...categories.map((cat) => _CategorySection(
                  category: cat,
                  items: menu.where((m) => m.category == cat).toList(),
                  selected: _selected,
                  onChanged: (id, qty) => setState(() => _selected[id] = qty),
                )),
            const SizedBox(height: 8),

            // ── Error ──────────────────────────────────────────
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
              const SizedBox(height: 10),
            ],

            // ── Submit ─────────────────────────────────────────
            FilledButton.icon(
              onPressed: _loading ? null : _submit,
              icon: _loading
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_outline),
              label: Text(
                _total > 0
                    ? 'Confirmar pedido · €${_total.toStringAsFixed(2)}'
                    : 'Confirmar pedido',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                backgroundColor: _orange,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  final String category;
  final List<MenuItem> items;
  final Map<String, int> selected;
  final void Function(String id, int qty) onChanged;

  const _CategorySection({
    required this.category,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            category.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 0.8,
            ),
          ),
        ),
        ...items.map((item) {
          final qty = selected[item.id] ?? 0;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: qty > 0
                  ? _orange.withAlpha(15)
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: qty > 0 ? _orange.withAlpha(80) : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name,
                          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                      Text('€${item.price.toStringAsFixed(2)}',
                          style: const TextStyle(color: Colors.grey, fontSize: 12)),
                    ],
                  ),
                ),
                _QtyControl(
                  qty: qty,
                  onDecrement: qty > 0 ? () => onChanged(item.id, qty - 1) : null,
                  onIncrement: () => onChanged(item.id, qty + 1),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 4),
      ],
    );
  }
}

class _QtyControl extends StatelessWidget {
  final int qty;
  final VoidCallback? onDecrement;
  final VoidCallback onIncrement;

  const _QtyControl({required this.qty, required this.onDecrement, required this.onIncrement});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (qty > 0) ...[
          GestureDetector(
            onTap: onDecrement,
            child: Container(
              width: 28, height: 28,
              decoration: BoxDecoration(
                color: Colors.red.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.remove, size: 16, color: Colors.red),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '$qty',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ],
        GestureDetector(
          onTap: onIncrement,
          child: Container(
            width: 28, height: 28,
            decoration: const BoxDecoration(color: _orange, shape: BoxShape.circle),
            child: const Icon(Icons.add, size: 16, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 0.8,
        ),
      );
}

class _PaymentOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? _orange.withAlpha(20) : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? _orange : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? _orange : Colors.grey),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? _orange : Colors.grey,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
