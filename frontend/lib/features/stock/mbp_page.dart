import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/stock/mbp_service.dart';

enum _MbpTab { availability, issues, movements }

const _mbpUnits = <String, String>{
  'шт.': 'штука',
  'компл.': 'комплект',
  'набор': 'набор',
  'упак.': 'упаковка',
  'коробка': 'коробка',
  'пара': 'пара',
  'лист': 'лист',
  'рул.': 'рулон',
  'мешок': 'мешок',
  'м': 'метр',
  'м.п.': 'погонный метр',
  'см': 'сантиметр',
  'м²': 'квадратный метр',
  'м³': 'кубический метр',
  'кг': 'килограмм',
  'г': 'грамм',
  'т': 'тонна',
  'л': 'литр',
  'мл': 'миллилитр',
};

class MbpPage extends StatefulWidget {
  const MbpPage({required this.authService, super.key});

  final AuthService authService;

  @override
  State<MbpPage> createState() => _MbpPageState();
}

class _MbpPageState extends State<MbpPage> {
  late final _service = MbpService(widget.authService);
  List<MbpItem> _items = [];
  List<MbpEmployee> _employees = [];
  List<MbpMovementRecord> _movements = [];
  final Map<String, TextEditingController> _quantityControllers = {};
  final Map<String, String?> _employeeSelections = {};
  final Set<String> _selectedItemIds = {};
  final TextEditingController _searchController = TextEditingController();
  _MbpTab _tab = _MbpTab.availability;
  String _search = '';
  String? _filterItemId;
  String? _filterEmployeeId;
  Object? _loadError;
  bool _isLoading = true;
  bool _onlyAvailable = false;
  bool _showFilters = false;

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
      final result = await Future.wait([
        _service.listItems(),
        _service.listEmployees(),
        _service.listMovements(),
      ]);
      _items = result[0] as List<MbpItem>;
      _employees = result[1] as List<MbpEmployee>;
      _movements = result[2] as List<MbpMovementRecord>;
      _syncRowInputs();
    } catch (error) {
      _loadError = error;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _receive() async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => const _MbpReceiptDialog(),
    );
    if (data == null) return;
    await _run(() => _service.receive(data), 'МБП принято на учет.');
  }

  Future<void> _editItem(MbpItem item) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _MbpEditDialog(item: item),
    );
    if (data == null) return;
    await _run(
      () => _service.updateItem(item.id, data),
      'Позиция МБП обновлена.',
    );
  }

  Future<void> _deleteItem(MbpItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить позицию МБП?'),
        content: const Text(
          'Позиция исчезнет из наличия, а записи в журнале сохранятся. '
          'Удалить можно только позицию с нулевым остатком.',
        ),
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
    );
    if (confirmed != true) return;
    await _run(
      () => _service.deleteItem(item.id),
      'Позиция МБП удалена из наличия.',
    );
  }

  void _syncRowInputs() {
    final itemIds = _items.map((item) => item.id).toSet();
    for (final item in _items) {
      _quantityControllers.putIfAbsent(item.id, () => TextEditingController());
    }
    for (final id in _quantityControllers.keys.toList()) {
      if (!itemIds.contains(id)) {
        _quantityControllers.remove(id)?.dispose();
        _employeeSelections.remove(id);
      }
    }
    final employeeIds = _employees.map((employee) => employee.id).toSet();
    _employeeSelections.removeWhere(
      (id, employeeId) =>
          !itemIds.contains(id) ||
          (employeeId != null && !employeeIds.contains(employeeId)),
    );
    _selectedItemIds.removeWhere((id) => !itemIds.contains(id));
  }

  Future<void> _issue(MbpItem item) async {
    final request = _issueRequest(item);
    if (request == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Укажите количество в пределах остатка и выберите сотрудника.',
          ),
        ),
      );
      return;
    }
    final completed = await _run(
      () => _service.issue(request),
      'МБП списано сотруднику.',
    );
    if (completed && mounted) _quantityControllers[item.id]?.clear();
  }

  Map<String, Object?>? _issueRequest(MbpItem item) {
    final quantity =
        double.tryParse(
          (_quantityControllers[item.id]?.text ?? '').replaceAll(',', '.'),
        ) ??
        0;
    final available = double.tryParse(item.quantity) ?? 0;
    final employeeId = _employeeSelections[item.id];
    if (quantity <= 0 || quantity > available || employeeId == null) {
      return null;
    }
    return {
      'itemId': item.id,
      'employeeUserId': employeeId,
      'quantity': quantity,
    };
  }

  Future<void> _issueSelected() async {
    final selected = _items
        .where((item) => _selectedItemIds.contains(item.id))
        .toList();
    if (selected.isEmpty) return;
    final requests = <Map<String, Object?>>[];
    for (final item in selected) {
      final request = _issueRequest(item);
      if (request == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Заполните количество и выберите сотрудника для «${item.name}».',
            ),
          ),
        );
        return;
      }
      requests.add(request);
    }

    final completed = await _run(
      () => _service.issueBatch(requests),
      'Списание выполнено для ${requests.length} позиций.',
    );
    if (completed && mounted) {
      setState(() {
        _selectedItemIds.clear();
        for (final item in selected) {
          _quantityControllers[item.id]?.clear();
        }
      });
    }
  }

  @override
  void dispose() {
    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    _searchController.dispose();
    super.dispose();
  }

  Future<bool> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      await _load();
      if (!mounted) return false;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
      return true;
    } catch (error) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выполнить операцию: $error')),
      );
      return false;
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
            : _mainView(),
      ),
    ],
  );

  Widget _header() => Material(
    color: const Color(0xFF0F172A),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            color: AppColors.amber500,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Малоценные предметы',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Обновить',
            color: Colors.white,
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    ),
  );

  Widget _mainView() => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Учет МБП',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _receive,
                  icon: const Icon(Icons.add),
                  label: const Text('Принять на учет'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _summaryCards(),
            const SizedBox(height: 18),
            _tabs(),
            const SizedBox(height: 12),
            _toolbar(),
            if (_showFilters && _tab != _MbpTab.availability) ...[
              const SizedBox(height: 12),
              _movementFilters(),
            ],
            const SizedBox(height: 10),
            if (_tab == _MbpTab.availability)
              _inventoryTable()
            else
              _movementTable(),
          ],
        ),
      ),
    ),
  );

  Widget _summaryCards() => Wrap(
    spacing: 12,
    runSpacing: 12,
    children: [
      _summaryCard(
        icon: Icons.inventory_2_outlined,
        color: const Color(0xFFF97316),
        title: 'Позиции на учете',
        value: '${_items.length}',
      ),
      _summaryCard(
        icon: Icons.widgets_outlined,
        color: const Color(0xFF16A36A),
        title: 'Общее наличие',
        value: _quantitySummary(
          _items.map((item) => (item.quantity, item.unit)),
        ),
      ),
      _summaryCard(
        icon: Icons.receipt_long_outlined,
        color: const Color(0xFF7C3AED),
        title: 'Списано за месяц',
        value: _quantitySummary(
          _movements
              .where(
                (movement) =>
                    movement.type == 'ISSUE' &&
                    movement.occurredAt.year == DateTime.now().year &&
                    movement.occurredAt.month == DateTime.now().month,
              )
              .map((movement) => (movement.quantity, movement.unit)),
        ),
      ),
    ],
  );

  Widget _summaryCard({
    required IconData icon,
    required Color color,
    required String title,
    required String value,
  }) => SizedBox(
    width: 250,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withAlpha(24),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.slate600),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  String _quantitySummary(Iterable<(String, String)> values) {
    final totals = <String, double>{};
    for (final (rawQuantity, unit) in values) {
      totals.update(
        unit,
        (total) => total + (double.tryParse(rawQuantity) ?? 0),
        ifAbsent: () => double.tryParse(rawQuantity) ?? 0,
      );
    }
    if (totals.isEmpty) return '0';
    return totals.entries
        .map((entry) => '${_formatQuantity(entry.value)} ${entry.key}')
        .join(' · ');
  }

  String _formatQuantity(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();

  Widget _tabs() => Row(
    children: [
      _tabButton(_MbpTab.availability, Icons.inventory_2_outlined, 'Наличие'),
      _tabButton(_MbpTab.issues, Icons.call_made_outlined, 'Списание'),
      _tabButton(_MbpTab.movements, Icons.swap_vert, 'Движения'),
    ],
  );

  Widget _tabButton(_MbpTab tab, IconData icon, String label) {
    final selected = _tab == tab;
    return InkWell(
      onTap: () => setState(() {
        _tab = tab;
        _showFilters = false;
      }),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? AppColors.slate900 : AppColors.slate600,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? AppColors.slate900 : AppColors.slate600,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 3,
              width: 82,
              color: selected ? AppColors.amber500 : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolbar() => Wrap(
    spacing: 10,
    runSpacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      SizedBox(
        width: 300,
        child: TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            hintText: 'Поиск по позиции...',
            prefixIcon: Icon(Icons.search),
            isDense: true,
          ),
          onChanged: (value) => setState(() => _search = value.trim()),
        ),
      ),
      if (_tab == _MbpTab.availability)
        FilterChip(
          label: const Text('Только в наличии'),
          selected: _onlyAvailable,
          onSelected: (value) => setState(() => _onlyAvailable = value),
        ),
      if (_tab != _MbpTab.availability)
        OutlinedButton.icon(
          onPressed: () => setState(() => _showFilters = !_showFilters),
          icon: const Icon(Icons.filter_list),
          label: const Text('Фильтры'),
        ),
      if (_tab == _MbpTab.availability)
        FilledButton.tonalIcon(
          onPressed: _selectedItemIds.isEmpty ? null : _issueSelected,
          icon: const Icon(Icons.playlist_add_check),
          label: Text(
            _selectedItemIds.isEmpty
                ? 'Массовое списание'
                : 'Списать выбранное (${_selectedItemIds.length})',
          ),
        ),
      IconButton(
        tooltip: 'Обновить данные',
        onPressed: _load,
        icon: const Icon(Icons.refresh),
      ),
    ],
  );

  Widget _inventoryTable() {
    final visibleItems = _items.where((item) {
      final matchesSearch = item.name.toLowerCase().contains(
        _search.toLowerCase(),
      );
      final hasStock = (double.tryParse(item.quantity) ?? 0) > 0;
      return matchesSearch && (!_onlyAvailable || hasStock);
    }).toList();
    if (visibleItems.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('По заданным условиям позиции МБП не найдены.'),
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Card(
        child: DataTable(
          columns: [
            DataColumn(
              label: Checkbox(
                value:
                    visibleItems.isNotEmpty &&
                    visibleItems.every(
                      (item) => _selectedItemIds.contains(item.id),
                    ),
                onChanged: (selected) => setState(() {
                  if (selected == true) {
                    _selectedItemIds.addAll(
                      visibleItems.map((item) => item.id),
                    );
                  } else {
                    _selectedItemIds.removeAll(
                      visibleItems.map((item) => item.id),
                    );
                  }
                }),
              ),
            ),
            DataColumn(label: Text('Позиция МБП')),
            DataColumn(label: Text('Наличие')),
            DataColumn(label: Text('Количество для списания')),
            DataColumn(label: Text('Кому списать')),
            DataColumn(label: Text('Списание')),
            DataColumn(label: Text('Управление')),
          ],
          rows: [
            for (final item in visibleItems)
              DataRow(
                cells: [
                  DataCell(
                    Checkbox(
                      value: _selectedItemIds.contains(item.id),
                      onChanged: (selected) => setState(() {
                        if (selected == true) {
                          _selectedItemIds.add(item.id);
                        } else {
                          _selectedItemIds.remove(item.id);
                        }
                      }),
                    ),
                  ),
                  DataCell(Text(item.name)),
                  DataCell(Text('${item.quantity} ${item.unit}')),
                  DataCell(
                    SizedBox(
                      width: 140,
                      child: TextField(
                        key: ValueKey('mbp-quantity-${item.id}'),
                        controller: _quantityControllers[item.id],
                        enabled: (double.tryParse(item.quantity) ?? 0) > 0,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Количество',
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(
                          'mbp-employee-${item.id}-${_employeeSelections[item.id]}',
                        ),
                        initialValue: _employeeSelections[item.id],
                        isExpanded: true,
                        decoration: const InputDecoration(
                          hintText: 'Выберите сотрудника',
                          isDense: true,
                        ),
                        items: [
                          for (final employee in _employees)
                            DropdownMenuItem(
                              value: employee.id,
                              child: Text(
                                employee.fullName,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _employees.isEmpty
                            ? null
                            : (value) => setState(
                                () => _employeeSelections[item.id] = value,
                              ),
                      ),
                    ),
                  ),
                  DataCell(
                    FilledButton.tonal(
                      onPressed:
                          (double.tryParse(item.quantity) ?? 0) > 0 &&
                              _employees.isNotEmpty
                          ? () => _issue(item)
                          : null,
                      child: const Text('Списать'),
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: ValueKey('mbp-edit-${item.id}'),
                          tooltip: 'Изменить позицию',
                          onPressed: () => _editItem(item),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          key: ValueKey('mbp-delete-${item.id}'),
                          tooltip: (double.tryParse(item.quantity) ?? 0) > 0
                              ? 'Сначала спишите остаток'
                              : 'Удалить позицию',
                          onPressed: (double.tryParse(item.quantity) ?? 0) > 0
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
    );
  }

  Widget _movementFilters() {
    final journalEmployees = <String, String>{
      for (final employee in _employees) employee.id: employee.fullName,
      for (final movement in _movements)
        if (movement.employeeId != null)
          movement.employeeId!: movement.employeeName ?? '',
    };
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      children: [
        SizedBox(
          width: 300,
          child: DropdownButtonFormField<String>(
            key: ValueKey('mbp-journal-item-$_filterItemId'),
            initialValue: _filterItemId ?? '',
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Фильтр по позиции МБП',
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('Все позиции')),
              for (final item in _items)
                DropdownMenuItem(value: item.id, child: Text(item.name)),
            ],
            onChanged: (value) => setState(
              () =>
                  _filterItemId = value == null || value.isEmpty ? null : value,
            ),
          ),
        ),
        SizedBox(
          width: 300,
          child: DropdownButtonFormField<String>(
            key: ValueKey('mbp-journal-employee-$_filterEmployeeId'),
            initialValue: _filterEmployeeId ?? '',
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Фильтр по получателю',
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('Все получатели')),
              for (final entry in journalEmployees.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => setState(
              () => _filterEmployeeId = value == null || value.isEmpty
                  ? null
                  : value,
            ),
          ),
        ),
      ],
    );
  }

  Widget _movementTable() {
    final movements = _movements.where((movement) {
      final isIssueTab = _tab == _MbpTab.issues;
      final matchesSearch =
          movement.itemName.toLowerCase().contains(_search.toLowerCase()) ||
          (movement.employeeName ?? '').toLowerCase().contains(
            _search.toLowerCase(),
          );
      return (!isIssueTab || movement.type == 'ISSUE') &&
          matchesSearch &&
          (_filterItemId == null || movement.itemId == _filterItemId) &&
          (_filterEmployeeId == null ||
              movement.employeeId == _filterEmployeeId);
    }).toList();
    if (movements.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('По заданным условиям движения не найдены.'),
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Card(
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Дата')),
            DataColumn(label: Text('Операция')),
            DataColumn(label: Text('Позиция МБП')),
            DataColumn(label: Text('Получатель')),
            DataColumn(label: Text('Количество')),
            DataColumn(label: Text('Документ / назначение')),
          ],
          rows: [
            for (final movement in movements)
              DataRow(
                cells: [
                  DataCell(Text(_formatDate(movement.occurredAt))),
                  DataCell(
                    Text(movement.type == 'ISSUE' ? 'Списание' : 'Поступление'),
                  ),
                  DataCell(Text(movement.itemName)),
                  DataCell(Text(movement.employeeName ?? '—')),
                  DataCell(Text('${movement.quantity} ${movement.unit}')),
                  DataCell(Text(movement.note.isEmpty ? '—' : movement.note)),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${twoDigits(local.day)}.${twoDigits(local.month)}.${local.year} '
        '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }

  Widget _errorView() => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Не удалось загрузить данные МБП.'),
          const SizedBox(height: 8),
          Text('$_loadError', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.tonal(onPressed: _load, child: const Text('Повторить')),
        ],
      ),
    ),
  );
}

class _MbpReceiptDialog extends StatefulWidget {
  const _MbpReceiptDialog();

  @override
  State<_MbpReceiptDialog> createState() => _MbpReceiptDialogState();
}

class _MbpReceiptDialogState extends State<_MbpReceiptDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _quantity = TextEditingController();
  final _document = TextEditingController();
  String _unit = 'шт.';

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _document.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Заполните поле' : null;

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final quantity = double.tryParse(_quantity.text.replaceAll(',', '.'));
    if (quantity == null || quantity <= 0) return;
    Navigator.pop(context, <String, Object?>{
      'name': _name.text.trim(),
      'unit': _unit,
      'quantity': quantity,
      'documentNumber': _document.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(20),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 560,
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 16, 18),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.slate100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    color: AppColors.slate900,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Принять на учет',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Добавьте позицию и укажите количество',
                        style: TextStyle(color: AppColors.slate600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Закрыть',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Данные МБП',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const ValueKey('mbp-receipt-name'),
                      controller: _name,
                      decoration: const InputDecoration(
                        labelText: 'Наименование',
                        hintText: 'Например, круг отрезной',
                        prefixIcon: Icon(Icons.label_outline),
                      ),
                      validator: _required,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<String>(
                            key: const ValueKey('mbp-receipt-unit'),
                            initialValue: _unit,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Единица измерения',
                              prefixIcon: Icon(Icons.straighten),
                            ),
                            items: [
                              for (final entry in _mbpUnits.entries)
                                DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(
                                    '${entry.key} — ${entry.value}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) setState(() => _unit = value);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            key: const ValueKey('mbp-receipt-quantity'),
                            controller: _quantity,
                            decoration: const InputDecoration(
                              labelText: 'Количество',
                              prefixIcon: Icon(Icons.numbers),
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (value) {
                              final number = double.tryParse(
                                (value ?? '').replaceAll(',', '.'),
                              );
                              return number == null || number <= 0
                                  ? 'Укажите количество больше нуля'
                                  : null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const ValueKey('mbp-receipt-document'),
                      controller: _document,
                      decoration: const InputDecoration(
                        labelText: 'Документ (необязательно)',
                        hintText: 'Номер накладной или акта',
                        prefixIcon: Icon(Icons.description_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Отмена'),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  key: const ValueKey('mbp-receipt-submit'),
                  onPressed: _save,
                  icon: const Icon(Icons.check),
                  label: const Text('Принять на учет'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _MbpEditDialog extends StatefulWidget {
  const _MbpEditDialog({required this.item});

  final MbpItem item;

  @override
  State<_MbpEditDialog> createState() => _MbpEditDialogState();
}

class _MbpEditDialogState extends State<_MbpEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late String _unit;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.item.name);
    _unit = widget.item.unit;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, <String, Object?>{
      'name': _name.text.trim(),
      'unit': _unit,
    });
  }

  @override
  Widget build(BuildContext context) {
    final units = _mbpUnits.containsKey(_unit)
        ? _mbpUnits
        : {..._mbpUnits, _unit: _unit};
    return AlertDialog(
      title: const Text('Изменить позицию МБП'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const ValueKey('mbp-edit-name'),
                controller: _name,
                decoration: const InputDecoration(labelText: 'Наименование'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Укажите наименование'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const ValueKey('mbp-edit-unit'),
                initialValue: _unit,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Единица измерения',
                ),
                items: [
                  for (final entry in units.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text('${entry.key} — ${entry.value}'),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _unit = value);
                },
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
          key: const ValueKey('mbp-edit-save'),
          onPressed: _save,
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}
