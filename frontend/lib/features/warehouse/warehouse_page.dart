import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/warehouse/warehouse_models.dart';
import 'package:smartstroy_frontend/features/warehouse/warehouse_service.dart';

class _WarehouseColors {
  const _WarehouseColors._();

  static const slate950 = Color(0xFF020617);
  static const slate900 = Color(0xFF0F172A);
  static const slate800 = Color(0xFF1E293B);
  static const slate700 = Color(0xFF334155);
  static const slate600 = Color(0xFF475569);
  static const slate500 = Color(0xFF64748B);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate100 = Color(0xFFF1F5F9);
  static const amber500 = Color(0xFFF59E0B);
  static const amber100 = Color(0xFFFEF3C7);
  static const emerald700 = Color(0xFF047857);
  static const blue700 = Color(0xFF1D4ED8);
  static const teal700 = Color(0xFF0F766E);
  static const rose700 = Color(0xFFBE123C);
}

class WarehousePage extends StatefulWidget {
  const WarehousePage({required this.authService, super.key});

  final AuthService authService;

  @override
  State<WarehousePage> createState() => _WarehousePageState();
}

class _WarehousePageState extends State<WarehousePage> {
  late final WarehouseService _service = WarehouseService(widget.authService);
  WarehouseSnapshot? _snapshot;
  Object? _loadError;
  bool _isLoading = true;
  int _section = 0;
  String _month = _monthKey(DateTime.now());
  String _search = '';
  String _statusFilter = 'ALL';

  static const _sections = [
    'Склад и отгрузка',
    'Сводные остатки',
    'Отгрузки',
    'Приход труб',
    'Расходники',
    'Зарплата',
  ];

  static const _statusLabels = {
    'WHOLE': 'Целая',
    'PIECE': 'Кусок',
    'REMNANT': 'Деловой остаток',
    'SCRAP': 'Неликвид / обрезь',
    'SHIPPED': 'Отгружена',
  };

