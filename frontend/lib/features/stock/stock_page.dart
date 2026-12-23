import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/buyers/buyer_model.dart';
import 'package:smartstroy_frontend/features/buyers/buyers_service.dart';
import 'package:smartstroy_frontend/features/stock/stock_models.dart';
import 'package:smartstroy_frontend/features/stock/stock_service.dart';

class StockPage extends StatefulWidget {
  const StockPage({
    required this.authService,
    required this.canWrite,
    this.canReadBuyers = false,
    this.canWriteBuyers = false,
    this.showShipmentsOnly = false,
    super.key,
  });

  final AuthService authService;
  final bool canWrite;
  final bool canReadBuyers;
  final bool canWriteBuyers;
  final bool showShipmentsOnly;

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  static const _newBuyerOption = '__new_buyer__';
  static const _units = {
    'шт.': 'штука',
    'компл.': 'комплект',
    'м': 'метр',
    'м.п.': 'погонный метр',
    'м²': 'квадратный метр',
    'м³': 'кубический метр',
    'кг': 'килограмм',
    'т': 'тонна',
    'л': 'литр',
    'упак.': 'упаковка',
    'мешок': 'мешок',
    'лист': 'лист',
    'рул.': 'рулон',
    'пара': 'пара',
  };
  static const _counterpartyTypes = {
    'LEGAL_ENTITY': 'Юридическое лицо',
    'SOLE_PROPRIETOR': 'ИП',
    'INDIVIDUAL': 'Физическое лицо',
  };
  static const _shipmentDocumentTypes = {
    'INVOICE': 'Счёт',
    'WAYBILL': 'Товарная накладная',
    'CMR': 'CMR',
    'ACT': 'Акт',
    'OTHER': 'Другой документ',
  };

  late final _service = StockService(widget.authService);
  late final _buyersService = BuyersService(widget.authService);
  final _itemsHorizontalScrollController = ScrollController();
  List<StockCategoryRecord> _categories = [];
  List<StockItemRecord> _items = [];
  List<StockWarehouseRecord> _warehouses = [];
  List<StockShipmentRecord> _shipments = [];
  StockCategoryRecord? _selectedCategory;
  bool _showWarehouses = false;
  bool _isLoading = true;
  Object? _loadError;

