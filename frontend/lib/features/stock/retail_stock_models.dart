typedef RetailJson = Map<String, dynamic>;

String retailString(Object? value, [String fallback = '']) =>
    value?.toString() ?? fallback;

double retailNumber(Object? value) =>
    double.tryParse(value?.toString() ?? '') ?? 0;

class RetailWarehouse {
  const RetailWarehouse({
    required this.id,
    required this.number,
    required this.address,
  });

  factory RetailWarehouse.fromJson(RetailJson json) => RetailWarehouse(
    id: retailString(json['id']),
    number: retailString(json['number']),
    address: retailString(json['address']),
  );

  final String id;
  final String number;
  final String address;
}

class RetailUnit {
  const RetailUnit({
    required this.id,
    required this.registryNumber,
    required this.warehouseId,
    required this.warehouseNumber,
    required this.categoryName,
    required this.itemName,
    required this.attributes,
    required this.diameterMm,
    required this.wallMm,
    required this.originalLengthM,
    required this.remainingLengthM,
    required this.status,
    required this.note,
    required this.supplierName,
    required this.documentNumber,
    required this.createdAt,
  });

  factory RetailUnit.fromJson(RetailJson json) {
    final warehouse = json['warehouse'] is Map
        ? Map<String, dynamic>.from(json['warehouse'] as Map)
        : <String, dynamic>{};
    final receipt = json['receipt'] is Map
        ? Map<String, dynamic>.from(json['receipt'] as Map)
        : <String, dynamic>{};
    final attributes = json['attributes'] is Map
        ? Map<String, dynamic>.from(json['attributes'] as Map)
        : <String, dynamic>{};
    return RetailUnit(
      id: retailString(json['id']),
      registryNumber: json['registryNumber'] as int? ?? 0,
      warehouseId: retailString(json['warehouseId']),
      warehouseNumber: retailString(warehouse['number']),
      categoryName: retailString(json['categoryName']),
      itemName: retailString(json['itemName']),
      attributes: attributes.map((key, value) => MapEntry(key, '$value')),
      diameterMm: _retailNullableNumber(json['diameterMm']),
      wallMm: _retailNullableNumber(json['wallMm']),
      originalLengthM: retailNumber(json['originalLengthM']),
      remainingLengthM: retailNumber(json['remainingLengthM']),
      status: retailString(json['status']),
      note: retailString(json['note']),
      supplierName: retailString(receipt['supplierName']),
      documentNumber: retailString(receipt['documentNumber']),
      createdAt: retailString(json['createdAt']),
    );
  }

  final String id;
  final int registryNumber;
  final String warehouseId;
  final String warehouseNumber;
  final String categoryName;
  final String itemName;
  final Map<String, String> attributes;
  final double? diameterMm;
  final double? wallMm;
  final double originalLengthM;
  final double remainingLengthM;
  final String status;
  final String note;
  final String supplierName;
  final String documentNumber;
  final String createdAt;
}

class RetailSummaryGroup {
  const RetailSummaryGroup({
    required this.categoryName,
    required this.diameterMm,
    required this.wallMm,
    required this.units,
    required this.totalLengthM,
    required this.statuses,
  });

  factory RetailSummaryGroup.fromJson(RetailJson json) {
    final statuses = json['statuses'] is Map
        ? Map<String, dynamic>.from(json['statuses'] as Map)
        : <String, dynamic>{};
    return RetailSummaryGroup(
      categoryName: retailString(json['categoryName']),
      diameterMm: _retailNullableNumber(json['diameterMm']),
      wallMm: _retailNullableNumber(json['wallMm']),
      units: json['units'] as int? ?? 0,
      totalLengthM: retailNumber(json['totalLengthM']),
      statuses: statuses.map((key, value) => MapEntry(key, value as int? ?? 0)),
    );
  }

  final String categoryName;
  final double? diameterMm;
  final double? wallMm;
  final int units;
  final double totalLengthM;
  final Map<String, int> statuses;
}

class RetailInventorySummary {
  const RetailInventorySummary({
    required this.unitCount,
    required this.problemUnitCount,
    required this.availableLengthM,
    required this.categories,
  });