  static String _monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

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
      _snapshot = await _service.load(_month);
    } catch (error) {
      _loadError = error;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _run(Future<void> Function() operation) async {
    try {
      await operation();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Изменения сохранены')));
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выполнить операцию: $error')),
      );
    }
  }

  double _weightTons(double diameter, double wall, double length) =>
      0.0246615 * wall * (diameter - wall) * length / 1000;

  String _fixed(double value, int digits) => value.toStringAsFixed(digits);

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Column(
      children: [
        _buildToolbar(),
        if (_isLoading)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_loadError != null)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 40),
                    const SizedBox(height: 12),
                    Text('Не удалось загрузить склад: $_loadError'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Повторить'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (snapshot == null)
          const Expanded(child: Center(child: Text('Нет данных склада')))
        else
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: Theme(
                data: Theme.of(context).copyWith(
                  dataTableTheme: DataTableThemeData(
                    headingRowColor: const WidgetStatePropertyAll(
                      _WarehouseColors.slate800,
                    ),
                    headingTextStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    dataTextStyle: const TextStyle(
                      color: _WarehouseColors.slate700,
                      fontSize: 13,
                    ),
                    dividerThickness: 1,
                    horizontalMargin: 16,
                    columnSpacing: 24,
                  ),
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    _buildKpis(snapshot),
                    const SizedBox(height: 16),
                    _buildSectionSelector(),
                    const SizedBox(height: 12),
                    switch (_section) {
                      0 => _buildInventory(snapshot),
                      1 => _buildSummary(snapshot),
                      2 => _buildShipments(snapshot),
                      3 => _buildIncoming(snapshot),
                      4 => _buildConsumables(snapshot),
                      _ => _buildSalary(snapshot),
                    },
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildToolbar() {
    final now = DateTime.now();
    final months = [
      for (var offset = -12; offset <= 12; offset++)
        DateTime(now.year, now.month + offset, 1),
    ];
    return Material(
      color: _WarehouseColors.slate900,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _WarehouseColors.slate800)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _WarehouseColors.amber500,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.track_changes,
                  color: _WarehouseColors.slate950,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Склад трубного проката',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<String>(
                  initialValue: _month,
                  decoration: const InputDecoration(
                    labelText: 'Отчетный месяц',
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  items: [
                    for (final month in months)
                      DropdownMenuItem(
                        value: _monthKey(month),
                        child: Text(
                          '${month.month.toString().padLeft(2, '0')}.${month.year}',
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _month = value);
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Обновить',
                onPressed: _load,
                color: _WarehouseColors.amber500,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKpis(WarehouseSnapshot snapshot) {
    final available = snapshot.pipes.where((pipe) => !pipe.isShipped).toList();
    final remainingMeters = available.fold<double>(
      0,
      (sum, pipe) => sum + pipe.remaining,
    );
    final shippedMeters = snapshot.shipments.fold<double>(
      0,
      (sum, shipment) => sum + shipment.shippedLength,
    );
    final baseTotal = snapshot.shipments.fold<double>(
      0,
      (sum, shipment) => sum + shipment.base,
    );
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _KpiCard(
          label: 'В наличии',
          value: '${available.length} шт.',
          detail: '${_fixed(remainingMeters, 2)} пог. м',
          icon: Icons.inventory_outlined,
          accent: _WarehouseColors.slate800,
        ),
        _KpiCard(
          label: 'Отгружено за весь период',
          value: '${_fixed(shippedMeters, 2)} м',
          detail: '${snapshot.shipments.length} операций',
          icon: Icons.local_shipping_outlined,
          accent: _WarehouseColors.emerald700,
        ),
        _KpiCard(
          label: 'Расчетная база',
          value: '${_fixed(baseTotal, 2)} BYN',
          detail: 'по журналу отгрузок',
          icon: Icons.payments_outlined,
          accent: _WarehouseColors.teal700,
        ),
      ],
    );
  }

  Widget _buildSectionSelector() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (var index = 0; index < _sections.length; index++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(_sections[index]),
              selected: _section == index,
              showCheckmark: false,
              backgroundColor: Colors.white,
              selectedColor: _WarehouseColors.slate900,
              side: BorderSide(
                color: _section == index
                    ? _WarehouseColors.slate900
                    : _WarehouseColors.slate200,
              ),
              labelStyle: TextStyle(
                color: _section == index
                    ? Colors.white
                    : _WarehouseColors.slate600,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) => setState(() => _section = index),
            ),
          ),
      ],
    ),
  );

  Widget _buildInventory(WarehouseSnapshot snapshot) {
    final diameters =
        snapshot.pipes.map((pipe) => pipe.diameter).toSet().toList()..sort();
    final query = _search.trim().toLowerCase();
    final pipes = snapshot.pipes.where((pipe) {
      if (_statusFilter == 'AVAILABLE' && pipe.isShipped) return false;
      if (_statusFilter != 'ALL' &&
          _statusFilter != 'AVAILABLE' &&
          pipe.status != _statusFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return [
        pipe.number,
        pipe.diameter.toString(),
        pipe.wall.toString(),
        pipe.client,
        pipe.ttn,
        pipe.note,
      ].join(' ').toLowerCase().contains(query);
    }).toList()..sort((a, b) => _pipeNumber(a).compareTo(_pipeNumber(b)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          color: _WarehouseColors.slate100,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Поиск по №, клиенту, ТТН, примечанию',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (value) => setState(() => _search = value),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String>(
                    initialValue: _statusFilter,
                    decoration: const InputDecoration(
                      labelText: 'Статус',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'ALL',
                        child: Text('Все позиции'),
                      ),
                      const DropdownMenuItem(
                        value: 'AVAILABLE',
                        child: Text('Только в наличии'),
                      ),
                      for (final entry in _statusLabels.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _statusFilter = value ?? 'ALL'),
                  ),
                ),
                Text('${pipes.length} из ${snapshot.pipes.length} позиций'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Поштучный реестр',
          trailing: Text('Диаметров: ${diameters.length}'),
          child: pipes.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: Text('По заданным условиям ничего нет')),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('№ трубы')),
                      DataColumn(label: Text('D × S, мм')),
                      DataColumn(numeric: true, label: Text('Исходная, м')),
                      DataColumn(numeric: true, label: Text('Отгружено, м')),
                      DataColumn(numeric: true, label: Text('Остаток, м')),
                      DataColumn(numeric: true, label: Text('Вес остатка, т')),
                      DataColumn(label: Text('Статус')),
                      DataColumn(label: Text('Клиент / ТТН')),
                      DataColumn(label: Text('Действия')),
                    ],
                    rows: [
                      for (final pipe in pipes)
                        DataRow(
                          color: WidgetStatePropertyAll(
                            _statusBackground(pipe.status),
                          ),
                          cells: [
                            DataCell(Text('№${pipe.number}')),
                            DataCell(
                              Text(
                                '${_fixed(pipe.diameter, 0)} × ${_fixed(pipe.wall, 1)}',
                              ),
                            ),
                            DataCell(Text(_fixed(pipe.length, 2))),
                            DataCell(Text(_fixed(pipe.shippedLength, 2))),
                            DataCell(Text(_fixed(pipe.remaining, 2))),
                            DataCell(
                              Text(
                                _fixed(
                                  _weightTons(
                                    pipe.diameter,
                                    pipe.wall,
                                    pipe.remaining,
                                  ),
                                  3,
                                ),
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _statusBackground(pipe.status),
                                  border: Border.all(
                                    color: _statusColor(pipe.status)
                                        .withValues(alpha: 0.28),
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value:
                                        _statusLabels.containsKey(pipe.status)
                                        ? pipe.status
                                        : 'WHOLE',
                                    style: TextStyle(
                                      color: _statusColor(pipe.status),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    items: [
                                      for (final entry in _statusLabels.entries)
                                        DropdownMenuItem(
                                          value: entry.key,
                                          child: Text(entry.value),
                                        ),
                                    ],
                                    onChanged: (status) {
                                      if (status == null) return;
                                      _run(
                                        () => _service.updatePipe(pipe.id, {
                                          'status': status,
                                        }),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              SizedBox(
                                width: 210,
                                child: Text(
                                  [
                                    if (pipe.client.isNotEmpty) pipe.client,
                                    if (pipe.ttn.isNotEmpty) pipe.ttn,
                                  ].join(' • '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            DataCell(
                              Wrap(
                                spacing: 4,
                                children: [
                                  IconButton(
                                    tooltip: 'Отгрузить / отрезать',
                                    onPressed: pipe.isShipped
                                        ? null
                                        : () => _openShipment(pipe),
                                    icon: const Icon(
                                      Icons.local_shipping_outlined,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Редактировать позицию',
                                    onPressed: () => _editPipe(pipe),
                                    icon: const Icon(Icons.edit_outlined),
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
  }

  int _pipeNumber(WarehousePipe pipe) =>
      int.tryParse(pipe.number) ?? pipe.number.hashCode;

  Widget _buildSummary(WarehouseSnapshot snapshot) {
    final groups = <String, _PipeGroup>{};
    for (final pipe in snapshot.pipes) {
      final key = '${pipe.diameter}x${pipe.wall}';
      final group = groups.putIfAbsent(
        key,
        () => _PipeGroup(pipe.diameter, pipe.wall),
      );
      group.add(pipe, _weightTons);
    }
    final items = groups.values.toList()
      ..sort((a, b) {
        final diameter = a.diameter.compareTo(b.diameter);
        return diameter == 0 ? a.wall.compareTo(b.wall) : diameter;
      });
    return _SectionCard(
      title: 'Остатки по типоразмерам',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('D × S, мм')),
            DataColumn(numeric: true, label: Text('Целых')),
            DataColumn(numeric: true, label: Text('Кусков')),
            DataColumn(numeric: true, label: Text('Деловых остатков')),
            DataColumn(numeric: true, label: Text('Неликвид')),
            DataColumn(numeric: true, label: Text('Остаток, м')),
            DataColumn(numeric: true, label: Text('Вес, т')),
            DataColumn(numeric: true, label: Text('Отгружено, м')),
          ],
          rows: [
            for (final group in items)
              DataRow(
                cells: [
                  DataCell(
                    Text(
                      '${_fixed(group.diameter, 0)} × ${_fixed(group.wall, 1)}',
                    ),
                  ),
                  DataCell(
                    Text(
                      '${group.whole}',
                      style: const TextStyle(
                        color: _WarehouseColors.emerald700,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${group.piece}',
                      style: const TextStyle(
                        color: _WarehouseColors.blue700,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${group.remnant}',
                      style: const TextStyle(
                        color: Color(0xFFB45309),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${group.scrap}',
                      style: const TextStyle(
                        color: _WarehouseColors.slate500,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataCell(Text(_fixed(group.remaining, 2))),
                  DataCell(Text(_fixed(group.weight, 3))),
                  DataCell(Text(_fixed(group.shipped, 2))),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildShipments(WarehouseSnapshot snapshot) => _SectionCard(
    title: 'Журнал отгрузок',
    child: snapshot.shipments.isEmpty
        ? const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: Text('Отгрузок пока нет')),
          )
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Дата')),
                DataColumn(label: Text('№ трубы')),
                DataColumn(label: Text('D × S')),
                DataColumn(numeric: true, label: Text('Длина, м')),
                DataColumn(numeric: true, label: Text('Вес, т')),
                DataColumn(label: Text('Клиент')),
                DataColumn(label: Text('ТТН')),
                DataColumn(numeric: true, label: Text('Резка, BYN')),
                DataColumn(numeric: true, label: Text('База, BYN')),
              ],
              rows: [
                for (final shipment in snapshot.shipments)
                  DataRow(
                    cells: [
                      DataCell(Text(shipment.date)),
                      DataCell(Text('№${shipment.pipeNumber}')),
                      DataCell(
                        Text(
                          '${_fixed(shipment.diameter, 0)} × ${_fixed(shipment.wall, 1)}',
                        ),
                      ),
                      DataCell(Text(_fixed(shipment.shippedLength, 2))),
                      DataCell(Text(_fixed(shipment.weightTons, 3))),
                      DataCell(Text(shipment.client)),
                      DataCell(Text(shipment.ttn)),
                      DataCell(Text(_fixed(shipment.cutCost, 2))),
                      DataCell(Text(_fixed(shipment.base, 2))),
                    ],
                  ),
              ],
            ),
          ),
  );

  Widget _buildIncoming(WarehouseSnapshot snapshot) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          onPressed: _openIncoming,
          icon: const Icon(Icons.add),
          label: const Text('Оприходовать трубы'),
        ),
      ),
      const SizedBox(height: 12),
      _SectionCard(
        title: 'Журнал приходов',
        child: snapshot.incoming.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('Приходов пока нет')),
              )
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Дата')),
                    DataColumn(label: Text('Поставщик')),
                    DataColumn(label: Text('Документ')),
                    DataColumn(label: Text('Размер')),
                    DataColumn(numeric: true, label: Text('Кол-во')),
                    DataColumn(numeric: true, label: Text('Общий метраж, м')),
                  ],
                  rows: [
                    for (final item in snapshot.incoming)
                      DataRow(
                        cells: [
                          DataCell(Text(item.date)),
                          DataCell(Text(item.supplier)),
                          DataCell(Text(item.document)),
                          DataCell(
                            Text(
                              '${_fixed(item.diameter, 0)} × ${_fixed(item.wall, 1)}',
                            ),
                          ),
                          DataCell(Text('${item.quantity}')),
                          DataCell(Text(_fixed(item.totalLength, 2))),
                        ],
                      ),
                  ],
                ),
              ),
      ),
    ],
  );

  Widget _buildConsumables(WarehouseSnapshot snapshot) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final item in snapshot.consumables)
            _KpiCard(
              label: item.name,
              value: '${_fixed(item.balance, 1)} ${item.unit}',
              detail: item.balance <= 2 ? 'Малый запас' : 'В наличии',
              icon: Icons.propane_tank_outlined,
              accent: item.balance <= 2
                  ? _WarehouseColors.rose700
                  : _WarehouseColors.emerald700,
            ),
        ],
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          onPressed: snapshot.consumables.isEmpty
              ? null
              : () => _openConsumableMovement(snapshot.consumables),
          icon: const Icon(Icons.swap_vert),
          label: const Text('Приход / списание'),
        ),
      ),
      const SizedBox(height: 12),
      _SectionCard(
        title: 'Журнал движения расходников',
        child: snapshot.movements.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('Операций пока нет')),
              )
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Дата')),
                    DataColumn(label: Text('Материал')),
                    DataColumn(label: Text('Операция')),
                    DataColumn(numeric: true, label: Text('Кол-во')),
                    DataColumn(label: Text('Основание')),
                  ],
                  rows: [
                    for (final movement in snapshot.movements)
                      DataRow(
                        cells: [
                          DataCell(Text(movement.date)),
                          DataCell(Text(movement.itemName)),
                          DataCell(
                            Text(movement.type == 'in' ? 'Приход' : 'Списание'),
                          ),
                          DataCell(Text(_fixed(movement.quantity, 1))),
                          DataCell(Text(movement.note)),
                        ],
                      ),
                  ],
                ),
              ),
      ),
    ],
  );

  Widget _buildSalary(WarehouseSnapshot snapshot) {
    final entries = snapshot.salary.isNotEmpty
        ? snapshot.salary
        : const [
            WarehouseSalary(
              employeeId: 'gorbach',
              employeeName: 'Горбач В.В.',
              base: 0,
              rateCut: 0,
              rateShip: 0,
              bonus: 0,
              deduct: 0,
              advance: 0,
              paid: false,
              note: '',
            ),
            WarehouseSalary(
              employeeId: 'hirevich',
              employeeName: 'Хиревич Е.С.',
              base: 0,
              rateCut: 0,
              rateShip: 0,
              bonus: 0,
              deduct: 0,
              advance: 0,
              paid: false,
              note: '',
            ),
            WarehouseSalary(
              employeeId: 'goncharuk',
              employeeName: 'Гончарук О.Г.',
              base: 0,
              rateCut: 0,
              rateShip: 0,
              bonus: 0,
              deduct: 0,
              advance: 0,
              paid: false,
              note: '',
            ),
          ];
    return _SectionCard(
      title: 'Зарплатная ведомость — $_month',
      trailing: Text('Период $_month'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'База отгрузки: ${_fixed(snapshot.salaryShipBase, 2)} BYN  •  '
              'База резки: ${_fixed(snapshot.salaryCutBase, 2)} BYN',
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Сотрудник')),
                DataColumn(numeric: true, label: Text('Оклад')),
                DataColumn(numeric: true, label: Text('% резки')),
                DataColumn(numeric: true, label: Text('От резки')),
                DataColumn(numeric: true, label: Text('% отгрузки')),
                DataColumn(numeric: true, label: Text('От отгрузки')),
                DataColumn(numeric: true, label: Text('Премия')),
                DataColumn(numeric: true, label: Text('Начислено')),
                DataColumn(numeric: true, label: Text('Удержания')),
                DataColumn(numeric: true, label: Text('Аванс')),
                DataColumn(numeric: true, label: Text('К выплате')),
                DataColumn(label: Text('Выплачено')),
              ],
              rows: [
                for (final entry in entries)
                  DataRow(
                    cells: [
                      DataCell(Text(entry.employeeName)),
                      DataCell(Text(_fixed(entry.base, 2))),
                      DataCell(Text(_fixed(entry.rateCut, 1))),
                      DataCell(
                        Text(
                          _fixed(
                            snapshot.salaryCutBase * entry.rateCut / 100,
                            2,
                          ),
                        ),
                      ),
                      DataCell(Text(_fixed(entry.rateShip, 1))),
                      DataCell(
                        Text(
                          _fixed(
                            snapshot.salaryShipBase * entry.rateShip / 100,
                            2,
                          ),
                        ),
                      ),
                      DataCell(Text(_fixed(entry.bonus, 2))),
                      DataCell(
                        Text(
                          _fixed(
                            entry.base +
                                snapshot.salaryCutBase * entry.rateCut / 100 +
                                snapshot.salaryShipBase * entry.rateShip / 100 +
                                entry.bonus,
                            2,
                          ),
                        ),
                      ),
                      DataCell(Text(_fixed(entry.deduct, 2))),
                      DataCell(Text(_fixed(entry.advance, 2))),
                      DataCell(
                        Text(
                          _fixed(
                            entry.base +
                                snapshot.salaryCutBase * entry.rateCut / 100 +
                                snapshot.salaryShipBase * entry.rateShip / 100 +
                                entry.bonus -
                                entry.deduct -
                                entry.advance,
                            2,
                          ),
                        ),
                      ),
                      DataCell(
                        Icon(
                          entry.paid ? Icons.check_circle : Icons.pending,
                          color: entry.paid ? Colors.green : Colors.orange,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _editSalary(snapshot),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Изменить ведомость'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openShipment(WarehousePipe pipe) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _ShipmentDialog(pipe: pipe),
    );
    if (data == null) return;
    await _run(() => _service.createShipment(data));
  }

  Future<void> _openIncoming() async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => const _IncomingDialog(),
    );
    if (data == null) return;
    await _run(() => _service.createIncoming(data));
  }

  Future<void> _openConsumableMovement(
    List<WarehouseConsumable> consumables,
  ) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _ConsumableDialog(consumables: consumables),
    );
    if (data == null) return;
    await _run(() => _service.moveConsumable(data));
  }

  Future<void> _editPipe(WarehousePipe pipe) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _PipeEditDialog(pipe: pipe),
    );
    if (data == null) return;
    await _run(() => _service.updatePipe(pipe.id, data));
  }

  Future<void> _editSalary(WarehouseSnapshot snapshot) async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _SalaryDialog(
        month: _month,
        salary: snapshot.salary,
        shipBase: snapshot.salaryShipBase,
        cutBase: snapshot.salaryCutBase,
        shipments: snapshot.shipments,
      ),
    );
    if (data == null) return;
    await _run(() => _service.saveSalary(_month, data));
  }
}

