import 'dart:convert';

import 'package:smartstroy_frontend/features/stock/retail_stock_models.dart';

String buildRetailShipmentDocumentHtml(
  RetailShipment shipment, {
  required bool includePrices,
}) {
  final escape = const HtmlEscape().convert;
  final item = '${shipment.unit.categoryName} · ${shipment.unit.itemName}';
  final rows = <(String, String)>[
    ('Дата', _date(shipment.shipmentDate)),
    ('Реестр', '${shipment.unit.registryNumber}'),
    ('Позиция', item),
    ('Диаметр, мм', shipment.unit.diameterMm?.toString() ?? '—'),
    ('Стенка, мм', shipment.unit.wallMm?.toString() ?? '—'),
    ('Отгруженная длина, м', _number(shipment.shippedLengthM)),
    if (shipment.customerName.isNotEmpty) ('Покупатель', shipment.customerName),
    if (shipment.ttnNumber.isNotEmpty) ('ТТН', shipment.ttnNumber),
    if (shipment.eripNumber.isNotEmpty) ('ЕРИП', shipment.eripNumber),
    if (shipment.contractNumber.isNotEmpty)
      ('Договор', shipment.contractNumber),
    if (shipment.powerOfAttorney.isNotEmpty)
      ('Доверенность', shipment.powerOfAttorney),
    if (shipment.carrierName.isNotEmpty) ('Перевозчик', shipment.carrierName),
    if (shipment.transportType.isNotEmpty)
      ('Транспорт', shipment.transportType),
    if (shipment.driverName.isNotEmpty) ('Водитель', shipment.driverName),
    if (shipment.vehicleNumber.isNotEmpty)
      ('Автомобиль', shipment.vehicleNumber),
    if (shipment.cutCount > 0) ('Количество резов', '${shipment.cutCount}'),
    ('Кислород', _number(shipment.oxygenQuantity)),
    ('Пропан', _number(shipment.propaneQuantity)),
    if (includePrices) ('Стоимость товара, BYN', _money(shipment.pipeCost)),
    if (includePrices) ('Доставка, BYN', _money(shipment.deliveryCost)),
    if (includePrices) ('Резка, BYN', _money(shipment.cutCost)),
    if (includePrices)
      ('Итого по расчёту, BYN', _money(shipment.baseCalculation)),
    if (shipment.note.isNotEmpty) ('Примечание', shipment.note),
  ];
  final tableRows = rows
      .map(
        (row) =>
            '<tr><th>${escape(row.$1)}</th><td>${escape(row.$2)}</td></tr>',
      )
      .join();
  return '''<!doctype html>
<html lang="ru"><head><meta charset="utf-8"><title>Отгрузка №${shipment.unit.registryNumber}</title>
<style>
body{font:14px Arial,sans-serif;color:#111;margin:24px auto;max-width:800px}
h1{font-size:21px;margin:0 0 18px}table{width:100%;border-collapse:collapse}
th,td{border:1px solid #777;padding:8px;text-align:left;vertical-align:top}
th{width:34%;background:#f2f2f2}.foot{margin-top:24px;color:#555;font-size:12px}
@media print{body{margin:0 auto}}
</style></head><body><h1>Документ отгрузки</h1>
<table>$tableRows</table><div class="foot">Сформировано в SmartStroy · ${escape(DateTime.now().toIso8601String().substring(0, 10))}</div>
<script>window.addEventListener('load',function(){setTimeout(function(){window.print();},300);});</script>
</body></html>''';
}

String retailShipmentsCsv(
  List<RetailShipment> shipments, {
  required bool includePrices,
}) {
  final columns = <String>[
    'Дата',
    'Реестр',
    'Категория',
    'Позиция',
    'Диаметр, мм',
    'Стенка, мм',
    'Длина, м',
    'Покупатель',
    'ТТН',
    'ЕРИП',
    'Договор',
    'Доверенность',
    'Перевозчик',
    'Транспорт',
    'Водитель',
    'Автомобиль',
    'Резы',
    'Кислород',
    'Пропан',
    if (includePrices) 'Стоимость товара, BYN',
    if (includePrices) 'Доставка, BYN',
    if (includePrices) 'Резка, BYN',
    if (includePrices) 'База расчёта, BYN',
    'Примечание',
  ];
  final rows = shipments.map(
    (shipment) => <Object?>[
      _date(shipment.shipmentDate),
      shipment.unit.registryNumber,
      shipment.unit.categoryName,
      shipment.unit.itemName,
      shipment.unit.diameterMm,
      shipment.unit.wallMm,
      shipment.shippedLengthM,
      shipment.customerName,
      shipment.ttnNumber,
      shipment.eripNumber,
      shipment.contractNumber,
      shipment.powerOfAttorney,
      shipment.carrierName,
      shipment.transportType,
      shipment.driverName,
      shipment.vehicleNumber,
      shipment.cutCount,
      shipment.oxygenQuantity,
      shipment.propaneQuantity,
      if (includePrices) shipment.pipeCost,
      if (includePrices) shipment.deliveryCost,
      if (includePrices) shipment.cutCost,
      if (includePrices) shipment.baseCalculation,
      shipment.note,
    ],
  );
  return '\uFEFF${[columns, ...rows].map((row) => row.map(_csvCell).join(';')).join('\r\n')}';
}

String _csvCell(Object? value) {
  var text = value?.toString() ?? '';
  if (RegExp(r'^[=+\-@\t\r]').hasMatch(text)) text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}

String _date(String value) =>
    value.length >= 10 ? value.substring(0, 10) : value;

String _number(double value) => value.toStringAsFixed(3);

String _money(double value) => value.toStringAsFixed(2);
