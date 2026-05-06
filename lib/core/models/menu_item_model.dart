class MenuItem {
  final String id;
  final String name;
  final double price;
  final String category;
  final bool isAvailable;

  const MenuItem({
    required this.id,
    required this.name,
    required this.price,
    required this.category,
    this.isAvailable = true,
  });

  MenuItem copyWith({
    String? name,
    double? price,
    String? category,
    bool? isAvailable,
  }) =>
      MenuItem(
        id: id,
        name: name ?? this.name,
        price: price ?? this.price,
        category: category ?? this.category,
        isAvailable: isAvailable ?? this.isAvailable,
      );
}