class _PipeGroup {
  _PipeGroup(this.diameter, this.wall);

  final double diameter;
  final double wall;
  int whole = 0;
  int piece = 0;
  int remnant = 0;
  int scrap = 0;
  double remaining = 0;
  double weight = 0;
  double shipped = 0;

  void add(
    WarehousePipe pipe,
    double Function(double, double, double) weightFor,
  ) {
    switch (pipe.status) {
      case 'WHOLE':
        whole++;
      case 'PIECE':
        piece++;
      case 'REMNANT':
        remnant++;
      case 'SCRAP':
        scrap++;
    }
    if (!pipe.isShipped) {
      remaining += pipe.remaining;
      weight += weightFor(pipe.diameter, pipe.wall, pipe.remaining);
    }
    shipped += pipe.shippedLength;
  }
}

Color _statusColor(String status) => switch (status) {
  'WHOLE' => _WarehouseColors.emerald700,
  'PIECE' => _WarehouseColors.blue700,
  'REMNANT' => const Color(0xFFB45309),
  'SCRAP' => _WarehouseColors.slate600,
  'SHIPPED' => _WarehouseColors.rose700,
  _ => _WarehouseColors.slate600,
};

Color _statusBackground(String status) => switch (status) {
  'WHOLE' => const Color(0xFFECFDF5),
  'PIECE' => const Color(0xFFEFF6FF),
  'REMNANT' => _WarehouseColors.amber100,
  'SCRAP' => _WarehouseColors.slate100,
  'SHIPPED' => const Color(0xFFFFF1F2),
  _ => Colors.white,
};

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          color: _WarehouseColors.slate100,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: _WarehouseColors.slate800,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
        const Divider(height: 1),
        child,
      ],
    ),
  );
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    this.accent = _WarehouseColors.slate800,
  });

  final String label;
  final String value;
  final String detail;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 250,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(0),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 92,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(12),
                ),
              ),
            ),
            const SizedBox(width: 12),
            CircleAvatar(
              backgroundColor: accent.withValues(alpha: 0.12),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: _WarehouseColors.slate500,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: _WarehouseColors.slate900,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    detail,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: _WarehouseColors.slate500),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    ),
  );
}

