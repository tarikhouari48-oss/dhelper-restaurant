import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/order_model.dart';
import '../../../core/models/menu_item_model.dart';
import '../../../core/services/restaurant_service.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/services/ticket_service.dart';

const _orange = Color(0xFFFF6A00);
const _orangeLight = Color(0xFFFFF3EB);

final _menuProvider = StreamProvider<List<MenuItem>>((ref) {
  return ref.watch(restaurantServiceProvider).watchMenu();
});

class NewOrderScreen extends ConsumerStatefulWidget {
  const NewOrderScreen({super.key});

  @override
  ConsumerState<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends ConsumerState<NewOrderScreen> {
  final _nameCtrl    = TextEditingController();
  final _phoneCtrl   = TextEditingController();
  final _addressCtrl = TextEditingController();

  final Map<String, int> _cart = {};
  PaymentType _payment = PaymentType.cash;
  String _selectedCat  = 'Todos';
  bool _loading        = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  double _total(List<MenuItem> menu) {
    double sum = 0;
    for (final e in _cart.entries) {
      if (e.value == 0) continue;
      try {
        final item = menu.firstWhere((m) => m.id == e.key);
        sum += item.price * e.value;
      } catch (_) {}
    }
    return sum;
  }

  int get _cartCount => _cart.values.fold(0, (a, b) => a + b);

  void _add(String id)    => setState(() => _cart[id] = (_cart[id] ?? 0) + 1);
  void _remove(String id) => setState(() {
    final v = (_cart[id] ?? 0) - 1;
    if (v <= 0) _cart.remove(id); else _cart[id] = v;
  });

  Future<void> _submit(List<MenuItem> menu) async {
    final name    = _nameCtrl.text.trim();
    final phone   = _phoneCtrl.text.trim();
    final address = _addressCtrl.text.trim();

    if (name.isEmpty || phone.isEmpty || address.isEmpty) {
      setState(() => _error = 'Rellena todos los campos del cliente');
      return;
    }
    final items = _cart.entries
        .where((e) => e.value > 0)
        .map((e) {
          final m = menu.firstWhere((m) => m.id == e.key);
          return OrderItem(name: m.name, quantity: e.value, price: m.price);
        })
        .toList();

    if (items.isEmpty) {
      setState(() => _error = 'Añade al menos un artículo');
      return;
    }

    setState(() { _loading = true; _error = null; });
    final svc = ref.read(restaurantServiceProvider);

    final created = await svc.createOrder(RestaurantOrder(
      id: '',
      customerName: name,
      phoneNumber: phone,
      deliveryAddress: address,
      items: items,
      status: OrderStatus.pending,
      createdAt: DateTime.now(),
      paymentType: _payment,
    ));

    SoundService.playNewOrder();
    await TicketService().printOrderTickets(created);

    if (mounted) {
      _nameCtrl.clear();
      _phoneCtrl.clear();
      _addressCtrl.clear();
      setState(() { _cart.clear(); _loading = false; _error = null; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✓ Pedido creado'),
        backgroundColor: _orange,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final menuAsync = ref.watch(_menuProvider);
    final menu = menuAsync.valueOrNull ?? [];

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final wide = constraints.maxWidth >= 700;

        if (wide) {
          return _WideLayout(
            menu: menu,
            cart: _cart,
            payment: _payment,
            selectedCat: _selectedCat,
            nameCtrl: _nameCtrl,
            phoneCtrl: _phoneCtrl,
            addressCtrl: _addressCtrl,
            loading: _loading,
            error: _error,
            total: _total(menu),
            cartCount: _cartCount,
            onAdd: _add,
            onRemove: _remove,
            onCatChange: (c) => setState(() => _selectedCat = c),
            onPaymentChange: (p) => setState(() => _payment = p),
            onSubmit: () => _submit(menu),
          );
        } else {
          return _NarrowLayout(
            menu: menu,
            cart: _cart,
            payment: _payment,
            selectedCat: _selectedCat,
            nameCtrl: _nameCtrl,
            phoneCtrl: _phoneCtrl,
            addressCtrl: _addressCtrl,
            loading: _loading,
            error: _error,
            total: _total(menu),
            cartCount: _cartCount,
            onAdd: _add,
            onRemove: _remove,
            onCatChange: (c) => setState(() => _selectedCat = c),
            onPaymentChange: (p) => setState(() => _payment = p),
            onSubmit: () => _submit(menu),
          );
        }
      },
    );
  }
}

// ═══════════════════════════════════════════════════════
//  WIDE LAYOUT — split view (items | order panel)
// ═══════════════════════════════════════════════════════

class _WideLayout extends StatelessWidget {
  final List<MenuItem> menu;
  final Map<String, int> cart;
  final PaymentType payment;
  final String selectedCat;
  final TextEditingController nameCtrl, phoneCtrl, addressCtrl;
  final bool loading;
  final String? error;
  final double total;
  final int cartCount;
  final void Function(String) onAdd, onRemove, onCatChange;
  final void Function(PaymentType) onPaymentChange;
  final VoidCallback onSubmit;

  const _WideLayout({
    required this.menu, required this.cart, required this.payment,
    required this.selectedCat, required this.nameCtrl, required this.phoneCtrl,
    required this.addressCtrl, required this.loading, required this.error,
    required this.total, required this.cartCount,
    required this.onAdd, required this.onRemove, required this.onCatChange,
    required this.onPaymentChange, required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // ── Items grid (left 60%) ──
        Expanded(
          flex: 60,
          child: _ItemsPanel(
            menu: menu,
            cart: cart,
            selectedCat: selectedCat,
            onAdd: onAdd,
            onRemove: onRemove,
            onCatChange: onCatChange,
          ),
        ),
        // ── Divider ──
        Container(width: 1, color: Theme.of(context).dividerColor),
        // ── Order panel (right 40%) ──
        SizedBox(
          width: 340,
          child: _OrderPanel(
            menu: menu,
            cart: cart,
            payment: payment,
            nameCtrl: nameCtrl,
            phoneCtrl: phoneCtrl,
            addressCtrl: addressCtrl,
            loading: loading,
            error: error,
            total: total,
            onRemove: onRemove,
            onAdd: onAdd,
            onPaymentChange: onPaymentChange,
            onSubmit: onSubmit,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════
//  NARROW LAYOUT — items full + FAB cart + bottom sheet
// ═══════════════════════════════════════════════════════

class _NarrowLayout extends StatelessWidget {
  final List<MenuItem> menu;
  final Map<String, int> cart;
  final PaymentType payment;
  final String selectedCat;
  final TextEditingController nameCtrl, phoneCtrl, addressCtrl;
  final bool loading;
  final String? error;
  final double total;
  final int cartCount;
  final void Function(String) onAdd, onRemove, onCatChange;
  final void Function(PaymentType) onPaymentChange;
  final VoidCallback onSubmit;

  const _NarrowLayout({
    required this.menu, required this.cart, required this.payment,
    required this.selectedCat, required this.nameCtrl, required this.phoneCtrl,
    required this.addressCtrl, required this.loading, required this.error,
    required this.total, required this.cartCount,
    required this.onAdd, required this.onRemove, required this.onCatChange,
    required this.onPaymentChange, required this.onSubmit,
  });

  void _openCart(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .85,
        minChildSize: .4,
        maxChildSize: .95,
        builder: (_, sc) => _OrderPanel(
          menu: menu, cart: cart, payment: payment,
          nameCtrl: nameCtrl, phoneCtrl: phoneCtrl, addressCtrl: addressCtrl,
          loading: loading, error: error, total: total,
          onRemove: onRemove, onAdd: onAdd,
          onPaymentChange: onPaymentChange, onSubmit: onSubmit,
          scrollController: sc,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _ItemsPanel(
        menu: menu, cart: cart, selectedCat: selectedCat,
        onAdd: onAdd, onRemove: onRemove, onCatChange: onCatChange,
      ),
      floatingActionButton: cartCount > 0
          ? FloatingActionButton.extended(
              onPressed: () => _openCart(context),
              backgroundColor: _orange,
              icon: Badge(
                label: Text('$cartCount'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              label: Text(
                '€${total.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            )
          : null,
    );
  }
}

// ═══════════════════════════════════════════════════════
//  ITEMS PANEL — categories + grid
// ═══════════════════════════════════════════════════════

class _ItemsPanel extends StatelessWidget {
  final List<MenuItem> menu;
  final Map<String, int> cart;
  final String selectedCat;
  final void Function(String) onAdd, onRemove, onCatChange;

  const _ItemsPanel({
    required this.menu, required this.cart, required this.selectedCat,
    required this.onAdd, required this.onRemove, required this.onCatChange,
  });

  @override
  Widget build(BuildContext context) {
    final cats = ['Todos', ...menu.map((i) => i.category).toSet().toList()..sort()];
    final active = cats.contains(selectedCat) ? selectedCat : 'Todos';
    final filtered = active == 'Todos'
        ? menu.where((i) => i.isAvailable).toList()
        : menu.where((i) => i.category == active && i.isAvailable).toList();

    return Column(
      children: [
        // ── AppBar-style header ──
        Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Nuevo Pedido',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              // Category chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: cats.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = cats[i];
                    final sel = cat == active;
                    return GestureDetector(
                      onTap: () => onCatChange(cat),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: sel ? _orange : Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            color: sel ? Colors.white : Theme.of(context).colorScheme.onSurface,
                            fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
        const Divider(height: 1),
        // ── Items grid ──
        Expanded(
          child: menu.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? Center(
                      child: Text('Sin artículos en "$active"',
                          style: const TextStyle(color: Colors.grey)))
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 180,
                        mainAxisExtent: 110,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) => _ItemCard(
                        item: filtered[i],
                        qty: cart[filtered[i].id] ?? 0,
                        onAdd: () => onAdd(filtered[i].id),
                        onRemove: () => onRemove(filtered[i].id),
                      ),
                    ),
        ),
      ],
    );
  }
}

// ── Item card ──────────────────────────────────────────

class _ItemCard extends StatelessWidget {
  final MenuItem item;
  final int qty;
  final VoidCallback onAdd, onRemove;

  const _ItemCard({
    required this.item, required this.qty,
    required this.onAdd, required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final selected = qty > 0;
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onAdd,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: selected ? _orangeLight : cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? _orange : Colors.transparent,
            width: 2,
          ),
          boxShadow: selected
              ? [BoxShadow(color: _orange.withAlpha(40), blurRadius: 8, offset: const Offset(0, 2))]
              : [],
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    item.name,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: selected ? _orange : cs.onSurface,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '€${item.price.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: selected ? _orange : Colors.grey,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      if (selected)
                        GestureDetector(
                          onTap: onRemove,
                          child: Container(
                            width: 26, height: 26,
                            decoration: const BoxDecoration(
                              color: _orange, shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.remove, size: 14, color: Colors.white),
                          ),
                        )
                      else
                        Container(
                          width: 26, height: 26,
                          decoration: const BoxDecoration(color: _orange, shape: BoxShape.circle),
                          child: const Icon(Icons.add, size: 14, color: Colors.white),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            // Qty badge
            if (qty > 0)
              Positioned(
                top: 6, right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: _orange,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$qty',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
//  ORDER PANEL — customer info + cart + confirm
// ═══════════════════════════════════════════════════════

class _OrderPanel extends StatelessWidget {
  final List<MenuItem> menu;
  final Map<String, int> cart;
  final PaymentType payment;
  final TextEditingController nameCtrl, phoneCtrl, addressCtrl;
  final bool loading;
  final String? error;
  final double total;
  final void Function(String) onRemove, onAdd;
  final void Function(PaymentType) onPaymentChange;
  final VoidCallback onSubmit;
  final ScrollController? scrollController;

  const _OrderPanel({
    required this.menu, required this.cart, required this.payment,
    required this.nameCtrl, required this.phoneCtrl, required this.addressCtrl,
    required this.loading, required this.error, required this.total,
    required this.onRemove, required this.onAdd,
    required this.onPaymentChange, required this.onSubmit,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cartItems = cart.entries
        .where((e) => e.value > 0)
        .map((e) {
          try {
            final m = menu.firstWhere((m) => m.id == e.key);
            return (item: m, qty: e.value);
          } catch (_) { return null; }
        })
        .whereType<({MenuItem item, int qty})>()
        .toList();

    return Container(
      color: cs.surface,
      child: Column(
        children: [
          // ── Drag handle (narrow only) ──
          if (scrollController != null)
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 4),
                width: 36, height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          // ── Header ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const Icon(Icons.receipt_long_outlined, color: _orange, size: 20),
                const SizedBox(width: 8),
                Text('Resumen del pedido',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const Divider(height: 1),
          // ── Scrollable content ──
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              children: [

                // ── Customer fields ──
                _FieldLabel('CLIENTE'),
                const SizedBox(height: 6),
                _Field(ctrl: nameCtrl, hint: 'Nombre', icon: Icons.person_outline),
                const SizedBox(height: 8),
                _Field(ctrl: phoneCtrl, hint: 'Teléfono', icon: Icons.phone_outlined,
                    keyboard: TextInputType.phone),
                const SizedBox(height: 8),
                _Field(ctrl: addressCtrl, hint: 'Dirección de entrega',
                    icon: Icons.location_on_outlined),
                const SizedBox(height: 16),

                // ── Payment ──
                _FieldLabel('PAGO'),
                const SizedBox(height: 8),
                _PaymentRow(current: payment, onChanged: onPaymentChange),
                const SizedBox(height: 16),

                // ── Cart items ──
                _FieldLabel('ARTÍCULOS'),
                const SizedBox(height: 8),
                if (cartItems.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    alignment: Alignment.center,
                    child: const Text('Toca un artículo para añadirlo',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                  )
                else
                  ...cartItems.map((e) => _CartRow(
                    item: e.item,
                    qty: e.qty,
                    onAdd: () => onAdd(e.item.id),
                    onRemove: () => onRemove(e.item.id),
                  )),

                if (cartItems.isNotEmpty) ...[
                  const Divider(height: 24),
                  // ── Total ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('TOTAL',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                      Text('€${total.toStringAsFixed(2)}',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w900, color: _orange)),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],

                // ── Error ──
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!,
                      style: const TextStyle(color: Colors.red, fontSize: 12)),
                ],
                const SizedBox(height: 16),

                // ── Confirm button ──
                FilledButton.icon(
                  onPressed: loading ? null : onSubmit,
                  icon: loading
                      ? const SizedBox(width: 18, height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle_outline),
                  label: Text(
                    total > 0
                        ? 'Confirmar · €${total.toStringAsFixed(2)}'
                        : 'Confirmar pedido',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                    backgroundColor: _orange,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Cart row ───────────────────────────────────────────

class _CartRow extends StatelessWidget {
  final MenuItem item;
  final int qty;
  final VoidCallback onAdd, onRemove;

  const _CartRow({required this.item, required this.qty, required this.onAdd, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          // Qty controls
          GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 26, height: 26,
              decoration: BoxDecoration(
                color: Colors.red.withAlpha(20), shape: BoxShape.circle,
              ),
              child: const Icon(Icons.remove, size: 14, color: Colors.red),
            ),
          ),
          Container(
            width: 30,
            alignment: Alignment.center,
            child: Text('$qty',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ),
          GestureDetector(
            onTap: onAdd,
            child: Container(
              width: 26, height: 26,
              decoration: const BoxDecoration(color: _orange, shape: BoxShape.circle),
              child: const Icon(Icons.add, size: 14, color: Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          // Name
          Expanded(
            child: Text(item.name,
                style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          // Price
          Text(
            '€${(item.price * qty).toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: _orange),
          ),
        ],
      ),
    );
  }
}

// ── Payment row ────────────────────────────────────────

class _PaymentRow extends StatelessWidget {
  final PaymentType current;
  final void Function(PaymentType) onChanged;

  const _PaymentRow({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _PayChip(icon: Icons.payments_outlined,  label: 'Efectivo', type: PaymentType.cash,  current: current, onTap: onChanged),
        const SizedBox(width: 8),
        _PayChip(icon: Icons.credit_card_outlined, label: 'Tarjeta', type: PaymentType.card, current: current, onTap: onChanged),
        const SizedBox(width: 8),
        _PayChip(icon: Icons.phone_android,       label: 'Bizum',   type: PaymentType.bizum, current: current, onTap: onChanged),
      ],
    );
  }
}

class _PayChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final PaymentType type, current;
  final void Function(PaymentType) onTap;

  const _PayChip({required this.icon, required this.label, required this.type,
      required this.current, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sel = type == current;
    return Expanded(
      child: GestureDetector(
        onTap: () => onTap(type),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: sel ? _orangeLight : Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: sel ? _orange : Colors.transparent, width: 1.5),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: sel ? _orange : Colors.grey),
              const SizedBox(height: 3),
              Text(label, style: TextStyle(
                fontSize: 11, fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                color: sel ? _orange : Colors.grey,
              )),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Small helpers ──────────────────────────────────────

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold,
          color: Colors.grey, letterSpacing: 1));
}

class _Field extends StatelessWidget {
  final TextEditingController ctrl;
  final String hint;
  final IconData icon;
  final TextInputType? keyboard;

  const _Field({required this.ctrl, required this.hint, required this.icon, this.keyboard});

  @override
  Widget build(BuildContext context) => TextField(
    controller: ctrl,
    keyboardType: keyboard,
    textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, size: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      isDense: true,
    ),
  );
}
