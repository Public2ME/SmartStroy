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
      _suppliers = await _service.list();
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
    final suppliers = _suppliers.where((supplier) {
      if (query.isEmpty) return true;
      return [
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
    }).toList();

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
                      _toolbar(suppliers.length),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) => _directoryTable(
                          suppliers,
                          compact: constraints.maxWidth < 700,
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
              color: _SupplierColors.slate600,
              fontWeight: FontWeight.w600,
            ),
          ),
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
    required bool compact,
  }) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          color: _SupplierColors.slate100,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Text(
            'ПОСТАВЩИКИ',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: _SupplierColors.slate800,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ),
        const Divider(height: 1),
        if (suppliers.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                _searchController.text.isEmpty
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
                for (final supplier in suppliers)
                  DataRow(
                    cells: [
                      DataCell(
                        SizedBox(
                          width: 200,
                          child: Text(
                            supplier.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _SupplierColors.slate900,
                            ),
                          ),
                        ),
                      ),
                      DataCell(_textOrDash(supplier.taxId)),
                      DataCell(_CountryTag(code: supplier.registrationCountry)),
                      DataCell(_constrained(supplier.address, 240)),
                      DataCell(_textOrDash(supplier.contactPerson)),
                      DataCell(_textOrDash(supplier.email)),
                      DataCell(_textOrDash(supplier.phone)),
                      DataCell(_constrained(supplier.bankName, 180)),
                      DataCell(_constrained(supplier.bankAccount, 220)),
                      DataCell(_textOrDash(supplier.bankBic)),
                      if (widget.canWrite)
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Редактировать',
                                onPressed: () =>
                                    _editSupplier(supplier: supplier),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Удалить',
                                color: _SupplierColors.rose700,
                                onPressed: () => _deleteSupplier(supplier),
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
                child: Text(
                  supplier.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _SupplierColors.slate900,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.canWrite) ...[
                IconButton(
                  tooltip: 'Редактировать',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _editSupplier(supplier: supplier),
                  icon: const Icon(Icons.edit_outlined),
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

  Future<void> _deleteSupplier(SupplierRecord supplier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить поставщика?'),
        content: Text(
          '«${supplier.name}» будет скрыт из справочника. Запись останется в базе.',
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
  const _SupplierFormDialog({this.supplier});

  final SupplierRecord? supplier;

  @override
  State<_SupplierFormDialog> createState() => _SupplierFormDialogState();
}

class _SupplierFormDialogState extends State<_SupplierFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.supplier?.name ?? '');
  late final _taxId = TextEditingController(text: widget.supplier?.taxId ?? '');
  late final _address = TextEditingController(
    text: widget.supplier?.address ?? '',
  );
  late final _contact = TextEditingController(
    text: widget.supplier?.contactPerson ?? '',
  );
  late final _email = TextEditingController(text: widget.supplier?.email ?? '');
  late final _phone = TextEditingController(text: widget.supplier?.phone ?? '');
  late final _bankName = TextEditingController(
    text: widget.supplier?.bankName ?? '',
  );
  late final _bankAccount = TextEditingController(
    text: widget.supplier?.bankAccount ?? '',
  );
  late final _bankBic = TextEditingController(
    text: widget.supplier?.bankBic ?? '',
  );
  late String _country = widget.supplier?.registrationCountry ?? 'RB';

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
      widget.supplier == null ? 'Новый поставщик' : 'Редактирование поставщика',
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
                decoration: const InputDecoration(
                  labelText: 'Страна регистрации',
                ),
                items: const [
                  DropdownMenuItem(value: 'RB', child: Text('РБ — Беларусь')),
                  DropdownMenuItem(value: 'RU', child: Text('РФ — Россия')),
                ],
                onChanged: (value) => setState(() => _country = value ?? 'RB'),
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