double _parseNumber(String value) =>
    double.tryParse(value.trim().replaceAll(',', '.')) ?? 0;

Object _apiId(String value) => int.tryParse(value) ?? value;

class _ShipmentDialog extends StatefulWidget {
  const _ShipmentDialog({required this.pipe});

  final WarehousePipe pipe;

  @override
  State<_ShipmentDialog> createState() => _ShipmentDialogState();
}

class _ShipmentDialogState extends State<_ShipmentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _length = TextEditingController(
    text: widget.pipe.remaining.toStringAsFixed(2),
  );
  final _client = TextEditingController();
  final _ttn = TextEditingController();
  final _contract = TextEditingController();
  final _poa = TextEditingController();
  final _carrier = TextEditingController();
  final _driver = TextEditingController();
  final _vehicle = TextEditingController();
  final _price = TextEditingController(text: '0');
  final _delivery = TextEditingController(text: '0');
  final _cuts = TextEditingController(text: '0');
  final _cutCost = TextEditingController(text: '0');
  final _oxygen = TextEditingController(text: '0');
  final _oxygenPrice = TextEditingController(text: '0');
  final _propane = TextEditingController(text: '0');
  final _propanePrice = TextEditingController(text: '0');
  final _note = TextEditingController();
  final _date = TextEditingController(text: _today());
  String _clientType = 'Организация';
  String _transportType = 'Организация';
  String _remnantStatus = 'REMNANT';
  String _priceUnit = 'meter';
  bool _whole = true;

  static String _today() {
    final date = DateTime.now();
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  double get _shippedLength => _parseNumber(_length.text);
  double get _remaining =>
      (widget.pipe.remaining - _shippedLength).clamp(0, double.infinity);
  double get _weight =>
      0.0246615 *
      widget.pipe.wall *
      (widget.pipe.diameter - widget.pipe.wall) *
      _shippedLength /
      1000;
  double get _pipeCost => _money(
    _priceUnit == 'ton'
        ? _weight * _parseNumber(_price.text)
        : _shippedLength * _parseNumber(_price.text),
  );
  double get _oxygenCost =>
      _money(_parseNumber(_oxygen.text) * _parseNumber(_oxygenPrice.text));
  double get _propaneCost =>
      _money(_parseNumber(_propane.text) * _parseNumber(_propanePrice.text));
  double get _totalBase => _money(
    _pipeCost +
        _parseNumber(_delivery.text) +
        _oxygenCost +
        _propaneCost +
        _parseNumber(_cutCost.text),
  );

  double _money(double value) => (value * 100).roundToDouble() / 100;

  @override
  void dispose() {
    for (final controller in [
      _length,
      _client,
      _ttn,
      _contract,
      _poa,
      _carrier,
      _driver,
      _vehicle,
      _price,
      _delivery,
      _cuts,
      _cutCost,
      _oxygen,
      _oxygenPrice,
      _propane,
      _propanePrice,
      _note,
      _date,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Отгрузка трубы №${widget.pipe.number}'),
    content: SizedBox(
      width: 720,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Отгрузить весь остаток'),
                value: _whole,
                onChanged: (value) => setState(() {
                  _whole = value;
                  _length.text = value
                      ? widget.pipe.remaining.toStringAsFixed(2)
                      : (widget.pipe.remaining / 2).toStringAsFixed(2);
                }),
              ),
              _field(
                _length,
                'Длина отгрузки, м',
                number: true,
                validator: (value) {
                  final length = _parseNumber(value ?? '');
                  if (length <= 0 || length > widget.pipe.remaining) {
                    return 'Введите длину от 0 до ${widget.pipe.remaining.toStringAsFixed(2)} м';
                  }
                  return null;
                },
                onChanged: (_) => setState(() {}),
                readOnly: _whole,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Остаток после операции: ${_remaining.toStringAsFixed(2)} м • '
                  'Вес: ${_weight.toStringAsFixed(3)} т',
                ),
              ),
              if (_remaining > 0.001)
                DropdownButtonFormField<String>(
                  initialValue: _remnantStatus,
                  decoration: const InputDecoration(
                    labelText: 'Статус остатка',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'REMNANT',
                      child: Text('Деловой остаток'),
                    ),
                    DropdownMenuItem(value: 'PIECE', child: Text('Кусок')),
                    DropdownMenuItem(
                      value: 'SCRAP',
                      child: Text('Неликвид / обрезь'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _remnantStatus = value ?? 'REMNANT'),
                ),
              _field(_date, 'Дата отгрузки (ГГГГ-ММ-ДД)', required: true),
              _field(_client, 'Клиент / покупатель', required: true),
              DropdownButtonFormField<String>(
                initialValue: _clientType,
                decoration: const InputDecoration(labelText: 'Тип клиента'),
                items: const [
                  DropdownMenuItem(
                    value: 'Организация',
                    child: Text('Организация'),
                  ),
                  DropdownMenuItem(value: 'ИП', child: Text('ИП')),
                  DropdownMenuItem(
                    value: 'Физлицо (ЕРИП)',
                    child: Text('Физлицо (ЕРИП)'),
                  ),
                  DropdownMenuItem(
                    value: 'Самовывоз',
                    child: Text('Самовывоз'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _clientType = value ?? 'Организация'),
              ),
              _field(_ttn, '№ ТТН / ЕРИП'),
              _field(_contract, 'Договор'),
              _field(_poa, 'Доверенность'),
              DropdownButtonFormField<String>(
                initialValue: _transportType,
                decoration: const InputDecoration(labelText: 'Тип транспорта'),
                items: const [
                  DropdownMenuItem(
                    value: 'Организация',
                    child: Text('Организация'),
                  ),
                  DropdownMenuItem(value: 'ИП', child: Text('ИП')),
                  DropdownMenuItem(
                    value: 'Самовывоз',
                    child: Text('Самовывоз'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _transportType = value ?? 'Организация'),
              ),
              _field(_carrier, 'Перевозчик'),
              _field(_driver, 'ФИО водителя'),
              _field(_vehicle, 'Автомобиль / госномер'),
              DropdownButtonFormField<String>(
                initialValue: _priceUnit,
                decoration: const InputDecoration(labelText: 'Цена трубы за'),
                items: const [
                  DropdownMenuItem(value: 'meter', child: Text('1 метр')),
                  DropdownMenuItem(value: 'ton', child: Text('1 тонну')),
                ],
                onChanged: (value) =>
                    setState(() => _priceUnit = value ?? 'meter'),
              ),
              _field(
                _price,
                'Цена трубы, BYN',
                number: true,
                onChanged: (_) => setState(() {}),
              ),
              _field(
                _delivery,
                'Доставка, BYN',
                number: true,
                onChanged: (_) => setState(() {}),
              ),
              _field(_cuts, 'Количество резов', number: true),
              _field(
                _cutCost,
                'Стоимость резки, BYN',
                number: true,
                onChanged: (_) => setState(() {}),
              ),
              _field(
                _oxygen,
                'Кислород, бал.',
                number: true,
                onChanged: (_) => setState(() {}),
              ),
              _field(
                _oxygenPrice,
                'Цена кислорода, BYN/бал.',
                number: true,
                onChanged: (_) => setState(() {}),
              ),
              _field(
                _propane,
                'Пропан, бал.',
                number: true,
                onChanged: (_) => setState(() {}),
              ),
              _field(
                _propanePrice,
                'Цена пропана, BYN/бал.',
                number: true,
                onChanged: (_) => setState(() {}),
              ),
              _field(_note, 'Примечание'),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'База: ${_totalBase.toStringAsFixed(2)} BYN '
                    '(труба ${_pipeCost.toStringAsFixed(2)}, '
                    'O₂ ${_oxygenCost.toStringAsFixed(2)}, '
                    'пропан ${_propaneCost.toStringAsFixed(2)})',
                  ),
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
      FilledButton(
        onPressed: _submit,
        child: const Text('Подтвердить отгрузку'),
      ),
    ],
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, <String, Object?>{
      'pipeId': _apiId(widget.pipe.id),
      'shippedLen': _shippedLength,
      'ship_date': _date.text.trim(),
      'remnantStatus': _remnantStatus,
      'cuts': _parseNumber(_cuts.text).toInt(),
      'cut_cost': _parseNumber(_cutCost.text),
      'oxygen': _parseNumber(_oxygen.text),
      'oxygenPrice': _parseNumber(_oxygenPrice.text),
      'oxygen_cost': _oxygenCost,
      'propane': _parseNumber(_propane.text),
      'propanePrice': _parseNumber(_propanePrice.text),
      'propane_cost': _propaneCost,
      'pipe_cost': _pipeCost,
      'delivery': _parseNumber(_delivery.text),
      'client': _client.text.trim(),
      'client_type': _clientType,
      'transport_type': _transportType,
      'driver': _driver.text.trim(),
      'carrier': _carrier.text.trim(),
      'vehicle': _vehicle.text.trim(),
      'poa': _poa.text.trim(),
      'ttn': _ttn.text.trim(),
      'contract': _contract.text.trim(),
      'base_calc': _totalBase,
      'note': _note.text.trim(),
    });
  }
}

Widget _field(
  TextEditingController controller,
  String label, {
  bool required = false,
  bool number = false,
  TextInputType? keyboardType,
  bool readOnly = false,
  String? Function(String?)? validator,
  ValueChanged<String>? onChanged,
}) => Padding(
  padding: const EdgeInsets.only(top: 10),
  child: TextFormField(
    controller: controller,
    readOnly: readOnly,
    keyboardType:
        keyboardType ??
        (number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text),
    onChanged: onChanged,
    validator:
        validator ??
        (value) {
          final input = value?.trim() ?? '';
          if (required && input.isEmpty) return 'Обязательное поле';
          if (number && input.isNotEmpty) {
            final parsed = double.tryParse(input.replaceAll(',', '.'));
            if (parsed == null) return 'Введите число';
            if (parsed < 0) return 'Значение не может быть отрицательным';
          }
          return null;
        },
    decoration: InputDecoration(labelText: label),
  ),
);

class _IncomingDialog extends StatefulWidget {
  const _IncomingDialog();

  @override
  State<_IncomingDialog> createState() => _IncomingDialogState();
}

class _IncomingDialogState extends State<_IncomingDialog> {
  final _formKey = GlobalKey<FormState>();
  final _date = TextEditingController(text: _ShipmentDialogState._today());
  final _supplier = TextEditingController();
  final _document = TextEditingController();
  final _diameter = TextEditingController();
  final _wall = TextEditingController();
  final _lengths = TextEditingController();
  final _price = TextEditingController(text: '0');
  String _status = 'AUTO';

  @override
  void dispose() {
    _date.dispose();
    _supplier.dispose();
    _document.dispose();
    _diameter.dispose();
    _wall.dispose();
    _lengths.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Оприходование труб'),
    content: SizedBox(
      width: 520,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_date, 'Дата прихода', required: true),
              _field(_supplier, 'Поставщик', required: true),
              _field(_document, '№ ТТН / счета', required: true),
              _field(_diameter, 'Диаметр D, мм', required: true, number: true),
              _field(_wall, 'Толщина S, мм', required: true, number: true),
              _field(
                _lengths,
                'Длины труб, м (через запятую)',
                required: true,
                validator: (value) {
                  final lengths = (value ?? '')
                      .split(RegExp(r'[,;\s]+'))
                      .map(_parseNumber)
                      .toList();
                  if (lengths.isEmpty || lengths.any((length) => length <= 0)) {
                    return 'Введите положительные длины через запятую';
                  }
                  if (lengths.length > 200) {
                    return 'За один раз можно добавить не более 200 труб';
                  }
                  return null;
                },
              ),
              _field(_price, 'Цена закупки, BYN/т', number: true),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Статус'),
                items: const [
                  DropdownMenuItem(value: 'AUTO', child: Text('Автоматически')),
                  DropdownMenuItem(value: 'WHOLE', child: Text('Целая')),
                  DropdownMenuItem(value: 'PIECE', child: Text('Кусок')),
                  DropdownMenuItem(
                    value: 'REMNANT',
                    child: Text('Деловой остаток'),
                  ),
                  DropdownMenuItem(
                    value: 'SCRAP',
                    child: Text('Неликвид / обрезь'),
                  ),
                ],
                onChanged: (value) => setState(() => _status = value ?? 'AUTO'),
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
          final lengths = _lengths.text
              .split(RegExp(r'[,;\s]+'))
              .map(_parseNumber)
              .toList();
          if (lengths.isEmpty || lengths.any((length) => length <= 0)) {
            return;
          }
          Navigator.pop(context, <String, Object?>{
            'date': _date.text.trim(),
            'supplier': _supplier.text.trim(),
            'doc': _document.text.trim(),
            'diam': _parseNumber(_diameter.text),
            'wall': _parseNumber(_wall.text),
            'lengths': lengths,
            'pricePerTon': _parseNumber(_price.text),
            'status': _status,
          });
        },
        child: const Text('Добавить на склад'),
      ),
    ],
  );
}

