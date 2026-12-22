typedef StockJson = Map<String, dynamic>;

class StockCategoryRecord {
  const StockCategoryRecord({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.itemCount,
  });

  factory StockCategoryRecord.fromJson(StockJson json) => StockCategoryRecord(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    imageUrl: json['imageUrl']?.toString() ?? '',
    itemCount: (json['_count'] as Map?)?['items'] as int? ?? 0,
  );

  final String id;
  final String name;
  final String description;
  final String imageUrl;
  final int itemCount;
}

class StockWarehouseRecord {
  const StockWarehouseRecord({
    required this.id,
    required this.number,
    required this.address,
    required this.storekeeperName,
    required this.phone,
  });

  factory StockWarehouseRecord.fromJson(StockJson json) => StockWarehouseRecord(
    id: json['id']?.toString() ?? '',
    number: json['number']?.toString() ?? '',
    address: json['address']?.toString() ?? '',
    storekeeperName: json['storekeeperName']?.toString() ?? '',
    phone: json['phone']?.toString() ?? '',
  );

  final String id;
  final String number;
  final String address;
  final String storekeeperName;
  final String phone;
}

class StockSupplierOption {
  const StockSupplierOption({required this.id, required this.name});

  factory StockSupplierOption.fromJson(StockJson json) => StockSupplierOption(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
  );

  final String id;
  final String name;
}

class StockItemRecord {
  const StockItemRecord({
    required this.id,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.receiptCount,
    required this.attributes,
    required this.attributeUnits,
    required this.latestSupplier,
    required this.warehouseQuantities,
  });

  factory StockItemRecord.fromJson(StockJson json) {
    final receipts = (json['receipts'] as List?) ?? const [];
    final latest = receipts.isEmpty
        ? null
        : receipts.first as Map<String, dynamic>;
    final supplier = latest?['supplier'] as Map<String, dynamic>?;
    final balances = (json['balances'] as List?) ?? const [];
    final counts = (json['_count'] as Map?) ?? const {};
    final rawAttributes = json['attributes'];
    final rawAttributeUnits = json['attributeUnits'];
    return StockItemRecord(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      unit: json['unit']?.toString() ?? '',
      quantity: json['quantity']?.toString() ?? '0',
      receiptCount: counts['receipts'] as int? ?? 0,
      attributes: rawAttributes is Map
          ? rawAttributes.map((key, value) => MapEntry('$key', '$value'))
          : const {},
      attributeUnits: rawAttributeUnits is Map
          ? rawAttributeUnits.map((key, value) => MapEntry('$key', '$value'))
          : const {},
      latestSupplier: supplier?['name']?.toString() ?? '',
      warehouseQuantities: balances
          .whereType<Map<String, dynamic>>()
          .map((balance) {
            final warehouse =
                balance['warehouse'] as Map<String, dynamic>? ?? const {};
            return '${warehouse['number']}: ${balance['quantity']}';
          })
          .join(', '),
    );
  }

  final String id;
  final String name;
  final String unit;
  final String quantity;
  final int receiptCount;
  final Map<String, String> attributes;
  final Map<String, String> attributeUnits;
  final String latestSupplier;
  final String warehouseQuantities;
}
