import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/buyers/buyer_model.dart';
import 'package:smartstroy_frontend/features/stock/retail_stock_models.dart';
import 'package:smartstroy_frontend/features/stock/retail_stock_service.dart';
import 'package:smartstroy_frontend/features/stock/retail_stock_document.dart';
import 'package:smartstroy_frontend/features/stock/stock_models.dart';
import 'package:smartstroy_frontend/features/stock/stock_service.dart';

import 'retail_document_action_unsupported.dart'
    if (dart.library.html) 'retail_document_action_web.dart'
    as retail_document_action;

const _retailBlue = Color(0xFF2563EB);
const _retailBlueBg = Color(0xFFEFF6FF);
const _retailGreen = Color(0xFF15803D);
const _retailGreenBg = Color(0xFFF0FDF4);
const _retailAmber = Color(0xFFB45309);
const _retailAmberBg = Color(0xFFFFFBEB);
const _retailRed = Color(0xFFB91C1C);
const _retailRedBg = Color(0xFFFEF2F2);

class RetailStockPage extends StatefulWidget {
  const RetailStockPage({
    required this.authService,
    required this.canOperate,
    required this.canManagePayroll,
    required this.canManagePrices,
    super.key,
  });

  final AuthService authService;
  final bool canOperate;
  final bool canManagePayroll;
  final bool canManagePrices;

  @override
  State<RetailStockPage> createState() => _RetailStockPageState();
}

class _RetailStockPageState extends State<RetailStockPage> {
  late final _service = RetailStockService(widget.authService);
  late final _catalogService = StockService(widget.authService);
  final _searchController = TextEditingController();
  List<RetailWarehouse> _warehouses = [];
  List<StockCategoryRecord> _categories = [];
  List<StockSupplierOption> _suppliers = [];
  List<BuyerRecord> _buyers = [];
  List<RetailUnit> _units = [];
  List<RetailReceipt> _receipts = [];
  List<RetailShipment> _shipments = [];
  List<RetailConsumable> _consumables = [];
  RetailInventorySummary? _summary;
  RetailPayroll? _payroll;
  String _search = '';
  String _month = _monthKey(DateTime.now());
  String? _loadError;
  bool _isLoading = true;
  bool _isBusy = false;
  final Map<String, List<StockItemRecord>> _itemsByCategory = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final result = await Future.wait<Object>([
        _service.listWarehouses(),
        _service.listUnits(),
        _service.getSummary(),
        _service.listReceipts(),
        _service.listShipments(),
        _service.listConsumables(),
        _catalogService.listCategories(),
        _catalogService.listSuppliers(),
        _catalogService.listShipmentBuyers(),
      ]);
      if (!mounted) return;
      setState(() {
        _warehouses = result[0] as List<RetailWarehouse>;
        _units = result[1] as List<RetailUnit>;
        _summary = result[2] as RetailInventorySummary;
        _receipts = result[3] as List<RetailReceipt>;
        _shipments = result[4] as List<RetailShipment>;
        _consumables = result[5] as List<RetailConsumable>;
        _categories = result[6] as List<StockCategoryRecord>;
        _suppliers = result[7] as List<StockSupplierOption>;
        _buyers = result[8] as List<BuyerRecord>;
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = '$error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadPayroll() async {
    try {
      final payroll = await _service.getPayroll(_month);
      if (mounted) setState(() => _payroll = payroll);
    } catch (error) {
      if (mounted) _showMessage('Не удалось загрузить расчёт зарплат: $error');
    }
  }

  Future<void> _run(
    Future<void> Function() action,
    String successMessage, {
    bool reloadPayroll = false,
  }) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
      await _load();
      if (reloadPayroll && widget.canManagePayroll) await _loadPayroll();
      if (mounted) _showMessage(successMessage);
    } catch (error) {
      if (mounted) _showMessage('Операция не выполнена: $error');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<List<StockItemRecord>> _loadCatalogItems(String categoryId) async {
    final cached = _itemsByCategory[categoryId];
    if (cached != null) return cached;
    final items = await _catalogService.listItems(categoryId);
    _itemsByCategory[categoryId] = items;
    return items;
  }

  Future<void> _receive() async {
    if (_warehouses.isEmpty) {
      _showMessage('Сначала создайте склад в разделе «Складской учет».');
      return;
    }
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _RetailReceiptDialog(
        warehouses: _warehouses,
        categories: _categories,
        suppliers: _suppliers,
        loadCatalogItems: _loadCatalogItems,
      ),
    );
    if (data == null) return;
    await _run(
      () => _service.createReceipt(data),
      'Поступление принято, позиции добавлены в реестр.',
    );
  }

