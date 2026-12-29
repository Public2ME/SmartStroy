import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/buyers/buyer_model.dart';
import 'package:smartstroy_frontend/features/buyers/buyers_service.dart';

class _BuyerColors {
  const _BuyerColors._();

  static const slate900 = Color(0xFF0F172A);
  static const slate800 = Color(0xFF1E293B);
  static const slate600 = Color(0xFF475569);
  static const slate100 = Color(0xFFF1F5F9);
  static const amber500 = Color(0xFFF59E0B);
  static const blue700 = Color(0xFF1D4ED8);
  static const rose700 = Color(0xFFBE123C);
  static const green700 = Color(0xFF15803D);
  static const blue600 = Color(0xFF2563EB);
  static const violet700 = Color(0xFF6D28D9);
}

class BuyersPage extends StatefulWidget {
  const BuyersPage({
    required this.authService,
    required this.canWrite,
    super.key,
  });

  final AuthService authService;
  final bool canWrite;

  @override
  State<BuyersPage> createState() => _BuyersPageState();
}

class _BuyersPageState extends State<BuyersPage> {
  late final _service = BuyersService(widget.authService);
  final _searchController = TextEditingController();
  List<BuyerRecord> _buyers = [];
  List<BuyerRecord> _archivedBuyers = [];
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
      _buyers = result[0];
      _archivedBuyers = result[1];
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
        const SnackBar(content: Text('Справочник покупателей обновлен')),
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
    final source = _showArchive ? _archivedBuyers : _buyers;
    final filteredBuyers = source.where((buyer) {
      final matchesSearch =
          query.isEmpty ||
          [
            buyer.name,
            buyer.taxId,
            buyer.registrationCountry,
            buyer.address,
            buyer.contactPerson,
            buyer.email,
            buyer.phone,
            buyer.bankName,
            buyer.bankAccount,
            buyer.bankBic,
          ].join(' ').toLowerCase().contains(query);
      final matchesCountry =
          _countryFilter == 'all' ||
          buyer.registrationCountry == _countryFilter;
      final matchesStatus =
          _showArchive ||
          _statusFilter == 'all' ||
          (_statusFilter == 'active' ? buyer.isActive : !buyer.isActive);
      return matchesSearch && matchesCountry && matchesStatus;
    }).toList();
    final pageCount = filteredBuyers.isEmpty
        ? 1
        : (filteredBuyers.length / _pageSize).ceil();
    if (_pageIndex >= pageCount) _pageIndex = pageCount - 1;
    final start = _pageIndex * _pageSize;
    final pageBuyers = filteredBuyers.skip(start).take(_pageSize).toList();

