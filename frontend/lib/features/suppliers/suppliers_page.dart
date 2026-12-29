import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/suppliers/supplier_model.dart';
import 'package:smartstroy_frontend/features/suppliers/suppliers_service.dart';

class _SupplierColors {
  const _SupplierColors._();

  static const slate900 = Color(0xFF0F172A);
  static const slate800 = Color(0xFF1E293B);
  static const slate700 = Color(0xFF334155);
  static const slate600 = Color(0xFF475569);
  static const slate100 = Color(0xFFF1F5F9);
  static const amber500 = Color(0xFFF59E0B);
  static const blue700 = Color(0xFF1D4ED8);
  static const rose700 = Color(0xFFBE123C);
  static const green700 = Color(0xFF15803D);
  static const blue600 = Color(0xFF2563EB);
  static const violet700 = Color(0xFF6D28D9);
}

class SuppliersPage extends StatefulWidget {
  const SuppliersPage({
    required this.authService,
    required this.canWrite,
    super.key,
  });

  final AuthService authService;
  final bool canWrite;

  @override
  State<SuppliersPage> createState() => _SuppliersPageState();
}

class _SuppliersPageState extends State<SuppliersPage> {
  late final _service = SuppliersService(widget.authService);
  final _searchController = TextEditingController();
  List<SupplierRecord> _suppliers = [];
  List<SupplierRecord> _archivedSuppliers = [];
  bool _isLoading = true;
  Object? _loadError;
  bool _showArchive = false;
  String _countryFilter = 'all';
  String _statusFilter = 'all';
  int _pageIndex = 0;
  int _pageSize = 25;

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
      final result = await Future.wait([
        _service.list(),
        _service.listArchive(),
      ]);
      _suppliers = result[0];
      _archivedSuppliers = result[1];
    } catch (error) {
      _loadError = error;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Справочник поставщиков обновлен')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выполнить операцию: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final source = _showArchive ? _archivedSuppliers : _suppliers;
    final filteredSuppliers = source.where((supplier) {
      final matchesSearch =
          query.isEmpty ||
          [
            supplier.name,
            supplier.taxId,
            supplier.registrationCountry,
            supplier.address,
            supplier.contactPerson,
            supplier.email,
            supplier.phone,
            supplier.bankName,
            supplier.bankAccount,
            supplier.bankBic,
          ].join(' ').toLowerCase().contains(query);
      final matchesCountry =
          _countryFilter == 'all' ||
          supplier.registrationCountry == _countryFilter;
      final matchesStatus =
          _showArchive ||
          _statusFilter == 'all' ||
          (_statusFilter == 'active' ? supplier.isActive : !supplier.isActive);
      return matchesSearch && matchesCountry && matchesStatus;
    }).toList();
    final pageCount = filteredSuppliers.isEmpty
        ? 1
        : (filteredSuppliers.length / _pageSize).ceil();
    if (_pageIndex >= pageCount) _pageIndex = pageCount - 1;
    final pageSuppliers = filteredSuppliers
        .skip(_pageIndex * _pageSize)
        .take(_pageSize)
        .toList();

    return Column(
      children: [
        _header(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
              ? _errorView()
              : Theme(
                  data: Theme.of(context).copyWith(
                    dataTableTheme: DataTableThemeData(
                      headingRowColor: const WidgetStatePropertyAll(
                        _SupplierColors.slate800,
                      ),
                      headingTextStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      dataTextStyle: const TextStyle(
                        color: _SupplierColors.slate700,
                        fontSize: 13,
                      ),
                      dividerThickness: 1,
                      horizontalMargin: 16,
                      columnSpacing: 24,
                    ),
                  ),
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (!_showArchive) ...[
                        _summaryCards(),
                        const SizedBox(height: 14),
                      ],
                      _tabs(),
                      const SizedBox(height: 12),
                      _toolbar(filteredSuppliers.length),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) => Theme(
                          data: Theme.of(context).copyWith(
                            dataTableTheme: DataTableThemeData(
                              headingRowColor: const WidgetStatePropertyAll(
                                _SupplierColors.slate800,
                              ),
                              headingTextStyle: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                              dataTextStyle: const TextStyle(
                                color: _SupplierColors.slate700,
                                fontSize: 13,
                              ),
                              dividerThickness: 1,
                              horizontalMargin: 16,
                              columnSpacing: 24,
                            ),
                          ),
                          child: _directoryTable(
                            pageSuppliers,
                            totalCount: filteredSuppliers.length,
                            compact: constraints.maxWidth < 700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _header() => Material(
    color: _SupplierColors.slate900,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _SupplierColors.amber500,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.business_outlined,
              color: _SupplierColors.slate900,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Справочник поставщиков',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Контрагенты и контактная информация',
                  style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Обновить',
            color: _SupplierColors.amber500,
            onPressed: _load,
            icon: const Icon(Icons.refresh),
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
          Text('Не удалось загрузить справочник: $_loadError'),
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

  Widget _summaryCards() {
    final activeCount = _suppliers
        .where((supplier) => supplier.isActive)
        .length;
    final inactiveCount = _suppliers.length - activeCount;
    final residentCount = _suppliers
        .where((supplier) => supplier.registrationCountry == 'RB')
        .length;
    final foreignCount = _suppliers.length - residentCount;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _summaryCard(
          'Всего поставщиков',
          _suppliers.length,
          Icons.groups_outlined,
          _SupplierColors.blue600,
        ),
        _summaryCard(
          'Активные',
          activeCount,
          Icons.check_circle_outline,
          _SupplierColors.green700,
        ),
        _summaryCard(
          'Неактивные',
          inactiveCount,
          Icons.pause_circle_outline,
          _SupplierColors.rose700,
        ),
        _summaryCard(
          'Резиденты РБ',
          residentCount,
          Icons.account_balance_outlined,
          _SupplierColors.violet700,
        ),
        _summaryCard(
          'Иностранные',
          foreignCount,
          Icons.language,
          _SupplierColors.blue600,
        ),
      ],
    );
  }

  Widget _summaryCard(String label, int value, IconData icon, Color color) =>
      SizedBox(
        width: 205,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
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
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _SupplierColors.slate600,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '$value',
                        style: const TextStyle(
                          color: _SupplierColors.slate900,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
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

  Widget _tabs() => Wrap(
    spacing: 8,
    children: [
      ChoiceChip(
        avatar: const Icon(Icons.people_outline, size: 18),
        label: const Text('Поставщики'),
        selected: !_showArchive,
        onSelected: (_) => setState(() {
          _showArchive = false;
          _pageIndex = 0;
        }),
      ),
      ChoiceChip(
        avatar: const Icon(Icons.archive_outlined, size: 18),
        label: Text('Архив (${_archivedSuppliers.length})'),
        selected: _showArchive,
        onSelected: (_) => setState(() {
          _showArchive = true;
          _pageIndex = 0;
        }),
      ),
    ],
  );

  Widget _toolbar(int count) => Card(
    color: _SupplierColors.slate100,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 330,
            child: TextField(
              key: const ValueKey('supplier-search'),
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Поиск: название, УНП/ИНН, контакты...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (_) => setState(() => _pageIndex = 0),
            ),
          ),
          SizedBox(
            width: 170,
            child: DropdownButtonFormField<String>(
              key: const ValueKey('supplier-country-filter'),
              initialValue: _countryFilter,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Страна регистрации',
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('Все страны')),
                DropdownMenuItem(value: 'RB', child: Text('Резиденты РБ')),
                DropdownMenuItem(value: 'RU', child: Text('Иностранные')),
              ],
              onChanged: (value) => setState(() {
                _countryFilter = value ?? 'all';
                _pageIndex = 0;
              }),
            ),
          ),
          if (!_showArchive)
            SizedBox(
              width: 145,
              child: DropdownButtonFormField<String>(
                key: const ValueKey('supplier-status-filter'),
                initialValue: _statusFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Статус',
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Все статусы')),
                  DropdownMenuItem(value: 'active', child: Text('Активные')),
                  DropdownMenuItem(
                    value: 'inactive',
                    child: Text('Неактивные'),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _statusFilter = value ?? 'all';
                  _pageIndex = 0;
                }),
              ),
            ),
          Text('Записей: $count'),
          if (widget.canWrite)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _SupplierColors.amber500,
                foregroundColor: _SupplierColors.slate900,
              ),
              onPressed: () => _editSupplier(),
              icon: const Icon(Icons.add),
              label: const Text('Добавить поставщика'),
            ),
        ],
      ),
    ),
  );

  Widget _directoryTable(
    List<SupplierRecord> suppliers, {
    required int totalCount,
    required bool compact,
  }) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (suppliers.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                _showArchive
                    ? 'В архиве пока нет поставщиков.'
                    : totalCount == 0 && _searchController.text.isEmpty
                    ? 'Список пока пуст.'
                    : 'Поставщики не найдены.',
              ),
            ),
          )
        else if (compact)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                for (var index = 0; index < suppliers.length; index++) ...[
                  _supplierCard(suppliers[index]),
                  if (index < suppliers.length - 1) const SizedBox(height: 10),
                ],
              ],
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                const DataColumn(label: Text('Наименование')),
                const DataColumn(label: Text('УНП / ИНН')),
                const DataColumn(label: Text('Страна')),
                const DataColumn(label: Text('Адрес')),
                const DataColumn(label: Text('Контактное лицо')),
                const DataColumn(label: Text('Контакты')),
                const DataColumn(label: Text('Статус')),
                if (widget.canWrite) const DataColumn(label: Text('Действия')),
              ],
              rows: [
                for (final supplier in suppliers)
                  DataRow(
                    cells: [
                      DataCell(
                        SizedBox(
                          width: 210,
                          child: InkWell(
                            onTap: () => _showDetails(supplier),
                            child: Text(
                              supplier.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _SupplierColors.slate900,
                                decoration: TextDecoration.underline,
                                decorationColor: _SupplierColors.slate600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      DataCell(_textOrDash(supplier.taxId)),
                      DataCell(_CountryTag(code: supplier.registrationCountry)),
                      DataCell(_constrained(supplier.address, 180)),
                      DataCell(_constrained(supplier.contactPerson, 150)),
                      DataCell(_contactCell(supplier)),
                      DataCell(_statusTag(supplier)),
                      if (widget.canWrite)
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_showArchive)
                                IconButton(
                                  tooltip: 'Восстановить',
                                  onPressed: () => _restoreSupplier(supplier),
                                  icon: const Icon(Icons.unarchive_outlined),
                                )
                              else ...[
                                IconButton(
                                  tooltip: 'Редактировать',
                                  onPressed: () =>
                                      _editSupplier(supplier: supplier),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  tooltip: 'Копировать',
                                  onPressed: () => _copySupplier(supplier),
                                  icon: const Icon(Icons.copy_outlined),
                                ),
                                IconButton(
                                  tooltip: 'Удалить',
                                  color: _SupplierColors.rose700,
                                  onPressed: () => _deleteSupplier(supplier),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        const Divider(height: 1),
        _pagination(totalCount),
      ],
    ),
  );

  Widget _contactCell(SupplierRecord supplier) => SizedBox(
    width: 190,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (supplier.email.isNotEmpty)
          _contactLine(Icons.mail_outline, supplier.email),
        if (supplier.phone.isNotEmpty)
          _contactLine(Icons.call_outlined, supplier.phone),
        if (supplier.email.isEmpty && supplier.phone.isEmpty) const Text('—'),
      ],
    ),
  );

  Widget _contactLine(IconData icon, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Icon(icon, size: 15, color: _SupplierColors.slate600),
        const SizedBox(width: 6),
        Expanded(
          child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    ),
  );

  Widget _statusTag(SupplierRecord supplier) {
    final archived = _showArchive;
    final color = archived
        ? _SupplierColors.slate600
        : supplier.isActive
        ? _SupplierColors.green700
        : _SupplierColors.rose700;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        archived
            ? 'Архив'
            : supplier.isActive
            ? 'Активный'
            : 'Неактивный',
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _pagination(int totalCount) {
    final first = totalCount == 0 ? 0 : _pageIndex * _pageSize + 1;
    final last = ((_pageIndex + 1) * _pageSize).clamp(0, totalCount);
    final pageCount = totalCount == 0 ? 1 : (totalCount / _pageSize).ceil();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Показывать по:'),
          SizedBox(
            width: 84,
            child: DropdownButtonFormField<int>(
              key: const ValueKey('supplier-page-size'),
              initialValue: _pageSize,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true),
              items: const [
                DropdownMenuItem(value: 10, child: Text('10')),
                DropdownMenuItem(value: 25, child: Text('25')),
                DropdownMenuItem(value: 50, child: Text('50')),
                DropdownMenuItem(value: 100, child: Text('100')),
              ],
              onChanged: (value) => setState(() {
                _pageSize = value ?? 25;
                _pageIndex = 0;
              }),
            ),
          ),
          Text('$first–$last из $totalCount'),
          IconButton(
            tooltip: 'Предыдущая страница',
            onPressed: _pageIndex > 0
                ? () => setState(() => _pageIndex--)
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Text('${_pageIndex + 1} / $pageCount'),
          IconButton(
            tooltip: 'Следующая страница',
            onPressed: _pageIndex + 1 < pageCount
                ? () => setState(() => _pageIndex++)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  Widget _supplierCard(SupplierRecord supplier) => Card(
    margin: EdgeInsets.zero,
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _showDetails(supplier),
                  child: Text(
                    supplier.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _SupplierColors.slate900,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              _statusTag(supplier),
              if (widget.canWrite) ...[
                if (_showArchive)
                  IconButton(
                    tooltip: 'Восстановить',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _restoreSupplier(supplier),
                    icon: const Icon(Icons.unarchive_outlined),
                  )
                else ...[
                  IconButton(
                    tooltip: 'Редактировать',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _editSupplier(supplier: supplier),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Копировать',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _copySupplier(supplier),
                    icon: const Icon(Icons.copy_outlined),
                  ),
                  IconButton(
                    tooltip: 'Удалить',
                    color: _SupplierColors.rose700,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _deleteSupplier(supplier),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ],
            ],
          ),
          const SizedBox(height: 4),
          _supplierDetail(
            'Страна регистрации',
            supplier.registrationCountry == 'RB' ? 'РБ' : 'РФ',
          ),
          _supplierDetail('УНП / ИНН', supplier.taxId),
          _supplierDetail('Адрес', supplier.address),
          _supplierDetail('Контактное лицо', supplier.contactPerson),
          _supplierDetail('Почта', supplier.email),
          _supplierDetail('Телефон', supplier.phone),
          const Divider(height: 18),
          _supplierDetail('Банк', supplier.bankName),
          _supplierDetail('IBAN / счет', supplier.bankAccount),
          _supplierDetail('БИК / SWIFT', supplier.bankBic),
        ],
      ),
    ),
  );

  Widget _supplierDetail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: const TextStyle(
              color: _SupplierColors.slate600,
              fontSize: 12,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: const TextStyle(
              color: _SupplierColors.slate900,
              fontSize: 13,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _textOrDash(String value) => Text(value.isEmpty ? '—' : value);

  Widget _constrained(String value, double width) => SizedBox(
    width: width,
    child: Text(
      value.isEmpty ? '—' : value,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
  );

  Future<void> _editSupplier({SupplierRecord? supplier}) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _SupplierFormDialog(supplier: supplier),
    );
    if (data == null) return;
    await _run(
      () => supplier == null
          ? _service.create(data)
          : _service.update(supplier.id, data),
    );
  }

  Future<void> _copySupplier(SupplierRecord supplier) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _SupplierFormDialog(copyFrom: supplier),
    );
    if (data == null) return;
    await _run(() => _service.create(data));
  }

  Future<void> _restoreSupplier(SupplierRecord supplier) async {
    await _run(() => _service.restore(supplier.id));
  }

  Future<void> _showDetails(SupplierRecord supplier) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) =>
          _SupplierDetailsPanel(supplier: supplier, isArchived: _showArchive),
    );
  }

  Future<void> _deleteSupplier(SupplierRecord supplier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить поставщика?'),
        content: Text(
          '«${supplier.name}» будет перемещен в архив. Запись останется в базе, ее можно будет восстановить.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _SupplierColors.rose700,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() => _service.delete(supplier.id));
    }
  }
}