  bool get _canCreateShipment =>
      widget.canWrite && (widget.canReadBuyers || widget.canWriteBuyers);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _itemsHorizontalScrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      if (_showWarehouses) {
        _warehouses = await _service.listWarehouses();
      } else if (widget.showShipmentsOnly) {
        _shipments = await _service.listShipments();
      } else if (_selectedCategory case final category?) {
        _items = await _service.listItems(category.id);
        _categories = await _service.listCategories();
        _selectedCategory = _categories
            .where((item) => item.id == category.id)
            .firstOrNull;
      } else {
        _categories = await _service.listCategories();
      }
    } catch (error) {
      _loadError = error;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _run(Future<void> Function() action, String message) async {
    try {
      await action();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выполнить операцию: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (!widget.showShipmentsOnly) _header(),
      Expanded(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? _errorView()
            : widget.showShipmentsOnly
            ? _shipmentDirectory()
            : _showWarehouses
            ? _warehouseDirectory()
            : _selectedCategory == null
            ? _categoryDirectory()
            : _itemDirectory(),
      ),
    ],
  );

  Widget _header() => Material(
    color: const Color(0xFF0F172A),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          if (_showWarehouses || _selectedCategory != null)
            IconButton(
              tooltip: 'Назад',
              color: Colors.white,
              onPressed: () {
                setState(() {
                  _showWarehouses = false;
                  _selectedCategory = null;
                });
                _load();
              },
              icon: const Icon(Icons.arrow_back),
            )
          else
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.amber500,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.warehouse_outlined,
                color: Color(0xFF0F172A),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _showWarehouses
                      ? 'Склады'
                      : _selectedCategory?.name ?? 'Складской учет',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _showWarehouses
                      ? 'Адреса и ответственные кладовщики'
                      : _selectedCategory == null
                      ? 'Категории материалов и товаров'
                      : 'Товары и остатки категории',
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Обновить',
            color: AppColors.amber500,
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
          if (!_showWarehouses && _selectedCategory == null)
            IconButton(
              tooltip: 'Склады',
              color: Colors.white,
              onPressed: () {
                setState(() => _showWarehouses = true);
                _load();
              },
              icon: const Icon(Icons.warehouse_outlined),
            ),
          if (widget.canWrite && _showWarehouses)
            IconButton(
              tooltip: 'Добавить склад',
              color: AppColors.amber500,
              onPressed: () => _editWarehouse(),
              icon: const Icon(Icons.add),
            ),
          if (widget.canWrite && !_showWarehouses && _selectedCategory == null)
            IconButton(
              tooltip: 'Добавить категорию',
              color: AppColors.amber500,
              onPressed: () => _editCategory(),
              icon: const Icon(Icons.add),
            ),
          if (widget.canWrite && _selectedCategory != null) ...[
            IconButton(
              tooltip: 'Редактировать категорию',
              color: Colors.white,
              onPressed: () => _editCategory(_selectedCategory),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Оформить приемку',
              color: AppColors.amber500,
              onPressed: _createReceipt,
              icon: const Icon(Icons.add_shopping_cart),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _errorView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 40),
          const SizedBox(height: 12),
          Text('Не удалось загрузить складской учет: $_loadError'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Повторить'),
          ),
        ],
      ),
    ),
  );

  Widget _categoryDirectory() {
    if (_categories.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.category_outlined, size: 44),
            const SizedBox(height: 10),
            const Text('Категорий пока нет'),
            if (_canCreateShipment) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _editCategory(),
                icon: const Icon(Icons.add),
                label: const Text('Создать категорию'),
              ),
            ],
          ],
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 300,
        mainAxisExtent: 200,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: _categories.length,
      itemBuilder: (context, index) {
        final category = _categories[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              setState(() {
                _selectedCategory = category;
                _isLoading = true;
              });
              await _load();
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7E6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _categoryIcon(category.name),
                          color: AppColors.slate900,
                        ),
                      ),
                      const Spacer(),
                      if (_canCreateShipment)
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          onSelected: (action) {
                            if (action == 'edit') _editCategory(category);
                            if (action == 'delete') _deleteCategory(category);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Изменить'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Удалить'),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    category.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Text(
                        category.description.isEmpty
                            ? 'Товаров: ${category.itemCount}'
                            : category.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        '${category.itemCount} позиций',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: AppColors.slate600),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.arrow_forward,
                        size: 18,
                        color: AppColors.slate600,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  IconData _categoryIcon(String name) => switch (name.trim().toLowerCase()) {
    'металлопрокат' => Icons.view_in_ar_outlined,
    'вус, ппу и пи' => Icons.shield_outlined,
    'арматура' => Icons.construction,
    'рельсы' => Icons.train,
    'балка' => Icons.account_tree_outlined,
    'детали трубопроводов' => Icons.device_hub_outlined,
    'спецтрубы' => Icons.precision_manufacturing_outlined,
    'трубы малого диаметра' => Icons.water_drop_outlined,
    'промышленное и б/у сырьё' => Icons.recycling,
    'шпунт' => Icons.foundation,
    'скользящие опоры' => Icons.support,
    'труба электросварная' => Icons.horizontal_rule,
    'труба б/у' => Icons.recycling,
    _ => Icons.inventory_2_outlined,
  };

  Widget _itemDirectory() => LayoutBuilder(
    builder: (context, constraints) {
      final useCards = constraints.maxWidth < 720;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Позиций: ${_items.length}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (widget.canWrite)
                FilledButton.icon(
                  onPressed: () => _editStockItem(),
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Добавить позицию'),
                ),
              if (widget.canWrite)
                FilledButton.icon(
                  onPressed: _createReceipt,
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('Приемка'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_items.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: Text('В категории пока нет товаров')),
              ),
            )
          else if (useCards)
            for (final item in _items) _stockItemCard(item)
          else
            _stockItemTable(),
        ],
      );
    },
  );

  Widget _stockItemCard(StockItemRecord item) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.name,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (widget.canWrite) _stockItemActions(item),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _formatAttributes(item).isEmpty
                ? 'Параметры не заданы'
                : _formatAttributes(item),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const Divider(height: 24),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              _stockItemField('Ед. изм.', item.unit),
              _stockItemField('Остаток', item.quantity),
              _stockItemField(
                'Последний поставщик',
                item.latestSupplier.isEmpty ? '—' : item.latestSupplier,
              ),
              _stockItemField(
                'Остатки по складам',
                item.warehouseQuantities.isEmpty
                    ? '—'
                    : item.warehouseQuantities,
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _stockItemField(String label, String value) => SizedBox(
    width: 140,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: AppColors.slate600),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );

  Widget _stockItemTable() => Card(
    clipBehavior: Clip.antiAlias,
    child: Scrollbar(
      controller: _itemsHorizontalScrollController,
      thumbVisibility: true,
      trackVisibility: true,
      interactive: true,
      child: SingleChildScrollView(
        controller: _itemsHorizontalScrollController,
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: const WidgetStatePropertyAll(Color(0xFF1E293B)),
          headingTextStyle: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
          columns: [
            DataColumn(label: Text('Наименование товара')),
            DataColumn(label: Text('Параметры')),
            DataColumn(label: Text('Ед. изм.')),
            DataColumn(label: Text('Остаток')),
            DataColumn(label: Text('Последний поставщик')),
            DataColumn(label: Text('Остатки по складам')),
            if (widget.canWrite) DataColumn(label: Text('Действия')),
          ],
          rows: [
            for (final item in _items)
              DataRow(
                cells: [
                  DataCell(Text(item.name)),
                  DataCell(Text(_formatAttributes(item))),
                  DataCell(Text(item.unit)),
                  DataCell(Text(item.quantity)),
                  DataCell(Text(item.latestSupplier)),
                  DataCell(Text(item.warehouseQuantities)),
                  if (widget.canWrite) DataCell(_stockItemActions(item)),
                ],
              ),
          ],
        ),
      ),
    ),
  );

  Widget _stockItemActions(StockItemRecord item) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Изменить позицию',
        onPressed: () => _editStockItem(item),
        icon: const Icon(Icons.edit_outlined),
      ),
      IconButton(
        tooltip: _canDeleteStockItem(item)
            ? 'Удалить позицию'
            : 'Нельзя удалить позицию с остатком или историей операций',
        onPressed: _canDeleteStockItem(item)
            ? () => _deleteStockItem(item)
            : null,
        icon: const Icon(Icons.delete_outline),
      ),
    ],
  );

  bool _canDeleteStockItem(StockItemRecord item) =>
      item.receiptCount == 0 &&
      item.shipmentCount == 0 &&
      (double.tryParse(item.quantity) ?? 0) <= 0;

  Widget _responsiveFormFields(List<Widget> fields, {int desktopColumns = 2}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 600 ? desktopColumns : 1;
          final spacing = 12.0;
          final fieldWidth = columns == 1
              ? constraints.maxWidth
              : (constraints.maxWidth - spacing * (columns - 1)) / columns;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: spacing,
              runSpacing: 10,
              children: [
                for (final field in fields)
                  SizedBox(width: fieldWidth, child: field),
              ],
            ),
          );
        },
      );

  Widget _formSectionHeader(
    String title,
    IconData icon, {
    Color accent = AppColors.amber500,
  }) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 14, bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.slate100,
      borderRadius: BorderRadius.circular(8),
      border: Border(left: BorderSide(color: accent, width: 4)),
    ),
    child: Row(
      children: [
        Icon(icon, size: 20, color: accent),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );

  Widget _dialogTitle(String title, IconData icon) => Row(
    children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.amber500,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.slate900),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            color: AppColors.slate900,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );

  Widget _stockFormDialog(Widget dialog) {
    final theme = Theme.of(context);
    const labelStyle = TextStyle(
      color: Color(0xFF78350F),
      backgroundColor: Color(0xFFFFF1CC),
      fontWeight: FontWeight.w600,
    );
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          labelStyle: labelStyle,
          floatingLabelStyle: labelStyle,
        ),
      ),
      child: dialog,
    );
  }

  Widget _shipmentDirectory() {
    if (_shipments.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.local_shipping_outlined, size: 44),
            const SizedBox(height: 10),
            const Text('Отгрузок пока нет'),
            if (widget.canWrite) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _createShipment,
                icon: const Icon(Icons.add),
                label: const Text('Создать отгрузку'),
              ),
            ],
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.canWrite)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _createShipment,
              icon: const Icon(Icons.add),
              label: const Text('Создать отгрузку'),
            ),
          ),
        const SizedBox(height: 12),
        for (final shipment in _shipments)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.local_shipping_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${shipment.shipmentDate} · ${shipment.counterpartyName}',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '${_money(shipment.totalAmount)} ${shipment.currency}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_counterpartyTypes[shipment.counterpartyType] ?? shipment.counterpartyType}'
                    '${shipment.counterpartyUnp.isEmpty ? '' : ' · УНП ${shipment.counterpartyUnp}'}',
                  ),
                  if (shipment.counterpartyAddress.isNotEmpty)
                    Text('Адрес: ${shipment.counterpartyAddress}'),
                  if (shipment.counterpartyPhone.isNotEmpty)
                    Text('Телефон: ${shipment.counterpartyPhone}'),
                  Text(
                    'Склад № ${shipment.warehouseNumber} · '
                    'Кладовщик: ${shipment.storekeeperName}',
                  ),
                  if (shipment.vehicleNumber.isNotEmpty ||
                      shipment.driverName.isNotEmpty)
                    Text(
                      'Авто: ${shipment.vehicleNumber.isEmpty ? '—' : shipment.vehicleNumber} · '
                      'Водитель: ${shipment.driverName.isEmpty ? '—' : shipment.driverName}',
                    ),
                  const Divider(),
                  for (final line in shipment.lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${line.itemName}: ${line.quantity} ${line.unit} × '
                        '${_money(line.unitPrice)} = ${_money(line.lineTotal)} ${shipment.currency}',
                      ),
                    ),
                  if (shipment.documents.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Документы: ${shipment.documents.map((document) => '${_shipmentDocumentTypes[document.type] ?? document.type} № ${document.number}').join(', ')}',
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _createShipment() async {
    List<StockWarehouseRecord> warehouses;
    List<StockShipmentItemOption> items;
    var buyers = <BuyerRecord>[];
    try {
      warehouses = await _service.listWarehouses();
      items = await _service.listShipmentItems();
      if (widget.canReadBuyers) {
        buyers = await _buyersService.list();
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось загрузить данные отгрузки: $error')),
      );
      return;
    }
    if (!mounted) return;
    if (!widget.canReadBuyers && !widget.canWriteBuyers) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Для выбора или добавления покупателя нужны права на справочник покупателей.',
          ),
        ),
      );
      return;
    }
    if (buyers.isEmpty && !widget.canWriteBuyers) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Покупателей нет в справочнике. Попросите доступ на добавление покупателей.',
          ),
        ),
      );
      return;
    }
    if (warehouses.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Сначала добавьте склад.')));
      return;
    }
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('На складах нет позиций для отгрузки.')),
      );
      return;
    }

    final warehouseWithStock = warehouses
        .where(
          (warehouse) =>
              items.any((item) => item.availableAt(warehouse.id) > 0),
        )
        .firstOrNull;
    if (warehouseWithStock == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('На действующих складах нет доступных остатков.'),
        ),
      );
      return;
    }

    var warehouseId = warehouseWithStock.id;
    var counterpartyType = 'LEGAL_ENTITY';
    var buyerCountry = 'RB';
    var shipmentDate = DateTime.now();
    final formKey = GlobalKey<FormState>();
    BuyerRecord? selectedBuyer = buyers.firstOrNull;
    var creatingNewBuyer = selectedBuyer == null;
    var selectedBuyerOption = selectedBuyer?.id ?? _newBuyerOption;
    final counterpartyName = TextEditingController(
      text: selectedBuyer?.name ?? '',
    );
    final counterpartyUnp = TextEditingController(
      text: selectedBuyer?.taxId ?? '',
    );
    final counterpartyAddress = TextEditingController(
      text: selectedBuyer?.address ?? '',
    );
    final counterpartyPhone = TextEditingController(
      text: selectedBuyer?.phone ?? '',
    );
    final buyerEmail = TextEditingController(text: selectedBuyer?.email ?? '');
    final contactPerson = TextEditingController(
      text: selectedBuyer?.contactPerson ?? '',
    );
    final vehicleNumber = TextEditingController();
    final driverName = TextEditingController();
    final lines = <_ShipmentLineInput>[
      _ShipmentLineInput(
        itemId: items
            .where((item) => item.availableAt(warehouseId) > 0)
            .firstOrNull
            ?.id,
      ),
    ];
    final documents = <_ShipmentDocumentInput>[_ShipmentDocumentInput()];
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final availableItems = items
              .where((item) => item.availableAt(warehouseId) > 0)
              .toList();
          return _stockFormDialog(
            AlertDialog(
              constraints: const BoxConstraints(maxWidth: 1120),
              title: _dialogTitle(
                'Новая отгрузка',
                Icons.local_shipping_outlined,
              ),
              content: SizedBox(
                width: 1120,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _formSectionHeader(
                          'Получатель',
                          Icons.person_outline,
                          accent: Colors.blue.shade700,
                        ),
                        _responsiveFormFields([
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: shipmentDate,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) {
                                setDialogState(() => shipmentDate = picked);
                              }
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Дата отгрузки',
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(_dateOnly(shipmentDate)),
                              ),
                            ),
                          ),
                          DropdownButtonFormField<String>(
                            key: ValueKey(selectedBuyerOption),
                            initialValue: selectedBuyerOption,
                            decoration: const InputDecoration(
                              labelText: 'Покупатель из справочника',
                            ),
                            validator: (value) => value == null
                                ? 'Выберите покупателя или добавьте нового.'
                                : null,
                            items: [
                              for (final buyer in buyers)
                                DropdownMenuItem(
                                  value: buyer.id,
                                  child: Text(
                                    buyer.taxId.isNotEmpty
                                        ? '${buyer.name} · УНП ${buyer.taxId}'
                                        : buyer.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              if (widget.canWriteBuyers)
                                const DropdownMenuItem(
                                  value: _newBuyerOption,
                                  child: Text('+ Добавить нового покупателя'),
                                ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setDialogState(() {
                                selectedBuyerOption = value;
                                creatingNewBuyer = value == _newBuyerOption;
                                selectedBuyer = creatingNewBuyer
                                    ? null
                                    : buyers.firstWhere(
                                        (buyer) => buyer.id == value,
                                      );
                                counterpartyName.text =
                                    selectedBuyer?.name ?? '';
                                counterpartyUnp.text =
                                    selectedBuyer?.taxId ?? '';
                                counterpartyAddress.text =
                                    selectedBuyer?.address ?? '';
                                counterpartyPhone.text =
                                    selectedBuyer?.phone ?? '';
                                buyerCountry =
                                    selectedBuyer?.registrationCountry ?? 'RB';
                                buyerEmail.text = selectedBuyer?.email ?? '';
                                contactPerson.text =
                                    selectedBuyer?.contactPerson ?? '';
                              });
                            },
                          ),
                        ], desktopColumns: 2),
                        _responsiveFormFields(
                          [
                            DropdownButtonFormField<String>(
                              initialValue: counterpartyType,
                              decoration: const InputDecoration(
                                labelText: 'Тип получателя',
                              ),
                              items: [
                                for (final entry in _counterpartyTypes.entries)
                                  DropdownMenuItem(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setDialogState(
                                    () => counterpartyType = value,
                                  );
                                }
                              },
                            ),
                            TextFormField(
                              controller: counterpartyName,
                              readOnly: !creatingNewBuyer,
                              decoration: const InputDecoration(
                                labelText: 'Наименование / ФИО получателя',
                              ),
                              validator: _requiredValidator,
                            ),
                            if (counterpartyType != 'INDIVIDUAL')
                              TextFormField(
                                controller: counterpartyUnp,
                                readOnly: !creatingNewBuyer,
                                decoration: const InputDecoration(
                                  labelText: 'УНП',
                                ),
                                validator: _requiredValidator,
                              ),
                          ],
                          desktopColumns: counterpartyType == 'INDIVIDUAL'
                              ? 2
                              : 3,
                        ),
                        _responsiveFormFields([
                          TextFormField(
                            controller: counterpartyAddress,
                            readOnly: !creatingNewBuyer,
                            decoration: const InputDecoration(
                              labelText: 'Адрес получателя',
                            ),
                          ),
                          TextFormField(
                            controller: counterpartyPhone,
                            readOnly: !creatingNewBuyer,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Телефон получателя',
                            ),
                          ),
                          TextFormField(
                            controller: contactPerson,
                            readOnly: !creatingNewBuyer,
                            decoration: const InputDecoration(
                              labelText: 'Контактное лицо',
                            ),
                          ),
                        ], desktopColumns: 3),
                        if (creatingNewBuyer)
                          _responsiveFormFields([
                            DropdownButtonFormField<String>(
                              initialValue: buyerCountry,
                              decoration: const InputDecoration(
                                labelText: 'Страна регистрации',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'RB',
                                  child: Text('РБ'),
                                ),
                                DropdownMenuItem(
                                  value: 'RU',
                                  child: Text('РФ'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setDialogState(() => buyerCountry = value);
                                }
                              },
                            ),
                            TextFormField(
                              controller: buyerEmail,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Электронная почта',
                              ),
                            ),
                          ], desktopColumns: 2),
                        _formSectionHeader(
                          'Склад и перевозка',
                          Icons.local_shipping_outlined,
                          accent: Colors.teal.shade700,
                        ),
                        _responsiveFormFields([
                          DropdownButtonFormField<String>(
                            initialValue: warehouseId,
                            decoration: const InputDecoration(
                              labelText: 'Склад отгрузки',
                            ),
                            items: [
                              for (final warehouse in warehouses)
                                DropdownMenuItem(
                                  value: warehouse.id,
                                  child: Text(
                                    '№ ${warehouse.number} — ${warehouse.address}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setDialogState(() {
                                warehouseId = value;
                                final available = items
                                    .where(
                                      (item) => item.availableAt(value) > 0,
                                    )
                                    .toList();
                                for (final line in lines) {
                                  if (!available.any(
                                    (item) => item.id == line.itemId,
                                  )) {
                                    line.itemId = available.firstOrNull?.id;
                                  }
                                }
                              });
                            },
                          ),
                          TextFormField(
                            controller: vehicleNumber,
                            decoration: const InputDecoration(
                              labelText: 'Государственный номер автомобиля',
                            ),
                          ),
                          TextFormField(
                            controller: driverName,
                            decoration: const InputDecoration(
                              labelText: 'ФИО водителя',
                            ),
                          ),
                        ], desktopColumns: 3),
                        if (warehouses.any(
                          (warehouse) => warehouse.id == warehouseId,
                        ))
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE6F4EA),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Кладовщик: ${warehouses.firstWhere((warehouse) => warehouse.id == warehouseId).storekeeperName}',
                              style: const TextStyle(
                                color: Color(0xFF176B36),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (availableItems.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'На выбранном складе нет доступных позиций.',
                            ),
                          ),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Позиции отгрузки',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.slate900,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: availableItems.isEmpty
                                  ? null
                                  : () => setDialogState(
                                      () => lines.add(
                                        _ShipmentLineInput(
                                          itemId: availableItems.first.id,
                                        ),
                                      ),
                                    ),
                              icon: const Icon(Icons.add),
                              label: const Text('Добавить позицию'),
                            ),
                          ],
                        ),
                        for (var index = 0; index < lines.length; index++)
                          Card(
                            color: const Color(0xFFFFFBEB),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: const BorderSide(color: Color(0xFFFCD34D)),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Позиция ${index + 1}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF92400E),
                                          ),
                                        ),
                                      ),
                                      if (lines.length > 1)
                                        IconButton(
                                          tooltip: 'Удалить позицию',
                                          onPressed: () => setDialogState(
                                            () =>
                                                lines.removeAt(index).dispose(),
                                          ),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  DropdownButtonFormField<String>(
                                    initialValue:
                                        availableItems.any(
                                          (item) =>
                                              item.id == lines[index].itemId,
                                        )
                                        ? lines[index].itemId
                                        : null,
                                    decoration: const InputDecoration(
                                      labelText: 'Товарная позиция',
                                    ),
                                    validator: (value) => value == null
                                        ? 'Выберите позицию.'
                                        : null,
                                    items: [
                                      for (final item in availableItems)
                                        DropdownMenuItem(
                                          value: item.id,
                                          child: Text(
                                            '${item.categoryName} · ${item.name} · '
                                            'остаток ${item.availableAt(warehouseId).toStringAsFixed(3)} ${item.unit}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                    onChanged: (value) => setDialogState(
                                      () => lines[index].itemId = value,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _responsiveFormFields([
                                    TextFormField(
                                      controller: lines[index].quantity,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: InputDecoration(
                                        labelText:
                                            'Количество (${availableItems.where((item) => item.id == lines[index].itemId).firstOrNull?.unit ?? 'ед.'})',
                                      ),
                                      validator: _positiveQuantityValidator,
                                      onChanged: (_) => setDialogState(() {}),
                                    ),
                                    TextFormField(
                                      controller: lines[index].unitPrice,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: const InputDecoration(
                                        labelText: 'Цена за единицу, BYN',
                                      ),
                                      validator: _nonNegativeMoneyValidator,
                                      onChanged: (_) => setDialogState(() {}),
                                    ),
                                  ], desktopColumns: 2),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      'Сумма строки: ${_shipmentLineAmount(lines[index])} BYN',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF3),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF86EFAC)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calculate_outlined,
                                color: Color(0xFF15803D),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Количество: ${_shipmentQuantitySummary(lines, items)}',
                                  style: const TextStyle(
                                    color: Color(0xFF166534),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${_shipmentTotal(lines)} BYN',
                                style: const TextStyle(
                                  color: Color(0xFF166534),
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _formSectionHeader(
                          'Документы',
                          Icons.description_outlined,
                          accent: Colors.indigo.shade600,
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => setDialogState(
                              () => documents.add(_ShipmentDocumentInput()),
                            ),
                            icon: const Icon(Icons.add),
                            label: const Text('Добавить документ'),
                          ),
                        ),
                        for (var index = 0; index < documents.length; index++)
                          Column(
                            children: [
                              _responsiveFormFields([
                                DropdownButtonFormField<String>(
                                  initialValue: documents[index].type,
                                  decoration: const InputDecoration(
                                    labelText: 'Вид документа',
                                  ),
                                  items: [
                                    for (final entry
                                        in _shipmentDocumentTypes.entries)
                                      DropdownMenuItem(
                                        value: entry.key,
                                        child: Text(entry.value),
                                      ),
                                  ],
                                  onChanged: (value) {
                                    if (value != null) {
                                      setDialogState(
                                        () => documents[index].type = value,
                                      );
                                    }
                                  },
                                ),
                                TextFormField(
                                  controller: documents[index].number,
                                  decoration: const InputDecoration(
                                    labelText: 'Номер',
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate:
                                          documents[index].documentDate ??
                                          shipmentDate,
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2100),
                                    );
                                    if (picked != null) {
                                      setDialogState(
                                        () => documents[index].documentDate =
                                            picked,
                                      );
                                    }
                                  },
                                  child: Text(
                                    documents[index].documentDate == null
                                        ? 'Дата'
                                        : _dateOnly(
                                            documents[index].documentDate!,
                                          ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ], desktopColumns: 3),
                              Align(
                                alignment: Alignment.centerRight,
                                child: IconButton(
                                  tooltip: 'Удалить документ',
                                  onPressed: () => setDialogState(
                                    () => documents.removeAt(index).dispose(),
                                  ),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;
                    final exceedsBalance = lines.any((line) {
                      final item = availableItems
                          .where((item) => item.id == line.itemId)
                          .firstOrNull;
                      final requested = double.tryParse(
                        line.quantity.text.trim().replaceAll(',', '.'),
                      );
                      return item == null ||
                          requested == null ||
                          requested > item.availableAt(warehouseId);
                    });
                    if (exceedsBalance) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Количество превышает доступный остаток на выбранном складе.',
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Оформить отгрузку'),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (saved == true && mounted) {
      BuyerRecord? createdBuyer;
      try {
        if (creatingNewBuyer) {
          createdBuyer = await _buyersService.createAndReturn({
            'name': counterpartyName.text.trim(),
            if (counterpartyType != 'INDIVIDUAL')
              'taxId': counterpartyUnp.text.trim(),
            'registrationCountry': buyerCountry,
            'address': counterpartyAddress.text.trim(),
            'contactPerson': contactPerson.text.trim(),
            'email': buyerEmail.text.trim(),
            'phone': counterpartyPhone.text.trim(),
          });
        }
        final buyerId = createdBuyer?.id ?? selectedBuyer?.id;
        if (buyerId == null) {
          throw StateError('Для отгрузки нужно выбрать покупателя.');
        }
        await _service.createShipment({
          'shipmentDate': _dateOnly(shipmentDate),
          'counterpartyType': counterpartyType,
          'buyerId': buyerId,
          'warehouseId': warehouseId,
          'vehicleNumber': vehicleNumber.text.trim(),
          'driverName': driverName.text.trim(),
          'lines': [
            for (final line in lines)
              {
                'itemId': line.itemId,
                'quantity': double.parse(
                  line.quantity.text.trim().replaceAll(',', '.'),
                ),
                'unitPrice': double.parse(
                  line.unitPrice.text.trim().replaceAll(',', '.'),
                ),
              },
          ],
          'documents': [
            for (final document in documents)
              if (document.number.text.trim().isNotEmpty)
                {
                  'type': document.type,
                  'number': document.number.text.trim(),
                  if (document.documentDate != null)
                    'documentDate': _dateOnly(document.documentDate!),
                },
          ],
        });
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Отгрузка оформлена')));
        }
      } catch (error) {
        if (mounted) {
          final message = createdBuyer == null
              ? 'Не удалось оформить отгрузку: $error'
              : 'Покупатель добавлен, но отгрузка не оформлена: $error';
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
      }
    }
    for (final line in lines) {
      line.dispose();
    }
    for (final document in documents) {
      document.dispose();
    }
    counterpartyName.dispose();
    counterpartyUnp.dispose();
    counterpartyAddress.dispose();
    counterpartyPhone.dispose();
    buyerEmail.dispose();
    contactPerson.dispose();
    vehicleNumber.dispose();
    driverName.dispose();
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _money(String value) =>
      (double.tryParse(value) ?? 0).toStringAsFixed(2);

  String _shipmentLineAmount(_ShipmentLineInput line) {
    final quantity = double.tryParse(
      line.quantity.text.trim().replaceAll(',', '.'),
    );
    final price = double.tryParse(
      line.unitPrice.text.trim().replaceAll(',', '.'),
    );
    return ((quantity ?? 0) * (price ?? 0)).toStringAsFixed(2);
  }

  String _shipmentTotal(List<_ShipmentLineInput> lines) {
    final total = lines.fold<double>(
      0,
      (sum, line) => sum + (double.tryParse(_shipmentLineAmount(line)) ?? 0),
    );
    return total.toStringAsFixed(2);
  }

  String _shipmentQuantitySummary(
    List<_ShipmentLineInput> lines,
    List<StockShipmentItemOption> items,
  ) {
    final totals = <String, double>{};
    for (final line in lines) {
      final unit = items
          .where((item) => item.id == line.itemId)
          .firstOrNull
          ?.unit;
      final quantity = double.tryParse(
        line.quantity.text.trim().replaceAll(',', '.'),
      );
      if (unit != null && quantity != null) {
        totals.update(
          unit,
          (total) => total + quantity,
          ifAbsent: () => quantity,
        );
      }
    }
    if (totals.isEmpty) return '—';
    return totals.entries
        .map((entry) => '${entry.value.toStringAsFixed(3)} ${entry.key}')
        .join(', ');
  }

  String? _nonNegativeMoneyValidator(String? value) {
    final normalized = value?.trim().replaceAll(',', '.') ?? '';
    final price = double.tryParse(normalized);
    if (price == null ||
        price < 0 ||
        price > 1_000_000_000 ||
        !RegExp(r'^\d+(?:\.\d{1,4})?$').hasMatch(normalized)) {
      return 'Укажите цену от 0 до 1 000 000 000 BYN (до 4 знаков).';
    }
    return null;
  }

  Widget _warehouseDirectory() {
    if (_warehouses.isEmpty) {
      return const Center(child: Text('Склады пока не добавлены'));
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Складов: ${_warehouses.length}'),
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Номер склада')),
                DataColumn(label: Text('Адрес')),
                DataColumn(label: Text('Кладовщик')),
                DataColumn(label: Text('Телефон')),
                DataColumn(label: Text('Действия')),
              ],
              rows: [
                for (final warehouse in _warehouses)
                  DataRow(
                    cells: [
                      DataCell(Text(warehouse.number)),
                      DataCell(Text(warehouse.address)),
                      DataCell(Text(warehouse.storekeeperName)),
                      DataCell(Text(warehouse.phone)),
                      DataCell(
                        widget.canWrite
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Изменить',
                                    onPressed: () => _editWarehouse(warehouse),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Удалить',
                                    onPressed: () =>
                                        _deleteWarehouse(warehouse),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _editCategory([StockCategoryRecord? category]) async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: category?.name ?? '');
    final description = TextEditingController(
      text: category?.description ?? '',
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _stockFormDialog(
        AlertDialog(
          constraints: const BoxConstraints(maxWidth: 720),
          title: _dialogTitle(
            category == null ? 'Новая категория' : 'Категория',
            Icons.category_outlined,
          ),
          content: SizedBox(
            width: 720,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: _responsiveFormFields([
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Наименование',
                    ),
                    validator: _requiredValidator,
                  ),
                  TextFormField(
                    controller: description,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Описание'),
                  ),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      await _run(() async {
        if (category == null) {
          await _service.createCategory(
            name: name.text.trim(),
            description: description.text.trim(),
          );
        } else {
          await _service.updateCategory(
            id: category.id,
            name: name.text.trim(),
            description: description.text.trim(),
          );
        }
      }, 'Категория сохранена');
    }
    name.dispose();
    description.dispose();
  }

  Future<void> _deleteCategory(StockCategoryRecord category) async {
    if (!await _confirm('Удалить категорию «${category.name}»?')) return;
    await _run(() => _service.deleteCategory(category.id), 'Категория удалена');
  }

  Future<void> _editWarehouse([StockWarehouseRecord? warehouse]) async {
    final formKey = GlobalKey<FormState>();
    final number = TextEditingController(text: warehouse?.number ?? '');
    final address = TextEditingController(text: warehouse?.address ?? '');
    final storekeeper = TextEditingController(
      text: warehouse?.storekeeperName ?? '',
    );
    final phone = TextEditingController(text: warehouse?.phone ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _stockFormDialog(
        AlertDialog(
          constraints: const BoxConstraints(maxWidth: 820),
          title: _dialogTitle(
            warehouse == null ? 'Новый склад' : 'Изменить склад',
            Icons.warehouse_outlined,
          ),
          content: SizedBox(
            width: 820,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: _responsiveFormFields([
                  TextFormField(
                    controller: number,
                    decoration: const InputDecoration(
                      labelText: 'Номер склада',
                    ),
                    validator: _requiredValidator,
                  ),
                  TextFormField(
                    controller: address,
                    decoration: const InputDecoration(labelText: 'Адрес'),
                    validator: _requiredValidator,
                  ),
                  TextFormField(
                    controller: storekeeper,
                    decoration: const InputDecoration(
                      labelText: 'Кладовщик ФИО',
                    ),
                    validator: _requiredValidator,
                  ),
                  TextFormField(
                    controller: phone,
                    decoration: const InputDecoration(labelText: 'Телефон'),
                    validator: _requiredValidator,
                  ),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      await _run(() async {
        final data = <String, Object?>{
          'number': number.text.trim(),
          'address': address.text.trim(),
          'storekeeperName': storekeeper.text.trim(),
          'phone': phone.text.trim(),
        };
        if (warehouse == null) {
          await _service.createWarehouse(data);
        } else {
          await _service.updateWarehouse(warehouse.id, data);
        }
      }, 'Склад сохранен');
    }
    number.dispose();
    address.dispose();
    storekeeper.dispose();
    phone.dispose();
  }

  Future<void> _deleteWarehouse(StockWarehouseRecord warehouse) async {
    if (!await _confirm('Удалить склад «${warehouse.number}»?')) return;
    await _run(() => _service.deleteWarehouse(warehouse.id), 'Склад удален');
  }

  String _formatAttributes(StockItemRecord item) => item.attributes.entries
      .map((entry) {
        final value = item.attributeUnits[entry.key];
        return '${entry.key}: ${entry.value}${value == null || value.isEmpty ? '' : ' $value'}';
      })
      .join(', ');

  List<_StockParameterPreset> _categoryParameters(String categoryName) {
    final characteristicFields = switch (categoryName
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toLowerCase()) {
      'металлопрокат' => [
        _StockParameterPreset('Толщина', 'мм'),
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Диаметр и стенка', 'мм'),
        _StockParameterPreset('Длина', 'м'),
        _StockParameterPreset('Размер', 'мм'),
        _StockParameterPreset('Профиль', ''),
        _StockParameterPreset('Сечение', 'мм²'),
        _StockParameterPreset('Толщина стенки', 'мм'),
        _StockParameterPreset('Типоразмер', ''),
        _StockParameterPreset('Ширина', 'мм'),
      ],
      'вус, ппу и пи' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Диаметр и стенка', 'мм'),
        _StockParameterPreset('Диаметр условный', 'мм'),
        _StockParameterPreset('Толщина стенки', 'мм'),
        _StockParameterPreset('Толщина изоляции', 'мм'),
        _StockParameterPreset('Тип изоляции', ''),
      ],
      'арматура' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Длина', 'м'),
        _StockParameterPreset('Класс арматуры', ''),
        _StockParameterPreset('Типоразмер', ''),
      ],
      'рельсы' => [
        _StockParameterPreset('Длина', 'м'),
        _StockParameterPreset('Профиль', ''),
        _StockParameterPreset('Типоразмер', ''),
      ],
      'балка' => [
        _StockParameterPreset('Длина', 'м'),
        _StockParameterPreset('Типоразмер', ''),
      ],
      'детали трубопроводов' => [
        _StockParameterPreset('Диаметр условный', 'мм'),
        _StockParameterPreset('Давление', 'МПа'),
        _StockParameterPreset('Тип детали', ''),
        _StockParameterPreset('Угол', '°'),
      ],
      'спецтрубы' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Диаметр и стенка', 'мм'),
        _StockParameterPreset('Размер', 'мм'),
        _StockParameterPreset('Сечение', 'мм²'),
        _StockParameterPreset('Толщина стенки', 'мм'),
        _StockParameterPreset('Тип трубы', ''),
      ],
      'трубы малого диаметра' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Диаметр и стенка', 'мм'),
        _StockParameterPreset('Диаметр условный', 'мм'),
        _StockParameterPreset('Толщина стенки', 'мм'),
      ],
      'промышленное и б/у сырьё' => [
        _StockParameterPreset('Диаметр и стенка', 'мм'),
        _StockParameterPreset('Размер', 'мм'),
        _StockParameterPreset('Состояние', ''),
        _StockParameterPreset('Тип материала', ''),
      ],
      'шпунт' => [
        _StockParameterPreset('Длина', 'м'),
        _StockParameterPreset('Профиль', ''),
        _StockParameterPreset('Типоразмер', ''),
      ],
      'скользящие опоры' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Диаметр условный', 'мм'),
        _StockParameterPreset('Размер', 'мм'),
        _StockParameterPreset('Тип опоры', ''),
      ],
      'труба электросварная' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Диаметр и стенка', 'мм'),
        _StockParameterPreset('Толщина стенки', 'мм'),
      ],
      'труба б/у' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Диаметр и стенка', 'мм'),
        _StockParameterPreset('Диаметр условный', 'мм'),
        _StockParameterPreset('Состояние', ''),
        _StockParameterPreset('Толщина стенки', 'мм'),
      ],
      _ => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Размер', 'мм'),
        _StockParameterPreset('Типоразмер', ''),
      ],
    };
    return [
      const _StockParameterPreset('Марка', ''),
      const _StockParameterPreset('Стандарт', ''),
      ...characteristicFields,
    ];
  }

  List<_StockParameterPreset> _requiredCategoryParameters(String categoryName) {
    final normalizedCategory = categoryName
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toLowerCase();
    final fields = _categoryParameters(categoryName);
    final primaryField = switch (normalizedCategory) {
      'металлопрокат' => 'Толщина',
      'вус, ппу и пи' => 'Диаметр',
      'арматура' => 'Диаметр',
      'рельсы' => 'Профиль',
      'балка' => 'Типоразмер',
      'детали трубопроводов' => 'Диаметр условный',
      'спецтрубы' => 'Диаметр и стенка',
      'трубы малого диаметра' || 'скользящие опоры' => 'Диаметр',
      'промышленное и б/у сырьё' ||
      'труба электросварная' ||
      'труба б/у' => 'Диаметр и стенка',
      'шпунт' => 'Профиль',
      _ => 'Типоразмер',
    };
    final additionalRequiredFields = switch (normalizedCategory) {
      'вус, ппу и пи' => ['Диаметр и стенка', 'Тип изоляции'],
      _ => [primaryField],
    };
    return [
      fields[0],
      fields[1],
      for (final name in additionalRequiredFields)
        fields.firstWhere((field) => field.name == name),
    ];
  }

  Future<void> _editStockItem([StockItemRecord? item]) async {
    final category = _selectedCategory;
    if (category == null) return;
    var initialWarehouses = <StockWarehouseRecord>[];
    if (item == null) {
      try {
        initialWarehouses = await _service.listWarehouses();
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Не удалось загрузить список складов: $error'),
          ),
        );
        return;
      }
      if (!mounted) return;
    }
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: item?.name ?? '');
    final quantity = TextEditingController(text: item?.quantity ?? '0');
    var initialWarehouseId = initialWarehouses.firstOrNull?.id;
    var unit = item?.unit ?? _units.keys.first;
    final normalizedCategoryName = category.name
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toLowerCase();
    final parameterPresets = _categoryParameters(category.name);
    final presetsByName = {
      for (final preset in parameterPresets) preset.name: preset,
    };
    final existingAttributes = item == null
        ? <String, String>{}
        : Map<String, String>.of(item.attributes);
    if (normalizedCategoryName == 'рельсы' &&
        !existingAttributes.containsKey('Профиль') &&
        existingAttributes.containsKey('Типоразмер')) {
      existingAttributes['Профиль'] = existingAttributes.remove('Типоразмер')!;
    }
    final parameters = item == null
        ? [
            for (final preset in _requiredCategoryParameters(category.name))
              _AttributeInput(name: preset.name, unit: preset.unit),
          ]
        : [
            for (final entry in existingAttributes.entries)
              _AttributeInput(
                name: entry.key,
                value: entry.value,
                unit:
                    presetsByName[entry.key]?.unit ??
                    item.attributeUnits[entry.key] ??
                    '',
              ),
          ];
    if (parameters.isEmpty) parameters.add(_AttributeInput());

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => _stockFormDialog(
          AlertDialog(
            constraints: const BoxConstraints(maxWidth: 1000),
            title: _dialogTitle(
              item == null ? 'Новая позиция' : 'Изменить позицию',
              Icons.inventory_2_outlined,
            ),
            content: SizedBox(
              width: 1000,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Категория: ${category.name}',
                          style: const TextStyle(
                            color: Color(0xFF1D4ED8),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _responsiveFormFields([
                        TextFormField(
                          controller: name,
                          decoration: const InputDecoration(
                            labelText: 'Наименование позиции',
                          ),
                          validator: _requiredValidator,
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: unit,
                          decoration: const InputDecoration(
                            labelText: 'Единица измерения товара',
                          ),
                          items: [
                            for (final unit in _units.entries)
                              DropdownMenuItem(
                                value: unit.key,
                                child: Text('${unit.key} — ${unit.value}'),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => unit = value);
                            }
                          },
                        ),
                      ]),
                      if (item == null) ...[
                        _formSectionHeader(
                          'Начальный остаток',
                          Icons.inventory_outlined,
                          accent: Colors.green.shade700,
                        ),
                        _responsiveFormFields([
                          TextFormField(
                            controller: quantity,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Начальное количество',
                            ),
                            validator: _nonNegativeQuantityValidator,
                          ),
                          if (initialWarehouses.isEmpty)
                            const InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Склад для начального остатка',
                                helperText: 'Сначала добавьте склад.',
                              ),
                              child: SizedBox(height: 24),
                            )
                          else
                            DropdownButtonFormField<String>(
                              initialValue: initialWarehouseId,
                              decoration: const InputDecoration(
                                labelText: 'Склад для начального остатка',
                              ),
                              items: [
                                for (final warehouse in initialWarehouses)
                                  DropdownMenuItem(
                                    value: warehouse.id,
                                    child: Text(warehouse.number),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setDialogState(
                                    () => initialWarehouseId = value,
                                  );
                                }
                              },
                            ),
                        ]),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text(
                              'Начальный остаток будет закреплён за выбранным складом.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.slate600,
                              ),
                            ),
                          ),
                        ),
                      ],
                      _formSectionHeader(
                        'Характеристики',
                        Icons.tune,
                        accent: Colors.indigo.shade600,
                      ),
                      _parameterEditor(
                        parameters,
                        setDialogState,
                        category.name,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  if (_hasInvalidParameters(parameters) ||
                      _hasMissingRequiredParameters(
                        parameters,
                        category.name,
                      )) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Для каждого параметра укажите и название, и значение.',
                        ),
                      ),
                    );
                    return;
                  }
                  final initialQuantity = double.tryParse(
                    quantity.text.trim().replaceAll(',', '.'),
                  );
                  if (item == null &&
                      (initialQuantity ?? 0) > 0 &&
                      initialWarehouseId == null) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text('Выберите склад для начального остатка.'),
                      ),
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('Сохранить'),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved == true && mounted) {
      final parameterValues = _serializeParameters(parameters);
      await _run(() async {
        final data = <String, Object?>{
          'name': name.text.trim(),
          'unit': unit,
          'attributes': parameterValues.attributes,
          'attributeUnits': parameterValues.units,
        };
        if (item == null) {
          final initialQuantity = double.parse(
            quantity.text.trim().replaceAll(',', '.'),
          );
          data['quantity'] = initialQuantity;
          if (initialQuantity > 0) {
            data['initialWarehouseId'] = initialWarehouseId;
          }
          await _service.createItem(category.id, data);
        } else {
          await _service.updateItem(item.id, data);
        }
      }, item == null ? 'Позиция создана' : 'Позиция изменена');
    }
    name.dispose();
    quantity.dispose();
    for (final parameter in parameters) {
      parameter.dispose();
    }
  }

  Future<void> _deleteStockItem(StockItemRecord item) async {
    if (!await _confirm('Удалить позицию «${item.name}»?')) return;
    await _run(() => _service.deleteItem(item.id), 'Позиция удалена');
  }

  Widget _parameterEditor(
    List<_AttributeInput> parameters,
    void Function(VoidCallback) setDialogState,
    String categoryName,
  ) => Column(
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Параметры по категории',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          PopupMenuButton<_StockParameterPreset>(
            tooltip: 'Добавить характеристику категории',
            onSelected: (preset) => setDialogState(() {
              parameters.add(
                _AttributeInput(name: preset.name, unit: preset.unit),
              );
            }),
            itemBuilder: (context) => [
              for (final preset in _categoryParameters(categoryName))
                if (!_requiredCategoryParameters(categoryName)
                    .any((required) => required.name == preset.name))
                  PopupMenuItem(
                    value: preset,
                    enabled: !parameters.any(
                      (parameter) =>
                          parameter.name.text.trim().toLowerCase() ==
                          preset.name.toLowerCase(),
                    ),
                    child: Text(
                      preset.unit.isEmpty
                          ? preset.name
                          : '${preset.name} (${preset.unit})',
                    ),
                  ),
            ],
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_circle_outline),
                  SizedBox(width: 4),
                  Text('Добавить'),
                ],
              ),
            ),
          ),
        ],
      ),
      for (var index = 0; index < parameters.length; index++)
        LayoutBuilder(
          builder: (context, constraints) {
            final nameField = TextField(
              controller: parameters[index].name,
              readOnly: true,
              decoration: const InputDecoration(labelText: 'Характеристика'),
            );
            final valueField = TextField(
              controller: parameters[index].value,
              decoration: const InputDecoration(labelText: 'Значение'),
            );
            final unitField = TextField(
              controller: parameters[index].unit,
              readOnly: true,
              decoration: InputDecoration(
                labelText: parameters[index].unit.text.isEmpty
                    ? 'Без единицы'
                    : 'Ед. изм.',
              ),
            );
            final removeButton = IconButton(
              tooltip: 'Удалить параметр',
              onPressed:
                  parameters.length == 1 ||
                      _requiredCategoryParameters(categoryName).any(
                        (required) =>
                            required.name == parameters[index].name.text,
                      )
                  ? null
                  : () => setDialogState(
                      () => parameters.removeAt(index).dispose(),
                    ),
              icon: const Icon(Icons.remove_circle_outline),
            );
            if (constraints.maxWidth >= 680) {
              return Row(
                children: [
                  Expanded(flex: 3, child: nameField),
                  const SizedBox(width: 8),
                  Expanded(flex: 3, child: valueField),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: unitField),
                  removeButton,
                ],
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: nameField),
                      removeButton,
                    ],
                  ),
                  valueField,
                  unitField,
                ],
              ),
            );
          },
        ),
    ],
  );

  bool _hasInvalidParameters(List<_AttributeInput> parameters) {
    final names = <String>{};
    for (final parameter in parameters) {
      final name = parameter.name.text.trim();
      final value = parameter.value.text.trim();
      if (name.isEmpty && value.isEmpty) continue;
      if (name.isEmpty || value.isEmpty || !names.add(name.toLowerCase())) {
        return true;
      }
    }
    return false;
  }

  bool _hasMissingRequiredParameters(
    List<_AttributeInput> parameters,
    String categoryName,
  ) {
    final values = {
      for (final parameter in parameters)
        parameter.name.text: parameter.value.text.trim(),
    };
    return _requiredCategoryParameters(categoryName)
        .any((required) => values[required.name]?.isNotEmpty != true);
  }

  _StockParameterValues _serializeParameters(List<_AttributeInput> parameters) {
    final attributes = <String, Object?>{};
    final units = <String, Object?>{};
    for (final parameter in parameters) {
      final name = parameter.name.text.trim();
      final value = parameter.value.text.trim();
      if (name.isEmpty || value.isEmpty) continue;
      attributes[name] = value;
      final unit = parameter.unit.text.trim();
      if (unit.isNotEmpty) units[name] = unit;
    }
    return _StockParameterValues(attributes: attributes, units: units);
  }

  Future<void> _createReceipt() async {
    List<StockSupplierOption> suppliers;
    List<StockWarehouseRecord> warehouses;
    List<StockCategoryRecord> categories;
    try {
      final values = await Future.wait([
        _service.listSuppliers(),
        _service.listWarehouses(),
        _service.listCategories(),
      ]);
      suppliers = values[0] as List<StockSupplierOption>;
      warehouses = values[1] as List<StockWarehouseRecord>;
      categories = values[2] as List<StockCategoryRecord>;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось загрузить справочники: $error')),
      );
      return;
    }
    if (categories.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сначала создайте категорию товаров.')),
      );
      return;
    }
    if (suppliers.isEmpty || warehouses.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            suppliers.isEmpty
                ? 'Сначала добавьте поставщика.'
                : 'Сначала добавьте склад.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;

    final preferredCategory = categories
        .where((item) => item.id == _selectedCategory?.id)
        .firstOrNull;
    final defaultCategoryId = preferredCategory?.id ?? categories.first.id;
    final formKey = GlobalKey<FormState>();
    final lines = <_ReceiptLineInput>[
      _ReceiptLineInput(
        categoryId: defaultCategoryId,
        requiredParameters: _requiredCategoryParameters(
          categories
              .firstWhere((category) => category.id == defaultCategoryId)
              .name,
        ),
      ),
    ];
    final contract = TextEditingController();
    final vehicle = TextEditingController();
    final driver = TextEditingController();
    final ttn = TextEditingController();
    var supplierId = suppliers.first.id;
    var warehouseId = warehouses.first.id;
    var deliveryDate = DateTime.now();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => _stockFormDialog(
          AlertDialog(
            constraints: const BoxConstraints(maxWidth: 1100),
            title: _dialogTitle(
              'Приемка по накладной',
              Icons.move_to_inbox_outlined,
            ),
            content: SizedBox(
              width: 1100,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Выберите категорию для каждой позиции и укажите параметры по спецификации.',
                          style: TextStyle(color: Color(0xFF1D4ED8)),
                        ),
                      ),
                      _formSectionHeader(
                        'Товарные позиции',
                        Icons.inventory_2_outlined,
                        accent: Colors.blue.shade700,
                      ),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Позиции приемки',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate900,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: lines.length >= 100
                                ? null
                                : () => setDialogState(
                                    () => lines.add(
                                      _ReceiptLineInput(
                                        categoryId: defaultCategoryId,
                                        requiredParameters:
                                            _requiredCategoryParameters(
                                              categories
                                                  .firstWhere(
                                                    (category) =>
                                                        category.id ==
                                                        defaultCategoryId,
                                                  )
                                                  .name,
                                            ),
                                      ),
                                    ),
                                  ),
                            icon: const Icon(Icons.add),
                            label: const Text('Добавить позицию'),
                          ),
                        ],
                      ),
                      for (var index = 0; index < lines.length; index++)
                        Card(
                          color: const Color(0xFFF8FAFC),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: AppColors.slate200),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Позиция ${index + 1}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.slate800,
                                        ),
                                      ),
                                    ),
                                    if (lines.length > 1)
                                      IconButton(
                                        tooltip: 'Удалить позицию',
                                        onPressed: () => setDialogState(
                                          () => lines.removeAt(index).dispose(),
                                        ),
                                        icon: const Icon(Icons.delete_outline),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _responsiveFormFields([
                                  DropdownButtonFormField<String>(
                                    initialValue: lines[index].categoryId,
                                    decoration: const InputDecoration(
                                      labelText: 'Категория товара',
                                    ),
                                    items: [
                                      for (final category in categories)
                                        DropdownMenuItem(
                                          value: category.id,
                                          child: Text(category.name),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        final category = categories.firstWhere(
                                          (category) => category.id == value,
                                        );
                                        setDialogState(() {
                                          for (final parameter
                                              in lines[index].parameters) {
                                            parameter.dispose();
                                          }
                                          lines[index].parameters
                                            ..clear()
                                            ..addAll([
                                              for (final preset
                                                  in _requiredCategoryParameters(
                                                    category.name,
                                                  ))
                                                _AttributeInput(
                                                  name: preset.name,
                                                  unit: preset.unit,
                                                ),
                                            ]);
                                          lines[index].categoryId = value;
                                        });
                                      }
                                    },
                                  ),
                                  TextFormField(
                                    controller: lines[index].name,
                                    decoration: const InputDecoration(
                                      labelText: 'Наименование товара',
                                    ),
                                    validator: _requiredValidator,
                                  ),
                                ]),
                                _responsiveFormFields([
                                  TextFormField(
                                    controller: lines[index].quantity,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Количество',
                                    ),
                                    validator: _positiveQuantityValidator,
                                  ),
                                  DropdownButtonFormField<String>(
                                    initialValue: lines[index].unit,
                                    decoration: const InputDecoration(
                                      labelText: 'Единица измерения',
                                    ),
                                    items: [
                                      for (final unit in _units.entries)
                                        DropdownMenuItem(
                                          value: unit.key,
                                          child: Text(
                                            '${unit.key} — ${unit.value}',
                                          ),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        setDialogState(
                                          () => lines[index].unit = value,
                                        );
                                      }
                                    },
                                  ),
                                ]),
                                const SizedBox(height: 8),
                                _parameterEditor(
                                  lines[index].parameters,
                                  setDialogState,
                                  categories
                                      .firstWhere(
                                        (category) =>
                                            category.id ==
                                            lines[index].categoryId,
                                      )
                                      .name,
                                ),
                              ],
                            ),
                          ),
                        ),
                      _formSectionHeader(
                        'Данные приемки',
                        Icons.local_shipping_outlined,
                        accent: Colors.teal.shade700,
                      ),
                      _responsiveFormFields([
                        DropdownButtonFormField<String>(
                          initialValue: supplierId,
                          decoration: const InputDecoration(
                            labelText: 'Поставщик',
                          ),
                          items: [
                            for (final supplier in suppliers)
                              DropdownMenuItem(
                                value: supplier.id,
                                child: Text(supplier.name),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => supplierId = value);
                            }
                          },
                        ),
                        TextFormField(
                          controller: contract,
                          decoration: const InputDecoration(
                            labelText: 'Номер договора',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final selected = await showDatePicker(
                              context: dialogContext,
                              initialDate: deliveryDate,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (selected != null) {
                              setDialogState(() => deliveryDate = selected);
                            }
                          },
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(
                            'Дата поставки: ${_formatDate(deliveryDate)}',
                          ),
                        ),
                        TextFormField(
                          controller: vehicle,
                          decoration: const InputDecoration(
                            labelText: 'Госномер автомобиля',
                          ),
                        ),
                        TextFormField(
                          controller: driver,
                          decoration: const InputDecoration(
                            labelText: 'Водитель ФИО',
                          ),
                        ),
                        TextFormField(
                          controller: ttn,
                          decoration: const InputDecoration(
                            labelText: 'Номер ТТН / CMR',
                          ),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: warehouseId,
                          decoration: const InputDecoration(
                            labelText: 'Номер склада',
                          ),
                          items: [
                            for (final warehouse in warehouses)
                              DropdownMenuItem(
                                value: warehouse.id,
                                child: Text(warehouse.number),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => warehouseId = value);
                            }
                          },
                        ),
                      ], desktopColumns: 3),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  if (lines.any((line) {
                    final categoryName = categories
                        .firstWhere(
                          (category) => category.id == line.categoryId,
                        )
                        .name;
                    return _hasInvalidParameters(line.parameters) ||
                        _hasMissingRequiredParameters(
                          line.parameters,
                          categoryName,
                        );
                  })) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Проверьте параметры: укажите название и значение.',
                        ),
                      ),
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('Принять'),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved == true && mounted) {
      final items = lines.map((line) {
        final parameterValues = _serializeParameters(line.parameters);
        return <String, Object?>{
          'categoryId': line.categoryId,
          'name': line.name.text.trim(),
          'unit': line.unit,
          'quantity': double.parse(line.quantity.text.replaceAll(',', '.')),
          'attributes': parameterValues.attributes,
          'attributeUnits': parameterValues.units,
        };
      }).toList();
      await _run(() async {
        await _service.receive({
          'items': items,
          'supplierId': supplierId,
          'contractNumber': contract.text.trim(),
          'deliveryDate': _formatDate(deliveryDate),
          'vehicleNumber': vehicle.text.trim(),
          'driverName': driver.text.trim(),
          'ttnCmr': ttn.text.trim(),
          'warehouseId': warehouseId,
        });
      }, 'Приемка сохранена: ${lines.length} позиций');
    }
    contract.dispose();
    vehicle.dispose();
    driver.dispose();
    ttn.dispose();
    for (final line in lines) {
      line.dispose();
    }
  }

  Future<bool> _confirm(String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Удалить'),
            ),
          ],
        ),
      ) ??
      false;

  String? _requiredValidator(String? value) =>
      value == null || value.trim().isEmpty ? 'Обязательное поле' : null;

  String? _positiveQuantityValidator(String? value) {
    final parsed = double.tryParse(value?.replaceAll(',', '.') ?? '');
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return 'Введите количество больше нуля';
    }
    return null;
  }

  String? _nonNegativeQuantityValidator(String? value) {
    final input = value?.trim().replaceAll(',', '.') ?? '';
    final parsed = double.tryParse(input);
    if (parsed == null || !parsed.isFinite || parsed < 0) {
      return 'Введите число не меньше нуля';
    }
    if (parsed > 1000000000 || RegExp(r'\.\d{4,}').hasMatch(input)) {
      return 'Максимум 1 000 000 000 и 3 знака после запятой';
    }
    return null;
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class _AttributeInput {
  _AttributeInput({String name = '', String value = '', String unit = ''})
    : name = TextEditingController(text: name),
      value = TextEditingController(text: value),
      unit = TextEditingController(text: unit);

  final TextEditingController name;
  final TextEditingController value;
  final TextEditingController unit;

  void dispose() {
    name.dispose();
    value.dispose();
    unit.dispose();
  }
}

class _ReceiptLineInput {
  _ReceiptLineInput({
    required this.categoryId,
    required List<_StockParameterPreset> requiredParameters,
  }) : parameters = [
         for (final preset in requiredParameters)
           _AttributeInput(name: preset.name, unit: preset.unit),
       ];

  final name = TextEditingController();
  final quantity = TextEditingController();
  String categoryId;
  String unit = 'шт.';
  final List<_AttributeInput> parameters;

  void dispose() {
    name.dispose();
    quantity.dispose();
    for (final parameter in parameters) {
      parameter.dispose();
    }
  }
}

class _ShipmentLineInput {
  _ShipmentLineInput({this.itemId});

  String? itemId;
  final quantity = TextEditingController();
  final unitPrice = TextEditingController();

  void dispose() {
    quantity.dispose();
    unitPrice.dispose();
  }
}

class _ShipmentDocumentInput {
  _ShipmentDocumentInput() : type = 'WAYBILL';

  String type;
  final number = TextEditingController();
  DateTime? documentDate;

  void dispose() => number.dispose();
}

class _StockParameterPreset {
  const _StockParameterPreset(this.name, this.unit);

  final String name;
  final String unit;
}

class _StockParameterValues {
  const _StockParameterValues({required this.attributes, required this.units});

  final Map<String, Object?> attributes;
  final Map<String, Object?> units;
}
