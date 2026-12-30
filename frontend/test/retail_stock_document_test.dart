import 'package:flutter_test/flutter_test.dart';
import 'package:smartstroy_frontend/features/stock/retail_stock_document.dart';
import 'package:smartstroy_frontend/features/stock/retail_stock_models.dart';

void main() {
  final shipment = RetailShipment(
    id: 'shipment-id',
    shipmentDate: '2026-12-30T00:00:00.000Z',
    shippedLengthM: 2,
    customerName: '<script>alert(1)</script>',
    ttnNumber: '',
    eripNumber: '',
    contractNumber: '',
    powerOfAttorney: '',
    carrierName: '',
    transportType: '',
    driverName: '',
    vehicleNumber: '',
    priceBasis: 'TON',
    pricePerUnit: 0,
    pipeCost: 123.45,
    deliveryCost: 0,
    cutCount: 0,
    cutCost: 0,
    oxygenQuantity: 0,
    oxygenCost: 0,
    propaneQuantity: 0,
    propaneCost: 0,
    baseCalculation: 123.45,
    note: '',
    unit: const RetailUnit(
      id: 'unit-id',
      registryNumber: 7,
      warehouseId: 'warehouse-id',
      warehouseNumber: 'W-1',
      categoryName: 'Трубы',
      itemName: 'Ø57',
      attributes: {},
      diameterMm: 57,
      wallMm: 3,
      originalLengthM: 6,
      remainingLengthM: 4,
      status: 'REMNANT',
      note: '',
      supplierName: '',
      documentNumber: '',
      createdAt: '',
    ),
  );

  test('escapes user data and can omit prices from the print form', () {
    final html = buildRetailShipmentDocumentHtml(
      shipment,
      includePrices: false,
    );

    expect(html, contains('&lt;script&gt;alert(1)&lt;&#47;script&gt;'));
    expect(html, isNot(contains('<script>alert(1)</script>')));
    expect(html, isNot(contains('123.45')));
  });

  test('includes price columns only for authorized CSV exports', () {
    final privateCsv = retailShipmentsCsv([shipment], includePrices: false);
    final pricedCsv = retailShipmentsCsv([shipment], includePrices: true);

    expect(privateCsv, isNot(contains('Стоимость товара')));
    expect(pricedCsv, contains('Стоимость товара'));
    expect(pricedCsv, contains('123.45'));
  });

  test('neutralizes spreadsheet formulas in exported text fields', () {
    final formulaShipment = RetailShipment(
      id: shipment.id,
      shipmentDate: shipment.shipmentDate,
      shippedLengthM: shipment.shippedLengthM,
      customerName: '=HYPERLINK("https://example.test")',
      ttnNumber: shipment.ttnNumber,
      eripNumber: shipment.eripNumber,
      contractNumber: shipment.contractNumber,
      powerOfAttorney: shipment.powerOfAttorney,
      carrierName: shipment.carrierName,
      transportType: shipment.transportType,
      driverName: shipment.driverName,
      vehicleNumber: shipment.vehicleNumber,
      priceBasis: shipment.priceBasis,
      pricePerUnit: shipment.pricePerUnit,
      pipeCost: shipment.pipeCost,
      deliveryCost: shipment.deliveryCost,
      cutCount: shipment.cutCount,
      cutCost: shipment.cutCost,
      oxygenQuantity: shipment.oxygenQuantity,
      oxygenCost: shipment.oxygenCost,
      propaneQuantity: shipment.propaneQuantity,
      propaneCost: shipment.propaneCost,
      baseCalculation: shipment.baseCalculation,
      note: shipment.note,
      unit: shipment.unit,
    );
    final csv = retailShipmentsCsv([formulaShipment], includePrices: false);

    expect(csv, contains('"\u0027=HYPERLINK'));
  });
}
