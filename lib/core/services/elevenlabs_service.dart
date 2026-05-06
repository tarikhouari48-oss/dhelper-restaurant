import 'dart:async';
import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter
import 'dart:js' as js;
// ignore: avoid_web_libraries_in_flutter
import 'dart:js_util' as js_util;
import '../models/order_model.dart';
import '../models/menu_item_model.dart';
import 'ai_call_service.dart';

class ElevenLabsService {
  final _callStateCtrl = StreamController<CallState>.broadcast();
  final _detectedOrderCtrl = StreamController<DetectedOrder?>.broadcast();

  Stream<CallState> get callStateStream => _callStateCtrl.stream;
  Stream<DetectedOrder?> get detectedOrderStream => _detectedOrderCtrl.stream;

  CallState _state = CallState.idle;
  CallState get currentState => _state;

  void startCall(String agentId, String restaurantName, List<MenuItem> menu) {
    final menuJson = jsonEncode(
      menu.where((m) => m.isAvailable).map((m) => {
        'name': m.name,
        'price': '${m.price.toStringAsFixed(2)}€',
        'category': m.category,
      }).toList(),
    );

    js.context['ElevenLabsAgent'].callMethod('start', [
      agentId,
      restaurantName,
      menuJson,
      js_util.allowInterop(_onState),
      js_util.allowInterop(_onOrder),
    ]);
  }

  void stopCall() {
    js.context['ElevenLabsAgent'].callMethod('stop', []);
    _setState(CallState.idle);
    _detectedOrderCtrl.add(null);
  }

  void _onState(String state) {
    switch (state) {
      case 'ringing':      _setState(CallState.ringing); break;
      case 'transcribing': _setState(CallState.transcribing); break;
      case 'orderDetected': _setState(CallState.orderDetected); break;
      case 'idle':         _setState(CallState.idle); break;
      case 'error_mic':
      case 'error':        _setState(CallState.idle); break;
    }
  }

  void _onOrder(String orderJson) {
    try {
      final data = jsonDecode(orderJson) as Map<String, dynamic>;

      final rawItems = data['items'];
      final List<OrderItem> items = [];

      if (rawItems is List) {
        for (final item in rawItems) {
          if (item is Map) {
            final name = item['name']?.toString() ?? item['nombre']?.toString() ?? '';
            final qty = int.tryParse(item['quantity']?.toString() ?? item['cantidad']?.toString() ?? '1') ?? 1;
            final price = double.tryParse(item['price']?.toString() ?? item['precio']?.toString() ?? '0') ?? 0.0;
            if (name.isNotEmpty) items.add(OrderItem(name: name, quantity: qty, price: price));
          }
        }
      }

      if (items.isEmpty) return;

      _detectedOrderCtrl.add(DetectedOrder(
        customerName: data['customer_name']?.toString() ?? data['nombre_cliente']?.toString() ?? 'Cliente',
        phoneNumber: data['phone']?.toString() ?? '—',
        deliveryAddress: data['delivery_address']?.toString() ?? data['direccion']?.toString() ?? '—',
        items: items,
      ));
    } catch (e) {
      // ignore malformed tool call
    }
  }

  void _setState(CallState s) {
    _state = s;
    _callStateCtrl.add(s);
  }

  void dispose() {
    stopCall();
    _callStateCtrl.close();
    _detectedOrderCtrl.close();
  }
}
