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
}
