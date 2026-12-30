import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';
import 'package:smartstroy_frontend/app/notification_audio.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/buyers/buyer_model.dart';
import 'package:smartstroy_frontend/features/buyers/buyers_service.dart';
import 'package:smartstroy_frontend/features/stock/stock_models.dart';
import 'package:smartstroy_frontend/features/stock/stock_service.dart';
import 'package:smartstroy_frontend/features/stock/shipment_ttn_template.dart';

import 'shipment_print_unsupported.dart'
    if (dart.library.html) 'shipment_print_web.dart'
    as shipment_print;

class StockPage extends StatefulWidget {
  const StockPage({
    required this.authService,
    required this.canWrite,
    this.canManageItems = false,
    this.canPriceShipments = false,
    this.canManageShipments = false,
    this.canOperate = false,
    this.canManageWarehouses = false,
    this.currentUserId = '',
    this.canReadBuyers = false,
    this.canWriteBuyers = false,
    this.showShipmentsOnly = false,
    super.key,
  });

  final AuthService authService;
  final bool canWrite;
  final bool canManageItems;
  final bool canPriceShipments;
  final bool canManageShipments;
  final bool canOperate;
  final bool canManageWarehouses;
  final String currentUserId;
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
  static const _shipmentPaymentMethods = {
    'CASHLESS': 'Безнал',
    'CASH': 'Наличные',
    'ERIP': 'ЕРИП',
  };

  late final _service = StockService(widget.authService);
  late final _buyersService = BuyersService(widget.authService);
  final _notificationAudio = NotificationAudio();
  final _itemsHorizontalScrollController = ScrollController();
  final _categorySearchController = TextEditingController();
  final _inventorySearchController = TextEditingController();
  final _shipmentNameFilterController = TextEditingController();
  final _shipmentUnpFilterController = TextEditingController();
  final _shipmentDocumentFilterController = TextEditingController();
  List<StockCategoryRecord> _categories = [];
  List<StockItemRecord> _items = [];
  List<StockWarehouseRecord> _warehouses = [];
  List<StockShipmentRecord> _shipments = [];
  StockCategoryRecord? _selectedCategory;
  StockInventoryOverview? _inventoryOverview;
  Object? _overviewError;
  bool _showWarehouses = false;
  bool _showCategoryPanel = false;
  bool _isLoading = true;
  Object? _loadError;
  String _inventoryPresenceFilter = 'ALL';
  int _inventoryPage = 0;
  int _inventoryPageSize = 25;
  String _shipmentSortBy = 'number';
  bool _shipmentSortDescending = true;
  String _shipmentGroupBy = 'date';
  String _shipmentWarehouseFilter = '';
  String _shipmentStorekeeperFilter = '';
  final Set<String> _expandedShipmentIds = {};
  OverlayEntry? _shipmentStatusNotification;
  Timer? _shipmentStatusNotificationTimer;

  bool get _canCreateShipment =>
      (widget.canOperate || widget.canManageShipments) &&
      (widget.canReadBuyers || widget.canWriteBuyers || _isAssignedStorekeeper);

  bool get _isAssignedStorekeeper => widget.canOperate && !widget.canWrite;

  List<StockWarehouseRecord> _operationWarehouses(
    List<StockWarehouseRecord> warehouses,
  ) => _isAssignedStorekeeper
      ? warehouses
            .where(
              (warehouse) =>
                  warehouse.storekeeperUserId == widget.currentUserId,
            )
            .toList()
      : warehouses;

  bool _canOperateShipment(StockShipmentRecord shipment) =>
      widget.canManageShipments ||
      widget.canWrite ||
      (shipment.status != 'SHIPPED' &&
          widget.canOperate &&
          shipment.warehouseStorekeeperUserId == widget.currentUserId);

  bool _canEditShipment(StockShipmentRecord shipment) =>
      shipment.status != 'SHIPPED' &&
      (widget.canManageShipments ||
          (widget.canWrite && widget.canOperate) ||
          (widget.canOperate && !_isAssignedStorekeeper));

  bool _canPriceShipment(StockShipmentRecord shipment) =>
      widget.canPriceShipments && shipment.totalAmount == null;

  bool _canSeeShipmentPrices(StockShipmentRecord shipment) =>
      !_isAssignedStorekeeper || shipment.paymentMethod == 'CASH';

  bool _canCheckShipment(StockShipmentRecord shipment) =>
      widget.canOperate &&
      shipment.warehouseStorekeeperUserId == widget.currentUserId &&
      shipment.status == 'WAITING_STOREKEEPER';

  String _shipmentStatusLabel(String status) => switch (status) {
    'WAITING_STOREKEEPER' => 'Ожидает кладовщика',
    'CORRECTION_REQUESTED' => 'Запрошена корректировка',
    'SHIPPED' => 'Отгружено',
    _ => 'Статус не указан',
  };

  Color _shipmentStatusColor(String status) => switch (status) {
    'WAITING_STOREKEEPER' => const Color(0xFFD97706),
    'CORRECTION_REQUESTED' => const Color(0xFFDC2626),
    'SHIPPED' => const Color(0xFF16A34A),
    _ => const Color(0xFF64748B),
  };

  String _shipmentAmountText(StockShipmentRecord shipment) {
    if (!_canSeeShipmentPrices(shipment)) return '—';
    if (shipment.totalAmount == null) return 'Не оценено';
    return '${_money(shipment.totalAmount)} ${shipment.currency}';
  }

