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
  bool _isLoading = true;
  Object? _loadError;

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
      _buyers = await _service.list();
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
    final buyers = _buyers.where((buyer) {
      if (query.isEmpty) return true;
      return [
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
    }).toList();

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
                    _toolbar(buyers.length),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) => _directory(
                        buyers,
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
            width: 360,
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Поиск по наименованию и контактам',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Text(
            'Записей: $count',
            style: const TextStyle(
              color: _BuyerColors.slate600,
              fontWeight: FontWeight.w600,
            ),
          ),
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

  Widget _directory(List<BuyerRecord> buyers, {required bool compact}) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          color: _BuyerColors.slate100,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Text(
            'ПОКУПАТЕЛИ',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: _BuyerColors.slate800,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ),
        const Divider(height: 1),
        if (buyers.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                _searchController.text.isEmpty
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
                const DataColumn(label: Text('Страна регистрации')),
                const DataColumn(label: Text('Адрес')),
                const DataColumn(label: Text('Контактное лицо')),
                const DataColumn(label: Text('Почта')),
                const DataColumn(label: Text('Телефон')),
                const DataColumn(label: Text('Банк')),
                const DataColumn(label: Text('IBAN / счет')),
                const DataColumn(label: Text('БИК / SWIFT')),
                if (widget.canWrite) const DataColumn(label: Text('Действия')),
              ],
              rows: [
                for (final buyer in buyers)
                  DataRow(
                    cells: [
                      DataCell(
                        SizedBox(
                          width: 200,
                          child: Text(
                            buyer.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _BuyerColors.slate900,
                            ),
                          ),
                        ),
                      ),
                      DataCell(_textOrDash(buyer.taxId)),
                      DataCell(_countryTag(buyer.registrationCountry)),
                      DataCell(_constrained(buyer.address, 240)),
                      DataCell(_textOrDash(buyer.contactPerson)),
                      DataCell(_textOrDash(buyer.email)),
                      DataCell(_textOrDash(buyer.phone)),
                      DataCell(_constrained(buyer.bankName, 180)),
                      DataCell(_constrained(buyer.bankAccount, 220)),
                      DataCell(_textOrDash(buyer.bankBic)),
                      if (widget.canWrite)
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Редактировать',
                                onPressed: () => _editBuyer(buyer: buyer),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Удалить',
                                color: _BuyerColors.rose700,
                                onPressed: () => _deleteBuyer(buyer),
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
      ],
    ),
  );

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
                child: Text(
                  buyer.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _BuyerColors.slate900,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.canWrite) ...[
                IconButton(
                  tooltip: 'Редактировать',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _editBuyer(buyer: buyer),
                  icon: const Icon(Icons.edit_outlined),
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

  Future<void> _deleteBuyer(BuyerRecord buyer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить покупателя?'),
        content: Text(
          '«${buyer.name}» будет скрыт из справочника. Запись останется в базе.',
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

class _BuyerFormDialog extends StatefulWidget {
  const _BuyerFormDialog({this.buyer});

  final BuyerRecord? buyer;

  @override
  State<_BuyerFormDialog> createState() => _BuyerFormDialogState();
}

class _BuyerFormDialogState extends State<_BuyerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.buyer?.name ?? '');
  late final _taxId = TextEditingController(text: widget.buyer?.taxId ?? '');
  late final _address = TextEditingController(
    text: widget.buyer?.address ?? '',
  );
  late final _contact = TextEditingController(
    text: widget.buyer?.contactPerson ?? '',
  );
  late final _email = TextEditingController(text: widget.buyer?.email ?? '');
  late final _phone = TextEditingController(text: widget.buyer?.phone ?? '');
  late final _bankName = TextEditingController(
    text: widget.buyer?.bankName ?? '',
  );
  late final _bankAccount = TextEditingController(
    text: widget.buyer?.bankAccount ?? '',
  );
  late final _bankBic = TextEditingController(
    text: widget.buyer?.bankBic ?? '',
  );
  late String _country = widget.buyer?.registrationCountry ?? 'RB';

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
      widget.buyer == null ? 'Новый покупатель' : 'Редактирование покупателя',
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