    return Column(
      children: [
        _header(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
              ? _errorView()
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (!_showArchive) ...[
                      _summaryCards(),
                      const SizedBox(height: 14),
                    ],
                    _tabs(),
                    const SizedBox(height: 12),
                    _toolbar(filteredBuyers.length),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) => _directory(
                        pageBuyers,
                        totalCount: filteredBuyers.length,
                        compact: constraints.maxWidth < 700,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _header() => Material(
    color: _BuyerColors.slate900,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _BuyerColors.amber500,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.person_search_outlined,
              color: _BuyerColors.slate900,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Справочник покупателей',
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
            color: _BuyerColors.amber500,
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
    final activeCount = _buyers.where((buyer) => buyer.isActive).length;
    final inactiveCount = _buyers.length - activeCount;
    final residentCount = _buyers
        .where((buyer) => buyer.registrationCountry == 'RB')
        .length;
    final foreignCount = _buyers.length - residentCount;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _summaryCard(
          'Всего покупателей',
          _buyers.length,
          Icons.groups_outlined,
          _BuyerColors.blue600,
        ),
        _summaryCard(
          'Активные',
          activeCount,
          Icons.check_circle_outline,
          _BuyerColors.green700,
        ),
        _summaryCard(
          'Неактивные',
          inactiveCount,
          Icons.pause_circle_outline,
          _BuyerColors.rose700,
        ),
        _summaryCard(
          'Резиденты РБ',
          residentCount,
          Icons.account_balance_outlined,
          _BuyerColors.violet700,
        ),
        _summaryCard(
          'Иностранные',
          foreignCount,
          Icons.language,
          _BuyerColors.blue600,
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
                          color: _BuyerColors.slate600,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '$value',
                        style: const TextStyle(
                          color: _BuyerColors.slate900,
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
        label: const Text('Покупатели'),
        selected: !_showArchive,
        onSelected: (_) => setState(() {
          _showArchive = false;
          _pageIndex = 0;
        }),
      ),
      ChoiceChip(
        avatar: const Icon(Icons.archive_outlined, size: 18),
        label: Text('Архив (${_archivedBuyers.length})'),
        selected: _showArchive,
        onSelected: (_) => setState(() {
          _showArchive = true;
          _pageIndex = 0;
        }),
      ),
    ],
  );

  Widget _toolbar(int count) => Card(
    color: _BuyerColors.slate100,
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
              key: const ValueKey('buyer-search'),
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
              key: const ValueKey('buyer-country-filter'),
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
                key: const ValueKey('buyer-status-filter'),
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
                backgroundColor: _BuyerColors.amber500,
                foregroundColor: _BuyerColors.slate900,
              ),
              onPressed: () => _editBuyer(),
              icon: const Icon(Icons.add),
              label: const Text('Добавить покупателя'),
            ),
        ],
      ),
    ),
  );

  Widget _directory(
    List<BuyerRecord> buyers, {
    required int totalCount,
    required bool compact,
  }) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (buyers.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                _showArchive
                    ? 'В архиве пока нет покупателей.'
                    : totalCount == 0 && _searchController.text.isEmpty
                    ? 'Список пока пуст.'
                    : 'Покупатели не найдены.',
              ),
            ),
          )
        else if (compact)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                for (var index = 0; index < buyers.length; index++) ...[
                  _buyerCard(buyers[index]),
                  if (index < buyers.length - 1) const SizedBox(height: 10),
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
                for (final buyer in buyers)
                  DataRow(
                    cells: [
                      DataCell(
                        SizedBox(
                          width: 210,
                          child: InkWell(
                            onTap: () => _showDetails(buyer),
                            child: Text(
                              buyer.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _BuyerColors.slate900,
                                decoration: TextDecoration.underline,
                                decorationColor: _BuyerColors.slate600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      DataCell(_textOrDash(buyer.taxId)),
                      DataCell(_countryTag(buyer.registrationCountry)),
                      DataCell(_constrained(buyer.address, 180)),
                      DataCell(_constrained(buyer.contactPerson, 150)),
                      DataCell(_contactCell(buyer)),
                      DataCell(_statusTag(buyer)),
                      if (widget.canWrite)
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_showArchive)
                                IconButton(
                                  tooltip: 'Восстановить',
                                  onPressed: () => _restoreBuyer(buyer),
                                  icon: const Icon(Icons.unarchive_outlined),
                                )
                              else ...[
                                IconButton(
                                  tooltip: 'Редактировать',
                                  onPressed: () => _editBuyer(buyer: buyer),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  tooltip: 'Копировать',
                                  onPressed: () => _copyBuyer(buyer),
                                  icon: const Icon(Icons.copy_outlined),
                                ),
                                IconButton(
                                  tooltip: 'Удалить',
                                  color: _BuyerColors.rose700,
                                  onPressed: () => _deleteBuyer(buyer),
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

  Widget _contactCell(BuyerRecord buyer) => SizedBox(
    width: 190,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (buyer.email.isNotEmpty)
          _contactLine(Icons.mail_outline, buyer.email),
        if (buyer.phone.isNotEmpty)
          _contactLine(Icons.call_outlined, buyer.phone),
        if (buyer.email.isEmpty && buyer.phone.isEmpty) const Text('—'),
      ],
    ),
  );

  Widget _contactLine(IconData icon, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Icon(icon, size: 15, color: _BuyerColors.slate600),
        const SizedBox(width: 6),
        Expanded(
          child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    ),
  );

  Widget _statusTag(BuyerRecord buyer) {
    final archived = _showArchive;
    final active = buyer.isActive;
    final color = archived
        ? _BuyerColors.slate600
        : active
        ? _BuyerColors.green700
        : _BuyerColors.rose700;
    final label = archived
        ? 'Архив'
        : active
        ? 'Активный'
        : 'Неактивный';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label,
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
              key: const ValueKey('buyer-page-size'),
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

  Widget _buyerCard(BuyerRecord buyer) => Card(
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
                  onTap: () => _showDetails(buyer),
                  child: Text(
                    buyer.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _BuyerColors.slate900,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              _statusTag(buyer),
              if (widget.canWrite) ...[
                if (_showArchive)
                  IconButton(
                    tooltip: 'Восстановить',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _restoreBuyer(buyer),
                    icon: const Icon(Icons.unarchive_outlined),
                  )
                else ...[
                  IconButton(
                    tooltip: 'Редактировать',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _editBuyer(buyer: buyer),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Копировать',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _copyBuyer(buyer),
                    icon: const Icon(Icons.copy_outlined),
                  ),
                  IconButton(
                    tooltip: 'Удалить',
                    color: _BuyerColors.rose700,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _deleteBuyer(buyer),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ],
            ],
          ),
          const SizedBox(height: 4),
          _detail('УНП / ИНН', buyer.taxId),
          _detail(
            'Страна регистрации',
            buyer.registrationCountry == 'RB' ? 'РБ' : 'РФ',
          ),
          _detail('Адрес', buyer.address),
          _detail('Контактное лицо', buyer.contactPerson),
          _detail('Почта', buyer.email),
          _detail('Телефон', buyer.phone),
          const Divider(height: 18),
          _detail('Банк', buyer.bankName),
          _detail('IBAN / счет', buyer.bankAccount),
          _detail('БИК / SWIFT', buyer.bankBic),
        ],
      ),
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

  Widget _countryTag(String country) {
    final isBelarus = country == 'RB';
    final color = isBelarus ? _BuyerColors.rose700 : _BuyerColors.blue700;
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

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: const TextStyle(color: _BuyerColors.slate600, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: const TextStyle(color: _BuyerColors.slate900, fontSize: 13),
          ),
        ),
      ],
    ),
  );

  Future<void> _editBuyer({BuyerRecord? buyer}) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _BuyerFormDialog(buyer: buyer),
    );
    if (data == null) return;
    await _run(
      () => buyer == null
          ? _service.create(data)
          : _service.update(buyer.id, data),
    );
  }

  Future<void> _copyBuyer(BuyerRecord buyer) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _BuyerFormDialog(copyFrom: buyer),
    );
    if (data == null) return;
    await _run(() => _service.create(data));
  }

  Future<void> _restoreBuyer(BuyerRecord buyer) async {
    await _run(() => _service.restore(buyer.id));
  }

  Future<void> _showDetails(BuyerRecord buyer) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) =>
          _BuyerDetailsPanel(buyer: buyer, isArchived: _showArchive),
    );
  }

  Future<void> _deleteBuyer(BuyerRecord buyer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить покупателя?'),
        content: Text(
          '«${buyer.name}» будет перемещен в архив. Запись останется в базе, ее можно будет восстановить.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _BuyerColors.rose700,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() => _service.delete(buyer.id));
    }
  }
}