  bool _canManageItem(StockItemRecord item) =>
      widget.canWrite || (widget.canManageItems && item.canManage);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _removeShipmentStatusNotification();
    unawaited(_notificationAudio.dispose());
    _itemsHorizontalScrollController.dispose();
    _categorySearchController.dispose();
    _inventorySearchController.dispose();
    _shipmentNameFilterController.dispose();
    _shipmentUnpFilterController.dispose();
    _shipmentDocumentFilterController.dispose();
    super.dispose();
  }

  void _removeShipmentStatusNotification() {
    _shipmentStatusNotificationTimer?.cancel();
    _shipmentStatusNotificationTimer = null;
    final notification = _shipmentStatusNotification;
    _shipmentStatusNotification = null;
    notification?.remove();
    notification?.dispose();
  }

  void _showShipmentStatusNotification({
    required String title,
    required String message,
    required Color color,
  }) {
    _removeShipmentStatusNotification();
    unawaited(_notificationAudio.play());
    final screenWidth = MediaQuery.sizeOf(context).width;
    final notification = OverlayEntry(
      builder: (context) => Positioned(
        right: 20,
        bottom: 20,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: screenWidth > 460 ? 420 : screenWidth - 40,
            ),
            child: Material(
              key: const ValueKey('shipment-status-notification'),
              color: Colors.white,
              elevation: 14,
              shadowColor: color.withAlpha(70),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: color.withAlpha(80)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: color.withAlpha(28),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.mark_chat_unread_rounded, color: color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(message),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Закрыть уведомление',
                      visualDensity: VisualDensity.compact,
                      onPressed: _removeShipmentStatusNotification,
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    _shipmentStatusNotification = notification;
    Overlay.of(context).insert(notification);
    _shipmentStatusNotificationTimer = Timer(
      const Duration(seconds: 8),
      _removeShipmentStatusNotification,
    );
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
      } else {
        final categories = await _service.listCategories();
        _categories = categories;
        _selectedCategory =
            categories
                .where((category) => category.id == _selectedCategory?.id)
                .firstOrNull ??
            categories.firstOrNull;
        if (_selectedCategory case final category?) {
          _items = await _service.listItems(category.id);
        } else {
          _items = [];
        }
        try {
          _inventoryOverview = await _service.getInventoryOverview();
          _overviewError = null;
        } catch (error) {
          _inventoryOverview = null;
          _overviewError = error;
        }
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
            : _inventoryDashboard(),
      ),
    ],
  );

  Widget _header() => Material(
    color: const Color(0xFF0F172A),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          if (_showWarehouses)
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
                  _showWarehouses ? 'Склады' : 'Складской учет',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _showWarehouses
                      ? 'Адреса и ответственные кладовщики'
                      : 'Материалы, остатки и складские операции',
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
          if (widget.canManageWarehouses && !_showWarehouses)
            IconButton(
              tooltip: 'Склады',
              color: Colors.white,
              onPressed: () {
                setState(() => _showWarehouses = true);
                _load();
              },
              icon: const Icon(Icons.warehouse_outlined),
            ),
          if (widget.canManageWarehouses && _showWarehouses)
            IconButton(
              tooltip: 'Добавить склад',
              color: AppColors.amber500,
              onPressed: () => _editWarehouse(),
              icon: const Icon(Icons.add),
            ),
          if (widget.canWrite && !_showWarehouses)
            IconButton(
              tooltip: 'Добавить категорию',
              color: AppColors.amber500,
              onPressed: () => _editCategory(),
              icon: const Icon(Icons.add),
            ),
          if (widget.canWrite && _selectedCategory != null)
            IconButton(
              tooltip: 'Редактировать категорию',
              color: Colors.white,
              onPressed: () => _editCategory(_selectedCategory),
              icon: const Icon(Icons.edit_outlined),
            ),
          if (widget.canOperate && _selectedCategory != null)
            IconButton(
              tooltip: 'Оформить приемку',
              color: AppColors.amber500,
              onPressed: _createReceipt,
              icon: const Icon(Icons.add_shopping_cart),
            ),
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

  Widget _inventoryDashboard() => LayoutBuilder(
    builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 1120;
      final mobile = constraints.maxWidth < 720;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (desktop) SizedBox(width: 248, child: _categorySidebar()),
          Expanded(
            child: _inventoryContent(
              mobile: mobile,
              showCollapsibleCategories: !desktop,
            ),
          ),
        ],
      );
    },
  );

  Widget _categorySidebar() => Container(
    decoration: const BoxDecoration(
      color: Color(0xFFF8FAFC),
      border: Border(right: BorderSide(color: Color(0xFFE2E8F0))),
    ),
    child: Material(
      color: const Color(0xFFF8FAFC),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _inventoryNavigationTiles(compact: true),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Категории материалов',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (widget.canWrite)
                  IconButton(
                    tooltip: 'Добавить категорию',
                    onPressed: () => _editCategory(),
                    icon: const Icon(Icons.add),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              controller: _categorySearchController,
              decoration: const InputDecoration(
                hintText: 'Поиск категорий',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final category in _visibleCategories)
                  _categoryNavigationTile(category),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  List<StockCategoryRecord> get _visibleCategories {
    final query = _categorySearchController.text.trim().toLowerCase();
    return _categories
        .where(
          (category) =>
              query.isEmpty || category.name.toLowerCase().contains(query),
        )
        .toList();
  }

  Widget _categoryNavigationTile(StockCategoryRecord category) {
    final selected = category.id == _selectedCategory?.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: selected ? const Color(0xFFFFF1CC) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          leading: Icon(
            selected ? Icons.folder_open_outlined : Icons.folder_outlined,
            size: 19,
            color: selected ? const Color(0xFFB45309) : const Color(0xFF64748B),
          ),
          title: Text(
            category.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${category.itemCount}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              if (widget.canWrite)
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  tooltip: 'Действия с категорией',
                  onSelected: (action) {
                    if (action == 'edit') _editCategory(category);
                    if (action == 'delete') _deleteCategory(category);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Изменить')),
                    PopupMenuItem(value: 'delete', child: Text('Удалить')),
                  ],
                ),
            ],
          ),
          onTap: () => _selectInventoryCategory(category),
        ),
      ),
    );
  }

  Widget _inventoryNavigationTiles({required bool compact}) => Column(
    children: [
      Material(
        color: const Color(0xFFFFF1CC),
        child: ListTile(
          dense: compact,
          visualDensity: VisualDensity.compact,
          selected: true,
          leading: const Icon(Icons.layers_outlined),
          title: const Text('Остатки'),
          onTap: () => setState(() => _showCategoryPanel = false),
        ),
      ),
      if (widget.canOperate)
        ListTile(
          dense: compact,
          visualDensity: VisualDensity.compact,
          leading: const Icon(Icons.south_west),
          title: const Text('Приемка'),
          onTap: _createReceipt,
        ),
    ],
  );

  void _selectInventoryCategory(StockCategoryRecord category) {
    if (_selectedCategory?.id == category.id) {
      setState(() => _showCategoryPanel = false);
      return;
    }
    setState(() {
      _selectedCategory = category;
      _showCategoryPanel = false;
      _inventoryPage = 0;
    });
    _load();
  }

  Widget _inventoryContent({
    required bool mobile,
    required bool showCollapsibleCategories,
  }) {
    final items = _filteredInventoryItems;
    final pageCount = (items.length / _inventoryPageSize).ceil();
    if (pageCount > 0 && _inventoryPage >= pageCount) {
      _inventoryPage = pageCount - 1;
    }
    final pageItems = items
        .skip(_inventoryPage * _inventoryPageSize)
        .take(_inventoryPageSize)
        .toList();
    return ListView(
      padding: EdgeInsets.all(mobile ? 12 : 18),
      children: [
        if (showCollapsibleCategories) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Категория: ${_selectedCategory?.name ?? 'не выбрана'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: _showCategoryPanel
                    ? 'Свернуть категории'
                    : 'Показать категории',
                onPressed: () =>
                    setState(() => _showCategoryPanel = !_showCategoryPanel),
                icon: Icon(_showCategoryPanel ? Icons.expand_less : Icons.menu),
              ),
            ],
          ),
          if (_showCategoryPanel)
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  _inventoryNavigationTiles(compact: true),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextField(
                      controller: _categorySearchController,
                      decoration: const InputDecoration(
                        hintText: 'Поиск категорий',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final category in _visibleCategories)
                          _categoryNavigationTile(category),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (_overviewError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MaterialBanner(
              content: Text(
                'Не удалось загрузить сводные показатели: $_overviewError',
              ),
              actions: [
                TextButton(onPressed: _load, child: const Text('Повторить')),
              ],
            ),
          ),
        _inventorySummaryCards(mobile),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Остатки: ${_selectedCategory?.name ?? 'все категории'}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
            ),
            if (widget.canOperate)
              FilledButton.tonalIcon(
                onPressed: _createReceipt,
                icon: const Icon(Icons.south_west),
                label: const Text('Приемка'),
              ),
            if (widget.canManageItems || widget.canWrite)
              FilledButton.icon(
                onPressed: _selectedCategory == null
                    ? null
                    : () => _editStockItem(),
                icon: const Icon(Icons.add),
                label: const Text('Новая позиция'),
              ),
          ],
        ),
        if (_selectedCategory == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                'Создайте категорию материалов, чтобы вести остатки.',
              ),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: mobile ? double.infinity : 360,
              child: TextField(
                key: const ValueKey('inventory-search'),
                controller: _inventorySearchController,
                decoration: InputDecoration(
                  hintText: 'Поиск по названию и характеристикам',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _inventorySearchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Очистить поиск',
                          onPressed: () {
                            _inventorySearchController.clear();
                            setState(() => _inventoryPage = 0);
                          },
                          icon: const Icon(Icons.close),
                        ),
                  isDense: true,
                ),
                onChanged: (_) => setState(() => _inventoryPage = 0),
              ),
            ),
            SizedBox(
              width: mobile ? double.infinity : 190,
              child: DropdownButtonFormField<String>(
                key: ValueKey(_inventoryPresenceFilter),
                initialValue: _inventoryPresenceFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Наличие',
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('Все позиции')),
                  DropdownMenuItem(
                    value: 'IN_STOCK',
                    child: Text('Есть остаток'),
                  ),
                  DropdownMenuItem(value: 'EMPTY', child: Text('Нет остатка')),
                ],
                onChanged: (value) => setState(() {
                  _inventoryPresenceFilter = value ?? 'ALL';
                  _inventoryPage = 0;
                }),
              ),
            ),
            Text(
              '${items.length} позиций',
              style: const TextStyle(
                color: Color(0xFF475569),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_selectedCategory == null)
          const SizedBox.shrink()
        else if (pageItems.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('По выбранным условиям позиции не найдены'),
              ),
            ),
          )
        else if (mobile)
          for (final item in pageItems) _stockItemCard(item)
        else
          _stockItemTable(pageItems),
        if (items.isNotEmpty) _inventoryPagination(items.length),
        const SizedBox(height: 14),
        _inventoryMovementJournal(mobile),
      ],
    );
  }

  Widget _inventorySummaryCards(bool mobile) {
    final overview = _inventoryOverview;
    final quantityText = overview == null || overview.unitTotals.isEmpty
        ? '—'
        : overview.unitTotals.entries
              .map(
                (entry) =>
                    '${_formatInventoryQuantity(entry.value)} ${entry.key}',
              )
              .join(' · ');
    final cards = [
      _summaryCard(
        'Позиции на складе',
        overview?.positions.toString() ?? '—',
        Icons.inventory_2_outlined,
        const Color(0xFFFFF1CC),
        const Color(0xFFD97706),
      ),
      _summaryCard(
        'Общий остаток',
        quantityText,
        Icons.widgets_outlined,
        const Color(0xFFE6F4EA),
        const Color(0xFF16834A),
      ),
      _summaryCard(
        'Движений за месяц',
        overview?.movementCountThisMonth.toString() ?? '—',
        Icons.swap_horiz,
        const Color(0xFFE8F1FF),
        const Color(0xFF2563EB),
      ),
      _summaryCard(
        'Нет остатка',
        overview?.problemItemCount.toString() ?? '—',
        Icons.warning_amber_outlined,
        const Color(0xFFF3E8FF),
        const Color(0xFF9333EA),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final card in cards)
            SizedBox(
              width: mobile
                  ? (constraints.maxWidth - 10) / 2
                  : (constraints.maxWidth - 30) / 4,
              child: card,
            ),
        ],
      ),
    );
  }

  Widget _summaryCard(
    String title,
    String value,
    IconData icon,
    Color tint,
    Color accent,
  ) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  List<StockItemRecord> get _filteredInventoryItems {
    final query = _inventorySearchController.text.trim().toLowerCase();
    return _items.where((item) {
      final quantity = double.tryParse(item.quantity) ?? 0;
      final matchesPresence = switch (_inventoryPresenceFilter) {
        'IN_STOCK' => quantity > 0,
        'EMPTY' => quantity <= 0,
        _ => true,
      };
      final matchesQuery =
          query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          item.attributes.entries.any(
            (entry) =>
                '${entry.key} ${entry.value} ${item.attributeUnits[entry.key] ?? ''}'
                    .toLowerCase()
                    .contains(query),
          );
      return matchesPresence && matchesQuery;
    }).toList();
  }

  Widget _inventoryPagination(int total) {
    final first = total == 0 ? 0 : _inventoryPage * _inventoryPageSize + 1;
    final last = ((_inventoryPage + 1) * _inventoryPageSize).clamp(0, total);
    final lastPage = (total / _inventoryPageSize).ceil() - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Показывать по:'),
          SizedBox(
            width: 82,
            child: DropdownButtonFormField<int>(
              initialValue: _inventoryPageSize,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true),
              items: const [
                DropdownMenuItem(value: 10, child: Text('10')),
                DropdownMenuItem(value: 25, child: Text('25')),
                DropdownMenuItem(value: 50, child: Text('50')),
              ],
              onChanged: (value) => setState(() {
                _inventoryPageSize = value ?? 25;
                _inventoryPage = 0;
              }),
            ),
          ),
          Text('$first–$last из $total'),
          IconButton(
            tooltip: 'Предыдущая страница',
            onPressed: _inventoryPage > 0
                ? () => setState(() => _inventoryPage--)
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Следующая страница',
            onPressed: _inventoryPage < lastPage
                ? () => setState(() => _inventoryPage++)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  String _formatInventoryQuantity(String value) {
    final quantity = double.tryParse(value);
    if (quantity == null) return value;
    return quantity == quantity.roundToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');
  }

  Widget _inventoryMovementJournal(bool mobile) {
    final movements = _inventoryOverview?.movements ?? const [];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Последние складские операции',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            if (_overviewError != null)
              const Text('Журнал операций недоступен. Повторите загрузку.')
            else if (movements.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('Операций пока нет'),
              )
            else if (mobile)
              for (final movement in movements) _inventoryMovementCard(movement)
            else
              _inventoryMovementTable(movements),
          ],
        ),
      ),
    );
  }

  Widget _inventoryMovementCard(StockInventoryMovement movement) {
    final isReceipt = movement.type == 'RECEIPT';
    final isShipment = movement.type == 'SHIPMENT';
    final color = isReceipt
        ? const Color(0xFF15803D)
        : isShipment
        ? const Color(0xFFDC2626)
        : const Color(0xFFD97706);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: isReceipt
            ? const Color(0xFFF0FDF4)
            : isShipment
            ? const Color(0xFFFEF2F2)
            : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(isReceipt ? Icons.south_west : Icons.north_east, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  movement.itemName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${isReceipt
                      ? 'Приемка'
                      : isShipment
                      ? 'Отгрузка'
                      : 'Списание'} · ${movement.categoryName} · ${_formatMovementDate(movement.occurredAt)} · № ${movement.warehouseNumber}',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${isReceipt ? '+' : '−'}${_formatInventoryQuantity(movement.quantity)} ${movement.unit}',
            style: TextStyle(color: color, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _inventoryMovementTable(
    List<StockInventoryMovement> movements,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: DataTable(
      headingRowHeight: 38,
      dataRowMinHeight: 42,
      dataRowMaxHeight: 48,
      columns: const [
        DataColumn(label: Text('Дата и время')),
        DataColumn(label: Text('Операция')),
        DataColumn(label: Text('Позиция')),
        DataColumn(label: Text('Количество')),
        DataColumn(label: Text('Склад')),
        DataColumn(label: Text('Документ')),
      ],
      rows: [
        for (final movement in movements)
          DataRow(
            cells: [
              DataCell(Text(_formatMovementDate(movement.occurredAt))),
              DataCell(_movementTypeChip(movement.type)),
              DataCell(Text('${movement.itemName} · ${movement.categoryName}')),
              DataCell(
                Text(
                  '${movement.type == 'RECEIPT' ? '+' : '−'}${_formatInventoryQuantity(movement.quantity)} ${movement.unit}',
                  style: TextStyle(
                    color: movement.type == 'RECEIPT'
                        ? const Color(0xFF15803D)
                        : movement.type == 'SHIPMENT'
                        ? const Color(0xFFDC2626)
                        : const Color(0xFFD97706),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              DataCell(Text('№ ${movement.warehouseNumber}')),
              DataCell(
                Text(
                  movement.documentNumber.isEmpty
                      ? '—'
                      : movement.documentNumber,
                ),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _movementTypeChip(String type) {
    final isReceipt = type == 'RECEIPT';
    final isShipment = type == 'SHIPMENT';
    final color = isReceipt
        ? const Color(0xFF15803D)
        : isShipment
        ? const Color(0xFFDC2626)
        : const Color(0xFFB45309);
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: Icon(
        isReceipt ? Icons.south_west : Icons.north_east,
        color: color,
        size: 15,
      ),
      label: Text(
        isReceipt
            ? 'Приемка'
            : isShipment
            ? 'Отгрузка'
            : 'Списание',
      ),
      labelStyle: TextStyle(color: color, fontSize: 11),
      backgroundColor: isReceipt
          ? const Color(0xFFE6F4EA)
          : isShipment
          ? const Color(0xFFFEE2E2)
          : const Color(0xFFFFF1CC),
      side: BorderSide.none,
    );
  }

  String _formatMovementDate(String value) {
    if (value.isEmpty) return '—';
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return value;
    return '${_dateOnly(date)} ${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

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
              if (_canManageItem(item)) _stockItemActions(item),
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

  Widget _stockItemTable(List<StockItemRecord> items) {
    final keysInItems = _items.expand((item) => item.attributes.keys).toSet();
    final normalizedCategory = (_selectedCategory?.name ?? '')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toLowerCase();
    final categoryOrder = switch (normalizedCategory) {
      'арматура' => ['Марка', 'Стандарт', 'Диаметр'],
      'труба' ||
      'трубы' ||
      'трубы малого диаметра' ||
      'труба электросварная' ||
      'труба б/у' ||
      'спецтрубы' => [
        'Диаметр',
        'Толщина стенки',
        'Длина',
        'Марка',
        'Стандарт',
      ],
      'балка' => ['Тип профиля', 'Номер', 'Стандарт', 'Марка'],
      _ => _categoryParameters(
        _selectedCategory?.name ?? '',
      ).map((parameter) => parameter.name).toList(),
    };
    final attributeKeys = [
      ...categoryOrder.where(keysInItems.contains),
      ...keysInItems.where((key) => !categoryOrder.contains(key)).toList()
        ..sort(),
    ];
    return Card(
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
              const DataColumn(label: Text('Наименование позиции')),
              for (final key in attributeKeys) DataColumn(label: Text(key)),
              const DataColumn(label: Text('Остаток')),
              const DataColumn(label: Text('Ед. изм.')),
              const DataColumn(label: Text('Склады')),
              if (widget.canManageItems || widget.canWrite)
                const DataColumn(label: Text('Действия')),
            ],
            rows: [
              for (final item in items)
                DataRow(
                  cells: [
                    DataCell(Text(item.name)),
                    for (final key in attributeKeys)
                      DataCell(
                        Text(
                          [
                            item.attributes[key] ?? '—',
                            if ((item.attributeUnits[key] ?? '').isNotEmpty)
                              item.attributeUnits[key]!,
                          ].join(' '),
                        ),
                      ),
                    DataCell(
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: (double.tryParse(item.quantity) ?? 0) > 0
                              ? const Color(0xFFE6F4EA)
                              : const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          child: Text(
                            _formatInventoryQuantity(item.quantity),
                            style: TextStyle(
                              color: (double.tryParse(item.quantity) ?? 0) > 0
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFB91C1C),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    DataCell(Text(item.unit)),
                    DataCell(
                      Text(
                        item.warehouseQuantities.isEmpty
                            ? '—'
                            : item.warehouseQuantities,
                      ),
                    ),
                    if (widget.canManageItems || widget.canWrite)
                      DataCell(
                        _canManageItem(item)
                            ? _stockItemActions(item)
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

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
      item.issueCount == 0 &&
      item.shipmentCount == 0 &&
      (double.tryParse(item.quantity) ?? 0) <= 0 &&
      (_isAssignedStorekeeper ? item.canManage : item.balanceCount == 0);

  Widget _responsiveFormFields(
    List<Widget> fields, {
    int desktopColumns = 2,
    bool compact = false,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 600 ? desktopColumns : 1;
      final spacing = compact ? 8.0 : 12.0;
      final fieldWidth = columns == 1
          ? constraints.maxWidth
          : (constraints.maxWidth - spacing * (columns - 1)) / columns;
      return Padding(
        padding: EdgeInsets.only(bottom: compact ? 4 : 8),
        child: Wrap(
          spacing: spacing,
          runSpacing: compact ? 6 : 10,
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
    bool compact = false,
  }) => Container(
    width: double.infinity,
    margin: EdgeInsets.only(top: compact ? 8 : 14, bottom: compact ? 4 : 8),
    padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 6 : 10),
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

  Widget _stockFormDialog(Widget dialog, {bool compact = false}) {
    final theme = Theme.of(context);
    const labelStyle = TextStyle(
      color: Color(0xFF78350F),
      backgroundColor: Color(0xFFFFF1CC),
      fontWeight: FontWeight.w600,
    );
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          labelStyle: compact
              ? const TextStyle(
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w600,
                )
              : labelStyle,
          floatingLabelStyle: compact
              ? const TextStyle(
                  color: Color(0xFF334155),
                  fontWeight: FontWeight.w600,
                )
              : labelStyle,
          isDense: compact ? true : null,
          contentPadding: compact
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
              : null,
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
            if (_canCreateShipment) ...[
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
    final warehouseNumbers =
        _shipments
            .map((shipment) => shipment.warehouseNumber)
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final storekeepers =
        _shipments
            .map((shipment) => shipment.storekeeperName)
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final shipments = _filteredShipments(warehouseNumbers, storekeepers);

    return Column(
      children: [
        if (_canCreateShipment)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _createShipment,
                icon: const Icon(Icons.add),
                label: const Text('Создать отгрузку'),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: _shipmentFilters(
            warehouseNumbers: warehouseNumbers,
            storekeepers: storekeepers,
            visibleCount: shipments.length,
          ),
        ),
        _shipmentTableHeader(),
        Expanded(
          child: shipments.isEmpty
              ? const Center(child: Text('По выбранным фильтрам отгрузок нет.'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: _shipmentListItems(shipments),
                ),
        ),
      ],
    );
  }

  List<Widget> _shipmentListItems(List<StockShipmentRecord> shipments) {
    if (_shipmentGroupBy == 'none') {
      return [for (final shipment in shipments) _shipmentListItem(shipment)];
    }
    final groups = <String, List<StockShipmentRecord>>{};
    for (final shipment in shipments) {
      final key = switch (_shipmentGroupBy) {
        'warehouse' => shipment.warehouseNumber,
        'recipient' => shipment.counterpartyName,
        _ => shipment.shipmentDate,
      };
      groups.putIfAbsent(key, () => []).add(shipment);
    }
    return [
      for (final entry in groups.entries) ...[
        _shipmentGroupHeader(entry.key, entry.value),
        for (final shipment in entry.value) _shipmentListItem(shipment),
      ],
    ];
  }

  Widget _shipmentGroupHeader(
    String value,
    List<StockShipmentRecord> shipments,
  ) {
    final title = switch (_shipmentGroupBy) {
      'warehouse' => 'Склад № $value',
      'recipient' => value,
      _ => _shipmentDate(value),
    };
    final total = shipments.fold<double>(
      0,
      (sum, shipment) =>
          sum + (double.tryParse(shipment.totalAmount ?? '') ?? 0),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 6, top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFDBEAFE),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          Icon(
            switch (_shipmentGroupBy) {
              'warehouse' => Icons.warehouse_outlined,
              'recipient' => Icons.person_outline,
              _ => Icons.calendar_today_outlined,
            },
            size: 18,
            color: Colors.blue.shade800,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: Colors.blue.shade900,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            _isAssignedStorekeeper
                ? '${shipments.length} отгр.'
                : shipments.any((shipment) => shipment.totalAmount == null)
                ? '${shipments.length} отгр. · Есть неоцененные'
                : '${shipments.length} отгр. · ${_money(total.toString())} BYN',
            style: TextStyle(
              color: Colors.blue.shade900,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _shipmentListItem(StockShipmentRecord shipment) {
    final isExpanded = _expandedShipmentIds.contains(shipment.id);
    return Column(
      children: [
        _shipmentCompactRow(shipment, isExpanded: isExpanded),
        if (isExpanded) ...[
          const SizedBox(height: 4),
          _shipmentCard(shipment, showActions: false),
        ],
      ],
    );
  }

  Widget _shipmentTableHeader() => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 1000) return const SizedBox.shrink();
      const headingStyle = TextStyle(
        color: Color(0xFF475569),
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.3,
      );
      return Padding(
        padding: const EdgeInsets.fromLTRB(62, 8, 30, 4),
        child: Row(
          children: const [
            Expanded(flex: 2, child: Text('№ ОТГРУЗКИ', style: headingStyle)),
            Expanded(flex: 3, child: Text('ПОЛУЧАТЕЛЬ', style: headingStyle)),
            Expanded(flex: 3, child: Text('ПЕРЕВОЗЧИК', style: headingStyle)),
            Expanded(flex: 2, child: Text('СУММА', style: headingStyle)),
            Expanded(flex: 2, child: Text('ОПЛАТА', style: headingStyle)),
            Expanded(flex: 3, child: Text('ПОЗИЦИИ', style: headingStyle)),
            SizedBox(width: 132),
          ],
        ),
      );
    },
  );

  List<StockShipmentRecord> _filteredShipments(
    List<String> warehouseNumbers,
    List<String> storekeepers,
  ) {
    final warehouseFilter = warehouseNumbers.contains(_shipmentWarehouseFilter)
        ? _shipmentWarehouseFilter
        : '';
    final storekeeperFilter = storekeepers.contains(_shipmentStorekeeperFilter)
        ? _shipmentStorekeeperFilter
        : '';
    final nameFilter = _shipmentNameFilterController.text.trim().toLowerCase();
    final unpFilter = _shipmentUnpFilterController.text.trim().toLowerCase();
    final documentFilter = _shipmentDocumentFilterController.text
        .trim()
        .toLowerCase();
    final shipments = _shipments.where((shipment) {
      if (warehouseFilter.isNotEmpty &&
          shipment.warehouseNumber != warehouseFilter) {
        return false;
      }
      if (storekeeperFilter.isNotEmpty &&
          shipment.storekeeperName != storekeeperFilter) {
        return false;
      }
      if (nameFilter.isNotEmpty &&
          !shipment.counterpartyName.toLowerCase().contains(nameFilter)) {
        return false;
      }
      if (unpFilter.isNotEmpty &&
          !shipment.counterpartyUnp.toLowerCase().contains(unpFilter)) {
        return false;
      }
      if (documentFilter.isNotEmpty &&
          !shipment.ttnNumber.toLowerCase().contains(documentFilter) &&
          !shipment.documents.any(
            (document) =>
                document.number.toLowerCase().contains(documentFilter),
          )) {
        return false;
      }
      return true;
    }).toList();

    shipments.sort((first, second) {
      final result = _shipmentSortBy == 'date'
          ? first.shipmentDate.compareTo(second.shipmentDate)
          : first.shipmentNumber.compareTo(second.shipmentNumber);
      return _shipmentSortDescending ? -result : result;
    });
    return shipments;
  }

  Widget _shipmentFilters({
    required List<String> warehouseNumbers,
    required List<String> storekeepers,
    required int visibleCount,
  }) => Card(
    color: const Color(0xFFF1F5F9),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.filter_list, color: Color(0xFF334155)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Фильтры и сортировка',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '$visibleCount из ${_shipments.length}',
                style: const TextStyle(
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                tooltip: 'Обновить отгрузки',
                onPressed: _load,
                icon: const Icon(Icons.refresh),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Сбросить фильтры и сортировку',
                onPressed: _resetShipmentFilters,
                icon: const Icon(Icons.filter_alt_off_outlined),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                SizedBox(
                  width: 210,
                  child: TextField(
                    key: const ValueKey('shipment-name-filter'),
                    controller: _shipmentNameFilterController,
                    decoration: const InputDecoration(
                      labelText: 'Наименование получателя',
                      prefixIcon: Icon(Icons.person_search_outlined),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 170,
                  child: TextField(
                    key: const ValueKey('shipment-unp-filter'),
                    controller: _shipmentUnpFilterController,
                    decoration: const InputDecoration(
                      labelText: 'УНП',
                      prefixIcon: Icon(Icons.badge_outlined),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 190,
                  child: TextField(
                    key: const ValueKey('shipment-document-filter'),
                    controller: _shipmentDocumentFilterController,
                    decoration: const InputDecoration(
                      labelText: 'Накладная / ТТН',
                      prefixIcon: Icon(Icons.receipt_long_outlined),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 190,
                  child: _shipmentFilterDropdown(
                    label: 'Склад',
                    value: warehouseNumbers.contains(_shipmentWarehouseFilter)
                        ? _shipmentWarehouseFilter
                        : '',
                    options: warehouseNumbers,
                    onChanged: (value) =>
                        setState(() => _shipmentWarehouseFilter = value ?? ''),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 210,
                  child: _shipmentFilterDropdown(
                    label: 'Кладовщик',
                    value: storekeepers.contains(_shipmentStorekeeperFilter)
                        ? _shipmentStorekeeperFilter
                        : '',
                    options: storekeepers,
                    onChanged: (value) => setState(
                      () => _shipmentStorekeeperFilter = value ?? '',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 240,
                  child: Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(_shipmentSortBy),
                          initialValue: _shipmentSortBy,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Сортировать по',
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'number',
                              child: Text('Номеру отгрузки'),
                            ),
                            DropdownMenuItem(
                              value: 'date',
                              child: Text('Дате отгрузки'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _shipmentSortBy = value);
                            }
                          },
                        ),
                      ),
                      IconButton(
                        tooltip: _shipmentSortDescending
                            ? 'По убыванию'
                            : 'По возрастанию',
                        onPressed: () => setState(
                          () => _shipmentSortDescending =
                              !_shipmentSortDescending,
                        ),
                        icon: Icon(
                          _shipmentSortDescending
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 210,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(_shipmentGroupBy),
                    initialValue: _shipmentGroupBy,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Группировать',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'date', child: Text('По дате')),
                      DropdownMenuItem(
                        value: 'warehouse',
                        child: Text('По складу'),
                      ),
                      DropdownMenuItem(
                        value: 'recipient',
                        child: Text('По получателю'),
                      ),
                      DropdownMenuItem(
                        value: 'none',
                        child: Text('Без группировки'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _shipmentGroupBy = value);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _shipmentFilterDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) => DropdownButtonFormField<String>(
    key: ValueKey('$label:$value:${options.join('|')}'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, isDense: true),
    items: [
      DropdownMenuItem(value: '', child: Text('Все: $label')),
      for (final option in options)
        DropdownMenuItem(value: option, child: Text(option)),
    ],
    onChanged: onChanged,
  );

  void _resetShipmentFilters() {
    setState(() {
      _shipmentNameFilterController.clear();
      _shipmentUnpFilterController.clear();
      _shipmentDocumentFilterController.clear();
      _shipmentWarehouseFilter = '';
      _shipmentStorekeeperFilter = '';
      _shipmentSortBy = 'number';
      _shipmentSortDescending = true;
      _shipmentGroupBy = 'date';
      _expandedShipmentIds.clear();
    });
  }

  Widget _shipmentCompactRow(
    StockShipmentRecord shipment, {
    required bool isExpanded,
  }) {
    final waybill = shipment.documents.where(
      (document) => document.type == 'WAYBILL',
    );
    final firstWaybill = waybill.isEmpty ? null : waybill.first;
    final firstLine = shipment.lines.isEmpty ? null : shipment.lines.first;
    final payment =
        _shipmentPaymentMethods[shipment.paymentMethod] ??
        shipment.paymentMethod;
    final carrierSummary = [
      if (shipment.vehicleNumber.isNotEmpty) shipment.vehicleNumber,
      if (shipment.driverName.isNotEmpty) shipment.driverName,
      if (shipment.ttnNumber.isNotEmpty)
        'ТТН ${shipment.ttnNumber}'
      else if (firstWaybill != null)
        'ТТН ${firstWaybill.number}',
    ].join(' · ');

    Widget cell(String label, String value, {Color? color}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color ?? const Color(0xFF0F172A),
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );

    final actions = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_canSeeShipmentPrices(shipment))
            IconButton(
              tooltip: 'Печать ТТН-1 (проект)',
              visualDensity: VisualDensity.compact,
              onPressed: () => _printShipmentTtn(shipment),
              icon: const Icon(Icons.print_outlined, color: Color(0xFF475569)),
            ),
          if (_canEditShipment(shipment))
            IconButton(
              tooltip: 'Изменить отгрузку',
              visualDensity: VisualDensity.compact,
              onPressed: () => _createShipment(shipment),
              icon: const Icon(Icons.edit_outlined, color: Color(0xFF1D4ED8)),
            ),
          if (_canOperateShipment(shipment))
            IconButton(
              tooltip: 'Удалить отгрузку',
              visualDensity: VisualDensity.compact,
              onPressed: () => _deleteShipment(shipment),
              icon: const Icon(Icons.delete_outline, color: Color(0xFFB91C1C)),
            ),
          if (_canCheckShipment(shipment))
            IconButton(
              tooltip: 'Сверить позиции',
              visualDensity: VisualDensity.compact,
              onPressed: () => _checkShipment(shipment),
              icon: const Icon(
                Icons.checklist_outlined,
                color: Color(0xFFB45309),
              ),
            ),
          if (_canPriceShipment(shipment))
            IconButton(
              tooltip: 'Указать цены',
              visualDensity: VisualDensity.compact,
              onPressed: () => _priceShipment(shipment),
              icon: const Icon(
                Icons.price_change_outlined,
                color: Color(0xFF15803D),
              ),
            ),
        ],
      ),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 5),
      clipBehavior: Clip.antiAlias,
      color: _shipmentStatusColor(shipment.status).withAlpha(30),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isExpanded
              ? const Color(0xFF60A5FA)
              : _shipmentStatusColor(shipment.status).withAlpha(110),
        ),
      ),
      child: InkWell(
        onTap: () => setState(() {
          if (isExpanded) {
            _expandedShipmentIds.remove(shipment.id);
          } else {
            _expandedShipmentIds.add(shipment.id);
          }
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final toggle = IconButton(
                tooltip: isExpanded
                    ? 'Скрыть детали отгрузки'
                    : 'Показать детали отгрузки',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  if (isExpanded) {
                    _expandedShipmentIds.remove(shipment.id);
                  } else {
                    _expandedShipmentIds.add(shipment.id);
                  }
                }),
                icon: Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: const Color(0xFF1D4ED8),
                ),
              );
              final numberCell = cell(
                '№ ${shipment.shipmentNumber.toString().padLeft(6, '0')}',
                '${_shipmentDate(shipment.shipmentDate)} · '
                    '${_shipmentStatusLabel(shipment.status)}',
                color: _shipmentStatusColor(shipment.status),
              );
              final recipientCell = cell(
                'ПОЛУЧАТЕЛЬ',
                shipment.counterpartyName,
              );
              final carrierCell = cell(
                'ПЕРЕВОЗЧИК · ТТН',
                carrierSummary.isEmpty ? 'Не указан' : carrierSummary,
                color: const Color(0xFF166534),
              );
              final totalCell = cell(
                'СУММА',
                _shipmentAmountText(shipment),
                color: const Color(0xFF15803D),
              );
              final paymentCell = cell('ОПЛАТА', payment);
              final linesCell = cell(
                'ПОЗИЦИИ · ${_shipmentRecordQuantitySummary(shipment.lines)}',
                firstLine == null
                    ? 'Нет позиций'
                    : '${firstLine.itemName} · ${firstLine.quantity} ${firstLine.unit}'
                          '${shipment.lines.length > 1 ? ' + ещё ${shipment.lines.length - 1}' : ''}',
                color: const Color(0xFF92400E),
              );

              if (constraints.maxWidth >= 1000) {
                return Row(
                  children: [
                    SizedBox(width: 32, child: toggle),
                    Expanded(flex: 2, child: numberCell),
                    Expanded(flex: 3, child: recipientCell),
                    Expanded(flex: 3, child: carrierCell),
                    Expanded(flex: 2, child: totalCell),
                    Expanded(flex: 2, child: paymentCell),
                    Expanded(flex: 3, child: linesCell),
                    SizedBox(width: 192, child: actions),
                  ],
                );
              }
              final cellWidth = (constraints.maxWidth - 48)
                  .clamp(180.0, 260.0)
                  .toDouble();
              return Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  toggle,
                  SizedBox(width: cellWidth, child: numberCell),
                  SizedBox(width: cellWidth, child: recipientCell),
                  SizedBox(width: cellWidth, child: carrierCell),
                  SizedBox(width: cellWidth, child: totalCell),
                  SizedBox(width: cellWidth, child: paymentCell),
                  SizedBox(width: cellWidth, child: linesCell),
                  actions,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _shipmentCard(
    StockShipmentRecord shipment, {
    bool showActions = true,
  }) {
    final shipmentInfo = _shipmentColumn(
      color: const Color(0xFFEFF6FF),
      title: 'Отгрузка',
      titleColor: Colors.blue.shade800,
      icon: Icons.local_shipping_outlined,
      children: [
        Text(
          '№ ${shipment.shipmentNumber.toString().padLeft(6, '0')}',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: Colors.blue.shade900,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        _shipmentInfoChip(
          Icons.calendar_month_outlined,
          shipment.shipmentDate,
          color: Colors.blue.shade800,
          emphasize: true,
        ),
        const SizedBox(height: 7),
        _shipmentInfoChip(
          Icons.sync_alt_outlined,
          _shipmentStatusLabel(shipment.status),
          color: _shipmentStatusColor(shipment.status),
          emphasize: true,
        ),
        const SizedBox(height: 7),
        _shipmentInfoChip(
          Icons.warehouse_outlined,
          'Склад № ${shipment.warehouseNumber}',
          color: Colors.blue.shade800,
        ),
        const SizedBox(height: 7),
        _shipmentInfoChip(
          Icons.badge_outlined,
          shipment.storekeeperName,
          color: Colors.blue.shade800,
        ),
      ],
    );
    final recipient = _shipmentColumn(
      color: const Color(0xFFF1F5F9),
      title: 'Получатель',
      titleColor: const Color(0xFF334155),
      icon: Icons.person_outline,
      children: [
        Text(
          shipment.counterpartyName,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: const Color(0xFF0F172A),
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 5),
        _shipmentInfoChip(
          Icons.badge_outlined,
          'УНП: ${shipment.counterpartyUnp.isEmpty ? '—' : shipment.counterpartyUnp}',
          color: const Color(0xFF475569),
          emphasize: true,
        ),
        if (shipment.counterpartyContactPerson.isNotEmpty) ...[
          const SizedBox(height: 7),
          _shipmentInfoChip(
            Icons.person_pin_outlined,
            shipment.counterpartyContactPerson,
            color: const Color(0xFF475569),
          ),
        ],
        const SizedBox(height: 7),
        _shipmentInfoChip(
          Icons.phone_outlined,
          shipment.counterpartyPhone.isEmpty
              ? 'Телефон не указан'
              : shipment.counterpartyPhone,
          color: const Color(0xFF475569),
        ),
      ],
    );
    final carrier = _shipmentColumn(
      color: const Color(0xFFECFDF3),
      title: 'Перевозчик',
      titleColor: const Color(0xFF166534),
      icon: Icons.local_shipping_outlined,
      children: [
        _shipmentInfoChip(
          Icons.directions_car_outlined,
          shipment.vehicleNumber.isEmpty
              ? 'Номер авто не указан'
              : shipment.vehicleNumber,
          color: const Color(0xFF166534),
          emphasize: true,
        ),
        const SizedBox(height: 7),
        _shipmentInfoChip(
          Icons.person_pin_outlined,
          shipment.driverName.isEmpty
              ? 'Водитель не указан'
              : shipment.driverName,
          color: const Color(0xFF166534),
          emphasize: true,
        ),
        if (shipment.ttnNumber.isNotEmpty) ...[
          const SizedBox(height: 7),
          _shipmentInfoChip(
            Icons.receipt_long_outlined,
            'ТТН № ${shipment.ttnNumber}',
            color: const Color(0xFF166534),
            emphasize: true,
          ),
        ],
        for (final document in shipment.documents.where(
          (document) => document.type == 'WAYBILL',
        )) ...[
          const SizedBox(height: 7),
          _shipmentInfoChip(
            Icons.receipt_long_outlined,
            'ТТН № ${document.number}'
            '${document.documentDate.isEmpty ? '' : ' · ${_shipmentDate(document.documentDate)}'}',
            color: const Color(0xFF166534),
            emphasize: true,
          ),
        ],
        if (shipment.ttnNumber.isEmpty &&
            !shipment.documents.any(
              (document) => document.type == 'WAYBILL',
            )) ...[
          const SizedBox(height: 7),
          _shipmentInfoChip(
            Icons.receipt_long_outlined,
            'ТТН не указана',
            color: const Color(0xFF166534),
          ),
        ],
      ],
    );
    final lines = _shipmentColumn(
      color: const Color(0xFFFFFBEB),
      title: 'Позиции отгрузки',
      titleColor: const Color(0xFF92400E),
      icon: Icons.inventory_2_outlined,
      titleTrailing: Text(
        '${shipment.lines.length} поз.',
        style: const TextStyle(
          color: Color(0xFF92400E),
          fontWeight: FontWeight.w700,
        ),
      ),
      children: [
        for (final line in shipment.lines.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    line.itemName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${line.quantity} ${line.unit}'),
                if (_canSeeShipmentPrices(shipment)) ...[
                  const SizedBox(width: 12),
                  Text(
                    line.lineTotal == null
                        ? 'Не оценено'
                        : '${_money(line.lineTotal)} ${shipment.currency}',
                    style: const TextStyle(
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (shipment.lines.length > 3)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Еще ${shipment.lines.length - 3} позиций',
              style: TextStyle(color: Colors.brown.shade700),
            ),
          ),
        const Divider(height: 18),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            _shipmentSummaryChip(
              Icons.scale_outlined,
              _shipmentRecordQuantitySummary(shipment.lines),
            ),
            if (_canSeeShipmentPrices(shipment))
              _shipmentSummaryChip(
                Icons.payments_outlined,
                _shipmentAmountText(shipment),
                emphasized: true,
              ),
          ],
        ),
        if (shipment.status == 'CORRECTION_REQUESTED') ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Запрос кладовщика на корректировку',
                  style: TextStyle(
                    color: Color(0xFFB91C1C),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                for (final line in shipment.lines)
                  Text(
                    '${line.itemName}: план ${line.quantity} ${line.unit}, '
                    'фактически ${line.checkedQuantity ?? '—'} ${line.unit}',
                    style: const TextStyle(color: Color(0xFF7F1D1D)),
                  ),
              ],
            ),
          ),
        ],
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: Colors.blue.shade800,
              ),
              const Text(
                'Способ оплаты:',
                style: TextStyle(
                  color: Color(0xFF1E3A8A),
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                _shipmentPaymentMethods[shipment.paymentMethod] ??
                    shipment.paymentMethod,
                style: TextStyle(
                  color: Colors.blue.shade900,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        if (shipment.documents.any(
          (document) => document.type != 'WAYBILL',
        )) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final document in shipment.documents.where(
                (document) => document.type != 'WAYBILL',
              ))
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.description_outlined, size: 16),
                  label: Text(
                    '${_shipmentDocumentTypes[document.type] ?? document.type} № ${document.number}'
                    '${document.documentDate.isEmpty ? '' : ' · ${_shipmentDate(document.documentDate)}'}',
                  ),
                ),
            ],
          ),
        ],
      ],
    );
    final actions = !showActions
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_canSeeShipmentPrices(shipment))
                _shipmentSummaryChip(
                  Icons.payments_outlined,
                  _shipmentAmountText(shipment),
                  emphasized: true,
                ),
              if (_canEditShipment(shipment))
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _createShipment(shipment),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(
                    shipment.status == 'CORRECTION_REQUESTED'
                        ? 'Скорректировать'
                        : 'Изменить',
                  ),
                ),
              if (_canCheckShipment(shipment))
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.amber.shade800,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _checkShipment(shipment),
                  icon: const Icon(Icons.checklist_outlined),
                  label: const Text('Сверить позиции'),
                ),
              if (_canOperateShipment(shipment))
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _deleteShipment(shipment),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Удалить'),
                ),
              if (_canPriceShipment(shipment))
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _priceShipment(shipment),
                  icon: const Icon(Icons.price_change_outlined),
                  label: const Text('Указать цены'),
                ),
              if (!_canOperateShipment(shipment) &&
                  !_canPriceShipment(shipment))
                const Text(
                  'Только просмотр',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
            ],
          );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      color: _shipmentStatusColor(shipment.status).withAlpha(30),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: _shipmentStatusColor(shipment.status).withAlpha(110),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.hasBoundedWidth && constraints.maxWidth >= 1100) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: shipmentInfo),
                    const SizedBox(width: 10),
                    Expanded(flex: 3, child: recipient),
                    const SizedBox(width: 10),
                    Expanded(flex: 3, child: carrier),
                    const SizedBox(width: 10),
                    Expanded(flex: 5, child: lines),
                    if (showActions) ...[
                      const SizedBox(width: 10),
                      SizedBox(width: 145, child: Center(child: actions)),
                    ],
                  ],
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                shipmentInfo,
                const SizedBox(height: 8),
                recipient,
                const SizedBox(height: 8),
                carrier,
                const SizedBox(height: 8),
                lines,
                if (showActions) ...[const SizedBox(height: 8), actions],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _shipmentColumn({
    required Color color,
    required Color titleColor,
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? titleTrailing,
  }) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: titleColor),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            ?titleTrailing,
          ],
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );

  Widget _shipmentInfoChip(
    IconData icon,
    String label, {
    Color color = Colors.blue,
    bool emphasize = false,
  }) => Row(
    children: [
      Icon(icon, size: emphasize ? 18 : 16, color: color),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: emphasize ? 14 : 13,
            fontWeight: emphasize ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ),
    ],
  );

  String _shipmentDate(String value) =>
      value.length > 10 ? value.substring(0, 10) : value;

  Future<void> _printShipmentTtn(StockShipmentRecord shipment) async {
    final details = await showDialog<ShipmentTtnDraftDetails>(
      context: context,
      builder: (context) => _ShipmentTtnDraftDialog(shipment: shipment),
    );
    if (details == null) return;

    try {
      await _service.updateShipmentTtnDetails(shipment.id, {
        'ttnNumber': details.number,
        'ttnShipperName': details.shipperName,
        'ttnShipperTaxId': details.shipperTaxId,
        'ttnShipperAddress': details.shipperAddress,
        'ttnPayerName': details.payerName,
        'ttnPayerAddress': details.payerAddress,
        'ttnCarrierName': details.carrierName,
        'ttnCarrierTaxId': details.carrierTaxId,
        'ttnCarrierAddress': details.carrierAddress,
        'ttnLoadingPoint': details.loadingPoint,
        'ttnUnloadingPoint': details.unloadingPoint,
        'vehicleNumber': details.vehicleNumber,
        'driverName': details.driverName,
        'ttnTrailerNumber': details.trailerNumber,
        'ttnTripSheetNumber': details.tripSheetNumber,
        'ttnBasis': details.basis,
        'ttnPackageCount': int.parse(details.packageCount),
        'ttnGrossWeight': double.parse(
          details.grossWeight.replaceAll(',', '.'),
        ),
        'ttnVatAmount': details.vatAmount.isEmpty
            ? null
            : double.parse(details.vatAmount.replaceAll(',', '.')),
      });
      await _load();
      if (!mounted) return;
      shipment_print.openPrintDocument(
        buildShipmentTtnDraftHtml(
          shipment: shipment,
          details: details,
          includePrices: _canSeeShipmentPrices(shipment),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось открыть печать ТТН-1: $error')),
      );
    }
  }

  Widget _shipmentSummaryChip(
    IconData icon,
    String label, {
    bool emphasized = false,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: emphasized ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 16,
          color: emphasized ? const Color(0xFF15803D) : const Color(0xFF92400E),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: emphasized
                ? const Color(0xFF166534)
                : const Color(0xFF78350F),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  String _shipmentRecordQuantitySummary(List<StockShipmentLineRecord> lines) {
    final totals = <String, double>{};
    for (final line in lines) {
      final quantity = double.tryParse(line.quantity) ?? 0;
      totals.update(
        line.unit,
        (total) => total + quantity,
        ifAbsent: () => quantity,
      );
    }
    if (totals.isEmpty) return '0';
    return totals.entries
        .map((entry) => '${_formatQuantity(entry.value)} ${entry.key}')
        .join(' · ');
  }

  String _formatQuantity(double quantity) =>
      quantity == quantity.roundToDouble()
      ? quantity.toStringAsFixed(0)
      : quantity
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');

  Future<void> _deleteShipment(StockShipmentRecord shipment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить отгрузку?'),
        content: Text(
          'Отгрузка от ${shipment.shipmentDate} для '
          '${shipment.counterpartyName} будет удалена, а количество товара '
          'вернется на склад.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.deleteShipment(shipment.id);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Отгрузка удалена, остатки возвращены на склад'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось удалить отгрузку: $error')),
      );
    }
  }

  Future<void> _createShipment([StockShipmentRecord? shipment]) async {
    List<StockWarehouseRecord> warehouses;
    List<StockShipmentItemOption> items;
    var buyers = <BuyerRecord>[];
    try {
      warehouses = _operationWarehouses(await _service.listWarehouseOptions());
      items = await _service.listShipmentItems();
      if (widget.canReadBuyers) {
        buyers = await _buyersService.list();
      } else if (_isAssignedStorekeeper) {
        buyers = await _service.listShipmentBuyers();
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось загрузить данные отгрузки: $error')),
      );
      return;
    }
    if (shipment != null) {
      final editableItems = [...items];
      for (final line in shipment.lines) {
        final index = editableItems.indexWhere(
          (item) => item.id == line.itemId,
        );
        if (index < 0) {
          editableItems.add(
            StockShipmentItemOption(
              id: line.itemId,
              name: line.itemName,
              unit: line.unit,
              categoryName: '',
              warehouseQuantities: {shipment.warehouseId: line.quantity},
            ),
          );
          continue;
        }
        final existing = editableItems[index];
        final quantities = {...existing.warehouseQuantities};
        final available =
            existing.availableAt(shipment.warehouseId) +
            (double.tryParse(line.quantity) ?? 0);
        quantities[shipment.warehouseId] = available.toString();
        editableItems[index] = StockShipmentItemOption(
          id: existing.id,
          name: existing.name,
          unit: existing.unit,
          categoryName: existing.categoryName,
          warehouseQuantities: quantities,
        );
      }
      items = editableItems;
    }
    if (!mounted) return;
    if (!widget.canReadBuyers &&
        !widget.canWriteBuyers &&
        !_isAssignedStorekeeper) {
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

    var warehouseId =
        warehouses.any((warehouse) => warehouse.id == shipment?.warehouseId)
        ? shipment!.warehouseId
        : warehouseWithStock.id;
    var counterpartyType = shipment?.counterpartyType ?? 'LEGAL_ENTITY';
    var paymentMethod = _isAssignedStorekeeper
        ? 'CASH'
        : shipment?.paymentMethod ?? 'CASHLESS';
    var buyerCountry = 'RB';
    var shipmentDate =
        DateTime.tryParse(shipment?.shipmentDate ?? '') ?? DateTime.now();
    final formKey = GlobalKey<FormState>();
    BuyerRecord? selectedBuyer = shipment == null
        ? buyers.firstOrNull
        : buyers.where((buyer) => buyer.id == shipment.buyerId).firstOrNull;
    var creatingNewBuyer = selectedBuyer == null;
    var selectedBuyerOption = selectedBuyer?.id ?? _newBuyerOption;
    final counterpartyName = TextEditingController(
      text: shipment?.counterpartyName ?? selectedBuyer?.name ?? '',
    );
    final counterpartyUnp = TextEditingController(
      text: shipment?.counterpartyUnp ?? selectedBuyer?.taxId ?? '',
    );
    final counterpartyAddress = TextEditingController(
      text: shipment?.counterpartyAddress ?? selectedBuyer?.address ?? '',
    );
    final counterpartyPhone = TextEditingController(
      text: shipment?.counterpartyPhone ?? selectedBuyer?.phone ?? '',
    );
    final buyerEmail = TextEditingController(text: selectedBuyer?.email ?? '');
    final contactPerson = TextEditingController(
      text: selectedBuyer?.contactPerson ?? '',
    );
    final vehicleNumber = TextEditingController(
      text: shipment?.vehicleNumber ?? '',
    );
    final driverName = TextEditingController(text: shipment?.driverName ?? '');
    final lines = shipment == null
        ? <_ShipmentLineInput>[
            _ShipmentLineInput(
              itemId: items
                  .where((item) => item.availableAt(warehouseId) > 0)
                  .firstOrNull
                  ?.id,
            ),
          ]
        : [
            for (final line in shipment.lines)
              _ShipmentLineInput(
                itemId: line.itemId,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
              ),
          ];
    final documents = shipment == null
        ? <_ShipmentDocumentInput>[_ShipmentDocumentInput()]
        : [
            for (final document in shipment.documents)
              _ShipmentDocumentInput(
                type: document.type,
                number: document.number,
                documentDate: DateTime.tryParse(document.documentDate),
              ),
          ];
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final availableItems = items
              .where((item) => item.availableAt(warehouseId) > 0)
              .toList();
          final formWidth = (MediaQuery.sizeOf(context).width - 48).clamp(
            280.0,
            1120.0,
          );
          return _stockFormDialog(
            AlertDialog(
              constraints: const BoxConstraints(maxWidth: 1120),
              title: _dialogTitle(
                shipment == null ? 'Новая отгрузка' : 'Изменение отгрузки',
                Icons.local_shipping_outlined,
              ),
              content: SizedBox(
                width: formWidth,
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
                          compact: true,
                        ),
                        _responsiveFormFields(
                          [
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
                              isExpanded: true,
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
                                      selectedBuyer?.registrationCountry ??
                                      'RB';
                                  buyerEmail.text = selectedBuyer?.email ?? '';
                                  contactPerson.text =
                                      selectedBuyer?.contactPerson ?? '';
                                });
                              },
                            ),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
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
                            if (creatingNewBuyer) ...[
                              DropdownButtonFormField<String>(
                                isExpanded: true,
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
                            ],
                          ],
                          desktopColumns: 4,
                          compact: true,
                        ),
                        _formSectionHeader(
                          'Склад и перевозка',
                          Icons.local_shipping_outlined,
                          accent: Colors.teal.shade700,
                          compact: true,
                        ),
                        _responsiveFormFields(
                          [
                            DropdownButtonFormField<String>(
                              isExpanded: true,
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
                          ],
                          desktopColumns: 3,
                          compact: true,
                        ),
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
                        Row(
                          children: [
                            Expanded(
                              child: _formSectionHeader(
                                'Документы отгрузки',
                                Icons.description_outlined,
                                accent: Colors.indigo.shade600,
                                compact: true,
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: () => setDialogState(
                                () => documents.add(_ShipmentDocumentInput()),
                              ),
                              icon: const Icon(Icons.add),
                              label: const Text('Добавить документ'),
                            ),
                          ],
                        ),
                        for (var index = 0; index < documents.length; index++)
                          _responsiveFormFields(
                            [
                              DropdownButtonFormField<String>(
                                key: ValueKey('shipment-document-type-$index'),
                                isExpanded: true,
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
                                key: ValueKey(
                                  'shipment-document-number-$index',
                                ),
                                controller: documents[index].number,
                                decoration: const InputDecoration(
                                  labelText: 'Номер документа',
                                ),
                                validator: (value) {
                                  final hasNumber =
                                      value?.trim().isNotEmpty ?? false;
                                  final hasDate =
                                      documents[index].documentDate != null;
                                  return hasNumber == hasDate
                                      ? null
                                      : 'Заполните и номер, и дату документа';
                                },
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: ValueKey(
                                        'shipment-document-date-$index',
                                      ),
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
                                            () =>
                                                documents[index].documentDate =
                                                    picked,
                                          );
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.calendar_today,
                                        size: 18,
                                      ),
                                      label: Text(
                                        documents[index].documentDate == null
                                            ? 'Дата документа'
                                            : _dateOnly(
                                                documents[index].documentDate!,
                                              ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Удалить документ',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => setDialogState(
                                      () => documents.removeAt(index).dispose(),
                                    ),
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            desktopColumns: 3,
                            compact: true,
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
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                children: [
                                  if (lines.length > 1)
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
                                  _responsiveFormFields(
                                    [
                                      DropdownButtonFormField<String>(
                                        isExpanded: true,
                                        initialValue:
                                            availableItems.any(
                                              (item) =>
                                                  item.id ==
                                                  lines[index].itemId,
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
                                                '${item.categoryName.isEmpty ? '' : '${item.categoryName} · '}${item.name} · '
                                                'остаток ${item.availableAt(warehouseId).toStringAsFixed(3)} ${item.unit}',
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                        ],
                                        onChanged: (value) => setDialogState(
                                          () => lines[index].itemId = value,
                                        ),
                                      ),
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
                                      if (!_isAssignedStorekeeper)
                                        TextFormField(
                                          controller: lines[index].unitPrice,
                                          keyboardType:
                                              const TextInputType.numberWithOptions(
                                                decimal: true,
                                              ),
                                          decoration: const InputDecoration(
                                            labelText: 'Цена за единицу, BYN',
                                          ),
                                          validator: (value) =>
                                              _shipmentPriceValidator(
                                                value,
                                                lines,
                                              ),
                                          onChanged: (_) =>
                                              setDialogState(() {}),
                                        ),
                                    ],
                                    desktopColumns: _isAssignedStorekeeper
                                        ? 2
                                        : 3,
                                    compact: true,
                                  ),
                                  if (!_isAssignedStorekeeper)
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
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final paymentField =
                                DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: paymentMethod,
                                  decoration: const InputDecoration(
                                    labelText: 'Способ оплаты',
                                    prefixIcon: Icon(
                                      Icons.account_balance_wallet_outlined,
                                    ),
                                  ),
                                  items: [
                                    for (final entry
                                        in _shipmentPaymentMethods.entries)
                                      if (!_isAssignedStorekeeper ||
                                          entry.key == 'CASH')
                                        DropdownMenuItem(
                                          value: entry.key,
                                          child: Text(entry.value),
                                        ),
                                  ],
                                  onChanged: (value) {
                                    if (value != null) {
                                      setDialogState(
                                        () => paymentMethod = value,
                                      );
                                    }
                                  },
                                );
                            final summary = Row(
                              children: [
                                const Icon(
                                  Icons.calculate_outlined,
                                  color: Color(0xFF15803D),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Количество: ${_shipmentQuantitySummary(lines, items)}',
                                    style: const TextStyle(
                                      color: Color(0xFF166534),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (_isAssignedStorekeeper)
                                  const Text(
                                    'Стоимость укажет бухгалтер',
                                    style: TextStyle(
                                      color: Color(0xFF166534),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                else
                                  Text(
                                    '${_shipmentTotal(lines)} BYN',
                                    style: const TextStyle(
                                      color: Color(0xFF166534),
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                              ],
                            );
                            return Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(top: 6),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF3),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF86EFAC),
                                ),
                              ),
                              child: constraints.maxWidth >= 820
                                  ? Row(
                                      children: [
                                        Expanded(child: summary),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 250,
                                          child: paymentField,
                                        ),
                                      ],
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        summary,
                                        const SizedBox(height: 8),
                                        paymentField,
                                      ],
                                    ),
                            );
                          },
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
                    final requestedByItem = <String, double>{};
                    for (final line in lines) {
                      final requested = double.tryParse(
                        line.quantity.text.trim().replaceAll(',', '.'),
                      );
                      if (line.itemId != null && requested != null) {
                        requestedByItem.update(
                          line.itemId!,
                          (total) => total + requested,
                          ifAbsent: () => requested,
                        );
                      }
                    }
                    final exceedsBalance = requestedByItem.entries.any(
                      (entry) =>
                          (availableItems
                                  .where((item) => item.id == entry.key)
                                  .firstOrNull
                                  ?.availableAt(warehouseId) ??
                              0) <
                          entry.value,
                    );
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
                  child: Text(
                    shipment == null
                        ? 'Оформить отгрузку'
                        : 'Сохранить изменения',
                  ),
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
        final data = <String, Object?>{
          'shipmentDate': _dateOnly(shipmentDate),
          'counterpartyType': counterpartyType,
          'buyerId': buyerId,
          'warehouseId': warehouseId,
          'paymentMethod': paymentMethod,
          'vehicleNumber': vehicleNumber.text.trim(),
          'driverName': driverName.text.trim(),
          'lines': [
            for (final line in lines)
              {
                'itemId': line.itemId,
                'quantity': double.parse(
                  line.quantity.text.trim().replaceAll(',', '.'),
                ),
                if (!_isAssignedStorekeeper &&
                    line.unitPrice.text.trim().isNotEmpty)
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
        };
        if (shipment == null) {
          await _service.createShipment(data);
        } else {
          await _service.updateShipment(shipment.id, data);
        }
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                shipment == null
                    ? 'Отгрузка оформлена'
                    : 'Изменения отгрузки сохранены',
              ),
            ),
          );
        }
      } catch (error) {
        if (mounted) {
          final message = createdBuyer == null
              ? 'Не удалось ${shipment == null ? 'оформить' : 'изменить'} отгрузку: $error'
              : 'Покупатель добавлен, но отгрузка не ${shipment == null ? 'оформлена' : 'изменена'}: $error';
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

  String _money(String? value) =>
      (double.tryParse(value ?? '') ?? 0).toStringAsFixed(2);

  Future<void> _checkShipment(StockShipmentRecord shipment) async {
    final quantities = shipment.lines
        .map((line) => line.checkedQuantity ?? '')
        .toList();
    final checked = shipment.lines.map((line) => line.isChecked).toList();
    final formKey = GlobalKey<FormState>();
    var errorMessage = '';
    var isSubmitting = false;
    String? completedAction;

    Future<void> submit(
      BuildContext dialogContext,
      StateSetter setDialogState,
      String action,
    ) async {
      if (!formKey.currentState!.validate()) return;
      setDialogState(() {
        errorMessage = '';
        isSubmitting = true;
      });
      try {
        await _service.confirmShipment(
          shipment.id,
          action: action,
          lines: [
            for (var index = 0; index < shipment.lines.length; index++)
              {
                'id': shipment.lines[index].id,
                'actualQuantity': double.parse(
                  quantities[index].trim().replaceAll(',', '.'),
                ),
                'checked': checked[index],
              },
          ],
        );
        completedAction = action;
        if (dialogContext.mounted) {
          Navigator.pop(dialogContext, true);
        }
      } catch (error) {
        if (!dialogContext.mounted) return;
        setDialogState(() {
          errorMessage = 'Не удалось сохранить сверку: $error';
          isSubmitting = false;
        });
      }
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final allLinesChecked = checked.every((value) => value);
          return AlertDialog(
            title: const Text('Сверка позиций отгрузки'),
            content: SizedBox(
              width: 600,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (
                        var index = 0;
                        index < shipment.lines.length;
                        index++
                      ) ...[
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: checked[index],
                          title: Text(shipment.lines[index].itemName),
                          subtitle: Text(
                            'По документам: ${shipment.lines[index].quantity} '
                            '${shipment.lines[index].unit}',
                          ),
                          onChanged: isSubmitting
                              ? null
                              : (value) => setDialogState(
                                  () => checked[index] = value ?? false,
                                ),
                        ),
                        TextFormField(
                          initialValue: quantities[index],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText:
                                'Фактическое количество, ${shipment.lines[index].unit}',
                          ),
                          validator: _nonNegativeQuantityValidator,
                          onChanged: (value) => quantities[index] = value,
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (errorMessage.isNotEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            errorMessage,
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting
                    ? null
                    : () => Navigator.pop(dialogContext, false),
                child: const Text('Отмена'),
              ),
              OutlinedButton(
                onPressed: !allLinesChecked || isSubmitting
                    ? null
                    : () => submit(
                        dialogContext,
                        setDialogState,
                        'REQUEST_CORRECTION',
                      ),
                child: const Text('Корректировка'),
              ),
              FilledButton(
                onPressed: !allLinesChecked || isSubmitting
                    ? null
                    : () => submit(dialogContext, setDialogState, 'SHIP'),
                child: const Text('Отгружено'),
              ),
            ],
          );
        },
      ),
    );
    if (saved != true) return;
    await _load();
    if (!mounted) return;
    final correctionRequested = completedAction == 'REQUEST_CORRECTION';
    _showShipmentStatusNotification(
      title: correctionRequested
          ? 'Запрошена корректировка'
          : 'Отгрузка подтверждена',
      message: correctionRequested
          ? 'Бухгалтер увидит запрос в журнале отгрузок.'
          : 'Статус отгрузки изменён на «Отгружено».',
      color: correctionRequested
          ? const Color(0xFFDC2626)
          : const Color(0xFF16A34A),
    );
  }

  Future<void> _priceShipment(StockShipmentRecord shipment) async {
    if (shipment.lines.any((line) => line.id.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось загрузить позиции для оценки отгрузки.'),
        ),
      );
      return;
    }

    final enteredPrices = List<String>.filled(shipment.lines.length, '');
    final formKey = GlobalKey<FormState>();
    try {
      final prices = await showDialog<List<Map<String, Object?>>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Оценка отгрузки'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (
                      var index = 0;
                      index < shipment.lines.length;
                      index++
                    ) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${shipment.lines[index].itemName} · '
                          '${shipment.lines[index].quantity} '
                          '${shipment.lines[index].unit}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextFormField(
                        initialValue: enteredPrices[index],
                        onChanged: (value) => enteredPrices[index] = value,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Цена за единицу, BYN',
                        ),
                        validator: _nonNegativeMoneyValidator,
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, [
                  for (var index = 0; index < shipment.lines.length; index++)
                    {
                      'id': shipment.lines[index].id,
                      'unitPrice': double.parse(
                        enteredPrices[index].trim().replaceAll(',', '.'),
                      ),
                    },
                ]);
              },
              child: const Text('Сохранить цены'),
            ),
          ],
        ),
      );
      if (prices == null) return;
      await _service.priceShipment(shipment.id, prices);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Цены отгрузки сохранены')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось оценить отгрузку: $error')),
      );
    }
  }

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

  String? _shipmentPriceValidator(
    String? value,
    List<_ShipmentLineInput> lines,
  ) {
    if (widget.canManageShipments &&
        lines.every((line) => line.unitPrice.text.trim().isEmpty)) {
      return null;
    }
    return _nonNegativeMoneyValidator(value);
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
                        widget.canManageWarehouses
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
    late final List<StockStorekeeperOption> storekeepers;
    try {
      storekeepers = await _service.listStorekeepers();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось загрузить кладовщиков: $error')),
      );
      return;
    }
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final number = TextEditingController(text: warehouse?.number ?? '');
    final address = TextEditingController(text: warehouse?.address ?? '');
    const legacyStorekeeperId = '__legacy_storekeeper__';
    final currentStorekeeperName = warehouse?.storekeeperName ?? '';
    final currentStorekeeperId = storekeepers
        .where((storekeeper) => storekeeper.id == warehouse?.storekeeperUserId)
        .firstOrNull
        ?.id;
    String? selectedStorekeeperId =
        currentStorekeeperId ??
        (currentStorekeeperName.isEmpty ? null : legacyStorekeeperId);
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
                  DropdownButtonFormField<String>(
                    initialValue: selectedStorekeeperId,
                    decoration: InputDecoration(
                      labelText: 'Кладовщик',
                      helperText: storekeepers.isEmpty && warehouse == null
                          ? 'Нет активных пользователей с ролью «Кладовщик».'
                          : null,
                    ),
                    items: [
                      for (final storekeeper in storekeepers)
                        DropdownMenuItem(
                          value: storekeeper.id,
                          child: Text(storekeeper.fullName),
                        ),
                      if (selectedStorekeeperId == legacyStorekeeperId)
                        DropdownMenuItem(
                          value: legacyStorekeeperId,
                          child: Text('$currentStorekeeperName (текущий)'),
                        ),
                    ],
                    onChanged:
                        storekeepers.isEmpty && selectedStorekeeperId == null
                        ? null
                        : (value) {
                            selectedStorekeeperId = value;
                            if (value != null && value != legacyStorekeeperId) {
                              phone.text = storekeepers
                                  .firstWhere(
                                    (storekeeper) => storekeeper.id == value,
                                  )
                                  .phone;
                            }
                          },
                    validator: (value) => value == null
                        ? 'Выберите пользователя с ролью «Кладовщик».'
                        : null,
                  ),
                  TextFormField(
                    key: const ValueKey('warehouse-phone'),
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
          'storekeeperUserId': selectedStorekeeperId == legacyStorekeeperId
              ? warehouse?.storekeeperUserId
              : selectedStorekeeperId,
          'storekeeperName': selectedStorekeeperId == legacyStorekeeperId
              ? currentStorekeeperName
              : storekeepers
                    .firstWhere(
                      (storekeeper) => storekeeper.id == selectedStorekeeperId,
                    )
                    .fullName,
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
        _StockParameterPreset('Тип профиля', ''),
        _StockParameterPreset('Номер', ''),
        _StockParameterPreset('Типоразмер', ''),
      ],
      'труба' || 'трубы' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Толщина стенки', 'мм'),
        _StockParameterPreset('Длина', 'м'),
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
        _StockParameterPreset('Длина', 'м'),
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
        _StockParameterPreset('Длина', 'м'),
        _StockParameterPreset('Толщина стенки', 'мм'),
      ],
      'труба б/у' => [
        _StockParameterPreset('Диаметр', 'мм'),
        _StockParameterPreset('Диаметр и стенка', 'мм'),
        _StockParameterPreset('Диаметр условный', 'мм'),
        _StockParameterPreset('Длина', 'м'),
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

  String? _parameterValueHint(String categoryName, String parameterName) {
    final category = categoryName
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toLowerCase();
    return switch (parameterName) {
      'Марка' => switch (category) {
        'арматура' => 'Например: A500C, A240',
        'рельсы' => 'Например: Р50',
        _ => 'Например: Ст3сп, 09Г2С, 20',
      },
      'Стандарт' => switch (category) {
        'арматура' => 'Например: ГОСТ 5781-82',
        'рельсы' => 'Например: ТУ 14-2Р-338-2004',
        'металлопрокат' => 'Например: ГОСТ 19903-2015',
        'спецтрубы' ||
        'трубы малого диаметра' ||
        'труба электросварная' ||
        'труба б/у' ||
        'вус, ппу и пи' => 'Например: ГОСТ 10704-91',
        _ => 'Например: ГОСТ 10704-91, ОСТ 36-26-77 или номер ТУ',
      },
      'Диаметр' => 'Например: 57',
      'Диаметр и стенка' => 'Например: 57×3,5',
      'Диаметр условный' => 'Например: 50',
      'Толщина стенки' => 'Например: 3,5',
      'Толщина изоляции' => 'Например: 40',
      'Толщина' => 'Например: 10',
      'Длина' => 'Например: 12',
      'Размер' => 'Например: 60×40×3',
      'Профиль' => switch (category) {
        'рельсы' => 'Например: Р50',
        'шпунт' => 'Например: AU 14',
        _ => 'Например: 20Б1',
      },
      'Сечение' => 'Например: 40×4',
      'Типоразмер' => switch (category) {
        'балка' => 'Например: 20Б1',
        'арматура' => 'Например: А500С Ø12',
        _ => 'Например: 40Б1',
      },
      'Ширина' => 'Например: 1500',
      'Давление' => 'Например: 1,6',
      'Угол' => 'Например: 90',
      'Тип изоляции' => 'Например: ВУС, ППУ или ПИ',
      'Тип детали' => 'Например: отвод 90°',
      'Класс арматуры' => 'Например: A500C',
      'Тип трубы' => 'Например: электросварная',
      'Состояние' => 'Например: б/у, рабочее состояние',
      'Тип материала' => 'Например: сталь',
      'Тип опоры' => 'Например: скользящая',
      _ => null,
    };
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
      'балка' => 'Тип профиля',
      'детали трубопроводов' => 'Диаметр условный',
      'спецтрубы' => 'Диаметр и стенка',
      'трубы малого диаметра' || 'скользящие опоры' => 'Диаметр',
      'труба' || 'трубы' => 'Диаметр',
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
        initialWarehouses = _operationWarehouses(
          await _service.listWarehouseOptions(),
        );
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
          if (initialQuantity > 0 || _isAssignedStorekeeper) {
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
    String categoryName, {
    bool showHints = false,
    bool compact = false,
  }) => Column(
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
            child: Padding(
              padding: EdgeInsets.all(compact ? 4 : 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_circle_outline),
                  const SizedBox(width: 4),
                  Text(compact ? 'Добавить характеристику' : 'Добавить'),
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
              decoration: InputDecoration(
                labelText:
                    'Характеристика${_requiredCategoryParameters(categoryName).any((required) => required.name == parameters[index].name.text) ? ' *' : ''}',
                isDense: compact ? true : null,
              ),
            );
            final valueField = TextField(
              controller: parameters[index].value,
              decoration: InputDecoration(
                labelText:
                    'Значение${_requiredCategoryParameters(categoryName).any((required) => required.name == parameters[index].name.text) ? ' *' : ''}',
                hintText: showHints
                    ? _parameterValueHint(
                        categoryName,
                        parameters[index].name.text,
                      )
                    : null,
                isDense: compact ? true : null,
              ),
            );
            final unitField = TextField(
              controller: parameters[index].unit,
              readOnly: true,
              decoration: InputDecoration(
                labelText: parameters[index].unit.text.isEmpty
                    ? 'Без единицы'
                    : 'Ед. изм.',
                isDense: compact ? true : null,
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
              padding: EdgeInsets.only(bottom: compact ? 4 : 8),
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
        _service.listWarehouseOptions(),
        _service.listCategories(),
      ]);
      suppliers = values[0] as List<StockSupplierOption>;
      warehouses = _operationWarehouses(
        values[1] as List<StockWarehouseRecord>,
      );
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
    _ReceiptLineInput copyReceiptLine(_ReceiptLineInput source) {
      final copy =
          _ReceiptLineInput(
              categoryId: source.categoryId,
              requiredParameters: const [],
            )
            ..name.text = source.name.text
            ..quantity.text = source.quantity.text
            ..unit = source.unit;
      copy.parameters.addAll([
        for (final parameter in source.parameters)
          _AttributeInput(
            name: parameter.name.text,
            value: parameter.value.text,
            unit: parameter.unit.text,
          ),
      ]);
      return copy;
    }

    final contract = TextEditingController();
    final vehicle = TextEditingController();
    final driver = TextEditingController();
    final ttn = TextEditingController();
    var supplierId = suppliers.first.id;
    var warehouseId = warehouses.first.id;
    var deliveryDate = DateTime.now();
    var isSaving = false;
    String? submitError;
    Future<dynamic>? dialogRouteCompleted;
    final saved = await showDialog<bool>(
      barrierDismissible: false,
      context: context,
      builder: (dialogContext) {
        dialogRouteCompleted = ModalRoute.of(dialogContext)?.completed;
        return StatefulBuilder(
          builder: (context, setDialogState) => PopScope(
            canPop: !isSaving,
            child: _stockFormDialog(
              AlertDialog(
                constraints: const BoxConstraints(maxWidth: 1480),
                title: Row(
                  children: [
                    Expanded(
                      child: _dialogTitle(
                        'Приемка по накладной',
                        Icons.move_to_inbox_outlined,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Закрыть',
                      onPressed: isSaving
                          ? null
                          : () => Navigator.pop(dialogContext, false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                content: SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 72).clamp(
                    280.0,
                    1440.0,
                  ),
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
                              style: TextStyle(
                                color: Color(0xFF1D4ED8),
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (submitError != null)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(top: 10),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                submitError!,
                                style: const TextStyle(
                                  color: Color(0xFFB91C1C),
                                ),
                              ),
                            ),
                          _formSectionHeader(
                            'Товарные позиции',
                            Icons.inventory_2_outlined,
                            accent: Colors.blue.shade700,
                            compact: true,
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
                                side: const BorderSide(
                                  color: AppColors.slate200,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(6),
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
                                        IconButton(
                                          tooltip: 'Копировать позицию',
                                          onPressed: lines.length >= 100
                                              ? null
                                              : () => setDialogState(
                                                  () => lines.insert(
                                                    index + 1,
                                                    copyReceiptLine(
                                                      lines[index],
                                                    ),
                                                  ),
                                                ),
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(
                                            Icons.content_copy_outlined,
                                            size: 19,
                                          ),
                                        ),
                                        if (lines.length > 1)
                                          IconButton(
                                            tooltip: 'Удалить позицию',
                                            onPressed: () => setDialogState(
                                              () => lines
                                                  .removeAt(index)
                                                  .dispose(),
                                            ),
                                            icon: const Icon(
                                              Icons.delete_outline,
                                            ),
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                      ],
                                    ),
                                    _responsiveFormFields([
                                      DropdownButtonFormField<String>(
                                        isExpanded: true,
                                        initialValue: lines[index].categoryId,
                                        decoration: const InputDecoration(
                                          labelText: 'Категория товара *',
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
                                            final category = categories
                                                .firstWhere(
                                                  (category) =>
                                                      category.id == value,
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
                                          labelText: 'Наименование товара *',
                                        ),
                                        validator: _requiredValidator,
                                      ),
                                    ], compact: true),
                                    _responsiveFormFields([
                                      TextFormField(
                                        controller: lines[index].quantity,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        decoration: const InputDecoration(
                                          labelText: 'Количество *',
                                        ),
                                        validator: _positiveQuantityValidator,
                                      ),
                                      DropdownButtonFormField<String>(
                                        isExpanded: true,
                                        initialValue: lines[index].unit,
                                        decoration: const InputDecoration(
                                          labelText: 'Единица измерения *',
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
                                    ], compact: true),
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
                                      showHints: true,
                                      compact: true,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (lines.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 8),
                              child: OutlinedButton.icon(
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
                            ),
                          _formSectionHeader(
                            'Данные приемки',
                            Icons.local_shipping_outlined,
                            accent: Colors.teal.shade700,
                            compact: true,
                          ),
                          _responsiveFormFields(
                            [
                              DropdownButtonFormField<String>(
                                initialValue: supplierId,
                                decoration: const InputDecoration(
                                  labelText: 'Поставщик *',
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
                                    setDialogState(
                                      () => deliveryDate = selected,
                                    );
                                  }
                                },
                                icon: const Icon(Icons.calendar_today_outlined),
                                label: Text(
                                  'Дата поставки * · ${_formatDate(deliveryDate)}',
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
                                  labelText: 'Номер склада *',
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
                            ],
                            desktopColumns: 3,
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () => Navigator.pop(dialogContext, false),
                    child: const Text('Отмена'),
                  ),
                  FilledButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            setDialogState(() => submitError = null);
                            if (!formKey.currentState!.validate()) return;
                            if (lines.any((line) {
                              final categoryName = categories
                                  .firstWhere(
                                    (category) =>
                                        category.id == line.categoryId,
                                  )
                                  .name;
                              return _hasInvalidParameters(line.parameters) ||
                                  _hasMissingRequiredParameters(
                                    line.parameters,
                                    categoryName,
                                  );
                            })) {
                              setDialogState(
                                () => submitError = 'Проверьте параметры и заполните обязательные поля категории.',
                              );
                              return;
                            }
                            final items = lines.map((line) {
                              final parameterValues = _serializeParameters(
                                line.parameters,
                              );
                              return <String, Object?>{
                                'categoryId': line.categoryId,
                                'name': line.name.text.trim(),
                                'unit': line.unit,
                                'quantity': double.parse(
                                  line.quantity.text.replaceAll(',', '.'),
                                ),
                                'attributes': parameterValues.attributes,
                                'attributeUnits': parameterValues.units,
                              };
                            }).toList();
                            setDialogState(() => isSaving = true);
                            try {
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
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext, true);
                              }
                            } catch (error) {
                              if (dialogContext.mounted) {
                                setDialogState(
                                  () => submitError =
                                      'Не удалось сохранить приемку: $error',
                                );
                              }
                            } finally {
                              if (dialogContext.mounted) {
                                setDialogState(() => isSaving = false);
                              }
                            }
                          },
                    child: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Принять'),
                  ),
                ],
              ),
              compact: true,
            ),
          ),
        );
      },
    );
    final transitionCompleted = dialogRouteCompleted;
    if (transitionCompleted != null) await transitionCompleted;
    if (saved == true && mounted) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Приемка сохранена: ${lines.length} позиций')),
        );
      }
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
  _ShipmentLineInput({this.itemId, String? quantity, String? unitPrice})
    : quantity = TextEditingController(text: quantity ?? ''),
      unitPrice = TextEditingController(text: unitPrice ?? '');

  String? itemId;
  final TextEditingController quantity;
  final TextEditingController unitPrice;

  void dispose() {
    quantity.dispose();
    unitPrice.dispose();
  }
}

class _ShipmentDocumentInput {
  _ShipmentDocumentInput({
    this.type = 'WAYBILL',
    String? number,
    this.documentDate,
  }) : number = TextEditingController(text: number ?? '');

  String type;
  final TextEditingController number;
  DateTime? documentDate;

  void dispose() => number.dispose();
}

class _ShipmentTtnDraftDialog extends StatefulWidget {
  const _ShipmentTtnDraftDialog({required this.shipment});

  final StockShipmentRecord shipment;

  @override
  State<_ShipmentTtnDraftDialog> createState() =>
      _ShipmentTtnDraftDialogState();
}

class _ShipmentTtnDraftDialogState extends State<_ShipmentTtnDraftDialog> {
  final _formKey = GlobalKey<FormState>();

  late final _number = TextEditingController(
    text: widget.shipment.ttnNumber.isNotEmpty
        ? widget.shipment.ttnNumber
        : widget.shipment.documents
              .where((document) => document.type == 'WAYBILL')
              .firstOrNull
              ?.number,
  );
  late final _shipperName = TextEditingController(
    text: widget.shipment.ttnShipperName,
  );
  late final _shipperTaxId = TextEditingController(
    text: widget.shipment.ttnShipperTaxId,
  );
  late final _shipperAddress = TextEditingController(
    text: widget.shipment.ttnShipperAddress,
  );
  late final _payerName = TextEditingController(
    text: widget.shipment.ttnPayerName,
  );
  late final _payerAddress = TextEditingController(
    text: widget.shipment.ttnPayerAddress,
  );
  late final _carrierName = TextEditingController(
    text: widget.shipment.ttnCarrierName,
  );
  late final _carrierTaxId = TextEditingController(
    text: widget.shipment.ttnCarrierTaxId,
  );
  late final _carrierAddress = TextEditingController(
    text: widget.shipment.ttnCarrierAddress,
  );
  late final _loadingPoint = TextEditingController(
    text: widget.shipment.ttnLoadingPoint.isNotEmpty
        ? widget.shipment.ttnLoadingPoint
        : widget.shipment.warehouseAddress,
  );
  late final _unloadingPoint = TextEditingController(
    text: widget.shipment.ttnUnloadingPoint.isNotEmpty
        ? widget.shipment.ttnUnloadingPoint
        : widget.shipment.counterpartyAddress,
  );
  late final _vehicleNumber = TextEditingController(
    text: widget.shipment.vehicleNumber,
  );
  late final _trailerNumber = TextEditingController(
    text: widget.shipment.ttnTrailerNumber,
  );
  late final _driverName = TextEditingController(
    text: widget.shipment.driverName,
  );
  late final _tripSheetNumber = TextEditingController(
    text: widget.shipment.ttnTripSheetNumber,
  );
  late final _basis = TextEditingController(
    text: widget.shipment.ttnBasis.isNotEmpty
        ? widget.shipment.ttnBasis
        : widget.shipment.documents
              .where((document) => document.type == 'INVOICE')
              .map((document) => document.number)
              .join(', '),
  );
  late final _packageCount = TextEditingController(
    text: widget.shipment.ttnPackageCount?.toString(),
  );
  late final _grossWeight = TextEditingController(
    text: widget.shipment.ttnGrossWeight,
  );
  late final _vatAmount = TextEditingController(
    text: widget.shipment.ttnVatAmount,
  );

  @override
  void dispose() {
    for (final controller in [
      _number,
      _shipperName,
      _shipperTaxId,
      _shipperAddress,
      _payerName,
      _payerAddress,
      _carrierName,
      _carrierTaxId,
      _carrierAddress,
      _loadingPoint,
      _unloadingPoint,
      _vehicleNumber,
      _trailerNumber,
      _driverName,
      _tripSheetNumber,
      _basis,
      _packageCount,
      _grossWeight,
      _vatAmount,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dialogWidth = (MediaQuery.sizeOf(context).width - 40).clamp(
      280.0,
      900.0,
    );
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1C2),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.print_outlined,
              color: Color(0xFF9A6700),
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Подготовка проекта ТТН-1',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Закрыть',
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SizedBox(
        width: dialogWidth,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Заполните реквизиты, которых нет в карточке отгрузки. '
                    'Форма сформирует четыре экземпляра. Это проект для переноса '
                    'на защищённый бланк ТТН-1, а не самостоятельный бланк.',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                ),
                const SizedBox(height: 10),
                _section(
                  title: 'ТТН-1 и стороны',
                  icon: Icons.description_outlined,
                  accent: const Color(0xFF3B82F6),
                  tint: const Color(0xFFF1F6FE),
                  children: [
                    _field(
                      _number,
                      'Серия и номер бланка ТТН-1 *',
                      icon: Icons.receipt_long_outlined,
                      required: true,
                    ),
                    _field(
                      _shipperName,
                      'Грузоотправитель — наименование *',
                      icon: Icons.business_outlined,
                      required: true,
                    ),
                    _field(
                      _shipperTaxId,
                      'УНП грузоотправителя *',
                      icon: Icons.badge_outlined,
                      required: true,
                    ),
                    _field(
                      _shipperAddress,
                      'Адрес грузоотправителя *',
                      icon: Icons.location_on_outlined,
                      required: true,
                    ),
                    _field(
                      _payerName,
                      'Плательщик / заказчик перевозки',
                      icon: Icons.person_outline,
                    ),
                    _field(
                      _payerAddress,
                      'Адрес плательщика',
                      icon: Icons.location_on_outlined,
                    ),
                    _field(
                      _carrierName,
                      'Перевозчик — наименование *',
                      icon: Icons.local_shipping_outlined,
                      required: true,
                    ),
                    _field(
                      _carrierTaxId,
                      'УНП перевозчика',
                      icon: Icons.badge_outlined,
                    ),
                    _field(
                      _carrierAddress,
                      'Адрес перевозчика *',
                      icon: Icons.location_on_outlined,
                      required: true,
                      fullWidth: true,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _section(
                  title: 'Перевозка и груз',
                  icon: Icons.local_shipping_outlined,
                  accent: const Color(0xFF3B8D66),
                  tint: const Color(0xFFF0F8F3),
                  children: [
                    _field(
                      _loadingPoint,
                      'Пункт погрузки *',
                      icon: Icons.home_outlined,
                      required: true,
                    ),
                    _field(
                      _unloadingPoint,
                      'Пункт разгрузки *',
                      icon: Icons.home_outlined,
                      required: true,
                    ),
                    _field(
                      _vehicleNumber,
                      'Государственный номер автомобиля *',
                      icon: Icons.directions_car_outlined,
                      required: true,
                    ),
                    _field(
                      _trailerNumber,
                      'Номер прицепа',
                      icon: Icons.local_shipping_outlined,
                    ),
                    _field(
                      _driverName,
                      'ФИО водителя *',
                      icon: Icons.person_outline,
                      required: true,
                    ),
                    _field(
                      _tripSheetNumber,
                      'Номер путевого листа',
                      icon: Icons.assignment_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _section(
                  title: 'Дополнительные сведения',
                  icon: Icons.inventory_2_outlined,
                  accent: const Color(0xFFD98B19),
                  tint: const Color(0xFFFFF8E8),
                  children: [
                    _field(
                      _basis,
                      'Основание отпуска (договор, заказ)',
                      icon: Icons.description_outlined,
                    ),
                    _field(
                      _packageCount,
                      'Количество грузовых мест *',
                      icon: Icons.inventory_2_outlined,
                      required: true,
                      numeric: true,
                      validator: _positiveInteger,
                    ),
                    _field(
                      _grossWeight,
                      'Масса брутто, кг *',
                      icon: Icons.scale_outlined,
                      required: true,
                      numeric: true,
                      validator: _positiveDecimal,
                    ),
                    _field(
                      _vatAmount,
                      'Сумма НДС, BYN (если применимо)',
                      icon: Icons.request_quote_outlined,
                      numeric: true,
                      validator: _optionalNonNegativeDecimal,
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
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton.icon(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            String read(TextEditingController controller) =>
                controller.text.trim();
            Navigator.pop(
              context,
              ShipmentTtnDraftDetails(
                number: read(_number),
                shipperName: read(_shipperName),
                shipperTaxId: read(_shipperTaxId),
                shipperAddress: read(_shipperAddress),
                payerName: read(_payerName),
                payerAddress: read(_payerAddress),
                carrierName: read(_carrierName),
                carrierTaxId: read(_carrierTaxId),
                carrierAddress: read(_carrierAddress),
                loadingPoint: read(_loadingPoint),
                unloadingPoint: read(_unloadingPoint),
                vehicleNumber: read(_vehicleNumber),
                trailerNumber: read(_trailerNumber),
                driverName: read(_driverName),
                tripSheetNumber: read(_tripSheetNumber),
                basis: read(_basis),
                packageCount: read(_packageCount),
                grossWeight: read(_grossWeight),
                vatAmount: read(_vatAmount),
              ),
            );
          },
          icon: const Icon(Icons.print_outlined),
          label: const Text('Сформировать и печатать'),
        ),
      ],
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required Color accent,
    required Color tint,
    required List<Widget> children,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: tint,
      border: Border.all(color: accent.withValues(alpha: 0.18)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                color: const Color(0xFF26364A),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _fields(children),
      ],
    ),
  );

  Widget _fields(List<Widget> children) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 420 ? 2 : 1;
      final gap = 10.0;
      final fieldWidth = columns == 1
          ? constraints.maxWidth
          : (constraints.maxWidth - gap) / 2;
      return Wrap(
        spacing: gap,
        runSpacing: 7,
        children: [
          for (final child in children)
            SizedBox(
              width: child is _FullWidthTtnField
                  ? constraints.maxWidth
                  : fieldWidth,
              child: child is _FullWidthTtnField ? child.child : child,
            ),
        ],
      );
    },
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    required IconData icon,
    bool required = false,
    bool numeric = false,
    bool fullWidth = false,
    String? Function(String?)? validator,
  }) {
    final field = TextFormField(
      controller: controller,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18),
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      validator:
          validator ??
          (value) => required && (value == null || value.trim().isEmpty)
              ? 'Заполните поле'
              : null,
    );
    return fullWidth ? _FullWidthTtnField(field) : field;
  }

  static String? _positiveInteger(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    return parsed == null || parsed <= 0
        ? 'Укажите целое число больше нуля'
        : null;
  }

  static String? _positiveDecimal(String? value) {
    final parsed = double.tryParse((value?.trim() ?? '').replaceAll(',', '.'));
    return parsed == null || parsed <= 0 ? 'Укажите число больше нуля' : null;
  }

  static String? _optionalNonNegativeDecimal(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
    return parsed == null || parsed < 0
        ? 'Укажите ноль или положительное число'
        : null;
  }
}

class _FullWidthTtnField extends StatelessWidget {
  const _FullWidthTtnField(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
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
