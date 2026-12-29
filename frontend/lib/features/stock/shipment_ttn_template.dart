import 'package:smartstroy_frontend/features/stock/stock_models.dart';

class ShipmentTtnDraftDetails {
  const ShipmentTtnDraftDetails({
    required this.number,
    required this.shipperName,
    required this.shipperTaxId,
    required this.shipperAddress,
    required this.payerName,
    required this.payerAddress,
    required this.carrierName,
    required this.carrierTaxId,
    required this.carrierAddress,
    required this.loadingPoint,
    required this.unloadingPoint,
    required this.vehicleNumber,
    required this.trailerNumber,
    required this.driverName,
    required this.tripSheetNumber,
    required this.basis,
    required this.packageCount,
    required this.grossWeight,
    required this.vatAmount,
  });

  final String number;
  final String shipperName;
  final String shipperTaxId;
  final String shipperAddress;
  final String payerName;
  final String payerAddress;
  final String carrierName;
  final String carrierTaxId;
  final String carrierAddress;
  final String loadingPoint;
  final String unloadingPoint;
  final String vehicleNumber;
  final String trailerNumber;
  final String driverName;
  final String tripSheetNumber;
  final String basis;
  final String packageCount;
  final String grossWeight;
  final String vatAmount;
}

String buildShipmentTtnDraftHtml({
  required StockShipmentRecord shipment,
  required ShipmentTtnDraftDetails details,
  required bool includePrices,
}) {
  final lines = shipment.lines.map((line) {
    final quantity = shipment.status == 'SHIPPED'
        ? line.checkedQuantity ?? line.quantity
        : line.quantity;
    return '''
      <tr>
        <td class="center">${_escapeHtml('${shipment.lines.indexOf(line) + 1}')}</td>
        <td>${_escapeHtml(line.itemName)}</td>
        <td></td>
        <td class="center">${_escapeHtml(line.unit)}</td>
        <td class="number">${_escapeHtml(_decimal(quantity))}</td>
        <td class="number">${includePrices ? _escapeHtml(_decimal(line.unitPrice)) : ''}</td>
        <td class="number">${includePrices ? _escapeHtml(_decimal(line.lineTotal)) : ''}</td>
        <td class="number"></td>
      </tr>
    ''';
  }).join();
  final totalAmount = includePrices ? _decimal(shipment.totalAmount) : '';
  final safeDetails = {
    'number': details.number,
    'shipperName': details.shipperName,
    'shipperTaxId': details.shipperTaxId,
    'shipperAddress': details.shipperAddress,
    'payerName': details.payerName,
    'payerAddress': details.payerAddress,
    'carrierName': details.carrierName,
    'carrierTaxId': details.carrierTaxId,
    'carrierAddress': details.carrierAddress,
    'loadingPoint': details.loadingPoint,
    'unloadingPoint': details.unloadingPoint,
    'vehicleNumber': details.vehicleNumber,
    'trailerNumber': details.trailerNumber,
    'driverName': details.driverName,
    'tripSheetNumber': details.tripSheetNumber,
    'basis': details.basis,
    'packageCount': details.packageCount,
    'grossWeight': details.grossWeight,
    'vatAmount': details.vatAmount,
  }.map((key, value) => MapEntry(key, _escapeHtml(value)));

  const copies = [
    'Грузополучателю',
    'Грузоотправителю',
    'Перевозчику — для расчётов за перевозку',
    'Перевозчику — для учёта транспортной работы',
  ];
  final pages = copies
      .map(
        (copyTitle) =>
            '''
    <section class="copy">
      <div class="notice">ПРОЕКТ ДЛЯ ПОДГОТОВКИ ТТН-1 · НЕ ЯВЛЯЕТСЯ ЗАЩИЩЁННЫМ БЛАНКОМ И НЕ ЗАМЕНЯЕТ ОФИЦИАЛЬНУЮ ТТН-1 ИЛИ ЭЛЕКТРОННУЮ НАКЛАДНУЮ</div>
      <header>
        <div>
          <h1>ТОВАРНО-ТРАНСПОРТНАЯ НАКЛАДНАЯ ТТН-1</h1>
          <div class="muted">Экземпляр: ${_escapeHtml(copyTitle)}</div>
        </div>
        <div class="number-block">
          <strong>Серия / номер бланка</strong><br>
          ${safeDetails['number']}<br>
          <strong>Дата составления</strong><br>
          ${_escapeHtml(shipment.shipmentDate)}
        </div>
      </header>
      <table class="parties">
        <tr><th>Грузоотправитель</th><td>${safeDetails['shipperName']}</td><th>УНП</th><td>${safeDetails['shipperTaxId']}</td></tr>
        <tr><th>Адрес грузоотправителя</th><td colspan="3">${safeDetails['shipperAddress']}</td></tr>
        <tr><th>Грузополучатель</th><td>${_escapeHtml(shipment.counterpartyName)}</td><th>УНП</th><td>${_escapeHtml(shipment.counterpartyUnp)}</td></tr>
        <tr><th>Адрес грузополучателя</th><td colspan="3">${_escapeHtml(shipment.counterpartyAddress)}</td></tr>
        <tr><th>Заказчик перевозки / плательщик</th><td>${safeDetails['payerName']}</td><th>Адрес</th><td>${safeDetails['payerAddress']}</td></tr>
        <tr><th>Перевозчик</th><td>${safeDetails['carrierName']}</td><th>УНП</th><td>${safeDetails['carrierTaxId']}</td></tr>
        <tr><th>Адрес перевозчика</th><td colspan="3">${safeDetails['carrierAddress']}</td></tr>
        <tr><th>Пункт погрузки</th><td colspan="3">${safeDetails['loadingPoint']}</td></tr>
        <tr><th>Пункт разгрузки</th><td colspan="3">${safeDetails['unloadingPoint']}</td></tr>
        <tr><th>Основание отпуска</th><td colspan="3">${safeDetails['basis']}</td></tr>
      </table>
      <table class="transport">
        <tr><th>Автомобиль</th><td>${safeDetails['vehicleNumber']}</td><th>Прицеп</th><td>${safeDetails['trailerNumber']}</td></tr>
        <tr><th>Водитель</th><td>${safeDetails['driverName']}</td><th>Путевой лист</th><td>${safeDetails['tripSheetNumber']}</td></tr>
        <tr><th>Количество грузовых мест</th><td>${safeDetails['packageCount']}</td><th>Масса брутто, кг</th><td>${safeDetails['grossWeight']}</td></tr>
      </table>
      <table class="goods">
        <thead>
          <tr>
            <th>№</th><th>Наименование товара</th><th>Код</th><th>Ед. изм.</th>
            <th>Количество</th><th>Цена</th><th>Сумма</th><th>НДС</th>
          </tr>
        </thead>
        <tbody>
          $lines
          <tr class="total"><td colspan="6">Итого по отгрузке</td><td class="number">$totalAmount</td><td class="number">${safeDetails['vatAmount']}</td></tr>
        </tbody>
      </table>
      <div class="totals">
        <span>Количество позиций: ${shipment.lines.length}</span>
        <span>Валюта: ${_escapeHtml(shipment.currency)}</span>
        <span>Статус отгрузки: ${_escapeHtml(_shipmentStatus(shipment.status))}</span>
      </div>
      <table class="signatures">
        <tr><th>Отпуск разрешил</th><td></td><th>Главный бухгалтер</th><td></td></tr>
        <tr><th>Отпустил (должность, ФИО, подпись)</th><td>${_escapeHtml(shipment.storekeeperName)}</td><th>Товар к перевозке принял (ФИО, подпись)</th><td>${safeDetails['driverName']}</td></tr>
        <tr><th>Принял грузополучатель (должность, ФИО, подпись)</th><td></td><th>Дата и время приёмки</th><td></td></tr>
      </table>
      <footer>Сформировано из учётной системы как проект. Перед использованием перенесите/оформите сведения на действующем защищённом бланке ТТН-1 либо в установленной системе электронных накладных.</footer>
    </section>
  ''',
      )
      .join();

  return '''
    <!doctype html>
    <html lang="ru">
      <head>
        <meta charset="utf-8">
        <title>Проект ТТН-1 ${safeDetails['number']}</title>
        <style>
          @page { size: A4 landscape; margin: 8mm; }
          * { box-sizing: border-box; }
          body { font: 10px Arial, sans-serif; color: #111; margin: 0; }
          .copy { break-after: page; page-break-after: always; }
          .copy:last-child { break-after: auto; page-break-after: auto; }
          .notice { border: 1px solid #8a1c1c; color: #8a1c1c; padding: 5px 8px; text-align: center; font-weight: bold; margin-bottom: 7px; }
          header { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 7px; }
          h1 { font-size: 15px; margin: 2px 0 4px; }
          .muted { color: #444; }
          .number-block { min-width: 180px; text-align: right; line-height: 1.5; }
          table { border-collapse: collapse; width: 100%; margin: 5px 0; }
          th, td { border: 1px solid #555; padding: 3px 5px; vertical-align: top; }
          .parties th, .transport th { width: 16%; text-align: left; background: #f0f0f0; }
          .parties td, .transport td { width: 34%; min-height: 20px; }
          .goods { table-layout: fixed; }
          .goods th { text-align: center; background: #f0f0f0; }
          .goods th:nth-child(1) { width: 4%; }
          .goods th:nth-child(2) { width: 34%; }
          .goods th:nth-child(3) { width: 8%; }
          .goods th:nth-child(4) { width: 8%; }
          .goods th:nth-child(5) { width: 10%; }
          .goods th:nth-child(6), .goods th:nth-child(7), .goods th:nth-child(8) { width: 12%; }
          .center { text-align: center; }
          .number { text-align: right; white-space: nowrap; }
          .total { font-weight: bold; }
          .totals { display: flex; justify-content: space-between; font-weight: bold; margin: 7px 0; }
          .signatures { margin-top: 10px; }
          .signatures th { text-align: left; width: 20%; }
          .signatures td { height: 28px; width: 30%; }
          footer { margin-top: 8px; font-size: 9px; color: #555; }
          @media screen { body { padding: 12px; background: #eee; } .copy { background: white; padding: 12px; margin: 0 auto 12px; max-width: 1120px; } }
        </style>
        <script>window.addEventListener('load', function () { window.setTimeout(function () { window.print(); }, 300); });</script>
      </head>
      <body>$pages</body>
    </html>
  ''';
}

String _decimal(String? value) => value?.replaceAll('.', ',') ?? '';

String _escapeHtml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

String _shipmentStatus(String status) => switch (status) {
  'SHIPPED' => 'Отгружено',
  'WAITING_STOREKEEPER' => 'Ожидает кладовщика',
  'CORRECTION_REQUESTED' => 'Запрошена корректировка',
  _ => status,
};