class _SupplierDetailsPanel extends StatelessWidget {
  const _SupplierDetailsPanel({
    required this.supplier,
    required this.isArchived,
  });

  final SupplierRecord supplier;
  final bool isArchived;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isBelarus = supplier.registrationCountry == 'RB';
    return Dialog(
      alignment: Alignment.centerRight,
      insetPadding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: size.width < 560 ? size.width : 520,
        height: size.height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 12, 16),
              child: Row(
                children: [
                  const Icon(
                    Icons.business_outlined,
                    color: _SupplierColors.blue700,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Карточка поставщика',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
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
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  Text(
                    supplier.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: _SupplierColors.slate900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isBelarus
                              ? const Color(0xFFFFF1F2)
                              : const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(isBelarus ? 'РБ' : 'РФ'),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isArchived
                              ? const Color(0xFFE2E8F0)
                              : supplier.isActive
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFFFE4E6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isArchived
                              ? 'В архиве'
                              : supplier.isActive
                              ? 'Активный'
                              : 'Неактивный',
                          style: TextStyle(
                            color: isArchived
                                ? _SupplierColors.slate600
                                : supplier.isActive
                                ? _SupplierColors.green700
                                : _SupplierColors.rose700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _section('Основная информация', [
                    ('УНП / ИНН', supplier.taxId),
                    (
                      'Страна регистрации',
                      isBelarus ? 'Республика Беларусь' : 'Россия',
                    ),
                    ('Адрес', supplier.address),
                    ('Контактное лицо', supplier.contactPerson),
                  ]),
                  const SizedBox(height: 18),
                  _section('Контакты', [
                    ('Электронная почта', supplier.email),
                    ('Телефон', supplier.phone),
                  ]),
                  const SizedBox(height: 18),
                  _section('Банковские реквизиты', [
                    ('Банк', supplier.bankName),
                    ('IBAN / расчетный счет', supplier.bankAccount),
                    ('БИК / SWIFT', supplier.bankBic),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _section(String title, List<(String, String)> entries) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _SupplierColors.slate800,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Divider(),
          for (final (label, value) in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 170,
                    child: Text(
                      label,
                      style: const TextStyle(color: _SupplierColors.slate600),
                    ),
                  ),
                  Expanded(child: Text(value.isEmpty ? '—' : value)),
                ],
              ),
            ),
        ],
      );
}

class _CountryTag extends StatelessWidget {
  const _CountryTag({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final isBelarus = code == 'RB';
    final color = isBelarus ? _SupplierColors.rose700 : _SupplierColors.blue700;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: isBelarus ? const Color(0xFFFFF1F2) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isBelarus ? 'РБ' : 'РФ',
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _SupplierFormDialog extends StatefulWidget {
  const _SupplierFormDialog({this.supplier, this.copyFrom});

  final SupplierRecord? supplier;
  final SupplierRecord? copyFrom;

  @override
  State<_SupplierFormDialog> createState() => _SupplierFormDialogState();
}

class _SupplierFormDialogState extends State<_SupplierFormDialog> {
  final _formKey = GlobalKey<FormState>();
  SupplierRecord? get _source => widget.supplier ?? widget.copyFrom;

  late final _name = TextEditingController(text: _source?.name ?? '');
  late final _taxId = TextEditingController(
    text: widget.copyFrom == null ? widget.supplier?.taxId ?? '' : '',
  );
  late final _address = TextEditingController(text: _source?.address ?? '');
  late final _contact = TextEditingController(
    text: _source?.contactPerson ?? '',
  );
  late final _email = TextEditingController(text: _source?.email ?? '');
  late final _phone = TextEditingController(text: _source?.phone ?? '');
  late final _bankName = TextEditingController(text: _source?.bankName ?? '');
  late final _bankAccount = TextEditingController(
    text: _source?.bankAccount ?? '',
  );
  late final _bankBic = TextEditingController(text: _source?.bankBic ?? '');
  late String _country = _source?.registrationCountry ?? 'RB';
  late bool _isActive = _source?.isActive ?? true;

  @override
  void dispose() {
    _name.dispose();
    _taxId.dispose();
    _address.dispose();
    _contact.dispose();
    _email.dispose();
    _phone.dispose();
    _bankName.dispose();
    _bankAccount.dispose();
    _bankBic.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.supplier != null
          ? 'Редактирование поставщика'
          : widget.copyFrom != null
          ? 'Копирование поставщика'
          : 'Новый поставщик',
    ),
    content: SizedBox(
      width: 540,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_name, 'Наименование *', required: true),
              _field(_taxId, 'УНП / ИНН'),
              DropdownButtonFormField<String>(
                initialValue: _country,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Страна регистрации',
                ),
                items: const [
                  DropdownMenuItem(value: 'RB', child: Text('РБ — Беларусь')),
                  DropdownMenuItem(value: 'RU', child: Text('РФ — Россия')),
                ],
                onChanged: (value) => setState(() => _country = value ?? 'RB'),
              ),
              DropdownButtonFormField<bool>(
                initialValue: _isActive,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Статус поставщика',
                ),
                items: const [
                  DropdownMenuItem(value: true, child: Text('Активный')),
                  DropdownMenuItem(value: false, child: Text('Неактивный')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _isActive = value);
                },
              ),
              _field(_address, 'Адрес'),
              _field(_contact, 'Контактное лицо'),
              _field(
                _email,
                'Почта',
                keyboardType: TextInputType.emailAddress,
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) return null;
                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                    return 'Введите корректный адрес почты';
                  }
                  return null;
                },
              ),
              _field(_phone, 'Телефон', keyboardType: TextInputType.phone),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Банковские реквизиты',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: _SupplierColors.slate800,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _field(_bankName, 'Наименование банка'),
              _field(_bankAccount, 'IBAN / расчетный счет'),
              _field(_bankBic, 'БИК / SWIFT'),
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
        style: FilledButton.styleFrom(
          backgroundColor: _SupplierColors.amber500,
          foregroundColor: _SupplierColors.slate900,
        ),
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(context, <String, Object?>{
            'name': _name.text.trim(),
            'taxId': _taxId.text.trim(),
            'registrationCountry': _country,
            'isActive': _isActive,
            'address': _address.text.trim(),
            'contactPerson': _contact.text.trim(),
            'email': _email.text.trim(),
            'phone': _phone.text.trim(),
            'bankName': _bankName.text.trim(),
            'bankAccount': _bankAccount.text.trim(),
            'bankBic': _bankBic.text.trim(),
          });
        },
        child: const Text('Сохранить'),
      ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator:
          validator ??
          (value) => required && (value == null || value.trim().isEmpty)
              ? 'Обязательное поле'
              : null,
      decoration: InputDecoration(labelText: label),
    ),
  );
}
