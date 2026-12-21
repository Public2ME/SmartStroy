class PositionItem {
  const PositionItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.sourceKind,
    required this.attributes,
    required this.prices,
    this.unit,
    this.sourceFile,
  });

  factory PositionItem.fromJson(Map<String, dynamic> json) {
    final rawAttributes = json['attributes'];
    return PositionItem(
      id: json['id']?.toString() ?? '',
      categoryId: json['categoryId']?.toString() ?? '',
      categoryName:
          (json['category'] as Map<String, dynamic>?)?['name']?.toString() ??
          '',
      name: json['name']?.toString() ?? '',
      unit: json['unit']?.toString(),
      sourceKind: json['sourceKind']?.toString() ?? 'MANUAL',
      sourceFile: json['sourceFile']?.toString(),
      attributes: rawAttributes is Map
          ? Map<String, dynamic>.from(rawAttributes)
          : const {},
      prices: (json['prices'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PositionPrice.fromJson)
          .toList(),
    );
  }

  final String id;
  final String categoryId;
  final String categoryName;
  final String name;
  final String? unit;
  final String sourceKind;
  final String? sourceFile;
  final Map<String, dynamic> attributes;
  final List<PositionPrice> prices;

  List<PositionPrice> get pricesForItemUnit => unit == null
      ? prices
      : prices.where((price) => price.unit == unit).toList();
}

class PositionPrice {
  const PositionPrice({
    required this.unit,
    required this.currency,
    required this.amount,
    this.amountWithVat,
    this.amountWithoutVat,
    this.minAmount,
    this.maxAmount,
  });

  factory PositionPrice.fromJson(Map<String, dynamic> json) => PositionPrice(
    unit: json['unit']?.toString() ?? '',
    currency: json['currency']?.toString() ?? 'BYN',
    amount: json['amount']?.toString() ?? '',
    amountWithVat: json['amountWithVat']?.toString(),
    amountWithoutVat: json['amountWithoutVat']?.toString(),
    minAmount: json['minAmount']?.toString(),
    maxAmount: json['maxAmount']?.toString(),
  );

  final String unit;
  final String currency;
  final String amount;
  final String? amountWithVat;
  final String? amountWithoutVat;
  final String? minAmount;
  final String? maxAmount;
}

class PositionItemPage {
  const PositionItemPage({required this.items, required this.total});

  final List<PositionItem> items;
  final int total;
}
