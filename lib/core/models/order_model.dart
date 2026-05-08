enum OrderStatus { pending, accepted, preparing, ready, pickedUp, delivered, rejected }
enum PaymentType { cash, card, bizum }

class OrderItem {
  final String name;
  final int quantity;
  final double price;

  const OrderItem({required this.name, required this.quantity, required this.price});

  Map<String, dynamic> toMap() => {'name': name, 'quantity': quantity, 'price': price};

  factory OrderItem.fromMap(Map<String, dynamic> m) => OrderItem(
        name: m['name']?.toString() ?? '',
        quantity: (m['quantity'] as num?)?.toInt() ?? 1,
        price: (m['price'] as num?)?.toDouble() ?? 0.0,
      );
}

class RestaurantOrder {
  final String id;
  final String customerName;
  final String phoneNumber;
  final String deliveryAddress;
  final List<OrderItem> items;
  final OrderStatus status;
  final DateTime createdAt;
  final bool fromAiCall;
  final PaymentType paymentType;

  const RestaurantOrder({
    required this.id,
    required this.customerName,
    required this.phoneNumber,
    required this.deliveryAddress,
    required this.items,
    required this.status,
    required this.createdAt,
    this.fromAiCall = false,
    this.paymentType = PaymentType.cash,
  });

  double get total => items.fold(0, (sum, i) => sum + i.price * i.quantity);

  Map<String, dynamic> toMap() => {
        'id': id,
        'customerName': customerName,
        'phoneNumber': phoneNumber,
        'deliveryAddress': deliveryAddress,
        'items': items.map((i) => i.toMap()).toList(),
        'status': status.name,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'fromCall': fromAiCall,
        'paymentType': paymentType.name,
      };

  factory RestaurantOrder.fromMap(Map<String, dynamic> m) => RestaurantOrder(
        id: m['id']?.toString() ?? '',
        customerName: m['customerName']?.toString() ?? '',
        phoneNumber: m['phoneNumber']?.toString() ?? '',
        deliveryAddress: m['deliveryAddress']?.toString() ?? '',
        items: (m['items'] as List<dynamic>?)
                ?.map((i) => OrderItem.fromMap(Map<String, dynamic>.from(i as Map)))
                .toList() ??
            [],
        status: OrderStatus.values.firstWhere(
          (s) => s.name == m['status'],
          orElse: () => OrderStatus.pending,
        ),
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            (m['createdAt'] as num?)?.toInt() ?? 0),
        fromAiCall: m['fromCall'] as bool? ?? false,
        paymentType: PaymentType.values.firstWhere(
          (p) => p.name == m['paymentType'],
          orElse: () => PaymentType.cash,
        ),
      );

  Map<String, dynamic> toSupabase() => {
        'customer_name':    customerName,
        'phone_number':     phoneNumber,
        'delivery_address': deliveryAddress,
        'items':            items.map((i) => i.toMap()).toList(),
        'status':           status.name,
        'created_at':       createdAt.millisecondsSinceEpoch,
        'from_call':        fromAiCall,
        'payment_type':     paymentType.name,
      };

  factory RestaurantOrder.fromSupabase(Map<String, dynamic> r) => RestaurantOrder(
        id:              r['id']?.toString() ?? '',
        customerName:    r['customer_name']?.toString() ?? '',
        phoneNumber:     r['phone_number']?.toString() ?? '',
        deliveryAddress: r['delivery_address']?.toString() ?? '',
        items:           (r['items'] as List<dynamic>? ?? [])
            .map((i) => OrderItem.fromMap(Map<String, dynamic>.from(i as Map)))
            .toList(),
        status: OrderStatus.values.firstWhere(
          (s) => s.name == r['status'],
          orElse: () => OrderStatus.pending,
        ),
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            (r['created_at'] as num?)?.toInt() ?? 0),
        fromAiCall:  r['from_call'] as bool? ?? false,
        paymentType: PaymentType.values.firstWhere(
          (p) => p.name == r['payment_type'],
          orElse: () => PaymentType.cash,
        ),
      );

  RestaurantOrder copyWith({String? id, OrderStatus? status}) => RestaurantOrder(
        id: id ?? this.id,
        customerName: customerName,
        phoneNumber: phoneNumber,
        deliveryAddress: deliveryAddress,
        items: items,
        status: status ?? this.status,
        createdAt: createdAt,
        fromAiCall: fromAiCall,
        paymentType: paymentType,
      );
}
