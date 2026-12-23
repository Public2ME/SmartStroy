import 'package:flutter_test/flutter_test.dart';
import 'package:smartstroy_frontend/features/stock/stock_models.dart';

void main() {
  test('keeps legacy product parameters readable without units', () {
    final item = StockItemRecord.fromJson({
      'id': 'item-1',
      'name': 'Труба',
      'unit': 'м',
      'quantity': '12.000',
      'attributes': {'Диаметр': '80'},
    });

    expect(item.attributes, {'Диаметр': '80'});
    expect(item.attributeUnits, isEmpty);
  });

  test('reads optional units for product parameters', () {
    final item = StockItemRecord.fromJson({
      'id': 'item-1',
      'name': 'Труба',
      'unit': 'м',
      'quantity': '12.000',
      'attributes': {'Диаметр': '80'},
      'attributeUnits': {'Диаметр': 'мм'},
    });

    expect(item.attributes, {'Диаметр': '80'});
    expect(item.attributeUnits, {'Диаметр': 'мм'});
  });

  test('reads shipment details and per-warehouse shipment availability', () {
    final item = StockShipmentItemOption.fromJson({
      'id': 'item-1',
      'name': 'Труба',
      'unit': 'м',
      'categoryName': 'Спецтрубы',
      'balances': [
        {'warehouseId': 'warehouse-1', 'quantity': '12.500'},
      ],
    });
    final shipment = StockShipmentRecord.fromJson({
      'id': 'shipment-1',
      'shipmentDate': '2026-12-23T00:00:00.000Z',
      'counterpartyType': 'LEGAL_ENTITY',
      'counterpartyName': 'ООО Строй',
      'warehouseNumber': 'WH-01',
      'storekeeperName': 'Иванов Иван',
      'currency': 'BYN',
      'totalAmount': '125.00',
      'lines': [
        {
          'itemName': 'Труба',
          'unit': 'м',
          'quantity': '10.000',
          'unitPrice': '12.5000',
          'lineTotal': '125.00',
        },
      ],
      'documents': [
        {'type': 'WAYBILL', 'number': 'ТН-41'},
      ],
    });

    expect(item.availableAt('warehouse-1'), 12.5);
    expect(shipment.shipmentDate, '2026-12-23');
    expect(shipment.totalAmount, '125.00');
    expect(shipment.lines.single.itemName, 'Труба');
    expect(shipment.documents.single.number, 'ТН-41');
  });
}
