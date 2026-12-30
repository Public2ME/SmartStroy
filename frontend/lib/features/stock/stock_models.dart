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

class StockInventoryOverview {
  const StockInventoryOverview({
    required this.positions,
    required this.unitTotals,
    required this.movementCountThisMonth,
    required this.problemItemCount,
    required this.movements,
  });

  factory StockInventoryOverview.fromJson(StockJson json) {
    final unitTotals = (json['unitTotals'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (entry) => MapEntry(
            entry['unit']?.toString() ?? '',
            entry['quantity']?.toString() ?? '0',
          ),
        )
        .where((entry) => entry.key.isNotEmpty);
    return StockInventoryOverview(
      positions: json['positions'] as int? ?? 0,
      unitTotals: Map.fromEntries(unitTotals),
      movementCountThisMonth: json['movementCountThisMonth'] as int? ?? 0,
      problemItemCount: json['problemItemCount'] as int? ?? 0,
      movements: (json['movements'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(StockInventoryMovement.fromJson)
          .toList(),
    );
  }

  final int positions;
  final Map<String, String> unitTotals;
  final int movementCountThisMonth;
  final int problemItemCount;
  final List<StockInventoryMovement> movements;
}

class StockInventoryMovement {
  const StockInventoryMovement({
    required this.id,
    required this.type,
    required this.occurredAt,
    required this.itemName,
    required this.categoryName,
    required this.quantity,
    required this.unit,
    required this.warehouseNumber,
    required this.documentNumber,
  });

  factory StockInventoryMovement.fromJson(StockJson json) =>
      StockInventoryMovement(
        id: json['id']?.toString() ?? '',
        type: json['type']?.toString() ?? '',
        occurredAt: json['occurredAt']?.toString() ?? '',
        itemName: json['itemName']?.toString() ?? '',
        categoryName: json['categoryName']?.toString() ?? '',
        quantity: json['quantity']?.toString() ?? '0',
        unit: json['unit']?.toString() ?? '',
        warehouseNumber: json['warehouseNumber']?.toString() ?? '',
        documentNumber: json['documentNumber']?.toString() ?? '',
      );

  final String id;
  final String type;
  final String occurredAt;
  final String itemName;
  final String categoryName;
  final String quantity;
  final String unit;
  final String warehouseNumber;
  final String documentNumber;
}

class StockWarehouseRecord {
  const StockWarehouseRecord({
    required this.id,
    required this.number,
    required this.address,
    required this.storekeeperUserId,
    required this.storekeeperName,
    required this.phone,
  });

  factory StockWarehouseRecord.fromJson(StockJson json) => StockWarehouseRecord(
    id: json['id']?.toString() ?? '',
    number: json['number']?.toString() ?? '',
    address: json['address']?.toString() ?? '',
    storekeeperUserId: json['storekeeperUserId']?.toString(),
    storekeeperName: json['storekeeperName']?.toString() ?? '',
    phone: json['phone']?.toString() ?? '',
  );

  final String id;
  final String number;
  final String address;
  final String? storekeeperUserId;
  final String storekeeperName;
  final String phone;
}

class StockStorekeeperOption {
  const StockStorekeeperOption({
    required this.id,
    required this.fullName,
    required this.phone,
  });

  factory StockStorekeeperOption.fromJson(StockJson json) =>
      StockStorekeeperOption(
        id: json['id']?.toString() ?? '',
        fullName: json['fullName']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
      );

  final String id;
  final String fullName;
  final String phone;
}

class StockShipmentItemOption {
  const StockShipmentItemOption({
    required this.id,
    required this.name,
    required this.unit,
    required this.categoryName,
    required this.warehouseQuantities,
  });

  factory StockShipmentItemOption.fromJson(StockJson json) {
    final balances = (json['balances'] as List?) ?? const [];
    return StockShipmentItemOption(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      unit: json['unit']?.toString() ?? '',
      categoryName: json['categoryName']?.toString() ?? '',
      warehouseQuantities: {
        for (final balance in balances.whereType<Map>())
          balance['warehouseId']?.toString() ?? '':
              balance['quantity']?.toString() ?? '0',
      }..remove(''),
    );
  }

  final String id;
  final String name;
  final String unit;
  final String categoryName;
  final Map<String, String> warehouseQuantities;

  double availableAt(String warehouseId) =>
      double.tryParse(warehouseQuantities[warehouseId] ?? '') ?? 0;
}

class StockShipmentLineRecord {
  const StockShipmentLineRecord({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.unit,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    required this.checkedQuantity,
    required this.isChecked,
  });

  factory StockShipmentLineRecord.fromJson(StockJson json) =>
      StockShipmentLineRecord(
        id: json['id']?.toString() ?? '',
        itemId: json['itemId']?.toString() ?? '',
        itemName: json['itemName']?.toString() ?? '',
        unit: json['unit']?.toString() ?? '',
        quantity: json['quantity']?.toString() ?? '0',
        unitPrice: json['unitPrice']?.toString(),
        lineTotal: json['lineTotal']?.toString(),
        checkedQuantity: json['checkedQuantity']?.toString(),
        isChecked: json['isChecked'] == true,
      );

  final String id;
  final String itemId;
  final String itemName;
  final String unit;
  final String quantity;
  final String? unitPrice;
  final String? lineTotal;
  final String? checkedQuantity;
  final bool isChecked;
}

class StockShipmentDocumentRecord {
  const StockShipmentDocumentRecord({
    required this.type,
    required this.number,
    required this.documentDate,
  });

  factory StockShipmentDocumentRecord.fromJson(StockJson json) =>
      StockShipmentDocumentRecord(
        type: json['type']?.toString() ?? '',
        number: json['number']?.toString() ?? '',
        documentDate: json['documentDate']?.toString() ?? '',
      );

  final String type;
  final String number;
  final String documentDate;
}

class StockShipmentRecord {
  const StockShipmentRecord({
    required this.id,
    required this.shipmentNumber,
    required this.shipmentDate,
    required this.buyerId,
    required this.warehouseId,
    required this.counterpartyType,
    required this.counterpartyName,
    required this.counterpartyUnp,
    required this.counterpartyContactPerson,
    required this.counterpartyAddress,
    required this.counterpartyPhone,
    required this.warehouseNumber,
    required this.warehouseAddress,
    required this.warehouseStorekeeperUserId,
    required this.storekeeperName,
    required this.vehicleNumber,
    required this.driverName,
    required this.ttnNumber,
    required this.ttnShipperName,
    required this.ttnShipperTaxId,
    required this.ttnShipperAddress,
    required this.ttnPayerName,
    required this.ttnPayerAddress,
    required this.ttnCarrierName,
    required this.ttnCarrierTaxId,
    required this.ttnCarrierAddress,
    required this.ttnLoadingPoint,
    required this.ttnUnloadingPoint,
    required this.ttnTrailerNumber,
    required this.ttnTripSheetNumber,
    required this.ttnBasis,
    required this.ttnPackageCount,
    required this.ttnGrossWeight,
    required this.ttnVatAmount,
    required this.currency,
    required this.paymentMethod,
    required this.totalAmount,
    required this.status,
    required this.lines,
    required this.documents,
  });

  factory StockShipmentRecord.fromJson(StockJson json) {
    final lines = (json['lines'] as List?) ?? const [];
    final documents = (json['documents'] as List?) ?? const [];
    final warehouse = json['warehouse'] as Map<String, dynamic>? ?? const {};
    final shipmentDate = json['shipmentDate']?.toString() ?? '';
    return StockShipmentRecord(
      id: json['id']?.toString() ?? '',
      shipmentNumber:
          int.tryParse(json['shipmentNumber']?.toString() ?? '') ?? 0,
      shipmentDate: shipmentDate.length > 10
          ? shipmentDate.substring(0, 10)
          : shipmentDate,
      buyerId: json['buyerId']?.toString() ?? '',
      warehouseId: json['warehouseId']?.toString() ?? '',
      counterpartyType: json['counterpartyType']?.toString() ?? '',
      counterpartyName: json['counterpartyName']?.toString() ?? '',
      counterpartyUnp: json['counterpartyUnp']?.toString() ?? '',
      counterpartyContactPerson:
          json['counterpartyContactPerson']?.toString() ?? '',
      counterpartyAddress: json['counterpartyAddress']?.toString() ?? '',
      counterpartyPhone: json['counterpartyPhone']?.toString() ?? '',
      warehouseNumber: json['warehouseNumber']?.toString() ?? '',
      warehouseAddress: warehouse['address']?.toString() ?? '',
      warehouseStorekeeperUserId:
          warehouse['storekeeperUserId']?.toString() ?? '',
      storekeeperName: json['storekeeperName']?.toString() ?? '',
      vehicleNumber: json['vehicleNumber']?.toString() ?? '',
      driverName: json['driverName']?.toString() ?? '',
      ttnNumber: json['ttnNumber']?.toString() ?? '',
      ttnShipperName: json['ttnShipperName']?.toString() ?? '',
      ttnShipperTaxId: json['ttnShipperTaxId']?.toString() ?? '',
      ttnShipperAddress: json['ttnShipperAddress']?.toString() ?? '',
      ttnPayerName: json['ttnPayerName']?.toString() ?? '',
      ttnPayerAddress: json['ttnPayerAddress']?.toString() ?? '',
      ttnCarrierName: json['ttnCarrierName']?.toString() ?? '',
      ttnCarrierTaxId: json['ttnCarrierTaxId']?.toString() ?? '',
      ttnCarrierAddress: json['ttnCarrierAddress']?.toString() ?? '',
      ttnLoadingPoint: json['ttnLoadingPoint']?.toString() ?? '',
      ttnUnloadingPoint: json['ttnUnloadingPoint']?.toString() ?? '',
      ttnTrailerNumber: json['ttnTrailerNumber']?.toString() ?? '',
      ttnTripSheetNumber: json['ttnTripSheetNumber']?.toString() ?? '',
      ttnBasis: json['ttnBasis']?.toString() ?? '',
      ttnPackageCount: int.tryParse(json['ttnPackageCount']?.toString() ?? ''),
      ttnGrossWeight: json['ttnGrossWeight']?.toString(),
      ttnVatAmount: json['ttnVatAmount']?.toString(),
      currency: json['currency']?.toString() ?? 'BYN',
      paymentMethod: json['paymentMethod']?.toString() ?? 'CASHLESS',
      totalAmount: json['totalAmount']?.toString(),
      status: json['status']?.toString() ?? 'SHIPPED',
      lines: [
        for (final line in lines.whereType<Map<String, dynamic>>())
          StockShipmentLineRecord.fromJson(line),
      ],
      documents: [
        for (final document in documents.whereType<Map<String, dynamic>>())
          StockShipmentDocumentRecord.fromJson(document),
      ],
    );
  }

  final String id;
  final int shipmentNumber;
  final String shipmentDate;
  final String buyerId;
  final String warehouseId;
  final String counterpartyType;
  final String counterpartyName;
  final String counterpartyUnp;
  final String counterpartyContactPerson;
  final String counterpartyAddress;
  final String counterpartyPhone;
  final String warehouseNumber;
  final String warehouseAddress;
  final String warehouseStorekeeperUserId;
  final String storekeeperName;
  final String vehicleNumber;
  final String driverName;
  final String ttnNumber;
  final String ttnShipperName;
  final String ttnShipperTaxId;
  final String ttnShipperAddress;
  final String ttnPayerName;
  final String ttnPayerAddress;
  final String ttnCarrierName;
  final String ttnCarrierTaxId;
  final String ttnCarrierAddress;
  final String ttnLoadingPoint;
  final String ttnUnloadingPoint;
  final String ttnTrailerNumber;
  final String ttnTripSheetNumber;
  final String ttnBasis;
  final int? ttnPackageCount;
  final String? ttnGrossWeight;
  final String? ttnVatAmount;
  final String currency;
  final String paymentMethod;
  final String? totalAmount;
  final String status;
  final List<StockShipmentLineRecord> lines;
  final List<StockShipmentDocumentRecord> documents;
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
    required this.issueCount,
    required this.balanceCount,
    required this.shipmentCount,
    required this.attributes,
    required this.attributeUnits,
    required this.latestSupplier,
    required this.warehouseQuantities,
    required this.canManage,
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
      issueCount: counts['issues'] as int? ?? 0,
      balanceCount: counts['balances'] as int? ?? 0,
      shipmentCount: counts['shipmentLines'] as int? ?? 0,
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
      canManage: json['canManage'] == true,
    );
  }

  final String id;
  final String name;
  final String unit;
  final String quantity;
  final int receiptCount;
  final int issueCount;
  final int balanceCount;
  final int shipmentCount;
  final Map<String, String> attributes;
  final Map<String, String> attributeUnits;
  final String latestSupplier;
  final String warehouseQuantities;
  final bool canManage;
}
