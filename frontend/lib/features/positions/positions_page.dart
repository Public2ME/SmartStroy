import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/positions/position_category.dart';
import 'package:smartstroy_frontend/features/positions/position_item.dart';
import 'package:smartstroy_frontend/features/positions/positions_service.dart';

class PositionsPage extends StatefulWidget {
  const PositionsPage({
    required this.authService,
    required this.canWrite,
    super.key,
  });

  final AuthService authService;
  final bool canWrite;

  @override
  State<PositionsPage> createState() => _PositionsPageState();
}

class _PositionsPageState extends State<PositionsPage> {
  late final _service = PositionsService(widget.authService);
  final _searchController = TextEditingController();
  final _itemSearchController = TextEditingController();
  List<PositionCategory> _categories = [];
  List<PositionItem> _items = [];
  PositionCategory? _selectedCategory;
  bool _isLoading = true;
  bool _isLoadingItems = false;
  bool _hasMoreItems = false;
  bool _isWorking = false;
  Object? _loadError;
  Object? _itemsError;
  int _itemTotal = 0;
  int _itemsRequestVersion = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _itemSearchController.dispose();
    super.dispose();
  }

  Future<bool> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      _categories = await _service.list();
      return true;
    } catch (error) {
      _loadError = error;
      return false;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _isWorking = true);
    try {
      await action();
      final refreshed = await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            refreshed
                ? 'Справочник категорий обновлён'
                : 'Изменение сохранено, но список не удалось обновить: $_loadError',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выполнить операцию: $error')),
      );
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _runItem(
    Future<void> Function() action, {
    String successMessage = 'Сортамент обновлён',
  }) async {
    setState(() => _isWorking = true);
    try {
      await action();
      await _loadItems(reset: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _itemsError == null
                ? successMessage
                : '$successMessage, но список не удалось обновить: $_itemsError',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выполнить операцию: $error')),
      );
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _header(),
        Expanded(
          child: _selectedCategory == null ? _categoriesView() : _itemsView(),
        ),
      ],
    );
  }

  Widget _categoriesView() {
    final query = _searchController.text.trim().toLowerCase();
    final categories = _categories.where((category) {
      return query.isEmpty ||
          '${category.name} ${category.description}'.toLowerCase().contains(
            query,
          );
    }).toList();

    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_loadError != null) return _errorView();

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000
            ? 3
            : constraints.maxWidth >= 640
            ? 2
            : 1;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _toolbar(categories.length),
            const SizedBox(height: 16),
            if (categories.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      query.isEmpty
                          ? 'Категорий пока нет.'
                          : 'Категории не найдены.',
                    ),
                  ),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: categories.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  mainAxisExtent: 190,
                ),
                itemBuilder: (context, index) => _CategoryCard(
                  category: categories[index],
                  index: index,
                  canWrite: widget.canWrite,
                  isWorking: _isWorking,
                  onTap: () => _openCategory(categories[index]),
                  onEdit: () => _editCategory(category: categories[index]),
                  onDelete: () => _deleteCategory(categories[index]),
                ),
              ),
            const SizedBox(height: 16),
            const Text(
              'Категории общие для всех проектов и сохраняются в базе.',
              style: TextStyle(color: AppColors.slate600, fontSize: 12),
            ),
          ],
        );
      },
    );
  }

  Widget _header() => Material(
    color: AppColors.slate900,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.amber500,
              borderRadius: BorderRadius.circular(10),
            ),
            child: _selectedCategory == null
                ? const Icon(
                    Icons.inventory_2_outlined,
                    color: AppColors.slate900,
                  )
                : IconButton(
                    tooltip: 'К категориям',
                    onPressed: _closeCategory,
                    icon: const Icon(
                      Icons.arrow_back,
                      color: AppColors.slate900,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _selectedCategory?.name ?? 'Позиции',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _selectedCategory == null
                      ? 'Глобальный каталог категорий'
                      : 'Сортамент · $_itemTotal позиций',
                  style: const TextStyle(
                    color: AppColors.slate300,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Обновить',
            color: AppColors.amber500,
            onPressed: _isWorking
                ? null
                : _selectedCategory == null
                ? _load
                : () => _loadItems(reset: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    ),
  );

  void _openCategory(PositionCategory category) {
    _itemsRequestVersion++;
    _itemSearchController.clear();
    setState(() {
      _selectedCategory = category;
      _items = [];
      _itemTotal = 0;
      _hasMoreItems = false;
      _itemsError = null;
    });
    _loadItems(reset: true);
  }

  void _closeCategory() {
    _itemsRequestVersion++;
    setState(() {
      _selectedCategory = null;
      _items = [];
      _itemsError = null;
    });
  }

  Future<void> _loadItems({bool reset = false}) async {
    final category = _selectedCategory;
    if (category == null) return;

    final requestVersion = ++_itemsRequestVersion;
    setState(() {
      _isLoadingItems = true;
      _itemsError = null;
      if (reset) {
        _items = [];
        _itemTotal = 0;
        _hasMoreItems = false;
      }
    });
    try {
      final page = await _service.listItems(
        category.id,
        offset: reset ? 0 : _items.length,
        limit: 50,
        search: _itemSearchController.text,
      );
      if (!mounted ||
          requestVersion != _itemsRequestVersion ||
          _selectedCategory?.id != category.id) {
        return;
      }
      setState(() {
        _items = reset ? page.items : [..._items, ...page.items];
        _itemTotal = page.total;
        _hasMoreItems = _items.length < _itemTotal;
      });
    } catch (error) {
      if (!mounted ||
          requestVersion != _itemsRequestVersion ||
          _selectedCategory?.id != category.id) {
        return;
      }
      setState(() => _itemsError = error);
    } finally {
      if (mounted &&
          requestVersion == _itemsRequestVersion &&
          _selectedCategory?.id == category.id) {
        setState(() => _isLoadingItems = false);
      }
    }
  }

  Widget _itemsView() {
    if (_isLoadingItems && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_itemsError != null && _items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 40),
              const SizedBox(height: 12),
              Text('Не удалось загрузить сортамент: $_itemsError'),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _loadItems(reset: true),
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        _itemsToolbar(),
        if (_itemsError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text(
              'Не удалось загрузить следующую страницу: $_itemsError',
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        Expanded(
          child: _items.isEmpty
              ? Center(
                  child: Text(
                    _itemSearchController.text.trim().isEmpty
                        ? 'В этой категории пока нет позиций.'
                        : 'Подходящие позиции не найдены.',
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 900) {
                      return _itemsTable();
                    }
                    return _itemsCards();
                  },
                ),
        ),
      ],
    );
  }

  Widget _itemsCards() => ListView.separated(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
    itemCount: _items.length + (_hasMoreItems ? 1 : 0),
    separatorBuilder: (context, index) => const SizedBox(height: 8),
    itemBuilder: (context, index) {
      if (index == _items.length) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _isLoadingItems
                ? const CircularProgressIndicator()
                : OutlinedButton.icon(
                    onPressed: () => _loadItems(),
                    icon: const Icon(Icons.expand_more),
                    label: const Text('Загрузить ещё'),
                  ),
          ),
        );
      }
      return _PositionItemCard(
        item: _items[index],
        showCategory: _items[index].categoryId != _selectedCategory?.id,
        canWrite: widget.canWrite,
        isWorking: _isWorking,
        onEdit: () => _editItem(item: _items[index]),
        onDelete: () => _deleteItem(_items[index]),
      );
    },
  );

  Widget _itemsTable() => ListView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
    children: [
      Card(
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: const WidgetStatePropertyAll(AppColors.slate900),
            headingTextStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
            columns: [
              const DataColumn(label: Text('Наименование')),
              if (_selectedCategory?.parentId == null)
                const DataColumn(label: Text('Категория')),
              const DataColumn(label: Text('Параметры')),
              const DataColumn(label: Text('Ед.')),
              const DataColumn(label: Text('Цена')),
              const DataColumn(label: Text('Источник')),
              if (widget.canWrite) const DataColumn(label: Text('Действия')),
            ],
            rows: [
              for (final item in _items)
                DataRow(
                  cells: [
                    DataCell(
                      SizedBox(
                        width: 260,
                        child: Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    if (_selectedCategory?.parentId == null)
                      DataCell(
                        SizedBox(
                          width: 150,
                          child: Text(
                            item.categoryName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    DataCell(
                      SizedBox(
                        width: 300,
                        child: Text(
                          _attributesLabel(item.attributes),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    DataCell(Text(item.unit ?? '—')),
                    DataCell(
                      SizedBox(
                        width: 230,
                        child: Text(
                          item.pricesForItemUnit.isEmpty
                              ? '—'
                              : item.pricesForItemUnit
                                    .map(_priceLabel)
                                    .join('\n'),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    DataCell(
                      SizedBox(
                        width: 160,
                        child: Text(
                          item.sourceFile ?? 'Вручную',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                    if (widget.canWrite)
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Редактировать позицию',
                              onPressed: _isWorking
                                  ? null
                                  : () => _editItem(item: item),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Удалить позицию',
                              color: Colors.red.shade700,
                              onPressed: _isWorking
                                  ? null
                                  : () => _deleteItem(item),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
      if (_hasMoreItems)
        Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _loadMoreButton(),
          ),
        ),
    ],
  );

  Widget _itemsToolbar() => Card(
    margin: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    color: AppColors.slate100,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 360,
            child: TextField(
              controller: _itemSearchController,
              decoration: InputDecoration(
                labelText: 'Поиск по сортаменту',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Искать',
                  onPressed: () => _loadItems(reset: true),
                  icon: const Icon(Icons.arrow_forward),
                ),
                isDense: true,
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _loadItems(reset: true),
            ),
          ),
          Text(
            'Позиций: $_itemTotal',
            style: const TextStyle(
              color: AppColors.slate600,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Text(
            'Цены справочные и требуют подтверждения.',
            style: TextStyle(color: AppColors.slate600, fontSize: 12),
          ),
          if (widget.canWrite)
            FilledButton.icon(
              onPressed: _isWorking ? null : () => _editItem(),
              icon: const Icon(Icons.add),
              label: const Text('Добавить позицию'),
            ),
        ],
      ),
    ),
  );

  Widget _loadMoreButton() => _isLoadingItems
      ? const CircularProgressIndicator()
      : OutlinedButton.icon(
          onPressed: _loadItems,
          icon: const Icon(Icons.expand_more),
          label: const Text('Загрузить ещё'),
        );

  String _attributesLabel(Map<String, dynamic> attributes) {
    if (attributes.isEmpty) return '—';
    const labels = <String, String>{
      'diameterMm': 'Диаметр',
      'wallThicknessMm': 'Стенка',
      'weightKgPerM': 'Вес',
      'steelGrades': 'Сталь',
      'standard': 'ГОСТ/ТУ',
      'section': 'Профиль',
      'length': 'Длина',
      'purpose': 'Назначение',
      'productGroup': 'Группа',
      'sizeRange': 'Размеры',
      'profileHeight': 'Высота',
      'markingRange': 'Маркировка',
      'application': 'Применение',
      'construction': 'Конструкция',
      'diameterRange': 'Диаметр',
      'specification': 'Характеристики',
      'materialGrades': 'Материал',
      'inspection': 'Контроль',
    };
    return attributes.entries
        .where(
          (entry) =>
              entry.value != null &&
              entry.value.toString().isNotEmpty &&
              entry.key != 'imageUrl' &&
              entry.key != 'sourceUrl',
        )
        .map(
          (entry) =>
              '${labels[entry.key] ?? entry.key}: ${entry.value.toString()}',
        )
        .join('; ');
  }

  String _priceLabel(PositionPrice price) {
    final amount = price.minAmount != null && price.maxAmount != null
        ? '${price.minAmount}–${price.maxAmount}'
        : price.amount;
    final taxDetails = [
      if (price.amountWithVat != null && price.amountWithVat != price.amount)
        'с НДС: ${price.amountWithVat}',
      if (price.amountWithoutVat != null) 'без НДС: ${price.amountWithoutVat}',
    ];
    final taxSuffix = taxDetails.isEmpty ? '' : ' (${taxDetails.join(', ')})';
    return '$amount ${price.currency} / ${price.unit}$taxSuffix';
  }

  List<PositionCategory> _editCategories() {
    final selected = _selectedCategory;
    if (selected == null) return _categories;
    final parentId = selected.parentId ?? selected.id;
    final children = _categories
        .where((category) => category.parentId == parentId)
        .toList();
    return children.isEmpty ? [selected] : children;
  }

  Future<void> _editItem({PositionItem? item}) async {
    final selectedCategory = _selectedCategory;
    if (selectedCategory == null) return;
    final availableCategories = _editCategories();
    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _PositionItemFormDialog(
        categories: availableCategories,
        selectedCategory: selectedCategory,
        item: item,
      ),
    );
    if (result == null) return;

    final categoryId = result.remove('categoryId') as String;
    if (item == null) {
      await _runItem(
        () => _service.createItem(categoryId, result),
        successMessage: 'Позиция добавлена',
      );
    } else {
      await _runItem(
        () => _service.updateItem(item.categoryId, item.id, {
          ...result,
          'categoryId': categoryId,
        }),
        successMessage: 'Позиция сохранена',
      );
    }
  }

  Future<void> _deleteItem(PositionItem item) async {
    final imported = item.sourceKind != 'MANUAL';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить позицию?'),
        content: Text(
          imported
              ? '«${item.name}» будет скрыта. Она загружена из ${item.sourceFile ?? 'источника'} и вернётся при следующем запуске seed.'
              : '«${item.name}» будет скрыта из сортамента. Запись останется в базе.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _runItem(
        () => _service.deleteItem(item.categoryId, item.id),
        successMessage: 'Позиция удалена',
      );
    }
  }

  Widget _toolbar(int count) => Card(
    color: AppColors.slate100,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 360,
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Поиск по категориям',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Text(
            'Категорий: $count',
            style: const TextStyle(
              color: AppColors.slate600,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (widget.canWrite)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.amber500,
                foregroundColor: AppColors.slate900,
              ),
              onPressed: _isWorking ? null : _editCategory,
              icon: const Icon(Icons.add),
              label: const Text('Добавить категорию'),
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
          Text('Не удалось загрузить категории: $_loadError'),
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

  Future<void> _editCategory({PositionCategory? category}) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _PositionCategoryFormDialog(category: category),
    );
    if (data == null) return;
    await _run(
      () => category == null
          ? _service.create(data)
          : _service.update(category.id, data),
    );
  }

  Future<void> _deleteCategory(PositionCategory category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить категорию?'),
        content: Text(
          '«${category.name}» будет скрыта из общего каталога. Запись останется в базе.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() => _service.delete(category.id));
    }
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.index,
    required this.canWrite,
    required this.isWorking,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final PositionCategory category;
  final int index;
  final bool canWrite;
  final bool isWorking;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.slate100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(category.icon, color: AppColors.slate900),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${(index + 1).toString().padLeft(2, '0')} / ГЛОБАЛЬНАЯ КАТЕГОРИЯ',
                    style: const TextStyle(
                      color: AppColors.slate600,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (canWrite) ...[
                  IconButton(
                    tooltip: 'Редактировать',
                    visualDensity: VisualDensity.compact,
                    onPressed: isWorking ? null : onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Удалить',
                    visualDensity: VisualDensity.compact,
                    color: Colors.red.shade700,
                    onPressed: isWorking ? null : onDelete,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Text(
                category.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.slate600, height: 1.35),
              ),
            ),
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(
                Icons.arrow_forward,
                color: AppColors.slate600,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PositionItemCard extends StatelessWidget {
  const _PositionItemCard({
    required this.item,
    required this.showCategory,
    required this.canWrite,
    required this.isWorking,
    required this.onEdit,
    required this.onDelete,
  });

  final PositionItem item;
  final bool showCategory;
  final bool canWrite;
  final bool isWorking;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  static const _attributeLabels = <String, String>{
    'diameterMm': 'Диаметр',
    'wallThicknessMm': 'Стенка',
    'weightKgPerM': 'Вес',
    'steelGrades': 'Сталь',
    'standard': 'Стандарт',
    'section': 'Профиль',
    'length': 'Длина',
    'purpose': 'Назначение',
    'productGroup': 'Группа',
    'sizeRange': 'Размеры',
    'profileHeight': 'Высота',
    'markingRange': 'Маркировка',
    'application': 'Применение',
    'construction': 'Конструкция',
    'diameterRange': 'Диапазон диаметров',
    'specification': 'Характеристики',
    'materialGrades': 'Материал',
    'inspection': 'Контроль',
  };

  @override
  Widget build(BuildContext context) {
    final visibleAttributes = item.attributes.entries
        .where(
          (entry) =>
              _attributeLabels.containsKey(entry.key) &&
              entry.value != null &&
              entry.value.toString().isNotEmpty,
        )
        .take(5);

    return Card(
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
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (item.unit != null)
                  Chip(
                    label: Text(item.unit!),
                    visualDensity: VisualDensity.compact,
                  ),
                if (canWrite) ...[
                  IconButton(
                    tooltip: 'Редактировать позицию',
                    onPressed: isWorking ? null : onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Удалить позицию',
                    color: Colors.red.shade700,
                    onPressed: isWorking ? null : onDelete,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ],
            ),
            if (showCategory && item.categoryName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  item.categoryName,
                  style: const TextStyle(
                    color: AppColors.slate600,
                    fontSize: 12,
                  ),
                ),
              ),
            for (final attribute in visibleAttributes)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  '${_attributeLabels[attribute.key]}: ${attribute.value}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.slate600,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            if (item.pricesForItemUnit.isEmpty)
              const Text(
                'Справочная позиция · цена не указана',
                style: TextStyle(
                  color: AppColors.slate600,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              for (final price in item.pricesForItemUnit)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _priceLabel(price),
                    style: const TextStyle(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            if (item.sourceFile != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Источник: ${item.sourceFile}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.slate600,
                    fontSize: 10,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _priceLabel(PositionPrice price) {
    final range = price.minAmount != null && price.maxAmount != null
        ? '${price.minAmount}–${price.maxAmount}'
        : price.amount;
    final taxDetails = [
      if (price.amountWithVat != null && price.amountWithVat != price.amount)
        'с НДС: ${price.amountWithVat}',
      if (price.amountWithoutVat != null) 'без НДС: ${price.amountWithoutVat}',
    ];
    final taxSuffix = taxDetails.isEmpty ? '' : ' (${taxDetails.join(', ')})';
    return '$range ${price.currency} / ${price.unit}$taxSuffix';
  }
}

class _PositionItemFormDialog extends StatefulWidget {
  const _PositionItemFormDialog({
    required this.categories,
    required this.selectedCategory,
    this.item,
  });

  final List<PositionCategory> categories;
  final PositionCategory selectedCategory;
  final PositionItem? item;

  @override
  State<_PositionItemFormDialog> createState() =>
      _PositionItemFormDialogState();
}

class _PositionItemFormDialogState extends State<_PositionItemFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late String? _unit = widget.item?.unit;
  final List<_AttributeInput> _attributes = [];
  final List<_PriceInput> _prices = [];
  late String _categoryId = _initialCategoryId();

  static const _attributeOptions = <String, String>{
    'diameterMm': 'Диаметр, мм',
    'wallThicknessMm': 'Толщина стенки, мм',
    'weightKgPerM': 'Вес, кг/м',
    'steelGrades': 'Марка стали',
    'standard': 'ГОСТ / ТУ',
    'section': 'Профиль',
    'length': 'Длина',
    'purpose': 'Назначение',
    'productGroup': 'Группа продукции',
    'sizeRange': 'Диапазон размеров',
    'profileHeight': 'Высота профиля',
    'markingRange': 'Маркировка',
    'application': 'Применение',
    'construction': 'Конструкция',
    'diameterRange': 'Диапазон диаметров',
    'specification': 'Характеристики',
    'materialGrades': 'Материал',
    'inspection': 'Контроль',
  };
  static const _numericAttributeKeys = {
    'diameterMm',
    'wallThicknessMm',
    'weightKgPerM',
    'profileHeight',
  };
  static const _preservedAttributeKeys = {
    'sourceUrl',
    'imageUrl',
    'referenceOnly',
  };
  static const _customAttribute = '__custom__';
  static const _unitOptions = ['м', 'м.п.', 'т', 'шт', 'шт.'];

  @override
  void initState() {
    super.initState();
    final existingAttributes =
        widget.item?.attributes ?? const <String, dynamic>{};
    for (final entry in existingAttributes.entries) {
      if (!_preservedAttributeKeys.contains(entry.key)) {
        _attributes.add(
          _AttributeInput(entry.key, value: entry.value.toString()),
        );
      }
    }
    for (final price
        in widget.item?.pricesForItemUnit ?? const <PositionPrice>[]) {
      _prices.add(_PriceInput.fromPrice(price));
    }
  }

  String _initialCategoryId() {
    final existingId = widget.item?.categoryId;
    if (existingId != null &&
        widget.categories.any((category) => category.id == existingId)) {
      return existingId;
    }
    if (widget.categories.any(
      (category) => category.id == widget.selectedCategory.id,
    )) {
      return widget.selectedCategory.id;
    }
    return widget.categories.first.id;
  }

  @override
  void dispose() {
    _name.dispose();
    for (final attribute in _attributes) {
      attribute.dispose();
    }
    for (final price in _prices) {
      price.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.item == null ? 'Новая позиция' : 'Редактирование позиции',
    ),
    content: SizedBox(
      width: MediaQuery.sizeOf(context).width > 800
          ? 720
          : MediaQuery.sizeOf(context).width * 0.88,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.68,
        ),
        child: Form(
          key: _formKey,
          child: ListView(
            shrinkWrap: true,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Наименование *'),
                validator: (value) => value?.trim().isEmpty ?? true
                    ? 'Введите наименование позиции'
                    : null,
              ),
              const SizedBox(height: 12),
              if (widget.categories.length > 1)
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Категория'),
                  items: [
                    for (final category in widget.categories)
                      DropdownMenuItem(
                        value: category.id,
                        child: Text(category.name),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _categoryId = value);
                  },
                ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _unit,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Единица измерения',
                ),
                items: [
                  for (final unit in {..._unitOptions, ?_unit})
                    DropdownMenuItem(value: unit, child: Text(unit)),
                ],
                validator: (value) => _prices.isNotEmpty && value == null
                    ? 'Выберите единицу измерения'
                    : null,
                onChanged: (value) => setState(() => _unit = value),
              ),
              const SizedBox(height: 12),
              _sectionTitle(
                title: 'Характеристики',
                action: TextButton.icon(
                  onPressed: _addAttribute,
                  icon: const Icon(Icons.add),
                  label: const Text('Добавить поле'),
                ),
              ),
              for (var index = 0; index < _attributes.length; index++)
                _attributeField(index),
              if (_attributes.isEmpty)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Добавьте текстовые или числовые параметры позиции.',
                    style: TextStyle(color: AppColors.slate600, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 12),
              _sectionTitle(
                title: 'Цены',
                action: TextButton.icon(
                  onPressed: _addPrice,
                  icon: const Icon(Icons.add),
                  label: const Text('Добавить цену'),
                ),
              ),
              for (var index = 0; index < _prices.length; index++)
                _priceFields(index),
              if (widget.item != null &&
                  widget.item!.unit != null &&
                  widget.item!.pricesForItemUnit.length !=
                      widget.item!.prices.length)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Цены в других единицах не используются и будут удалены при сохранении.',
                    style: TextStyle(color: Colors.deepOrange),
                  ),
                ),
              if (_prices.isEmpty)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'В выбранной единице цены пока нет.',
                    style: TextStyle(color: AppColors.slate600, fontSize: 12),
                  ),
                ),
              if (widget.item != null &&
                  widget.item!.sourceKind != 'MANUAL') ...[
                const SizedBox(height: 12),
                const Text(
                  'Внимание: следующий запуск импорта прайсов перезапишет эту позицию.',
                  style: TextStyle(color: Colors.deepOrange),
                ),
              ],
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
      FilledButton(onPressed: _save, child: const Text('Сохранить')),
    ],
  );

  Widget _sectionTitle({required String title, required Widget action}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final titleWidget = Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.slate900,
            ),
          );
          if (constraints.maxWidth < 360) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [titleWidget, action],
            );
          }
          return Row(
            children: [
              Expanded(child: titleWidget),
              action,
            ],
          );
        },
      );

  Widget _attributeField(int index) {
    final attribute = _attributes[index];
    final options = <String, String>{
      ..._attributeOptions,
      if (!_attributeOptions.containsKey(attribute.key) &&
          attribute.key != _customAttribute)
        attribute.key: attribute.key,
      _customAttribute: 'Другая характеристика',
    };
    final selector = DropdownButtonFormField<String>(
      initialValue: attribute.key,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Характеристика',
        isDense: true,
      ),
      items: [
        for (final entry in options.entries)
          DropdownMenuItem(
            value: entry.key,
            child: Text(entry.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) {
        if (value != null) setState(() => attribute.key = value);
      },
    );
    final customName = TextFormField(
      controller: attribute.customName,
      decoration: const InputDecoration(labelText: 'Название', isDense: true),
      validator: (value) =>
          value?.trim().isEmpty ?? true ? 'Введите название' : null,
    );
    final valueField = TextFormField(
      controller: attribute.value,
      keyboardType: _numericAttributeKeys.contains(attribute.key)
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: _numericAttributeKeys.contains(attribute.key)
            ? 'Числовое значение'
            : 'Текстовое значение',
        isDense: true,
      ),
      validator: (value) {
        if (_numericAttributeKeys.contains(attribute.key) &&
            (value?.trim().isNotEmpty ?? false) &&
            num.tryParse(value!.trim().replaceAll(',', '.')) == null) {
          return 'Введите число';
        }
        return null;
      },
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: selector),
                    IconButton(
                      tooltip: 'Удалить характеристику',
                      onPressed: () => _removeAttribute(index),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ],
                ),
                if (attribute.key == _customAttribute) customName,
                valueField,
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 4, child: selector),
              if (attribute.key == _customAttribute) ...[
                const SizedBox(width: 8),
                Expanded(flex: 3, child: customName),
              ],
              const SizedBox(width: 8),
              Expanded(flex: 5, child: valueField),
              IconButton(
                tooltip: 'Удалить характеристику',
                onPressed: () => _removeAttribute(index),
                icon: const Icon(Icons.remove_circle_outline),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _priceFields(int index) {
    final price = _prices[index];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: AppColors.slate100,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final currencyField = DropdownButtonFormField<String>(
                  initialValue: price.currency,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Валюта',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'BYN', child: Text('BYN')),
                    DropdownMenuItem(value: 'RUB', child: Text('RUB')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => price.currency = value);
                    }
                  },
                );
                final removeButton = IconButton(
                  tooltip: 'Удалить цену',
                  onPressed: () => _removePrice(index),
                  icon: const Icon(Icons.delete_outline),
                );
                if (constraints.maxWidth < 360) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: currencyField),
                          removeButton,
                        ],
                      ),
                    ],
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(width: 140, child: currencyField),
                    removeButton,
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _moneyField(price.amount, 'Цена', required: true),
                _moneyField(price.withVat, 'С НДС'),
                _moneyField(price.withoutVat, 'Без НДС'),
                _moneyField(price.minimum, 'Цена от'),
                _moneyField(price.maximum, 'Цена до'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _moneyField(
    TextEditingController controller,
    String label, {
    bool required = false,
  }) => SizedBox(
    width: 120,
    child: TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, isDense: true),
      validator: (value) {
        final text = value?.trim() ?? '';
        final number = num.tryParse(text.replaceAll(',', '.'));
        if (required && text.isEmpty) return 'Обязательно';
        if (text.isNotEmpty && (number == null || number < 0)) {
          return 'Введите сумму';
        }
        return null;
      },
    ),
  );

  void _addAttribute() {
    final usedKeys = _attributes.map((attribute) => attribute.key).toSet();
    final nextKey = _attributeOptions.keys.firstWhere(
      (key) => !usedKeys.contains(key),
      orElse: () => _customAttribute,
    );
    setState(() => _attributes.add(_AttributeInput(nextKey)));
  }

  void _removeAttribute(int index) {
    final attribute = _attributes.removeAt(index);
    attribute.dispose();
    setState(() {});
  }

  void _addPrice() => setState(() => _prices.add(_PriceInput()));

  void _removePrice(int index) {
    final price = _prices.removeAt(index);
    price.dispose();
    setState(() {});
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final existingAttributes =
        widget.item?.attributes ?? const <String, dynamic>{};
    final attributes = <String, Object?>{
      for (final entry in existingAttributes.entries)
        if (_preservedAttributeKeys.contains(entry.key)) entry.key: entry.value,
    };
    for (final attribute in _attributes) {
      final key = attribute.key == _customAttribute
          ? attribute.customName.text.trim()
          : attribute.key;
      final value = attribute.value.text.trim();
      if (key.isEmpty || value.isEmpty) continue;
      if (attributes.containsKey(key)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Название характеристики повторяется.')),
        );
        return;
      }
      attributes[key] = _numericAttributeKeys.contains(key)
          ? num.parse(value.replaceAll(',', '.'))
          : value;
    }
    for (final price in _prices) {
      final min = num.tryParse(price.minimum.text.trim().replaceAll(',', '.'));
      final max = num.tryParse(price.maximum.text.trim().replaceAll(',', '.'));
      if (min != null && max != null && min > max) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Цена «от» не может превышать цену «до».'),
          ),
        );
        return;
      }
    }
    final prices = _prices.map((price) {
      final values = <String, Object?>{
        'unit': _unit!,
        'currency': price.currency,
        'amount': price.amount.text.trim().replaceAll(',', '.'),
      };
      for (final entry in <String, TextEditingController>{
        'amountWithVat': price.withVat,
        'amountWithoutVat': price.withoutVat,
        'minAmount': price.minimum,
        'maxAmount': price.maximum,
      }.entries) {
        final value = entry.value.text.trim();
        if (value.isNotEmpty) values[entry.key] = value.replaceAll(',', '.');
      }
      return values;
    }).toList();
    Navigator.pop(context, <String, Object?>{
      'categoryId': _categoryId,
      'name': _name.text.trim(),
      'unit': _unit,
      'attributes': attributes,
      'prices': prices,
    });
  }
}

