import 'package:flutter_test/flutter_test.dart';
import 'package:smartstroy_frontend/features/stock/shipment_ttn_template.dart';
import 'package:smartstroy_frontend/features/stock/stock_models.dart';

void main() {
  final shipment = StockShipmentRecord.fromJson({
    'id': 'shipment-1',
    'shipmentNumber': 12,
    'shipmentDate': '2026-12-29',
    'counterpartyName': 'Покупатель & <Тест>',
    'counterpartyAddress': 'Минск',
    'counterpartyUnp': '123456789',
    'warehouseNumber': 'Склад 1',
    'warehouse': {'address': 'г. Минск, ул. Складская, 1'},
    'storekeeperName': 'Иванов И.И.',
    'vehicleNumber': '1234 AB-7',
    'driverName': 'Петров П.П.',
    'currency': 'BYN',
    'status': 'SHIPPED',
    'lines': [
      {
        'id': 'line-1',
        'itemName': 'Труба стальная',
        'unit': 'м',
        'quantity': '4.000',
        'checkedQuantity': '4.000',
        'unitPrice': '12.5000',
        'lineTotal': '50.00',
      },
    ],
    'documents': [],
  });

  const details = ShipmentTtnDraftDetails(
    number: 'ББ 000123',
    shipperName: 'ООО Отправитель',
    shipperTaxId: '111111111',
    shipperAddress: 'Минск, адрес 1',
    payerName: '',
    payerAddress: '',
    carrierName: 'ООО Перевозчик',
    carrierTaxId: '222222222',
    carrierAddress: 'Минск, адрес 2',
    loadingPoint: 'Минск, адрес 1',
    unloadingPoint: 'Минск, адрес 3',
    vehicleNumber: '1234 AB-7',
    trailerNumber: '',
    driverName: 'Петров П.П.',
    tripSheetNumber: '',
    basis: 'Заказ 15',
    packageCount: '2',
    grossWeight: '125.5',
    vatAmount: '',
  );

  test('builds four TTN-1 draft copies and escapes user-provided text', () {
    final html = buildShipmentTtnDraftHtml(
      shipment: shipment,
      details: details,
      includePrices: true,
    );

    expect('Экземпляр:'.allMatches(html), hasLength(4));
    expect(html, contains('ББ 000123'));
    expect(html, contains('ООО Отправитель'));
    expect(html, contains('Покупатель &amp; &lt;Тест&gt;'));
    expect(html, contains('12,5000'));
    expect(html, contains('50,00'));
    expect(html, contains('window.print()'));
    expect(html, contains('НЕ ЯВЛЯЕТСЯ ЗАЩИЩЁННЫМ БЛАНКОМ'));
  });

  test('omits shipment prices when the current user cannot see them', () {
    final html = buildShipmentTtnDraftHtml(
      shipment: shipment,
      details: details,
      includePrices: false,
    );

    expect(html, isNot(contains('12,5000')));
    expect(html, isNot(contains('50,00')));
    expect(html, contains('Труба стальная'));
  });
}
