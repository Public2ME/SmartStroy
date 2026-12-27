import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/features/auth/auth_models.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/dashboard/overview_page.dart';
import 'package:smartstroy_frontend/features/shared/placeholder_page.dart';
import 'package:smartstroy_frontend/features/users/users_page.dart';
import 'package:smartstroy_frontend/features/suppliers/suppliers_page.dart';
import 'package:smartstroy_frontend/features/buyers/buyers_page.dart';
import 'package:smartstroy_frontend/features/stock/stock_page.dart';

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

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  int _pageRevision = 0;

  bool get _isExternalAccount => widget.currentUser.roles.any(
    (role) => role.code == 'SUPPLIER' || role.code == 'BUYER',
  );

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

        return Scaffold(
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
        );
      },
    );
  }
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