class _AttributeInput {
  _AttributeInput(this.key, {String value = ''})
    : value = TextEditingController(text: value),
      customName = TextEditingController(text: key == '__custom__' ? '' : key);

  String key;
  final TextEditingController value;
  final TextEditingController customName;

  void dispose() {
    value.dispose();
    customName.dispose();
  }
}

class _PriceInput {
  _PriceInput({
    this.currency = 'BYN',
    String amount = '',
    String withVat = '',
    String withoutVat = '',
    String minimum = '',
    String maximum = '',
  }) : amount = TextEditingController(text: amount),
       withVat = TextEditingController(text: withVat),
       withoutVat = TextEditingController(text: withoutVat),
       minimum = TextEditingController(text: minimum),
       maximum = TextEditingController(text: maximum);

  factory _PriceInput.fromPrice(PositionPrice price) => _PriceInput(
    currency: price.currency,
    amount: price.amount,
    withVat: price.amountWithVat ?? '',
    withoutVat: price.amountWithoutVat ?? '',
    minimum: price.minAmount ?? '',
    maximum: price.maxAmount ?? '',
  );

  String currency;
  final TextEditingController amount;
  final TextEditingController withVat;
  final TextEditingController withoutVat;
  final TextEditingController minimum;
  final TextEditingController maximum;

