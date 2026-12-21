typedef JsonMap = Map<String, dynamic>;

dynamic valueOf(JsonMap json, List<String> keys, [dynamic fallback]) {
  for (final key in keys) {
    if (json.containsKey(key) && json[key] != null) return json[key];
  }
  return fallback;
}

double numberOf(JsonMap json, List<String> keys, [double fallback = 0]) {
  final value = valueOf(json, keys);
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

String stringOf(JsonMap json, List<String> keys, [String fallback = '']) =>
    valueOf(json, keys, fallback)?.toString() ?? fallback;

List<JsonMap> listOf(JsonMap json, List<String> keys) {
  final value = valueOf(json, keys, const <dynamic>[]);
  if (value is! List) return const [];
  return value.whereType<Map<String, dynamic>>().toList();
}

class WarehousePipe {
  const WarehousePipe({
    required this.id,
    required this.number,
    required this.diameter,
    required this.wall,
    required this.length,
    required this.shippedLength,
    required this.status,
    required this.client,
    required this.ttn,
    required this.note,
  });

  factory WarehousePipe.fromJson(JsonMap json) => WarehousePipe(
    id: stringOf(json, ['id', 'pipeId', 'pipe_id']),
    number: stringOf(json, ['number', 'pipeNumber', 'pipe_number', 'id']),
    diameter: numberOf(json, ['diam', 'diameter']),
    wall: numberOf(json, ['wall', 'thickness']),
    length: numberOf(json, ['length', 'originalLength', 'original_length']),
    shippedLength: numberOf(json, [
      'expense',
      'shippedLength',
      'shipped_length',
    ]),
    status: stringOf(json, ['status'], 'WHOLE'),
    client: stringOf(json, ['client']),
    ttn: stringOf(json, ['ttn']),
    note: stringOf(json, ['note']),
  );

  final String id;
  final String number;
  final double diameter;
  final double wall;
  final double length;
  final double shippedLength;
  final String status;
  final String client;
  final String ttn;
  final String note;

  double get remaining => (length - shippedLength).clamp(0, double.infinity);
  bool get isShipped => status == 'SHIPPED' || remaining <= 0.001;
}

class WarehouseShipment {
  const WarehouseShipment({
    required this.id,
    required this.pipeNumber,
    required this.diameter,
    required this.wall,
    required this.shippedLength,
    required this.weightTons,
    required this.date,
    required this.client,
    required this.ttn,
    required this.base,
    required this.cutCost,
  });

  factory WarehouseShipment.fromJson(JsonMap json) => WarehouseShipment(
    id: stringOf(json, ['id', 'uid']),
    pipeNumber: stringOf(json, ['pipeNumber', 'pipe_number', 'pipeId']),
    diameter: numberOf(json, ['diam', 'diameter']),
    wall: numberOf(json, ['wall', 'thickness']),
    shippedLength: numberOf(json, ['shippedLen', 'shippedLength', 'length']),
    weightTons: numberOf(json, ['weightTons', 'weight_tons']),
    date: stringOf(json, ['ship_date', 'shipDate', 'date']),
    client: stringOf(json, ['client']),
    ttn: stringOf(json, ['ttn']),
    base: numberOf(json, ['base_calc', 'baseCalc', 'base']),
    cutCost: numberOf(json, ['cut_cost', 'cutCost']),
  );

  final String id;
  final String pipeNumber;
  final double diameter;
  final double wall;
  final double shippedLength;
  final double weightTons;
  final String date;
  final String client;
  final String ttn;
  final double base;
  final double cutCost;
}

class WarehouseIncoming {
  const WarehouseIncoming({
    required this.date,
    required this.supplier,
    required this.document,
    required this.diameter,
    required this.wall,
    required this.quantity,
    required this.totalLength,
  });

  factory WarehouseIncoming.fromJson(JsonMap json) => WarehouseIncoming(
    date: stringOf(json, ['date']),
    supplier: stringOf(json, ['supplier']),
    document: stringOf(json, ['doc', 'document']),
    diameter: numberOf(json, ['diam', 'diameter']),
    wall: numberOf(json, ['wall', 'thickness']),
    quantity: numberOf(json, ['qty', 'quantity']).toInt(),
    totalLength: numberOf(json, ['totalLen', 'totalLength', 'total_length']),
  );

  final String date;
  final String supplier;
  final String document;
  final double diameter;
  final double wall;
  final int quantity;
  final double totalLength;
}

class WarehouseConsumable {
  const WarehouseConsumable({
    required this.key,
    required this.name,
    required this.unit,
    required this.balance,
  });

  factory WarehouseConsumable.fromJson(JsonMap json) => WarehouseConsumable(
    key: stringOf(json, ['key', 'itemKey', 'item_key', 'id']),
    name: stringOf(json, ['name']),
    unit: stringOf(json, ['unit']),
    balance: numberOf(json, ['balance', 'quantity']),
  );

  final String key;
  final String name;
  final String unit;
  final double balance;
}

class WarehouseMovement {
  const WarehouseMovement({
    required this.date,
    required this.itemName,
    required this.type,
    required this.quantity,
    required this.note,
  });

  factory WarehouseMovement.fromJson(JsonMap json) => WarehouseMovement(
    date: stringOf(json, ['date']),
    itemName: stringOf(json, ['itemName', 'item_name', 'itemKey', 'item_key']),
    type: stringOf(json, ['type']),
    quantity: numberOf(json, ['qty', 'quantity']),
    note: stringOf(json, ['note']),
  );

  final String date;
  final String itemName;
  final String type;
  final double quantity;
  final String note;
}

class WarehouseSalary {
  const WarehouseSalary({
    required this.employeeId,
    required this.employeeName,
    required this.base,
    required this.rateCut,
    required this.rateShip,
    required this.bonus,
    required this.deduct,
    required this.advance,
    required this.paid,
    required this.note,
  });

  factory WarehouseSalary.fromJson(JsonMap json) => WarehouseSalary(
    employeeId: stringOf(json, ['employeeId', 'employee_id', 'id']),
    employeeName: stringOf(json, ['employeeName', 'employee_name', 'name']),
    base: numberOf(json, ['base', 'salary']),
    rateCut: numberOf(json, ['rateCut', 'rate_cut']),
    rateShip: numberOf(json, ['rateShip', 'rate_ship']),
    bonus: numberOf(json, ['bonus']),
    deduct: numberOf(json, ['deduct', 'deductions']),
    advance: numberOf(json, ['advance']),
    paid: valueOf(json, ['paid'], false) == true,
    note: stringOf(json, ['note']),
  );

  final String employeeId;
  final String employeeName;
  final double base;
  final double rateCut;
  final double rateShip;
  final double bonus;
  final double deduct;
  final double advance;
  final bool paid;
  final String note;
}

class WarehouseSnapshot {
  const WarehouseSnapshot({
    required this.pipes,
    required this.shipments,
    required this.incoming,
    required this.consumables,
    required this.movements,
    required this.salary,
    required this.salaryShipBase,
    required this.salaryCutBase,
  });

  factory WarehouseSnapshot.fromJson(JsonMap json) {
    final consumablesJson = listOf(json, ['consumables']);
    final consumables = consumablesJson.map(WarehouseConsumable.fromJson);
    final salaryJson = valueOf(json, ['salary'], const <dynamic>[]);
    final salary = salaryJson is List
        ? salaryJson.whereType<Map<String, dynamic>>().map(
            WarehouseSalary.fromJson,
          )
        : const <WarehouseSalary>[];
    final salaryBases = valueOf(json, ['salaryBase', 'salaryBases']);
    final bases = salaryBases is Map<String, dynamic>
        ? salaryBases
        : salaryBases is Map
        ? Map<String, dynamic>.from(salaryBases)
        : const <String, dynamic>{};

    return WarehouseSnapshot(
      pipes: listOf(json, ['pipes']).map(WarehousePipe.fromJson).toList(),
      shipments: listOf(json, [
        'shipments',
      ]).map(WarehouseShipment.fromJson).toList(),
      incoming: listOf(json, [
        'incomingLogs',
        'incoming',
      ]).map(WarehouseIncoming.fromJson).toList(),
      consumables: consumables.toList(),
      movements: listOf(json, [
        'consumableLogs',
        'movements',
      ]).map(WarehouseMovement.fromJson).toList(),
      salary: salary.toList(),
      salaryShipBase: _numberFrom(bases, ['ship', 'shipBase', 'ship_base']),
      salaryCutBase: _numberFrom(bases, ['cut', 'cutBase', 'cut_base']),
    );
  }

  final List<WarehousePipe> pipes;
  final List<WarehouseShipment> shipments;
  final List<WarehouseIncoming> incoming;
  final List<WarehouseConsumable> consumables;
  final List<WarehouseMovement> movements;
  final List<WarehouseSalary> salary;
  final double salaryShipBase;
  final double salaryCutBase;

  static double _numberFrom(Map<String, dynamic> json, List<String> keys) {
    final value = valueOf(json, keys, 0);
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }
}
