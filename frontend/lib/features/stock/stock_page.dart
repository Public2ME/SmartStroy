import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/stock/stock_models.dart';
import 'package:smartstroy_frontend/features/stock/stock_service.dart';

class StockPage extends StatefulWidget {
  const StockPage({
    required this.authService,
    required this.canWrite,
    super.key,
  });

  final AuthService authService;
  final bool canWrite;

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  static const _units = [
    'шт.',
    'м',
    'м.п.',
    'кг',
    'т',
    'л',
    'м²',
    'м³',
    'компл.',
  ];
  static const _typicalParameters = [
    _StockParameterPreset('Диаметр', 'мм'),
    _StockParameterPreset('Толщина стенки', 'мм'),
    _StockParameterPreset('Длина', 'м'),
    _StockParameterPreset('Ширина', 'мм'),
    _StockParameterPreset('Высота', 'мм'),
    _StockParameterPreset('Масса', 'кг'),
    _StockParameterPreset('Марка', ''),
    _StockParameterPreset('Стандарт / ГОСТ', ''),
    _StockParameterPreset('Сечение', ''),
    _StockParameterPreset('Цвет', ''),
  ];

  late final _service = StockService(widget.authService);
  List<StockCategoryRecord> _categories = [];
  List<StockItemRecord> _items = [];
  List<StockWarehouseRecord> _warehouses = [];
  StockCategoryRecord? _selectedCategory;
  bool _showWarehouses = false;
  bool _isLoading = true;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      if (_showWarehouses) {
        _warehouses = await _service.listWarehouses();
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
      _header(),
      Expanded(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? _errorView()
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
              tooltip: 'Назад к категориям',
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
            if (widget.canWrite) ...[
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
        maxCrossAxisExtent: 330,
        mainAxisExtent: 300,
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SizedBox(
                    width: double.infinity,
                    child: Image.network(
                      widget.authService.assetUrl(category.imageUrl),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const ColoredBox(
                        color: Color(0xFFF1F5F9),
                        child: Center(
                          child: Icon(Icons.image_not_supported_outlined),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              category.description.isEmpty
                                  ? 'Товаров: ${category.itemCount}'
                                  : category.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (widget.canWrite)
                        PopupMenuButton<String>(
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
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _itemDirectory() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Товаров: ${_items.length}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (widget.canWrite)
            FilledButton.icon(
              onPressed: () => _editStockItem(),
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('Добавить товар'),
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
      else
        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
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
                      if (widget.canWrite)
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Изменить товар',
                                onPressed: () => _editStockItem(item),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip:
                                    item.receiptCount == 0 &&
                                        (double.tryParse(item.quantity) ?? 0) <=
                                            0
                                    ? 'Удалить товар'
                                    : 'Нельзя удалить товар с остатком или историей приемок',
                                onPressed:
                                    item.receiptCount == 0 &&
                                        (double.tryParse(item.quantity) ?? 0) <=
                                            0
                                    ? () => _deleteStockItem(item)
                                    : null,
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
    ],
  );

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
    PlatformFile? selectedFile;
    Uint8List? selectedImageBytes;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(category == null ? 'Новая категория' : 'Категория'),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Наименование',
                      ),
                      validator: _requiredValidator,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: description,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Описание'),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final result = await FilePicker.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
                        );
                        if (result.isNotEmpty) {
                          final selected = result.first;
                          final bytes = await selected.readAsBytes();
                          setDialogState(() {
                            selectedFile = selected;
                            selectedImageBytes = bytes;
                          });
                        }
                      },
                      icon: const Icon(Icons.image_outlined),
                      label: Text(
                        selectedFile?.name ??
                            (category == null
                                ? 'Выбрать картинку'
                                : 'Заменить картинку'),
                      ),
                    ),
                    if (category != null && selectedFile == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Image.network(
                          widget.authService.assetUrl(category.imageUrl),
                          height: 100,
                          errorBuilder: (_, _, _) =>
                              const Text('Текущее изображение недоступно'),
                        ),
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
                if (selectedFile == null && category == null) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Выберите картинку категории'),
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
    );
    if (saved == true && mounted) {
      await _run(() async {
        final bytes = selectedImageBytes;
        if (category == null) {
          if (bytes == null || selectedFile == null) {
            throw StateError('Не удалось прочитать файл изображения.');
          }
          await _service.createCategory(
            name: name.text.trim(),
            description: description.text.trim(),
            imageBytes: bytes,
            fileName: selectedFile!.name,
          );
        } else {
          await _service.updateCategory(
            id: category.id,
            name: name.text.trim(),
            description: description.text.trim(),
            imageBytes: bytes,
            fileName: selectedFile?.name,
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
      builder: (dialogContext) => AlertDialog(
        title: Text(warehouse == null ? 'Новый склад' : 'Изменить склад'),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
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
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Сохранить'),
          ),
        ],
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

  Future<void> _editStockItem([StockItemRecord? item]) async {
    final category = _selectedCategory;
    if (category == null) return;
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: item?.name ?? '');
    var unit = item?.unit ?? _units.first;
    final parameters = item == null
        ? <_AttributeInput>[_AttributeInput()]
        : [
            for (final entry in item.attributes.entries)
              _AttributeInput(
                name: entry.key,
                value: entry.value,
                unit: item.attributeUnits[entry.key] ?? '',
              ),
          ];
    if (parameters.isEmpty) parameters.add(_AttributeInput());

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(item == null ? 'Новый товар' : 'Изменить товар'),
          content: SizedBox(
            width: 620,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Категория: ${category.name}'),
                    ),
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Наименование товара',
                      ),
                      validator: _requiredValidator,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: unit,
                      decoration: const InputDecoration(
                        labelText: 'Единица измерения товара',
                      ),
                      items: [
                        for (final value in _units)
                          DropdownMenuItem(value: value, child: Text(value)),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => unit = value);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    _parameterEditor(parameters, setDialogState),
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
                if (_hasInvalidParameters(parameters)) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Для каждого параметра укажите и название, и значение.',
                      ),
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
          await _service.createItem(category.id, data);
        } else {
          await _service.updateItem(item.id, data);
        }
      }, item == null ? 'Товар создан' : 'Товар изменен');
    }
    name.dispose();
    for (final parameter in parameters) {
      parameter.dispose();
    }
  }