  void dispose() {
    amount.dispose();
    withVat.dispose();
    withoutVat.dispose();
    minimum.dispose();
    maximum.dispose();
  }
}

class _PositionCategoryFormDialog extends StatefulWidget {
  const _PositionCategoryFormDialog({this.category});

  final PositionCategory? category;

  @override
  State<_PositionCategoryFormDialog> createState() =>
      _PositionCategoryFormDialogState();
}

class _PositionCategoryFormDialogState
    extends State<_PositionCategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late final _description = TextEditingController(
    text: widget.category?.description ?? '',
  );
  late String _iconKey = widget.category?.iconKey ?? 'category';

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.category == null ? 'Новая категория' : 'Редактирование категории',
    ),
    content: SizedBox(
      width: 480,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Название *'),
                validator: (value) => value?.trim().isEmpty ?? true
                    ? 'Введите название категории'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Описание',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _iconKey,
                decoration: const InputDecoration(labelText: 'Значок'),
                items: [
                  for (final entry in positionCategoryIcons.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Row(
                        children: [
                          Icon(entry.value),
                          const SizedBox(width: 10),
                          Text(positionCategoryIconLabels[entry.key]!),
                        ],
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _iconKey = value);
                },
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
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(context, <String, Object?>{
            'name': _name.text.trim(),
            'description': _description.text.trim(),
            'iconKey': _iconKey,
          });
        },
        child: const Text('Сохранить'),
      ),
    ],
  );
}
