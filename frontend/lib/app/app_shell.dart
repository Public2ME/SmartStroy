import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/notification_audio.dart';
import 'package:smartstroy_frontend/features/auth/auth_models.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/dashboard/overview_page.dart';
import 'package:smartstroy_frontend/features/stock/stock_models.dart';
import 'package:smartstroy_frontend/features/stock/stock_service.dart';
import 'package:smartstroy_frontend/features/shared/placeholder_page.dart';
import 'package:smartstroy_frontend/features/users/users_page.dart';
import 'package:smartstroy_frontend/features/suppliers/suppliers_page.dart';
import 'package:smartstroy_frontend/features/buyers/buyers_page.dart';
import 'package:smartstroy_frontend/features/stock/stock_page.dart';
import 'package:smartstroy_frontend/features/stock/mbp_page.dart';
import 'package:smartstroy_frontend/features/stock/retail_stock_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    required this.authService,
    required this.currentUser,
    required this.onLogout,
    super.key,
  });

  final AuthService authService;
  final AuthUser currentUser;
  final Future<void> Function() onLogout;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  static const _shipmentPollInterval = Duration(seconds: 5);

  int _selectedIndex = 0;
  int _pageRevision = 0;
  late final _stockService = StockService(widget.authService);
  final _notificationAudio = NotificationAudio();
  Timer? _shipmentPollTimer;
  Timer? _shipmentNotificationTimer;
  Map<String, StockShipmentRecord>? _knownShipments;
  _ShipmentNotification? _shipmentNotification;
  bool _isCheckingShipments = false;

  bool get _isExternalAccount => widget.currentUser.roles.any(
    (role) => role.code == 'SUPPLIER' || role.code == 'BUYER',
  );

  bool get _canReceiveShipmentStatusUpdates =>
      widget.currentUser.permissions.contains('stock:write') ||
      widget.currentUser.permissions.contains('stock:shipment:manage') ||
      widget.currentUser.permissions.contains('stock:shipment:price');

  bool get _isStorekeeper =>
      widget.currentUser.roles.any((role) => role.code == 'STOREKEEPER');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.currentUser.permissions.contains('stock:read')) {
      unawaited(_checkShipmentUpdates());
      _shipmentPollTimer = Timer.periodic(
        _shipmentPollInterval,
        (_) => _checkShipmentUpdates(),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shipmentPollTimer?.cancel();
    _shipmentNotificationTimer?.cancel();
    unawaited(_notificationAudio.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkShipmentUpdates());
    }
  }

  Future<void> _checkShipmentUpdates() async {
    if (_isCheckingShipments || !mounted) return;
    _isCheckingShipments = true;
    try {
      final shipments = await _stockService.listShipments();
      if (!mounted) return;
      final previous = _knownShipments;
      _knownShipments = {
        for (final shipment in shipments) shipment.id: shipment,
      };
      if (previous == null) {
        if (_isStorekeeper) {
          final pendingAssignments = shipments.where(
            (shipment) =>
                shipment.status == 'WAITING_STOREKEEPER' &&
                shipment.warehouseStorekeeperUserId == widget.currentUser.id,
          );
          if (pendingAssignments.isNotEmpty) {
            final shipment = pendingAssignments.first;
            _showShipmentNotification(
              title: 'Отгрузка ожидает сверки',
              message: 'Отгрузка №${shipment.shipmentNumber} назначена вам.',
              color: const Color(0xFFD97706),
            );
          }
        } else if (_canReceiveShipmentStatusUpdates) {
          final correctionRequests = shipments.where(
            (shipment) => shipment.status == 'CORRECTION_REQUESTED',
          );
          if (correctionRequests.isNotEmpty) {
            final shipment = correctionRequests.first;
            _showShipmentNotification(
              title: 'Запрошена корректировка',
              message:
                  'Отгрузка №${shipment.shipmentNumber} ожидает обработки.',
              color: const Color(0xFFDC2626),
            );
          }
        }
        return;
      }

      if (_isStorekeeper) {
        final returnedCorrections = shipments
            .where(
              (shipment) =>
                  previous[shipment.id]?.status == 'CORRECTION_REQUESTED' &&
                  shipment.status == 'WAITING_STOREKEEPER' &&
                  shipment.warehouseStorekeeperUserId == widget.currentUser.id,
            )
            .toList();
        if (returnedCorrections.isNotEmpty) {
          final shipment = returnedCorrections.first;
          _showShipmentNotification(
            title: 'Отгрузка скорректирована',
            message:
                'В отгрузке №${shipment.shipmentNumber} появились изменения. '
                'Проверьте данные и повторите сверку.',
            color: const Color(0xFF2563EB),
          );
        } else {
          final newAssignments = shipments
              .where(
                (shipment) =>
                    !previous.containsKey(shipment.id) &&
                    shipment.status == 'WAITING_STOREKEEPER' &&
                    shipment.warehouseStorekeeperUserId ==
                        widget.currentUser.id,
              )
              .toList();
          if (newAssignments.isEmpty) return;
          final shipment = newAssignments.first;
          _showShipmentNotification(
            title: 'Новая отгрузка',
            message:
                'Отгрузка №${shipment.shipmentNumber} ожидает вашей сверки.',
            color: const Color(0xFFD97706),
          );
        }
      } else if (_canReceiveShipmentStatusUpdates) {
        final statusChanges = shipments.where((shipment) {
          final oldStatus = previous[shipment.id]?.status;
          return oldStatus == 'WAITING_STOREKEEPER' &&
              (shipment.status == 'SHIPPED' ||
                  shipment.status == 'CORRECTION_REQUESTED');
        }).toList();
        if (statusChanges.isNotEmpty) {
          final shipment = statusChanges.first;
          final correctionRequested = shipment.status == 'CORRECTION_REQUESTED';
          _showShipmentNotification(
            title: correctionRequested
                ? 'Запрошена корректировка'
                : 'Отгрузка подтверждена',
            message:
                'Кладовщик обновил статус отгрузки №${shipment.shipmentNumber}.',
            color: correctionRequested
                ? const Color(0xFFDC2626)
                : const Color(0xFF16A34A),
          );
        }
      }
    } catch (error) {
      debugPrint('Не удалось проверить статусы отгрузок: $error');
    } finally {
      _isCheckingShipments = false;
    }
  }

  void _showShipmentNotification({
    required String title,
    required String message,
    required Color color,
  }) {
    _shipmentNotificationTimer?.cancel();
    unawaited(_notificationAudio.play());
    setState(() {
      _shipmentNotification = _ShipmentNotification(
        title: title,
        message: message,
        color: color,
      );
    });
    _shipmentNotificationTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _shipmentNotification = null);
    });
  }

  void _dismissShipmentNotification() {
    _shipmentNotificationTimer?.cancel();
    _shipmentNotificationTimer = null;
    if (mounted) setState(() => _shipmentNotification = null);
  }

  void _openShipmentsFromNotification() {
    _dismissShipmentNotification();
    final index = _destinations.indexWhere(
      (destination) => destination.label == 'Отгрузки',
    );
    if (index >= 0) _selectPage(index);
  }

  List<_AppDestination> get _destinations => [
    const _AppDestination(
      label: 'Обзор',
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard,
    ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('project:read'))
      const _AppDestination(
        label: 'Проекты',
        icon: Icons.folder_outlined,
        selectedIcon: Icons.folder,
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('supplier:read'))
      const _AppDestination(
        label: 'Поставщики',
        icon: Icons.business_outlined,
        selectedIcon: Icons.business,
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('buyer:read'))
      const _AppDestination(
        label: 'Покупатели',
        icon: Icons.person_search_outlined,
        selectedIcon: Icons.person_search,
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('stock:read'))
      const _AppDestination(
        label: 'Складской учет',
        icon: Icons.warehouse_outlined,
        selectedIcon: Icons.warehouse,
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('stock:read'))
      const _AppDestination(
        label: 'Отгрузки',
        icon: Icons.local_shipping_outlined,
        selectedIcon: Icons.local_shipping,
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('stock:read'))
      const _AppDestination(
        label: 'Склад — розница',
        icon: Icons.inventory_outlined,
        selectedIcon: Icons.inventory,
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('stock:mbp:manage'))
      const _AppDestination(
        label: 'МБП',
        icon: Icons.inventory_2_outlined,
        selectedIcon: Icons.inventory_2,
      ),
    if (!_isExternalAccount && widget.currentUser.canManageUsers)
      const _AppDestination(
        label: 'Пользователи',
        icon: Icons.people_outline,
        selectedIcon: Icons.people,
      ),
  ];

  List<Widget> get _pages => [
    OverviewPage(
      isExternal: _isExternalAccount,
      externalRole: widget.currentUser.roles
          .where((role) => role.code == 'SUPPLIER' || role.code == 'BUYER')
          .firstOrNull
          ?.name,
      onOpenSuppliers: _destinationAction('Поставщики'),
      onOpenBuyers: _destinationAction('Покупатели'),
      onOpenStock: _destinationAction('Складской учет'),
      onOpenShipments: _destinationAction('Отгрузки'),
      onOpenMbp: _destinationAction('МБП'),
    ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('project:read'))
      PlaceholderPage(
        title: 'Проекты',
        description: 'Подключение списка проектов',
        icon: Icons.folder_outlined,
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('supplier:read'))
      SuppliersPage(
        authService: widget.authService,
        canWrite: widget.currentUser.permissions.contains('supplier:write'),
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('buyer:read'))
      BuyersPage(
        authService: widget.authService,
        canWrite: widget.currentUser.permissions.contains('buyer:write'),
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('stock:read'))
      StockPage(
        key: const ValueKey('stock-inventory'),
        authService: widget.authService,
        canWrite: widget.currentUser.permissions.contains('stock:write'),
        canManageItems:
            widget.currentUser.permissions.contains('stock:write') ||
            widget.currentUser.permissions.contains('stock:item:manage'),
        canPriceShipments: widget.currentUser.permissions.contains(
          'stock:shipment:price',
        ),
        canManageShipments: widget.currentUser.permissions.contains(
          'stock:shipment:manage',
        ),
        canOperate:
            widget.currentUser.permissions.contains('stock:operate') ||
            widget.currentUser.permissions.contains('stock:write'),
        canManageWarehouses: widget.currentUser.permissions.contains(
          'warehouse:manage',
        ),
        currentUserId: widget.currentUser.id,
        canReadBuyers: widget.currentUser.permissions.contains('buyer:read'),
        canWriteBuyers: widget.currentUser.permissions.contains('buyer:write'),
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('stock:read'))
      StockPage(
        key: const ValueKey('stock-shipments'),
        authService: widget.authService,
        canWrite: widget.currentUser.permissions.contains('stock:write'),
        canManageItems:
            widget.currentUser.permissions.contains('stock:write') ||
            widget.currentUser.permissions.contains('stock:item:manage'),
        canPriceShipments: widget.currentUser.permissions.contains(
          'stock:shipment:price',
        ),
        canManageShipments: widget.currentUser.permissions.contains(
          'stock:shipment:manage',
        ),
        canOperate:
            widget.currentUser.permissions.contains('stock:operate') ||
            widget.currentUser.permissions.contains('stock:write'),
        canManageWarehouses: widget.currentUser.permissions.contains(
          'warehouse:manage',
        ),
        currentUserId: widget.currentUser.id,
        canReadBuyers: widget.currentUser.permissions.contains('buyer:read'),
        canWriteBuyers: widget.currentUser.permissions.contains('buyer:write'),
        showShipmentsOnly: true,
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('stock:read'))
      RetailStockPage(
        authService: widget.authService,
        canOperate:
            widget.currentUser.permissions.contains('stock:operate') ||
            widget.currentUser.permissions.contains('stock:write'),
        canManagePayroll: widget.currentUser.permissions.contains(
          'stock:retail:payroll',
        ),
        canManagePrices: widget.currentUser.permissions.contains(
          'stock:shipment:price',
        ),
      ),
    if (!_isExternalAccount &&
        widget.currentUser.permissions.contains('stock:mbp:manage'))
      MbpPage(authService: widget.authService),
    if (!_isExternalAccount && widget.currentUser.canManageUsers)
      UsersPage(authService: widget.authService),
  ];

  VoidCallback? _destinationAction(String label) {
    final index = _destinations.indexWhere(
      (destination) => destination.label == label,
    );
    if (index < 0) return null;
    return () => _selectPage(index);
  }

  void _selectPage(int index) {
    setState(() {
      _selectedIndex = index;
      _pageRevision++;
    });
  }

  Future<void> _logout() async {
    try {
      await widget.onLogout();
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWideLayout = constraints.maxWidth >= 760;
        final content = KeyedSubtree(
          key: ValueKey(_pageRevision),
          child: _pages[_selectedIndex],
        );

        return Stack(
          children: [
            Scaffold(
              appBar: AppBar(
                title: Text(_destinations[_selectedIndex].label),
                actions: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Center(child: Text(widget.currentUser.fullName)),
                  ),
                  IconButton(
                    onPressed: _logout,
                    tooltip: 'Выйти',
                    icon: const Icon(Icons.logout),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              body: isWideLayout
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _selectedIndex,
                          onDestinationSelected: _selectPage,
                          labelType: NavigationRailLabelType.all,
                          destinations: [
                            for (final destination in _destinations)
                              NavigationRailDestination(
                                icon: Icon(destination.icon),
                                selectedIcon: Icon(destination.selectedIcon),
                                label: Text(destination.label),
                              ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: content),
                      ],
                    )
                  : content,
              bottomNavigationBar: isWideLayout
                  ? null
                  : NavigationBar(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _selectPage,
                      destinations: [
                        for (final destination in _destinations)
                          NavigationDestination(
                            icon: Icon(destination.icon),
                            selectedIcon: Icon(destination.selectedIcon),
                            label: destination.label,
                          ),
                      ],
                    ),
            ),
            if (_shipmentNotification case final notification?)
              Positioned(
                right: 16,
                bottom: isWideLayout ? 16 : 88,
                child: SafeArea(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth > 460
                          ? 420
                          : constraints.maxWidth - 32,
                    ),
                    child: Material(
                      key: const ValueKey('shipment-status-notification'),
                      color: Colors.white,
                      elevation: 14,
                      shadowColor: notification.color.withAlpha(70),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: notification.color.withAlpha(80),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.mark_chat_unread_rounded,
                                  color: notification.color,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      notification.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Закрыть уведомление',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: _dismissShipmentNotification,
                                  icon: const Icon(Icons.close, size: 18),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 34),
                              child: Text(notification.message),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _openShipmentsFromNotification,
                                child: const Text('Открыть отгрузки'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ShipmentNotification {
  const _ShipmentNotification({
    required this.title,
    required this.message,
    required this.color,
  });

  final String title;
  final String message;
  final Color color;
}

class _AppDestination {
  const _AppDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