  Future<void> _deleteStockItem(StockItemRecord item) async {
    if (!await _confirm('Удалить товар «${item.name}»?')) return;
    await _run(() => _service.deleteItem(item.id), 'Товар удален');
  }

  Widget _parameterEditor(
    List<_AttributeInput> parameters,
    void Function(VoidCallback) setDialogState,
  ) => Column(
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Параметры товара',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          PopupMenuButton<_StockParameterPreset>(
            tooltip: 'Добавить типовой или свой параметр',
            onSelected: (preset) => setDialogState(() {
              parameters.add(
                _AttributeInput(
                  name: preset.isCustom ? '' : preset.name,
                  unit: preset.unit,
                ),
              );
            }),
            itemBuilder: (context) => [
              for (final preset in _typicalParameters)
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
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: _customParameterPreset,
                child: Text('Свой параметр'),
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
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: parameters[index].name,
                decoration: const InputDecoration(labelText: 'Параметр'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: TextField(
                controller: parameters[index].value,
                decoration: const InputDecoration(labelText: 'Значение'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: TextField(
                controller: parameters[index].unit,
                decoration: const InputDecoration(
                  labelText: 'Ед. изм. (необязательно)',
                ),
              ),
            ),
            IconButton(
              tooltip: 'Удалить параметр',
              onPressed: parameters.length == 1
                  ? null
                  : () => setDialogState(
                      () => parameters.removeAt(index).dispose(),
                    ),
              icon: const Icon(Icons.remove_circle_outline),
            ),
          ],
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
      _ReceiptLineInput(categoryId: defaultCategoryId),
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
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Приемка по накладной'),
          content: SizedBox(
            width: 760,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Выберите категорию для каждой позиции.'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Товарные позиции',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: lines.length >= 100
                              ? null
                              : () => setDialogState(
                                  () => lines.add(
                                    _ReceiptLineInput(
                                      categoryId: defaultCategoryId,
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
                                    setDialogState(
                                      () => lines[index].categoryId = value,
                                    );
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
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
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
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: lines[index].unit,
                                      decoration: const InputDecoration(
                                        labelText: 'Единица измерения',
                                      ),
                                      items: [
                                        for (final value in _units)
                                          DropdownMenuItem(
                                            value: value,
                                            child: Text(value),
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
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _parameterEditor(
                                lines[index].parameters,
                                setDialogState,
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: supplierId,
                      decoration: const InputDecoration(labelText: 'Поставщик'),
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
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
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
                    const SizedBox(height: 8),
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
                if (lines.any(
                  (line) => _hasInvalidParameters(line.parameters),
                )) {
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
  _ReceiptLineInput({required this.categoryId});

  final name = TextEditingController();
  final quantity = TextEditingController();
  String categoryId;
  String unit = 'шт.';
  final parameters = <_AttributeInput>[_AttributeInput()];

  void dispose() {
    name.dispose();
    quantity.dispose();
    for (final parameter in parameters) {
      parameter.dispose();
    }
  }
}

class _StockParameterPreset {
  const _StockParameterPreset(this.name, this.unit, {this.isCustom = false});

  final String name;
  final String unit;
  final bool isCustom;
}

const _customParameterPreset = _StockParameterPreset('', '', isCustom: true);

class _StockParameterValues {
  const _StockParameterValues({required this.attributes, required this.units});

  final Map<String, Object?> attributes;
  final Map<String, Object?> units;
}