class _ConsumableDialog extends StatefulWidget {
  const _ConsumableDialog({required this.consumables});

  final List<WarehouseConsumable> consumables;

  @override
  State<_ConsumableDialog> createState() => _ConsumableDialogState();
}

class _ConsumableDialogState extends State<_ConsumableDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController(text: '1');
  final _date = TextEditingController(text: _ShipmentDialogState._today());
  final _note = TextEditingController();
  late String _itemKey = widget.consumables.first.key;
  String _type = 'in';

  @override
  void dispose() {
    _quantity.dispose();
    _date.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Движение расходников'),
    content: Form(
      key: _formKey,
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _itemKey,
              decoration: const InputDecoration(labelText: 'Материал'),
              items: [
                for (final item in widget.consumables)
                  DropdownMenuItem(
                    value: item.key,
                    child: Text('${item.name} (${item.unit})'),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _itemKey = value ?? _itemKey),
            ),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Операция'),
              items: const [
                DropdownMenuItem(value: 'in', child: Text('Приход')),
                DropdownMenuItem(value: 'out', child: Text('Списание')),
              ],
              onChanged: (value) => setState(() => _type = value ?? 'in'),
            ),
            _field(
              _quantity,
              'Количество',
              required: true,
              number: true,
              validator: (value) => _parseNumber(value ?? '') <= 0
                  ? 'Количество должно быть больше нуля'
                  : null,
            ),
            _field(_date, 'Дата', required: true),
            _field(_note, 'Основание / примечание'),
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
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(context, <String, Object?>{
            'itemKey': _itemKey,
            'type': _type,
            'qty': _parseNumber(_quantity.text),
            'date': _date.text.trim(),
            'note': _note.text.trim(),
          });
        },
        child: const Text('Провести операцию'),
      ),
    ],
  );
}