class _BuyerDetailsPanel extends StatelessWidget {
  const _BuyerDetailsPanel({required this.buyer, required this.isArchived});

  final BuyerRecord buyer;
  final bool isArchived;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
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
                    color: _BuyerColors.blue600,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Карточка покупателя',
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
                    buyer.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: _BuyerColors.slate900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _countryTagForPanel(buyer.registrationCountry),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isArchived
                              ? const Color(0xFFE2E8F0)
                              : buyer.isActive
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFFFE4E6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isArchived
                              ? 'В архиве'
                              : buyer.isActive
                              ? 'Активный'
                              : 'Неактивный',
                          style: TextStyle(
                            color: isArchived
                                ? _BuyerColors.slate600
                                : buyer.isActive
                                ? _BuyerColors.green700
                                : _BuyerColors.rose700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _section('Основная информация', [
                    ('УНП / ИНН', buyer.taxId),
                    (
                      'Страна регистрации',
                      buyer.registrationCountry == 'RB'
                          ? 'Республика Беларусь'
                          : 'Россия',
                    ),
                    ('Адрес', buyer.address),
                    ('Контактное лицо', buyer.contactPerson),
                  ]),
                  const SizedBox(height: 18),
                  _section('Контакты', [
                    ('Электронная почта', buyer.email),
                    ('Телефон', buyer.phone),
                  ]),
                  const SizedBox(height: 18),
                  _section('Банковские реквизиты', [
                    ('Банк', buyer.bankName),
                    ('IBAN / расчетный счет', buyer.bankAccount),
                    ('БИК / SWIFT', buyer.bankBic),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _countryTagForPanel(String country) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: country == 'RB'
          ? const Color(0xFFFFF1F2)
          : const Color(0xFFEFF6FF),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      country == 'RB' ? 'РБ' : 'РФ',
      style: TextStyle(
        color: country == 'RB' ? _BuyerColors.rose700 : _BuyerColors.blue700,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  static Widget _section(String title, List<(String, String)> entries) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _BuyerColors.slate800,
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
                      style: const TextStyle(color: _BuyerColors.slate600),
                    ),
                  ),
                  Expanded(child: Text(value.isEmpty ? '—' : value)),
                ],
              ),
            ),
        ],
      );
}

