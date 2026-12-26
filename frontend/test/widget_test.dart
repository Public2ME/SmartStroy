import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:http/testing.dart';
import 'package:smartstroy_frontend/app/app_shell.dart';
import 'package:smartstroy_frontend/features/auth/auth_models.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/auth/login_page.dart';
import 'package:smartstroy_frontend/features/auth/registration_page.dart';
import 'package:smartstroy_frontend/features/buyers/buyers_page.dart';
import 'package:smartstroy_frontend/features/public/landing_page.dart';
import 'package:smartstroy_frontend/features/stock/stock_page.dart';
import 'package:smartstroy_frontend/features/suppliers/suppliers_page.dart';

void main() {
  testWidgets('requires email and password before submitting', (tester) async {
    var submitted = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginPage(
          onLogin: (_, _) async {
            submitted = true;
          },
        ),
      ),
    );

    await tester.tap(find.text('Войти'));
    await tester.pumpAndSettle();

    expect(find.text('Введите корректный email'), findsOneWidget);
    expect(find.text('Введите пароль'), findsOneWidget);
    expect(submitted, isFalse);
  });

  testWidgets('shows suppliers as cards on narrow screens', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient(
        (_) async => http.Response(
          '[{"id":"supplier-1","name":"Supplier Co","registrationCountry":"RB",'
          '"bankName":"Belarus Bank","bankAccount":"BY00ACCOUNT","bankBic":"BANKBY2X"}]',
          200,
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuppliersPage(authService: authService, canWrite: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DataTable), findsNothing);
    expect(find.text('Supplier Co'), findsOneWidget);
    expect(find.text('Страна регистрации'), findsOneWidget);
    expect(find.text('Belarus Bank'), findsOneWidget);
    expect(find.text('BY00ACCOUNT'), findsOneWidget);
    expect(find.text('BANKBY2X'), findsOneWidget);

    await tester.tap(find.text('Добавить поставщика'));
    await tester.pumpAndSettle();
    expect(find.text('Наименование банка'), findsOneWidget);
    expect(find.text('IBAN / расчетный счет'), findsOneWidget);
    expect(find.text('БИК / SWIFT'), findsNWidgets(2));
  });

  testWidgets('shows buyer bank details and bank fields in the edit form', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient(
        (_) async => http.Response(
          '[{"id":"buyer-1","name":"Buyer Co","registrationCountry":"RB",'
          '"bankName":"Example Bank","bankAccount":"BY00BUYER","bankBic":"BUYERBIC"}]',
          200,
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BuyersPage(authService: authService, canWrite: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Example Bank'), findsOneWidget);
    expect(find.text('BY00BUYER'), findsOneWidget);
    expect(find.text('BUYERBIC'), findsOneWidget);

    await tester.tap(find.text('Добавить покупателя'));
    await tester.pumpAndSettle();
    expect(find.text('Наименование банка'), findsOneWidget);
    expect(find.text('IBAN / расчетный счет'), findsOneWidget);
    expect(find.text('БИК / SWIFT'), findsNWidgets(2));
  });

  testWidgets('loads inventory and shipments when switching between pages', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/stock/categories') {
          return http.Response(
            '[{"id":"category-1","name":"Трубы","_count":{"items":1}}]',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/stock/shipments') {
          return http.Response(
            '[{"id":"shipment-1","shipmentNumber":42,'
            '"shipmentDate":"2026-12-23",'
            '"counterpartyName":"ООО Строй","counterpartyType":"LEGAL_ENTITY",'
            '"counterpartyUnp":"123456789","counterpartyPhone":"+375 29 1234567",'
            '"counterpartyContactPerson":"Иван Петров",'
            '"warehouseNumber":"WH-01","storekeeperName":"Иванов Иван",'
            '"vehicleNumber":"1234 AB-7","driverName":"Петров Петр",'
            '"currency":"BYN","paymentMethod":"ERIP","totalAmount":"125.00","lines":['
            '{"itemId":"item-1","itemName":"Труба","unit":"шт.","quantity":"2.000","lineTotal":"50.00"},'
            '{"itemId":"item-2","itemName":"Арматура","unit":"шт.","quantity":"3.000","lineTotal":"25.00"},'
            '{"itemId":"item-3","itemName":"Лист","unit":"шт.","quantity":"1.000","lineTotal":"25.00"},'
            '{"itemId":"item-4","itemName":"Уголок","unit":"шт.","quantity":"1.000","lineTotal":"25.00"}'
            '],"documents":[{"type":"WAYBILL","number":"ТН-41",'
            '"documentDate":"2026-12-22T00:00:00.000Z"}]}]',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('[]', 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(
          authService: authService,
          currentUser: const AuthUser(
            id: 'user-1',
            email: 'user@example.com',
            fullName: 'Test User',
            roles: [],
            permissions: {'stock:read'},
          ),
          onLogout: () async {},
        ),
      ),
    );

    await tester.tap(find.text('Складской учет').last);
    await tester.pumpAndSettle();
    expect(find.text('Трубы'), findsOneWidget);

    await tester.tap(find.text('Отгрузки').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('ООО Строй'), findsOneWidget);
    expect(find.text('Позиции отгрузки'), findsNothing);
    await tester.tap(find.byTooltip('Показать детали отгрузки'));
    await tester.pumpAndSettle();
    expect(find.text('Отгрузка'), findsOneWidget);
    expect(find.text('№ 000042'), findsNWidgets(2));
    expect(find.text('Иван Петров'), findsOneWidget);
    expect(find.text('Склад № WH-01'), findsOneWidget);
    expect(find.text('Иванов Иван'), findsOneWidget);
    expect(find.text('Петров Петр'), findsOneWidget);
    expect(find.text('ТТН № ТН-41 · 2026-12-22'), findsOneWidget);
    expect(find.text('Получатель'), findsOneWidget);
    expect(find.text('Перевозчик'), findsOneWidget);
    expect(find.text('Позиции отгрузки'), findsOneWidget);
    expect(find.text('Еще 1 позиций'), findsOneWidget);
    expect(find.text('7 шт.'), findsWidgets);
    expect(find.text('125.00 BYN'), findsWidgets);
    expect(find.text('Способ оплаты:'), findsOneWidget);
    expect(find.text('ЕРИП'), findsWidgets);
    expect(find.text('Отгрузок пока нет'), findsNothing);
  });

  testWidgets('offers all payment methods in the shipment form', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const warehouseId = '00000000-0000-4000-8000-000000000001';
    final authService = AuthService(
      client: MockClient((request) async {
        final response = switch (request.url.path) {
          '/stock/warehouses' =>
            '[{"id":"$warehouseId","number":"1","address":"Minsk",'
                '"storekeeperName":"Manager","phone":"123"}]',
          '/stock/shipment-items' =>
            '[{"id":"00000000-0000-4000-8000-000000000002","name":"Pipe",'
                '"unit":"m","categoryName":"Pipes","balances":['
                '{"warehouseId":"$warehouseId","quantity":"10"}]}]',
          '/buyers' =>
            '[{"id":"00000000-0000-4000-8000-000000000003","name":"Buyer",'
                '"taxId":"123","registrationCountry":"RB"}]',
          _ => '[]',
        };
        return http.Response(
          response,
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPage(
            authService: authService,
            canWrite: true,
            canReadBuyers: true,
            showShipmentsOnly: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать отгрузку'));
    await tester.pumpAndSettle();

    expect(find.text('Способ оплаты'), findsOneWidget);
    final paymentDropdown = find.ancestor(
      of: find.text('Способ оплаты'),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    await tester.tap(paymentDropdown);
    await tester.pumpAndSettle();

    expect(find.text('Безнал'), findsWidgets);
    expect(find.text('Наличные'), findsOneWidget);
    expect(find.text('ЕРИП'), findsOneWidget);
  });

  testWidgets('filters shipments and sorts by number or date', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient(
        (_) async => http.Response(
          '[{"id":"shipment-1","shipmentNumber":8,"shipmentDate":"2026-12-10",'
          '"counterpartyName":"Alpha Ltd","counterpartyUnp":"111","warehouseNumber":"WH-A",'
          '"storekeeperName":"Alice","documents":[{"type":"WAYBILL","number":"TTN-A"}]},'
          '{"id":"shipment-2","shipmentNumber":3,"shipmentDate":"2026-12-20",'
          '"counterpartyName":"Beta Ltd","counterpartyUnp":"222","warehouseNumber":"WH-B",'
          '"storekeeperName":"Bob","documents":[{"type":"WAYBILL","number":"TTN-B"}]}]',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPage(
            authService: authService,
            canWrite: false,
            showShipmentsOnly: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Alpha Ltd')).dy,
      lessThan(tester.getTopLeft(find.text('Beta Ltd')).dy),
    );
    final sortDropdown = find.ancestor(
      of: find.text('Сортировать по'),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    await tester.tap(sortDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Дате отгрузки'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Beta Ltd')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha Ltd')).dy),
    );
    await tester.tap(find.byTooltip('По убыванию'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Alpha Ltd')).dy,
      lessThan(tester.getTopLeft(find.text('Beta Ltd')).dy),
    );
    await tester.tap(find.byTooltip('По возрастанию'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('shipment-name-filter')),
      'Beta',
    );
    await tester.pumpAndSettle();
    expect(find.text('Beta Ltd'), findsOneWidget);
    expect(find.text('Alpha Ltd'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('shipment-name-filter')),
      '',
    );
    await tester.enterText(
      find.byKey(const ValueKey('shipment-unp-filter')),
      '111',
    );
    await tester.pumpAndSettle();
    expect(find.text('Alpha Ltd'), findsOneWidget);
    expect(find.text('Beta Ltd'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('shipment-unp-filter')),
      '',
    );
    await tester.enterText(
      find.byKey(const ValueKey('shipment-document-filter')),
      'TTN-B',
    );
    await tester.pumpAndSettle();
    expect(find.text('Beta Ltd'), findsOneWidget);
    expect(find.text('Alpha Ltd'), findsNothing);

    await tester.tap(find.byTooltip('Сбросить фильтры и сортировку'));
    await tester.pumpAndSettle();
    final warehouseDropdown = find.ancestor(
      of: find.text('Склад'),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    await tester.tap(warehouseDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('WH-B').last);
    await tester.pumpAndSettle();
    expect(find.text('Beta Ltd'), findsOneWidget);
    expect(find.text('Alpha Ltd'), findsNothing);

    await tester.tap(find.byTooltip('Сбросить фильтры и сортировку'));
    await tester.pumpAndSettle();
    final storekeeperDropdown = find.ancestor(
      of: find.text('Кладовщик'),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    await tester.tap(storekeeperDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bob').last);
    await tester.pumpAndSettle();
    expect(find.text('Beta Ltd'), findsOneWidget);
    expect(find.text('Alpha Ltd'), findsNothing);

    await tester.tap(find.byTooltip('Сбросить фильтры и сортировку'));
    await tester.pumpAndSettle();
    final groupingDropdown = find.ancestor(
      of: find.text('Группировать'),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    await tester.tap(groupingDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('По складу'));
    await tester.pumpAndSettle();
    expect(find.text('Склад № WH-A'), findsOneWidget);
    expect(find.text('Склад № WH-B'), findsOneWidget);
  });

  testWidgets('shows organization details for legal entity registration', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RegistrationPage(
          onRegister: (_) async {},
          onBack: () {},
          onLogin: () {},
        ),
      ),
    );

    expect(find.text('ФИО'), findsOneWidget);
    expect(find.text('Наименование организации'), findsNothing);

    await tester.tap(find.text('Юрлицо'));
    await tester.pumpAndSettle();

    expect(find.text('Контактное лицо'), findsOneWidget);
    expect(find.text('Наименование организации'), findsOneWidget);
    expect(find.text('УНП / ИНН'), findsOneWidget);
    expect(find.text('Страна регистрации'), findsOneWidget);
  });

  testWidgets('landing page offers login and registration actions', (
    tester,
  ) async {
    var loginTapped = false;
    var registerTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LandingPage(
          onLogin: () => loginTapped = true,
          onRegister: () => registerTapped = true,
        ),
      ),
    );

    await tester.tap(find.text('Войти').first);
    await tester.tap(find.text('Регистрация'));

    expect(loginTapped, isTrue);
    expect(registerTapped, isTrue);
  });
}