class _PipeEditDialog extends StatefulWidget {
  const _PipeEditDialog({required this.pipe});

  final WarehousePipe pipe;

  @override
  State<_PipeEditDialog> createState() => _PipeEditDialogState();
}

class _PipeEditDialogState extends State<_PipeEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _diameter = TextEditingController(
    text: widget.pipe.diameter.toString(),
  );
  late final _wall = TextEditingController(text: widget.pipe.wall.toString());
  late final _length = TextEditingController(
    text: widget.pipe.length.toStringAsFixed(2),
  );
  late final _shipped = TextEditingController(
    text: widget.pipe.shippedLength.toStringAsFixed(2),
  );
  late final _client = TextEditingController(text: widget.pipe.client);
  late final _ttn = TextEditingController(text: widget.pipe.ttn);
  late final _note = TextEditingController(text: widget.pipe.note);
  late String _status = widget.pipe.status;

  @override
  void dispose() {
    _diameter.dispose();
    _wall.dispose();
    _length.dispose();
    _shipped.dispose();
    _client.dispose();
    _ttn.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Редактирование трубы №${widget.pipe.number}'),
    content: SizedBox(
      width: 480,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_diameter, 'Диаметр D, мм', number: true, required: true),
              _field(_wall, 'Толщина S, мм', number: true, required: true),
              _field(
                _length,
                'Исходная длина, м',
                number: true,
                required: true,
              ),
              _field(
                _shipped,
                'Отгружено, м',
                number: true,
                required: true,
                validator: (value) {
                  final shipped = _parseNumber(value ?? '');
                  if (shipped < 0 || shipped > _parseNumber(_length.text)) {
                    return 'Отгрузка не может превышать исходную длину';
                  }
                  return null;
                },
              ),
              DropdownButtonFormField<String>(
                initialValue: _statusLabels.containsKey(_status)
                    ? _status
                    : 'WHOLE',
                decoration: const InputDecoration(labelText: 'Статус'),
                items: const [
                  DropdownMenuItem(value: 'WHOLE', child: Text('Целая')),
                  DropdownMenuItem(value: 'PIECE', child: Text('Кусок')),
                  DropdownMenuItem(
                    value: 'REMNANT',
                    child: Text('Деловой остаток'),
                  ),
                  DropdownMenuItem(
                    value: 'SCRAP',
                    child: Text('Неликвид / обрезь'),
                  ),
                  DropdownMenuItem(
                    value: 'SHIPPED',
                    child: Text('Отгружена полностью'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _status = value ?? 'WHOLE'),
              ),
              _field(_client, 'Клиент'),
              _field(_ttn, 'ТТН / ЕРИП'),
              _field(_note, 'Примечание'),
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
            'diam': _parseNumber(_diameter.text),
            'wall': _parseNumber(_wall.text),
            'length': _parseNumber(_length.text),
            'expense': _parseNumber(_shipped.text),
            'status': _status,
            'client': _client.text.trim(),
            'ttn': _ttn.text.trim(),
            'note': _note.text.trim(),
          });
        },
        child: const Text('Сохранить'),
      ),
    ],
  );
}

