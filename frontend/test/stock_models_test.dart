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
      'shipmentNumber': 42,
      'shipmentDate': '2026-12-23T00:00:00.000Z',
      'counterpartyType': 'LEGAL_ENTITY',
      'counterpartyName': 'ООО Строй',
      'counterpartyContactPerson': 'Петров Петр',
      'warehouseNumber': 'WH-01',
      'storekeeperName': 'Иванов Иван',
      'currency': 'BYN',
      'paymentMethod': 'ERIP',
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
        {
          'type': 'WAYBILL',
          'number': 'ТН-41',
          'documentDate': '2026-12-22T00:00:00.000Z',
        },
      ],
    });

    expect(item.availableAt('warehouse-1'), 12.5);
    expect(shipment.shipmentDate, '2026-12-23');
    expect(shipment.shipmentNumber, 42);
    expect(shipment.counterpartyContactPerson, 'Петров Петр');
    expect(shipment.totalAmount, '125.00');
    expect(shipment.paymentMethod, 'ERIP');
    expect(shipment.lines.single.itemName, 'Труба');
    expect(shipment.documents.single.number, 'ТН-41');
    expect(shipment.documents.single.documentDate, '2026-12-22T00:00:00.000Z');
  });

  test('reads an unpriced shipment without inventing prices or totals', () {
    final shipment = StockShipmentRecord.fromJson({
      'id': 'shipment-2',
      'totalAmount': null,
      'status': 'CORRECTION_REQUESTED',
      'lines': [
        {
          'id': 'line-1',
          'itemName': 'Арматура',
          'quantity': '2.000',
          'unitPrice': null,
          'lineTotal': null,
          'checkedQuantity': '1.500',
          'isChecked': true,
        },
      ],
    });

    expect(shipment.totalAmount, isNull);
    expect(shipment.lines.single.id, 'line-1');
    expect(shipment.lines.single.unitPrice, isNull);
    expect(shipment.lines.single.lineTotal, isNull);
    expect(shipment.status, 'CORRECTION_REQUESTED');
    expect(shipment.lines.single.checkedQuantity, '1.500');
    expect(shipment.lines.single.isChecked, isTrue);
  });
}