  factory RetailInventorySummary.fromJson(RetailJson json) =>
      RetailInventorySummary(
        unitCount: json['unitCount'] as int? ?? 0,
        problemUnitCount: json['problemUnitCount'] as int? ?? 0,
        availableLengthM: retailNumber(json['availableLengthM']),
        categories: (json['categories'] as List? ?? const [])
            .whereType<Map>()
            .map(
              (item) =>
                  RetailSummaryGroup.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(),
      );

  final int unitCount;
  final int problemUnitCount;
  final double availableLengthM;
  final List<RetailSummaryGroup> categories;
}

class RetailReceipt {
  const RetailReceipt({
    required this.id,
    required this.receivedAt,
    required this.supplierName,
    required this.documentNumber,
    required this.note,
    required this.unitCount,
    required this.warehouseNumber,
  });

  factory RetailReceipt.fromJson(RetailJson json) {
    final count = json['_count'] is Map
        ? Map<String, dynamic>.from(json['_count'] as Map)
        : <String, dynamic>{};
    final units = json['units'] is List ? json['units'] as List : const [];
    final firstUnit = units.isNotEmpty && units.first is Map
        ? Map<String, dynamic>.from(units.first as Map)
        : <String, dynamic>{};
    final warehouse = firstUnit['warehouse'] is Map
        ? Map<String, dynamic>.from(firstUnit['warehouse'] as Map)
        : <String, dynamic>{};
    return RetailReceipt(
      id: retailString(json['id']),
      receivedAt: retailString(json['receivedAt']),
      supplierName: retailString(json['supplierName']),
      documentNumber: retailString(json['documentNumber']),
      note: retailString(json['note']),
      unitCount: count['units'] as int? ?? 0,
      warehouseNumber: retailString(warehouse['number']),
    );
  }

  final String id;
  final String receivedAt;
  final String supplierName;
  final String documentNumber;
  final String note;
  final int unitCount;
  final String warehouseNumber;
}

class RetailShipment {
  const RetailShipment({
    required this.id,
    required this.shipmentDate,
    required this.shippedLengthM,
    required this.customerName,
    required this.ttnNumber,
    required this.eripNumber,
    required this.contractNumber,
    required this.powerOfAttorney,
    required this.carrierName,
    required this.transportType,
    required this.driverName,
    required this.vehicleNumber,
    required this.priceBasis,
    required this.pricePerUnit,
    required this.pipeCost,
    required this.deliveryCost,
    required this.cutCount,
    required this.cutCost,
    required this.oxygenQuantity,
    required this.oxygenCost,
    required this.propaneQuantity,
    required this.propaneCost,
    required this.baseCalculation,
    required this.note,
    required this.unit,
  });

  factory RetailShipment.fromJson(RetailJson json) => RetailShipment(
    id: retailString(json['id']),
    shipmentDate: retailString(json['shipmentDate']),
    shippedLengthM: retailNumber(json['shippedLengthM']),
    customerName: retailString(json['customerName']),
    ttnNumber: retailString(json['ttnNumber']),
    eripNumber: retailString(json['eripNumber']),
    contractNumber: retailString(json['contractNumber']),
    powerOfAttorney: retailString(json['powerOfAttorney']),
    carrierName: retailString(json['carrierName']),
    transportType: retailString(json['transportType']),
    driverName: retailString(json['driverName']),
    vehicleNumber: retailString(json['vehicleNumber']),
    priceBasis: retailString(json['priceBasis']),
    pricePerUnit: retailNumber(json['pricePerUnit']),
    pipeCost: retailNumber(json['pipeCost']),
    deliveryCost: retailNumber(json['deliveryCost']),
    cutCount: json['cutCount'] as int? ?? 0,
    cutCost: retailNumber(json['cutCost']),
    oxygenQuantity: retailNumber(json['oxygenQuantity']),
    oxygenCost: retailNumber(json['oxygenCost']),
    propaneQuantity: retailNumber(json['propaneQuantity']),
    propaneCost: retailNumber(json['propaneCost']),
    baseCalculation: retailNumber(json['baseCalculation']),
    note: retailString(json['note']),
    unit: RetailUnit.fromJson(
      json['unit'] is Map
          ? Map<String, dynamic>.from(json['unit'] as Map)
          : <String, dynamic>{},
    ),
  );

