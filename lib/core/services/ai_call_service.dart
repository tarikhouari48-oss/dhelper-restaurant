import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/order_model.dart';
import '../models/menu_item_model.dart';

final aiCallServiceProvider = Provider<AiCallService>((ref) => AiCallService());

enum CallState { idle, ringing, transcribing, orderDetected }

class DetectedOrder {
  final String customerName;
  final String phoneNumber;
  final String deliveryAddress;
  final List<OrderItem> items;
  final PaymentType paymentType;

  const DetectedOrder({
    required this.customerName,
    required this.phoneNumber,
    required this.deliveryAddress,
    required this.items,
    this.paymentType = PaymentType.cash,
  });

  double get total => items.fold(0, (s, i) => s + i.price * i.quantity);
}

class AiCallService {
  final _callStateCtrl = StreamController<CallState>.broadcast();
  final _detectedOrderCtrl = StreamController<DetectedOrder?>.broadcast();
  final _rng = Random();

  Stream<CallState> get callStateStream => _callStateCtrl.stream;
  Stream<DetectedOrder?> get detectedOrderStream => _detectedOrderCtrl.stream;

  CallState _state = CallState.idle;

  // Multilingual customer simulation data
  static const _customers = [
    // Spanish
    (name: 'Miguel Torres',    phone: '+34 633 211 445', address: 'Carrer de Provença 78, Barcelona'),
    (name: 'Ana García',       phone: '+34 644 322 556', address: 'Avinguda Diagonal 155, Barcelona'),
    (name: 'Carlos López',     phone: '+34 655 433 667', address: 'Gran Via 450, Barcelona'),
    (name: 'Laura Fernández',  phone: '+34 666 544 778', address: 'Carrer de Mallorca 300, Barcelona'),
    // Arabic / Darija
    (name: 'Ahmed Benali',     phone: '+34 677 655 889', address: 'Carrer de Balmes 200, Barcelona'),
    (name: 'Fatima El Amrani', phone: '+34 688 766 990', address: 'Carrer de Muntaner 88, Barcelona'),
    (name: 'Youssef Khalil',   phone: '+34 699 877 001', address: 'Carrer de Còrsega 120, Barcelona'),
    (name: 'Nadia Mansouri',   phone: '+34 610 988 112', address: 'Carrer de Rosselló 45, Barcelona'),
    // French
    (name: 'Pierre Dupont',    phone: '+34 621 099 223', address: 'Carrer de Sants 60, Barcelona'),
    (name: 'Marie Laurent',    phone: '+34 632 100 334', address: 'Passeig de Gràcia 80, Barcelona'),
    // English
    (name: 'James Wilson',     phone: '+34 643 211 445', address: 'Carrer de Valencia 200, Barcelona'),
    (name: 'Emma Johnson',     phone: '+34 654 322 556', address: 'Avinguda del Parallel 55, Barcelona'),
  ];

  Future<void> simulateIncomingCall(List<MenuItem> menu) async {
    _setState(CallState.ringing);
    _detectedOrderCtrl.add(null);

    await Future.delayed(const Duration(seconds: 2));
    _setState(CallState.transcribing);

    await Future.delayed(const Duration(seconds: 3));

    // Pick only available items from the real menu
    final available = menu.where((m) => m.isAvailable).toList()..shuffle(_rng);

    // Pick 1–3 items max, prefer variety of categories
    final picked = <String, MenuItem>{};
    for (final item in available) {
      if (picked.length >= 3) break;
      if (!picked.containsKey(item.category)) {
        picked[item.category] = item;
      }
    }
    // If nothing picked (all unavailable), take first available without category filter
    if (picked.isEmpty && available.isNotEmpty) {
      picked['any'] = available.first;
    }

    final items = picked.values.map((m) => OrderItem(
      name: m.name,
      quantity: _rng.nextInt(2) + 1,
      price: m.price,
    )).toList();

    final customer = _customers[_rng.nextInt(_customers.length)];

    final payments = [PaymentType.cash, PaymentType.card, PaymentType.bizum];
    _detectedOrderCtrl.add(DetectedOrder(
      customerName: customer.name,
      phoneNumber: customer.phone,
      deliveryAddress: customer.address,
      items: items,
      paymentType: payments[_rng.nextInt(payments.length)],
    ));
    _setState(CallState.orderDetected);
  }

  void dismissCall() {
    _setState(CallState.idle);
    _detectedOrderCtrl.add(null);
  }

  void _setState(CallState state) {
    _state = state;
    _callStateCtrl.add(state);
  }

  CallState get currentState => _state;
}