class _BuyerFormDialog extends StatefulWidget {
  const _BuyerFormDialog({this.buyer, this.copyFrom});

  final BuyerRecord? buyer;
  final BuyerRecord? copyFrom;

  @override
  State<_BuyerFormDialog> createState() => _BuyerFormDialogState();
}

class _BuyerFormDialogState extends State<_BuyerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  BuyerRecord? get _source => widget.buyer ?? widget.copyFrom;

  late final _name = TextEditingController(text: _source?.name ?? '');
  late final _taxId = TextEditingController(
    text: widget.copyFrom == null ? widget.buyer?.taxId ?? '' : '',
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
      widget.buyer != null
          ? 'Редактирование покупателя'
          : widget.copyFrom != null
          ? 'Копирование покупателя'
          : 'Новый покупатель',
    ),
    content: SizedBox(
      width: 540,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children:
                [
                      _field(_name, 'Наименование *', required: true),
                      _field(_taxId, 'УНП / ИНН'),
                      DropdownButtonFormField<String>(
                        initialValue: _country,
                        decoration: const InputDecoration(
                          labelText: 'Страна регистрации',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'RB', child: Text('РБ')),
                          DropdownMenuItem(value: 'RU', child: Text('РФ')),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _country = value);
                        },
                      ),
                      DropdownButtonFormField<bool>(
                        initialValue: _isActive,
                        decoration: const InputDecoration(
                          labelText: 'Статус покупателя',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: true,
                            child: Text('Активный'),
                          ),
                          DropdownMenuItem(
                            value: false,
                            child: Text('Неактивный'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _isActive = value);
                          }
                        },
                      ),
                      _field(_address, 'Адрес', maxLines: 2),
                      _field(_contact, 'Контактное лицо'),
                      _field(
                        _email,
                        'Почта',
                        keyboardType: TextInputType.emailAddress,
                      ),
                      _field(
                        _phone,
                        'Телефон',
                        keyboardType: TextInputType.phone,
                      ),
                      const Divider(height: 28),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Банковские реквизиты',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: _BuyerColors.slate900,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      _field(_bankName, 'Наименование банка'),
                      _field(_bankAccount, 'IBAN / расчетный счет'),
                      _field(_bankBic, 'БИК / SWIFT'),
                    ]
                    .expand((field) => [field, const SizedBox(height: 12)])
                    .toList()
                  ..removeLast(),
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Сохранить')),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) => TextFormField(
    controller: controller,
    keyboardType: keyboardType,
    maxLines: maxLines,
    decoration: InputDecoration(labelText: label),
    validator: required
        ? (value) =>
              (value?.trim().isEmpty ?? true) ? 'Заполните это поле' : null
        : null,
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, {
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
  }
}