  final String id;
  final String shipmentDate;
  final double shippedLengthM;
  final String customerName;
  final String ttnNumber;
  final String eripNumber;
  final String contractNumber;
  final String powerOfAttorney;
  final String carrierName;
  final String transportType;
  final String driverName;
  final String vehicleNumber;
  final String priceBasis;
  final double pricePerUnit;
  final double pipeCost;
  final double deliveryCost;
  final int cutCount;
  final double cutCost;
  final double oxygenQuantity;
  final double oxygenCost;
  final double propaneQuantity;
  final double propaneCost;
  final double baseCalculation;
  final String note;
  final RetailUnit unit;
}

class RetailConsumableMovement {
  const RetailConsumableMovement({
    required this.id,
    required this.movementType,
    required this.quantity,
    required this.movedAt,
    required this.note,
    required this.shipmentLabel,
  });

  factory RetailConsumableMovement.fromJson(RetailJson json) {
    final shipment = json['shipment'] is Map
        ? Map<String, dynamic>.from(json['shipment'] as Map)
        : <String, dynamic>{};
    return RetailConsumableMovement(
      id: retailString(json['id']),
      movementType: retailString(json['movementType']),
      quantity: retailNumber(json['quantity']),
      movedAt: retailString(json['movedAt']),
      note: retailString(json['note']),
      shipmentLabel: [
        retailString(shipment['customerName']),
        retailString(shipment['ttnNumber']),
      ].where((part) => part.isNotEmpty).join(' · '),
    );
  }

  final String id;
  final String movementType;
  final double quantity;
  final String movedAt;
  final String note;
  final String shipmentLabel;
}

class RetailConsumable {
  const RetailConsumable({
    required this.id,
    required this.code,
    required this.name,
    required this.unit,
    required this.balance,
    required this.minimumBalance,
    required this.movements,
  });

  factory RetailConsumable.fromJson(RetailJson json) => RetailConsumable(
    id: retailString(json['id']),
    code: retailString(json['code']),
    name: retailString(json['name']),
    unit: retailString(json['unit']),
    balance: retailNumber(json['balance']),
    minimumBalance: retailNumber(json['minimumBalance']),
    movements: (json['movements'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) => RetailConsumableMovement.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList(),
  );

  final String id;
  final String code;
  final String name;
  final String unit;
  final double balance;
  final double minimumBalance;
  final List<RetailConsumableMovement> movements;
}

class RetailPayrollEmployee {
  const RetailPayrollEmployee({
    required this.id,
    required this.fullName,
    required this.base,
    required this.cuttingRate,
    required this.shipmentRate,
    required this.bonus,
    required this.extra,
    required this.deduction,
    required this.advance,
    required this.paid,
    required this.note,
    required this.salary,
  });

  factory RetailPayrollEmployee.fromJson(RetailJson json) =>
      RetailPayrollEmployee(
        id: retailString(json['id']),
        fullName: retailString(json['fullName']),
        base: retailNumber(json['base']),
        cuttingRate: retailNumber(json['cuttingRate']),
        shipmentRate: retailNumber(json['shipmentRate']),
        bonus: retailNumber(json['bonus']),
        extra: retailNumber(json['extra']),
        deduction: retailNumber(json['deduction']),
        advance: retailNumber(json['advance']),
        paid: json['paid'] as bool? ?? false,
        note: retailString(json['note']),
        salary: retailNumber(json['salary']),
      );

  final String id;
  final String fullName;
  final double base;
  final double cuttingRate;
  final double shipmentRate;
  final double bonus;
  final double extra;
  final double deduction;
  final double advance;
  final bool paid;
  final String note;
  final double salary;
}

class RetailPayroll {
  const RetailPayroll({
    required this.month,
    required this.shipmentBase,
    required this.cuttingBase,
    required this.shipmentBaseOverride,
    required this.cuttingBaseOverride,
    required this.employees,
  });

  factory RetailPayroll.fromJson(RetailJson json) => RetailPayroll(
    month: retailString(json['month']),
    shipmentBase: retailNumber(json['shipmentBase']),
    cuttingBase: retailNumber(json['cuttingBase']),
    shipmentBaseOverride: _retailNullableNumber(json['shipmentBaseOverride']),
    cuttingBaseOverride: _retailNullableNumber(json['cuttingBaseOverride']),
    employees: (json['employees'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              RetailPayrollEmployee.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList(),
  );

  final String month;
  final double shipmentBase;
  final double cuttingBase;
  final double? shipmentBaseOverride;
  final double? cuttingBaseOverride;
  final List<RetailPayrollEmployee> employees;
}

double? _retailNullableNumber(Object? value) =>
    value == null ? null : retailNumber(value);