  Future<void> _ship(RetailUnit unit) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _RetailShipmentDialog(
        unit: unit,
        canManagePrices: widget.canManagePrices,
        buyers: _buyers,
        suppliers: _suppliers,
      ),
    );
    if (data == null) return;
    await _run(
      () => _service.createShipment(unit.id, data),
      'Отгрузка записана, остаток и расходные материалы обновлены.',
    );
  }

  Future<void> _changeStatus(RetailUnit unit, String status) async {
    if (status == unit.status) return;
    await _run(
      () => _service.updateUnitStatus(unit.id, status),
      'Статус позиции изменён.',
    );
  }

  Future<void> _changeConsumable(RetailConsumable item) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _RetailConsumableDialog(item: item),
    );
    if (data == null) return;
    await _run(
      () => _service.createConsumableMovement(item.code, data),
      'Движение расходного материала записано.',
    );
  }

  Future<void> _changePayrollMonth() async {
    final initial = DateTime.tryParse('$_month-01') ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Выберите месяц расчёта',
    );
    if (picked == null) return;
    setState(() {
      _month = _monthKey(picked);
      _payroll = null;
    });
    await _loadPayroll();
  }

  Future<void> _editPayrollBase() async {
    final payroll = _payroll;
    if (payroll == null) return;
    final values = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _RetailPayrollBaseDialog(payroll: payroll),
    );
    if (values == null) return;
    await _run(
      () => _service.updatePayrollBase(_month, values),
      'База расчёта обновлена.',
      reloadPayroll: true,
    );
  }

  Future<void> _editPayrollEmployee(RetailPayrollEmployee employee) async {
    final values = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _RetailPayrollEmployeeDialog(employee: employee),
    );
    if (values == null) return;
    await _run(
      () => _service.updatePayrollRecord(_month, employee.id, values),
      'Начисление обновлено.',
      reloadPayroll: true,
    );
  }

  List<RetailUnit> get _filteredUnits {
    final query = _search.trim().toLowerCase();
    if (query.isEmpty) return _units;
    return _units.where((unit) {
      return [
        unit.registryNumber.toString(),
        unit.categoryName,
        unit.itemName,
        unit.warehouseNumber,
        unit.status,
        unit.diameterMm?.toString() ?? '',
        unit.wallMm?.toString() ?? '',
        unit.attributes.values.join(' '),
      ].join(' ').toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      const Tab(text: 'Остатки'),
      const Tab(text: 'Сводка'),
      const Tab(text: 'Отгрузки'),
      const Tab(text: 'Приёмка'),
      const Tab(text: 'Расходники'),
      if (widget.canManagePayroll) const Tab(text: 'Зарплата'),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              isScrollable: true,
              tabs: tabs,
              onTap: (index) {
                if (widget.canManagePayroll && index == tabs.length - 1) {
                  _loadPayroll();
                }
              },
            ),
          ),
          if (_isBusy) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                ? _ErrorPanel(message: _loadError!, onRetry: _load)
                : TabBarView(
                    children: [
                      _inventoryTab(),
                      _summaryTab(),
                      _shipmentsTab(),
                      _receiptsTab(),
                      _consumablesTab(),
                      if (widget.canManagePayroll) _payrollTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _inventoryTab() {
    final summary = _summary;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _MetricCard(
                title: 'Позиции',
                value: '${summary?.unitCount ?? 0}',
                icon: Icons.inventory_2_outlined,
                accent: _retailBlue,
              ),
              _MetricCard(
                title: 'Остаток, м',
                value: _formatNumber(summary?.availableLengthM ?? 0),
                icon: Icons.straighten,
                accent: _retailGreen,
              ),
              _MetricCard(
                title: 'Отгрузки за журналом',
                value: '${_shipments.length}',
                icon: Icons.local_shipping_outlined,
                accent: _retailBlue,
              ),
              _MetricCard(
                title: 'Проблемные позиции',
                value: '${summary?.problemUnitCount ?? 0}',
                icon: Icons.warning_amber_outlined,
                accent: _retailRed,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _search = value),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Поиск по позиции, размеру или складу',
                    isDense: true,
                  ),
                ),
              ),
              if (widget.canOperate) ...[
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: _isBusy ? null : _receive,
                  icon: const Icon(Icons.add),
                  label: const Text('Приёмка'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (_filteredUnits.isEmpty)
            const _EmptyPanel(
              title: 'Позиции не найдены',
              message: 'Добавьте поступление или измените поиск.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 720) {
                  return Column(
                    children: _filteredUnits
                        .map(
                          (unit) => _UnitCard(
                            unit: unit,
                            canOperate: widget.canOperate,
                            onShip: () => _ship(unit),
                            onStatusChanged: (status) =>
                                _changeStatus(unit, status),
                          ),
                        )
                        .toList(),
                  );
                }
                return _unitTable();
              },
            ),
        ],
      ),
    );
  }

  Widget _unitTable() => Card(
    clipBehavior: Clip.antiAlias,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: const WidgetStatePropertyAll(AppColors.slate800),
        headingTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        dataRowMinHeight: 48,
        dataRowMaxHeight: 56,
        columns: const [
          DataColumn(label: Text('№')),
          DataColumn(label: Text('Позиция')),
          DataColumn(label: Text('Размеры')),
          DataColumn(label: Text('Длина')),
          DataColumn(label: Text('Склад')),
          DataColumn(label: Text('Статус')),
          DataColumn(label: Text('Операция')),
        ],
        rows: _filteredUnits
            .map(
              (unit) => DataRow(
                cells: [
                  DataCell(Text('${unit.registryNumber}')),
                  DataCell(
                    SizedBox(
                      width: 220,
                      child: Text(
                        '${unit.categoryName} · ${unit.itemName}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(Text(_dimensions(unit))),
                  DataCell(
                    Text(
                      '${_formatNumber(unit.remainingLengthM)} / '
                      '${_formatNumber(unit.originalLengthM)} м',
                    ),
                  ),
                  DataCell(Text(unit.warehouseNumber)),
                  DataCell(_statusDropdown(unit)),
                  DataCell(
                    TextButton.icon(
                      onPressed:
                          widget.canOperate &&
                              unit.status != 'SHIPPED' &&
                              unit.status != 'SCRAP' &&
                              !_isBusy
                          ? () => _ship(unit)
                          : null,
                      icon: const Icon(Icons.content_cut),
                      label: const Text('Отгрузить / Рез'),
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    ),
  );

  Widget _statusDropdown(RetailUnit unit) => _RetailStatusDropdown(
    status: unit.status,
    enabled: widget.canOperate && !_isBusy,
    onChanged: (status) => _changeStatus(unit, status),
  );

  Widget _summaryTab() {
    final summary = _summary;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _MetricCard(
              title: 'Единиц хранения',
              value: '${summary?.unitCount ?? 0}',
              icon: Icons.widgets_outlined,
              accent: _retailBlue,
            ),
            _MetricCard(
              title: 'Длина в остатке, м',
              value: _formatNumber(summary?.availableLengthM ?? 0),
              icon: Icons.straighten,
              accent: _retailGreen,
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (summary == null || summary.categories.isEmpty)
          const _EmptyPanel(
            title: 'Сводных данных пока нет',
            message: 'Данные появятся после регистрации поступления.',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: const WidgetStatePropertyAll(
                  AppColors.slate800,
                ),
                headingTextStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                columns: const [
                  DataColumn(label: Text('Категория')),
                  DataColumn(label: Text('Диаметр, мм')),
                  DataColumn(label: Text('Стенка, мм')),
                  DataColumn(label: Text('Позиции')),
                  DataColumn(label: Text('Остаток, м')),
                  DataColumn(label: Text('Целая')),
                  DataColumn(label: Text('Кусок')),
                  DataColumn(label: Text('Деловой остаток')),
                  DataColumn(label: Text('Брак')),
                ],
                rows: summary.categories
                    .map(
                      (group) => DataRow(
                        cells: [
                          DataCell(Text(group.categoryName)),
                          DataCell(Text(_optionalNumber(group.diameterMm))),
                          DataCell(Text(_optionalNumber(group.wallMm))),
                          DataCell(Text('${group.units}')),
                          DataCell(Text(_formatNumber(group.totalLengthM))),
                          DataCell(Text('${group.statuses['WHOLE'] ?? 0}')),
                          DataCell(Text('${group.statuses['PIECE'] ?? 0}')),
                          DataCell(Text('${group.statuses['REMNANT'] ?? 0}')),
                          DataCell(Text('${group.statuses['SCRAP'] ?? 0}')),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _shipmentsTab() {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: OutlinedButton.icon(
              onPressed: _shipments.isEmpty ? null : _exportShipments,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Экспорт CSV'),
            ),
          ),
        ),
        Expanded(
          child: _shipments.isEmpty
              ? const _EmptyPanel(
                  title: 'Отгрузок ещё нет',
                  message: 'Используйте действие «Отгрузить / Рез» в остатках.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: _shipments.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final shipment = _shipments[index];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: _retailBlueBg,
                          foregroundColor: _retailBlue,
                          child: Icon(Icons.local_shipping_outlined),
                        ),
                        title: Text(
                          '${shipment.customerName.isEmpty ? 'Без покупателя' : shipment.customerName} · '
                          '${shipment.unit.categoryName} ${shipment.unit.itemName}',
                        ),
                        subtitle: Text(
                          '${_date(shipment.shipmentDate)} · '
                          '${_formatNumber(shipment.shippedLengthM)} м · '
                          '№ ${shipment.unit.registryNumber} · '
                          '${_documentSummary(shipment)}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Документы и расчёт',
                          icon: const Icon(Icons.description_outlined),
                          onPressed: () => _showShipmentDetails(shipment),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _exportShipments() {
    try {
      retail_document_action.downloadRetailCsv(
        retailShipmentsCsv(_shipments, includePrices: widget.canManagePrices),
        'retail-shipments-${DateTime.now().toIso8601String().substring(0, 10)}.csv',
      );
    } catch (error) {
      _showMessage('Не удалось экспортировать журнал: $error');
    }
  }

  void _showShipmentDetails(RetailShipment shipment) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Отгрузка · ${_date(shipment.shipmentDate)}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detail(
                  'Позиция',
                  '${shipment.unit.categoryName} · ${shipment.unit.itemName}',
                ),
                _detail('Реестр', '${shipment.unit.registryNumber}'),
                _detail('Покупатель', shipment.customerName),
                _detail('Длина', '${_formatNumber(shipment.shippedLengthM)} м'),
                _detail('ТТН', shipment.ttnNumber),
                _detail('ЕРИП', shipment.eripNumber),
                _detail('Договор', shipment.contractNumber),
                _detail('Доверенность', shipment.powerOfAttorney),
                _detail('Перевозчик', shipment.carrierName),
                _detail('Транспорт', shipment.transportType),
                _detail('Водитель', shipment.driverName),
                _detail('Автомобиль', shipment.vehicleNumber),
                if (widget.canManagePrices) ...[
                  _detail('Товар', '${_formatMoney(shipment.pipeCost)} BYN'),
                  _detail(
                    'Доставка',
                    '${_formatMoney(shipment.deliveryCost)} BYN',
                  ),
                  _detail('Резка', '${_formatMoney(shipment.cutCost)} BYN'),
                ],
                _detail('Кислород', _formatNumber(shipment.oxygenQuantity)),
                _detail('Пропан', _formatNumber(shipment.propaneQuantity)),
                if (widget.canManagePrices)
                  _detail(
                    'База расчёта',
                    '${_formatMoney(shipment.baseCalculation)} BYN',
                  ),
                if (shipment.note.isNotEmpty)
                  _detail('Примечание', shipment.note),
              ],
            ),
          ),
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () {
              try {
                retail_document_action.openRetailPrintDocument(
                  buildRetailShipmentDocumentHtml(
                    shipment,
                    includePrices: widget.canManagePrices,
                  ),
                );
              } catch (error) {
                _showMessage('Не удалось открыть печатную форму: $error');
              }
            },
            icon: const Icon(Icons.print_outlined),
            label: const Text('Печать'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  Widget _receiptsTab() {
    return Column(
      children: [
        if (widget.canOperate)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: FilledButton.icon(
                onPressed: _isBusy ? null : _receive,
                icon: const Icon(Icons.add),
                label: const Text('Оформить поступление'),
              ),
            ),
          ),
        Expanded(
          child: _receipts.isEmpty
              ? const _EmptyPanel(
                  title: 'Журнал приёмки пуст',
                  message:
                      'Создайте первое поступление длинномерного материала.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: _receipts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final receipt = _receipts[index];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: _retailGreenBg,
                          foregroundColor: _retailGreen,
                          child: Icon(Icons.move_to_inbox_outlined),
                        ),
                        title: Text(
                          receipt.documentNumber.isEmpty
                              ? 'Приёмка · ${_date(receipt.receivedAt)}'
                              : 'Документ ${receipt.documentNumber}',
                        ),
                        subtitle: Text(
                          '${receipt.supplierName} · ${receipt.unitCount} ед. · '
                          'Склад ${receipt.warehouseNumber}',
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _consumablesTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Остатки и журнал движения расходных материалов. Кислород и пропан '
          'списываются автоматически при оформлении отгрузки.',
        ),
        const SizedBox(height: 12),
        for (final item in _consumables)
          Card(
            child: ExpansionTile(
              leading: Icon(
                Icons.propane_tank_outlined,
                color: item.balance <= item.minimumBalance
                    ? _retailRed
                    : _retailGreen,
              ),
              tilePadding: const EdgeInsets.symmetric(horizontal: 16),
              title: Text(item.name),
              subtitle: Text(
                'Остаток: ${_formatNumber(item.balance)} ${item.unit}'
                '${item.balance <= item.minimumBalance ? ' · Низкий остаток' : ''}',
              ),
              trailing: widget.canOperate
                  ? IconButton(
                      tooltip: 'Приход / списание',
                      onPressed: _isBusy ? null : () => _changeConsumable(item),
                      icon: const Icon(Icons.add_circle_outline),
                    )
                  : null,
              children: [
                if (item.movements.isEmpty)
                  const ListTile(title: Text('Движений пока нет'))
                else
                  for (final movement in item.movements)
                    ListTile(
                      dense: true,
                      tileColor: movement.movementType == 'RECEIPT'
                          ? _retailGreenBg
                          : _retailAmberBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      leading: Icon(
                        movement.movementType == 'RECEIPT'
                            ? Icons.south_west
                            : Icons.north_east,
                        color: movement.movementType == 'RECEIPT'
                            ? _retailGreen
                            : _retailAmber,
                      ),
                      title: Text(
                        '${movement.movementType == 'RECEIPT' ? 'Приход' : 'Расход'} '
                        '${_formatNumber(movement.quantity)} ${item.unit}',
                      ),
                      subtitle: Text(
                        [
                          _date(movement.movedAt),
                          movement.shipmentLabel,
                          movement.note,
                        ].where((part) => part.isNotEmpty).join(' · '),
                      ),
                    ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _payrollTab() {
    if (!widget.canManagePayroll) return const SizedBox.shrink();
    final payroll = _payroll;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _changePayrollMonth,
                icon: const Icon(Icons.calendar_month),
                label: Text(_month),
              ),
              _MetricCard(
                title: 'База отгрузок',
                value: '${_formatMoney(payroll?.shipmentBase ?? 0)} BYN',
                icon: Icons.local_shipping_outlined,
              ),
              _MetricCard(
                title: 'База резки',
                value: '${_formatMoney(payroll?.cuttingBase ?? 0)} BYN',
                icon: Icons.content_cut,
              ),
              OutlinedButton.icon(
                onPressed: payroll == null ? null : _editPayrollBase,
                icon: const Icon(Icons.tune),
                label: const Text('Настроить базу'),
              ),
            ],
          ),
        ),
        Expanded(
          child: payroll == null
              ? const Center(child: CircularProgressIndicator())
              : payroll.employees.isEmpty
              ? const _EmptyPanel(
                  title: 'Сотрудники не найдены',
                  message: 'Добавьте сотрудников в разделе «Пользователи».',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: payroll.employees.length,
                  itemBuilder: (context, index) {
                    final employee = payroll.employees[index];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          employee.paid
                              ? Icons.check_circle
                              : Icons.account_circle_outlined,
                          color: employee.paid ? Colors.green : null,
                        ),
                        title: Text(employee.fullName),
                        subtitle: Text(
                          'Оклад ${_formatMoney(employee.base)} · '
                          'резка ${_formatNumber(employee.cuttingRate)}% · '
                          'отгрузки ${_formatNumber(employee.shipmentRate)}%',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${_formatMoney(employee.salary)} BYN',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            IconButton(
                              tooltip: 'Редактировать начисление',
                              onPressed: _isBusy
                                  ? null
                                  : () => _editPayrollEmployee(employee),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  String _dimensions(RetailUnit unit) => [
    if (unit.diameterMm != null) 'Ø${_optionalNumber(unit.diameterMm)}',
    if (unit.wallMm != null) 'ст. ${_optionalNumber(unit.wallMm)}',
    ...unit.attributes.values,
  ].join(' · ');

  String _documentSummary(RetailShipment shipment) => [
    if (shipment.ttnNumber.isNotEmpty) 'ТТН ${shipment.ttnNumber}',
    if (shipment.contractNumber.isNotEmpty)
      'договор ${shipment.contractNumber}',
    if (shipment.eripNumber.isNotEmpty) 'ЕРИП ${shipment.eripNumber}',
  ].join(', ');

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(child: SelectableText(value.isEmpty ? '—' : value)),
      ],
    ),
  );
}

const _statusLabels = <String, String>{
  'WHOLE': 'Целая',
  'PIECE': 'Кусок',
  'REMNANT': 'Деловой остаток',
  'SCRAP': 'Брак',
  'SHIPPED': 'Отгружена',
};

Color _statusColor(String status) => switch (status) {
  'WHOLE' => _retailGreen,
  'PIECE' => _retailBlue,
  'REMNANT' => _retailAmber,
  'SCRAP' => _retailRed,
  'SHIPPED' => AppColors.slate600,
  _ => AppColors.slate600,
};

Color _statusBackground(String status) => switch (status) {
  'WHOLE' => _retailGreenBg,
  'PIECE' => _retailBlueBg,
  'REMNANT' => _retailAmberBg,
  'SCRAP' => _retailRedBg,
  'SHIPPED' => AppColors.slate100,
  _ => AppColors.slate100,
};

class _RetailStatusDropdown extends StatelessWidget {
  const _RetailStatusDropdown({
    required this.status,
    required this.enabled,
    required this.onChanged,
  });

  final String status;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 6),
      decoration: BoxDecoration(
        color: _statusBackground(status),
        border: Border.all(color: color.withAlpha(55)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isDense: true,
          isExpanded: true,
          value: status,
          iconEnabledColor: color,
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
          items: _statusLabels.entries
              .map(
                (entry) => DropdownMenuItem(
                  value: entry.key,
                  child: Text(
                    entry.value,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _statusColor(entry.key),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: enabled
              ? (value) {
                  if (value != null) onChanged(value);
                }
              : null,
        ),
      ),
    );
  }
}

class _UnitCard extends StatelessWidget {
  const _UnitCard({
    required this.unit,
    required this.canOperate,
    required this.onShip,
    required this.onStatusChanged,
  });

  final RetailUnit unit;
  final bool canOperate;
  final VoidCallback onShip;
  final ValueChanged<String> onStatusChanged;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${unit.categoryName} · ${unit.itemName}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: _retailBlueBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Text(
                    '№ ${unit.registryNumber}',
                    style: const TextStyle(
                      color: _retailBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (unit.diameterMm != null)
                'Ø${_optionalNumber(unit.diameterMm)} мм',
              if (unit.wallMm != null)
                'стенка ${_optionalNumber(unit.wallMm)} мм',
              if (unit.attributes.isNotEmpty) ...unit.attributes.values,
            ].join(' · '),
          ),
          Text(
            'Остаток ${_formatNumber(unit.remainingLengthM)} из '
            '${_formatNumber(unit.originalLengthM)} м · склад ${unit.warehouseNumber}',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _RetailStatusDropdown(
                  status: unit.status,
                  enabled: canOperate,
                  onChanged: onStatusChanged,
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.tonalIcon(
                onPressed:
                    canOperate &&
                        unit.status != 'SHIPPED' &&
                        unit.status != 'SCRAP'
                    ? onShip
                    : null,
                icon: const Icon(Icons.content_cut),
                label: const Text('Отгрузить / Рез'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    this.accent = AppColors.slate900,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 205,
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          color: accent.withAlpha(12),
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: accent.withAlpha(28),
              child: Icon(icon, color: accent, size: 21),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.slate600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 40),
          const SizedBox(height: 10),
          const Text('Не удалось загрузить склад — розница'),
          const SizedBox(height: 6),
          SelectableText(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Повторить'),
          ),
        ],
      ),
    ),
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 42),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _RetailDialogTitle extends StatelessWidget {
  const _RetailDialogTitle({
    required this.title,
    required this.icon,
    required this.accent,
    required this.background,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final Color background;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 19,
        backgroundColor: background,
        foregroundColor: accent,
        child: Icon(icon, size: 20),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: AppColors.slate900,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );
}

class _RetailReceiptDialog extends StatefulWidget {
  const _RetailReceiptDialog({
    required this.warehouses,
    required this.categories,
    required this.suppliers,
    required this.loadCatalogItems,
  });

  final List<RetailWarehouse> warehouses;
  final List<StockCategoryRecord> categories;
  final List<StockSupplierOption> suppliers;
  final Future<List<StockItemRecord>> Function(String categoryId)
  loadCatalogItems;

  @override
  State<_RetailReceiptDialog> createState() => _RetailReceiptDialogState();
}

class _RetailReceiptDialogState extends State<_RetailReceiptDialog> {
  static const _manualCategoryId = '__manual_category__';

  final _formKey = GlobalKey<FormState>();
  final _customCategory = TextEditingController();
  final _name = TextEditingController();
  final _lengths = TextEditingController(text: '6');
  final _diameter = TextEditingController();
  final _wall = TextEditingController();
  final _supplier = TextEditingController();
  final _document = TextEditingController();
  final _note = TextEditingController();
  late String _warehouseId = widget.warehouses.first.id;
  late String _categoryId = widget.categories.isEmpty
      ? _manualCategoryId
      : widget.categories.first.id;
  List<StockItemRecord> _catalogItems = [];
  String? _selectedItemId;
  bool _isLoadingItems = false;
  DateTime _date = DateTime.now();

  bool get _isManualCategory => _categoryId == _manualCategoryId;

  String get _categoryName {
    if (_isManualCategory) return _customCategory.text.trim();
    return widget.categories
            .where((category) => category.id == _categoryId)
            .firstOrNull
            ?.name ??
        '';
  }

  StockItemRecord? get _selectedItem =>
      _catalogItems.where((item) => item.id == _selectedItemId).firstOrNull;

  @override
  void initState() {
    super.initState();
    if (!_isManualCategory) unawaited(_selectCategory(_categoryId));
  }

  @override
  void dispose() {
    for (final controller in [
      _customCategory,
      _name,
      _lengths,
      _diameter,
      _wall,
      _supplier,
      _document,
      _note,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _selectCategory(String categoryId) async {
    setState(() {
      _categoryId = categoryId;
      _selectedItemId = null;
      _catalogItems = [];
      _name.clear();
      _diameter.clear();
      _wall.clear();
      _isLoadingItems = categoryId != _manualCategoryId;
    });
    if (categoryId == _manualCategoryId) return;
    try {
      final items = await widget.loadCatalogItems(categoryId);
      if (mounted && _categoryId == categoryId) {
        setState(() {
          _catalogItems = items;
          _isLoadingItems = false;
        });
      }
    } catch (error) {
      if (mounted && _categoryId == categoryId) {
        setState(() => _isLoadingItems = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Не удалось загрузить позиции справочника: $error'),
          ),
        );
      }
    }
  }

  void _selectItem(String? itemId) {
    final item = _catalogItems
        .where((candidate) => candidate.id == itemId)
        .firstOrNull;
    setState(() {
      _selectedItemId = itemId;
      _name.text = item?.name ?? '';
      _diameter.text = item == null
          ? ''
          : _catalogDimension(item.attributes, const ['диаметр', 'diam']);
      _wall.text = item == null
          ? ''
          : _catalogDimension(item.attributes, const ['толщ', 'стен', 'wall']);
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final attributes = Map<String, String>.from(
      _selectedItem?.attributes ?? const {},
    );
    if (_diameter.text.trim().isNotEmpty) {
      attributes['Диаметр'] = _diameter.text.trim();
    }
    if (_wall.text.trim().isNotEmpty) {
      attributes['Толщина стенки'] = _wall.text.trim();
    }
    final lengths = _lengths.text
        .split(RegExp(r'[;\s]+'))
        .where((value) => value.isNotEmpty)
        .map((value) => double.parse(value.replaceAll(',', '.')))
        .toList();
    Navigator.pop(context, <String, Object?>{
      'receivedAt': _dateOnly(_date),
      'supplierName': _supplier.text.trim(),
      'documentNumber': _document.text.trim(),
      'note': _note.text.trim(),
      'warehouseId': _warehouseId,
      'units': lengths
          .map(
            (length) => <String, Object?>{
              'categoryName': _categoryName,
              'itemName': _name.text.trim(),
              'lengthM': length,
              'attributes': attributes,
              if (_diameter.text.trim().isNotEmpty)
                'diameterMm': _parseNumber(_diameter.text),
              if (_wall.text.trim().isNotEmpty)
                'wallMm': _parseNumber(_wall.text),
            },
          )
          .toList(),
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const _RetailDialogTitle(
      title: 'Поступление длинномерного материала',
      icon: Icons.move_to_inbox_outlined,
      accent: _retailGreen,
      background: _retailGreenBg,
    ),
    content: SizedBox(
      width: 620,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            children: [
              DropdownButtonFormField<String>(
                initialValue: _warehouseId,
                key: const ValueKey('retail-receipt-warehouse'),
                decoration: const InputDecoration(labelText: 'Склад'),
                items: widget.warehouses
                    .map(
                      (warehouse) => DropdownMenuItem(
                        value: warehouse.id,
                        child: Text(warehouse.number),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _warehouseId = value ?? _warehouseId),
              ),
              DropdownButtonFormField<String>(
                key: const ValueKey('retail-receipt-category'),
                initialValue: _categoryId,
                decoration: const InputDecoration(labelText: 'Категория'),
                items: [
                  ...widget.categories.map(
                    (category) => DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                  ),
                  const DropdownMenuItem(
                    value: _manualCategoryId,
                    child: Text('Ввести категорию вручную'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null && value != _categoryId) {
                    _selectCategory(value);
                  }
                },
              ),
              if (_isManualCategory)
                _dialogField(
                  _customCategory,
                  'Категория',
                  required: true,
                  key: const ValueKey('retail-receipt-custom-category'),
                ),
              if (!_isManualCategory)
                DropdownButtonFormField<String>(
                  key: const ValueKey('retail-receipt-item'),
                  initialValue: _selectedItemId,
                  decoration: InputDecoration(
                    labelText: 'Позиция из складского справочника',
                    helperText: _isLoadingItems
                        ? 'Загрузка позиций…'
                        : _catalogItems.isEmpty
                        ? 'В категории нет позиций — наименование можно ввести ниже'
                        : 'Выберите позицию для подстановки параметров',
                  ),
                  items: _catalogItems
                      .map(
                        (item) => DropdownMenuItem(
                          value: item.id,
                          child: Text(item.name),
                        ),
                      )
                      .toList(),
                  onChanged: _isLoadingItems ? null : _selectItem,
                ),
              _dialogField(
                _name,
                'Наименование / марка',
                required: true,
                key: const ValueKey('retail-receipt-item-name'),
              ),
              _dialogField(
                _lengths,
                'Длины, м (через ; или пробел)',
                required: true,
                numeric: false,
                validator: _validateLengths,
              ),
              Row(
                children: [
                  Expanded(
                    child: _dialogField(
                      _diameter,
                      'Диаметр, мм',
                      key: const ValueKey('retail-receipt-diameter'),
                      numeric: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _dialogField(
                      _wall,
                      'Стенка, мм',
                      key: const ValueKey('retail-receipt-wall'),
                      numeric: true,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _supplierAutocomplete()),
                  const SizedBox(width: 10),
                  Expanded(child: _dialogField(_document, 'Номер документа')),
                ],
              ),
              _dialogField(_note, 'Примечание'),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (date != null) setState(() => _date = date);
                  },
                  icon: const Icon(Icons.calendar_today),
                  label: Text('Дата: ${_dateOnly(_date)}'),
                ),
              ),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Каждая указанная длина попадёт в реестр отдельной позицией. '
                  'Короче 6 м автоматически отмечается как «Кусок».',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(onPressed: _save, child: const Text('Принять')),
    ],
  );

  Widget _supplierAutocomplete() => Autocomplete<StockSupplierOption>(
    displayStringForOption: (supplier) => supplier.name,
    optionsBuilder: (value) {
      final query = value.text.trim().toLowerCase();
      if (query.isEmpty) return widget.suppliers;
      return widget.suppliers.where(
        (supplier) => supplier.name.toLowerCase().contains(query),
      );
    },
    onSelected: (supplier) => _supplier.text = supplier.name,
    fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
      if (controller.text.isEmpty && _supplier.text.isNotEmpty) {
        controller.text = _supplier.text;
      }
      return TextFormField(
        key: const ValueKey('retail-receipt-supplier'),
        controller: controller,
        focusNode: focusNode,
        onChanged: (value) => _supplier.text = value,
        decoration: const InputDecoration(
          labelText: 'Поставщик',
          border: OutlineInputBorder(),
          isDense: true,
        ),
      );
    },
    optionsViewBuilder: (context, onSelected, options) => _AutocompleteOptions(
      options: options,
      label: (supplier) => supplier.name,
      onSelected: onSelected,
    ),
  );
}

class _RetailShipmentDialog extends StatefulWidget {
  const _RetailShipmentDialog({
    required this.unit,
    required this.canManagePrices,
    required this.buyers,
    required this.suppliers,
  });

  final RetailUnit unit;
  final bool canManagePrices;
  final List<BuyerRecord> buyers;
  final List<StockSupplierOption> suppliers;

  @override
  State<_RetailShipmentDialog> createState() => _RetailShipmentDialogState();
}

class _RetailShipmentDialogState extends State<_RetailShipmentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _customer = TextEditingController();
  final _customerType = TextEditingController();
  final _ttn = TextEditingController();
  final _erip = TextEditingController();
  final _contract = TextEditingController();
  final _power = TextEditingController();
  final _carrier = TextEditingController();
  final _transport = TextEditingController();
  final _driver = TextEditingController();
  final _vehicle = TextEditingController();
  final _length = TextEditingController();
  final _price = TextEditingController();
  final _delivery = TextEditingController(text: '0');
  final _cuts = TextEditingController(text: '0');
  final _cutCost = TextEditingController(text: '0');
  final _oxygen = TextEditingController(text: '0');
  final _oxygenPrice = TextEditingController(text: '0');
  final _propane = TextEditingController(text: '0');
  final _propanePrice = TextEditingController(text: '0');
  final _note = TextEditingController();
  bool _fullLength = true;
  String _remnantStatus = 'REMNANT';
  String _priceBasis = 'TON';
  DateTime _date = DateTime.now();

  Widget _buyerAutocomplete() => Autocomplete<BuyerRecord>(
    displayStringForOption: (buyer) => buyer.name,
    optionsBuilder: (value) {
      final query = value.text.trim().toLowerCase();
      if (query.isEmpty) return widget.buyers;
      return widget.buyers.where(
        (buyer) =>
            buyer.name.toLowerCase().contains(query) ||
            buyer.taxId.toLowerCase().contains(query),
      );
    },
    onSelected: (buyer) => _customer.text = buyer.name,
    fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
      if (controller.text.isEmpty && _customer.text.isNotEmpty) {
        controller.text = _customer.text;
      }
      return TextFormField(
        key: const ValueKey('retail-shipment-buyer'),
        controller: controller,
        focusNode: focusNode,
        onChanged: (value) => _customer.text = value,
        decoration: const InputDecoration(
          labelText: 'Покупатель из справочника',
          border: OutlineInputBorder(),
          isDense: true,
        ),
      );
    },
    optionsViewBuilder: (context, onSelected, options) => _AutocompleteOptions(
      options: options,
      label: (buyer) => buyer.taxId.isEmpty
          ? buyer.name
          : '${buyer.name} · УНП ${buyer.taxId}',
      onSelected: onSelected,
    ),
  );

  Widget _carrierAutocomplete() => Autocomplete<StockSupplierOption>(
    displayStringForOption: (supplier) => supplier.name,
    optionsBuilder: (value) {
      final query = value.text.trim().toLowerCase();
      if (query.isEmpty) return widget.suppliers;
      return widget.suppliers.where(
        (supplier) => supplier.name.toLowerCase().contains(query),
      );
    },
    onSelected: (supplier) => _carrier.text = supplier.name,
    fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
      if (controller.text.isEmpty && _carrier.text.isNotEmpty) {
        controller.text = _carrier.text;
      }
      return TextFormField(
        key: const ValueKey('retail-shipment-carrier'),
        controller: controller,
        focusNode: focusNode,
        onChanged: (value) => _carrier.text = value,
        decoration: const InputDecoration(
          labelText: 'Перевозчик из справочника',
          border: OutlineInputBorder(),
          isDense: true,
        ),
      );
    },
    optionsViewBuilder: (context, onSelected, options) => _AutocompleteOptions(
      options: options,
      label: (supplier) => supplier.name,
      onSelected: onSelected,
    ),
  );

  @override
  void initState() {
    super.initState();
    _length.text = widget.unit.remainingLengthM.toStringAsFixed(3);
  }

  @override
  void dispose() {
    for (final controller in [
      _customer,
      _customerType,
      _ttn,
      _erip,
      _contract,
      _power,
      _carrier,
      _transport,
      _driver,
      _vehicle,
      _length,
      _price,
      _delivery,
      _cuts,
      _cutCost,
      _oxygen,
      _oxygenPrice,
      _propane,
      _propanePrice,
      _note,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  double get _shipLength =>
      _fullLength ? widget.unit.remainingLengthM : _parseNumber(_length.text);

  double get _remaining =>
      (widget.unit.remainingLengthM - _shipLength).clamp(0, double.infinity);

  double get _kgPerMeter {
    final diameter = widget.unit.diameterMm;
    final wall = widget.unit.wallMm;
    if (diameter == null || wall == null || diameter <= wall) return 0;
    return 0.0246615 * wall * (diameter - wall);
  }

  double get _pipeCost {
    final price = _parseNumber(_price.text);
    return _priceBasis == 'METER'
        ? _shipLength * price
        : (_kgPerMeter * _shipLength / 1000) * price;
  }

  double get _totalBase =>
      _pipeCost +
      _parseNumber(_delivery.text) +
      _parseNumber(_cutCost.text) +
      _parseNumber(_oxygen.text) * _parseNumber(_oxygenPrice.text) +
      _parseNumber(_propane.text) * _parseNumber(_propanePrice.text);

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final data = <String, Object?>{
      'shipmentDate': _dateOnly(_date),
      'shippedLengthM': _shipLength,
      'priceBasis': _priceBasis,
      'customerName': _customer.text.trim(),
      'customerType': _customerType.text.trim(),
      'ttnNumber': _ttn.text.trim(),
      'eripNumber': _erip.text.trim(),
      'contractNumber': _contract.text.trim(),
      'powerOfAttorney': _power.text.trim(),
      'carrierName': _carrier.text.trim(),
      'transportType': _transport.text.trim(),
      'driverName': _driver.text.trim(),
      'vehicleNumber': _vehicle.text.trim(),
      'pricePerUnit': _parseNumber(_price.text),
      'pipeCost': _pipeCost,
      'deliveryCost': _parseNumber(_delivery.text),
      'cutCount': _parseNumber(_cuts.text).round(),
      'cutCost': _parseNumber(_cutCost.text),
      'oxygenQuantity': _parseNumber(_oxygen.text),
      'oxygenUnitPrice': _parseNumber(_oxygenPrice.text),
      'oxygenCost':
          _parseNumber(_oxygen.text) * _parseNumber(_oxygenPrice.text),
      'propaneQuantity': _parseNumber(_propane.text),
      'propaneUnitPrice': _parseNumber(_propanePrice.text),
      'propaneCost':
          _parseNumber(_propane.text) * _parseNumber(_propanePrice.text),
      'baseCalculation': _totalBase,
      'note': _note.text.trim(),
      if (_remaining > 0) 'remnantStatus': _remnantStatus,
    };
    Navigator.pop(context, data);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: _RetailDialogTitle(
      title: 'Отгрузить / Рез · №${widget.unit.registryNumber}',
      icon: Icons.local_shipping_outlined,
      accent: _retailBlue,
      background: _retailBlueBg,
    ),
    content: SizedBox(
      width: 850,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _retailBlueBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _retailBlue.withAlpha(45)),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Colors.white,
                      foregroundColor: _retailBlue,
                      child: Icon(Icons.straighten),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${widget.unit.categoryName} · ${widget.unit.itemName} · '
                        '${_dimensionsText(widget.unit)}\n'
                        'Остаток: ${_formatNumber(widget.unit.remainingLengthM)} м',
                        style: const TextStyle(
                          color: AppColors.slate900,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Вся длина'),
                    selected: _fullLength,
                    onSelected: (_) => setState(() {
                      _fullLength = true;
                      _length.text = widget.unit.remainingLengthM
                          .toStringAsFixed(3);
                    }),
                  ),
                  ChoiceChip(
                    label: const Text('Резать / частично'),
                    selected: !_fullLength,
                    onSelected: (_) => setState(() => _fullLength = false),
                  ),
                ],
              ),
              if (!_fullLength)
                _dialogField(
                  _length,
                  'Отгружаемая длина, м',
                  required: true,
                  numeric: true,
                  validator: (value) {
                    final length = _parseNumber(value ?? '');
                    if (length <= 0 || length > widget.unit.remainingLengthM) {
                      return 'Укажите длину в пределах остатка';
                    }
                    return null;
                  },
                ),
              if (_remaining > 0)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Останется: ${_formatNumber(_remaining)} м',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    DropdownButton<String>(
                      value: _remnantStatus,
                      items: const [
                        DropdownMenuItem(
                          value: 'REMNANT',
                          child: Text('Деловой остаток'),
                        ),
                        DropdownMenuItem(value: 'PIECE', child: Text('Кусок')),
                        DropdownMenuItem(value: 'SCRAP', child: Text('Брак')),
                      ],
                      onChanged: (value) => setState(
                        () => _remnantStatus = value ?? _remnantStatus,
                      ),
                    ),
                  ],
                ),
              const Divider(),
              Row(
                children: [
                  Expanded(child: _buyerAutocomplete()),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _dialogField(_customerType, 'Тип / категория'),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _dialogField(_ttn, 'ТТН №')),
                  const SizedBox(width: 10),
                  Expanded(child: _dialogField(_erip, 'ЕРИП / платёж №')),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _dialogField(_contract, 'Договор №')),
                  const SizedBox(width: 10),
                  Expanded(child: _dialogField(_power, 'Доверенность')),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _carrierAutocomplete()),
                  const SizedBox(width: 10),
                  Expanded(child: _dialogField(_transport, 'Вид транспорта')),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _dialogField(_driver, 'Водитель')),
                  const SizedBox(width: 10),
                  Expanded(child: _dialogField(_vehicle, 'Автомобиль')),
                ],
              ),
              if (widget.canManagePrices)
                Row(
                  children: [
                    DropdownButton<String>(
                      value: _priceBasis,
                      items: const [
                        DropdownMenuItem(
                          value: 'TON',
                          child: Text('Цена за тонну'),
                        ),
                        DropdownMenuItem(
                          value: 'METER',
                          child: Text('Цена за метр'),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _priceBasis = value ?? _priceBasis),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _dialogField(_price, 'Цена', numeric: true),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _dialogField(
                        _delivery,
                        'Доставка, BYN',
                        numeric: true,
                      ),
                    ),
                  ],
                ),
              Row(
                children: [
                  Expanded(
                    child: _dialogField(
                      _cuts,
                      'Количество резов',
                      numeric: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (widget.canManagePrices)
                    Expanded(
                      child: _dialogField(
                        _cutCost,
                        'Стоимость резки, BYN',
                        numeric: true,
                      ),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _dialogField(
                      _oxygen,
                      'Кислород, ед.',
                      numeric: true,
                    ),
                  ),
                  if (widget.canManagePrices) const SizedBox(width: 10),
                  if (widget.canManagePrices)
                    Expanded(
                      child: _dialogField(
                        _oxygenPrice,
                        'Цена кислорода',
                        numeric: true,
                      ),
                    ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: _dialogField(_propane, 'Пропан, ед.', numeric: true),
                  ),
                  if (widget.canManagePrices) const SizedBox(width: 10),
                  if (widget.canManagePrices)
                    Expanded(
                      child: _dialogField(
                        _propanePrice,
                        'Цена пропана',
                        numeric: true,
                      ),
                    ),
                  const Spacer(),
                ],
              ),
              _dialogField(_note, 'Примечание'),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text('Масса: ${_formatNumber(_kgPerMeter * _shipLength)} кг'),
                  if (widget.canManagePrices)
                    Text('Стоимость товара: ${_formatMoney(_pipeCost)} BYN'),
                  if (widget.canManagePrices)
                    Text('База расчёта: ${_formatMoney(_totalBase)} BYN'),
                ],
              ),
              TextButton.icon(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (date != null) setState(() => _date = date);
                },
                icon: const Icon(Icons.calendar_today),
                label: Text('Дата: ${_dateOnly(_date)}'),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton.icon(
        onPressed: _save,
        icon: const Icon(Icons.check),
        label: const Text('Подтвердить отгрузку'),
      ),
    ],
  );
}

class _RetailConsumableDialog extends StatefulWidget {
  const _RetailConsumableDialog({required this.item});

  final RetailConsumable item;

  @override
  State<_RetailConsumableDialog> createState() =>
      _RetailConsumableDialogState();
}

class _RetailConsumableDialogState extends State<_RetailConsumableDialog> {
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  String _type = 'RECEIPT';
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${widget.item.name}: движение'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Операция'),
            items: const [
              DropdownMenuItem(value: 'RECEIPT', child: Text('Приход')),
              DropdownMenuItem(value: 'ISSUE', child: Text('Списание')),
            ],
            onChanged: (value) => setState(() => _type = value ?? _type),
          ),
          _dialogField(
            _quantity,
            'Количество (${widget.item.unit})',
            numeric: true,
          ),
          _dialogField(_note, 'Основание / примечание'),
          TextButton(
            onPressed: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (date != null) setState(() => _date = date);
            },
            child: Text('Дата: ${_dateOnly(_date)}'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: () {
          final quantity = _parseNumber(_quantity.text);
          if (quantity <= 0) return;
          Navigator.pop(context, <String, Object?>{
            'movementType': _type,
            'quantity': quantity,
            'movedAt': _dateOnly(_date),
            'note': _note.text.trim(),
          });
        },
        child: const Text('Сохранить'),
      ),
    ],
  );
}

class _RetailPayrollBaseDialog extends StatefulWidget {
  const _RetailPayrollBaseDialog({required this.payroll});

  final RetailPayroll payroll;

  @override
  State<_RetailPayrollBaseDialog> createState() =>
      _RetailPayrollBaseDialogState();
}

class _RetailPayrollBaseDialogState extends State<_RetailPayrollBaseDialog> {
  late final _shipment = TextEditingController(
    text: widget.payroll.shipmentBaseOverride?.toString() ?? '',
  );
  late final _cutting = TextEditingController(
    text: widget.payroll.cuttingBaseOverride?.toString() ?? '',
  );

  @override
  void dispose() {
    _shipment.dispose();
    _cutting.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('База расчёта · ${widget.payroll.month}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Оставьте поле пустым, чтобы брать сумму из фактического журнала '
          '(отгрузки ${_formatMoney(widget.payroll.shipmentBase)} BYN, '
          'резка ${_formatMoney(widget.payroll.cuttingBase)} BYN).',
        ),
        _dialogField(_shipment, 'База отгрузок, BYN', numeric: true),
        _dialogField(_cutting, 'База резки, BYN', numeric: true),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, <String, Object?>{
          'shipmentBase': _shipment.text.trim().isEmpty
              ? null
              : _parseNumber(_shipment.text),
          'cuttingBase': _cutting.text.trim().isEmpty
              ? null
              : _parseNumber(_cutting.text),
        }),
        child: const Text('Сохранить'),
      ),
    ],
  );
}

class _RetailPayrollEmployeeDialog extends StatefulWidget {
  const _RetailPayrollEmployeeDialog({required this.employee});

  final RetailPayrollEmployee employee;

  @override
  State<_RetailPayrollEmployeeDialog> createState() =>
      _RetailPayrollEmployeeDialogState();
}

class _RetailPayrollEmployeeDialogState
    extends State<_RetailPayrollEmployeeDialog> {
  late final _base = TextEditingController(text: '${widget.employee.base}');
  late final _cuttingRate = TextEditingController(
    text: '${widget.employee.cuttingRate}',
  );
  late final _shipmentRate = TextEditingController(
    text: '${widget.employee.shipmentRate}',
  );
  late final _bonus = TextEditingController(text: '${widget.employee.bonus}');
  late final _extra = TextEditingController(text: '${widget.employee.extra}');
  late final _deduction = TextEditingController(
    text: '${widget.employee.deduction}',
  );
  late final _advance = TextEditingController(
    text: '${widget.employee.advance}',
  );
  late final _note = TextEditingController(text: widget.employee.note);
  late bool _paid = widget.employee.paid;

  @override
  void dispose() {
    for (final controller in [
      _base,
      _cuttingRate,
      _shipmentRate,
      _bonus,
      _extra,
      _deduction,
      _advance,
      _note,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Начисление · ${widget.employee.fullName}'),
    content: SizedBox(
      width: 540,
      child: SingleChildScrollView(
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _dialogField(
                    _base,
                    'Оклад / база, BYN',
                    numeric: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _dialogField(_cuttingRate, 'Резка, %', numeric: true),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _dialogField(
                    _shipmentRate,
                    'Отгрузки, %',
                    numeric: true,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _dialogField(_bonus, 'Премия, BYN', numeric: true),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _dialogField(_extra, 'Доплата, BYN', numeric: true),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _dialogField(
                    _deduction,
                    'Удержание, BYN',
                    numeric: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _dialogField(_advance, 'Аванс, BYN', numeric: true),
                ),
              ],
            ),
            _dialogField(_note, 'Примечание'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Выплачено'),
              value: _paid,
              onChanged: (value) => setState(() => _paid = value),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, <String, Object?>{
          'base': _parseNumber(_base.text),
          'cuttingRate': _parseNumber(_cuttingRate.text),
          'shipmentRate': _parseNumber(_shipmentRate.text),
          'bonus': _parseNumber(_bonus.text),
          'extra': _parseNumber(_extra.text),
          'deduction': _parseNumber(_deduction.text),
          'advance': _parseNumber(_advance.text),
          'paid': _paid,
          'note': _note.text.trim(),
        }),
        child: const Text('Сохранить'),
      ),
    ],
  );
}

Widget _dialogField(
  TextEditingController controller,
  String label, {
  Key? key,
  bool required = false,
  bool numeric = false,
  String? Function(String?)? validator,
}) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: TextFormField(
    key: key,
    controller: controller,
    keyboardType: numeric
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
    ),
    validator:
        validator ??
        (required
            ? (value) => value == null || value.trim().isEmpty
                  ? 'Обязательное поле'
                  : null
            : null),
  ),
);

class _AutocompleteOptions<T> extends StatelessWidget {
  const _AutocompleteOptions({
    required this.options,
    required this.label,
    required this.onSelected,
  });

  final Iterable<T> options;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final values = options.toList();
    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        elevation: 4,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 240),
          child: ListView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: values.length,
            itemBuilder: (context, index) => ListTile(
              dense: true,
              title: Text(label(values[index])),
              onTap: () => onSelected(values[index]),
            ),
          ),
        ),
      ),
    );
  }
}