const _statusLabels = {
  'WHOLE': 'Целая',
  'PIECE': 'Кусок',
  'REMNANT': 'Деловой остаток',
  'SCRAP': 'Неликвид / обрезь',
  'SHIPPED': 'Отгружена',
};

class _SalaryDialog extends StatefulWidget {
  const _SalaryDialog({
    required this.month,
    required this.salary,
    required this.shipBase,
    required this.cutBase,
    required this.shipments,
  });

  final String month;
  final List<WarehouseSalary> salary;
  final double shipBase;
  final double cutBase;
  final List<WarehouseShipment> shipments;

  @override
  State<_SalaryDialog> createState() => _SalaryDialogState();
}

class _SalaryDialogState extends State<_SalaryDialog> {
  late final _shipBase = TextEditingController(
    text: widget.shipBase.toStringAsFixed(2),
  );
  late final _cutBase = TextEditingController(
    text: widget.cutBase.toStringAsFixed(2),
  );
  late final List<_SalaryEntryControllers> _entries = _buildEntries();

  List<_SalaryEntryControllers> _buildEntries() {
    final existing = {for (final item in widget.salary) item.employeeId: item};
    const defaults = {
      'gorbach': 'Горбач В.В.',
      'hirevich': 'Хиревич Е.С.',
      'goncharuk': 'Гончарук О.Г.',
    };
    return [
      for (final entry in defaults.entries)
        _SalaryEntryControllers(
          existing[entry.key] ??
              WarehouseSalary(
                employeeId: entry.key,
                employeeName: entry.value,
                base: 0,
                rateCut: 0,
                rateShip: 0,
                bonus: 0,
                deduct: 0,
                advance: 0,
                paid: false,
                note: '',
              ),
        ),
      for (final item in widget.salary)
        if (!defaults.containsKey(item.employeeId))
          _SalaryEntryControllers(item),
    ];
  }