String _catalogDimension(Map<String, String> attributes, List<String> keys) {
  for (final entry in attributes.entries) {
    final key = entry.key.toLowerCase();
    if (!keys.any(key.contains)) continue;
    final match = RegExp(r'\d+(?:[.,]\d+)?').firstMatch(entry.value);
    if (match != null) return match.group(0)!.replaceAll(',', '.');
  }
  return '';
}

String? _validateLengths(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Укажите хотя бы одну длину';
  }
  final parts = value.split(RegExp(r'[;\s]+')).where((part) => part.isNotEmpty);
  if (parts.isEmpty || parts.length > 250) return 'Допустимо от 1 до 250 длин';
  for (final part in parts) {
    final length = double.tryParse(part.replaceAll(',', '.'));
    if (length == null || length <= 0 || length > 100000) {
      return 'Проверьте значения длины';
    }
  }
  return null;
}

double _parseNumber(String value) =>
    double.tryParse(value.trim().replaceAll(',', '.')) ?? 0;

String _monthKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';

String _dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String _date(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  return _dateOnly(date);
}

String _formatNumber(double value) =>
    value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

String _formatMoney(double value) => value.toStringAsFixed(2);

String _optionalNumber(double? value) =>
    value == null ? '—' : _formatNumber(value);

String _dimensionsText(RetailUnit unit) => [
  if (unit.diameterMm != null) 'Ø${_formatNumber(unit.diameterMm!)}',
  if (unit.wallMm != null) 'стенка ${_formatNumber(unit.wallMm!)}',
].join(' · ');