  @override
  void dispose() {
    _shipBase.dispose();
    _cutBase.dispose();
    for (final entry in _entries) {
      entry.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Зарплатная ведомость — ${widget.month}'),
    content: SizedBox(
      width: 760,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(_shipBase, 'База отгрузки, BYN', number: true),
            _field(_cutBase, 'База резки, BYN', number: true),
            for (final entry in _entries)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.employee.employeeName,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      _field(entry.base, 'Оклад, BYN', number: true),
                      _field(entry.rateCut, '% от резки', number: true),
                      _field(entry.rateShip, '% от отгрузки', number: true),
                      _field(
                        entry.bonus,
                        'Премия / доплата, BYN',
                        number: true,
                      ),
                      _field(entry.deduct, 'Удержания, BYN', number: true),
                      _field(entry.advance, 'Аванс, BYN', number: true),
                      _field(entry.note, 'Примечание'),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Выплачено'),
                        value: entry.paid,
                        onChanged: (value) =>
                            setState(() => entry.paid = value ?? false),
                      ),
                    ],
                  ),
                ),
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
          'shipBase': _parseNumber(_shipBase.text),
          'cutBase': _parseNumber(_cutBase.text),
          'employees': [
            for (final entry in _entries)
              {
                'employeeId': entry.employee.employeeId,
                'employeeName': entry.employee.employeeName,
                'base': _parseNumber(entry.base.text),
                'rateCut': _parseNumber(entry.rateCut.text),
                'rateShip': _parseNumber(entry.rateShip.text),
                'bonus': _parseNumber(entry.bonus.text),
                'deduct': _parseNumber(entry.deduct.text),
                'advance': _parseNumber(entry.advance.text),
                'paid': entry.paid,
                'note': entry.note.text.trim(),
              },
          ],
        }),
        child: const Text('Сохранить ведомость'),
      ),
    ],
  );
}

class _SalaryEntryControllers {
  _SalaryEntryControllers(this.employee)
    : base = TextEditingController(text: employee.base.toStringAsFixed(2)),
      rateCut = TextEditingController(text: employee.rateCut.toString()),
      rateShip = TextEditingController(text: employee.rateShip.toString()),
      bonus = TextEditingController(text: employee.bonus.toStringAsFixed(2)),
      deduct = TextEditingController(text: employee.deduct.toStringAsFixed(2)),
      advance = TextEditingController(
        text: employee.advance.toStringAsFixed(2),
      ),
      note = TextEditingController(text: employee.note),
      paid = employee.paid;

  final WarehouseSalary employee;
  final TextEditingController base;
  final TextEditingController rateCut;
  final TextEditingController rateShip;
  final TextEditingController bonus;
  final TextEditingController deduct;
  final TextEditingController advance;
  final TextEditingController note;
  bool paid;

  void dispose() {
    base.dispose();
    rateCut.dispose();
    rateShip.dispose();
    bonus.dispose();
    deduct.dispose();
    advance.dispose();
    note.dispose();
  }
}
