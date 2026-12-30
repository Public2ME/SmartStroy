import 'dart:convert';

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
import 'package:smartstroy_frontend/features/dashboard/overview_page.dart';
import 'package:smartstroy_frontend/features/public/landing_page.dart';
import 'package:smartstroy_frontend/features/stock/stock_page.dart';
import 'package:smartstroy_frontend/features/stock/mbp_page.dart';
import 'package:smartstroy_frontend/features/stock/retail_stock_page.dart';
import 'package:smartstroy_frontend/features/suppliers/suppliers_page.dart';

Map<String, Object?> _shipmentFixture({
  required bool priced,
  String paymentMethod = 'CASHLESS',
}) => {
  'id': 'shipment-1',
  'shipmentNumber': 15,
  'shipmentDate': '2026-12-23T00:00:00.000Z',
  'buyerId': 'buyer-1',
  'warehouseId': 'warehouse-1',
  'counterpartyType': 'LEGAL_ENTITY',
  'counterpartyName': 'ООО Строй',
  'warehouseNumber': 'WH-01',
  'storekeeperName': 'Иванов Иван',
  'warehouse': {'storekeeperUserId': 'storekeeper-1'},
  'currency': 'BYN',
  'paymentMethod': paymentMethod,
  'status': priced ? 'SHIPPED' : 'WAITING_STOREKEEPER',
  'totalAmount': priced ? '987.65' : null,
  'lines': [
    {
      'id': 'line-1',
      'itemId': 'item-1',
      'itemName': 'Арматура',
      'unit': 'т',
      'quantity': '1.000',
      'unitPrice': priced ? '987.6500' : null,
      'lineTotal': priced ? '987.65' : null,
      'checkedQuantity': null,
      'isChecked': false,
    },
  ],
  'documents': [],
};

void main() {
  testWidgets(
    'shows inventory summary, category-specific columns, and journal',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1600, 1000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final authService = AuthService(
        client: MockClient((request) async {
          final response = switch (request.url.path) {
            '/stock/categories' => [
              {
                'id': 'category-rebar',
                'name': 'Арматура',
                '_count': {'items': 2},
              },
            ],
            '/stock/categories/category-rebar/items' => [
              {
                'id': 'item-rebar-1',
                'name': 'Арматура A500C',
                'unit': 'шт.',
                'quantity': '56.000',
                'attributes': {'Марка': 'A500C', 'Диаметр': '12'},
                'attributeUnits': {'Диаметр': 'мм'},
                'balances': [
                  {
                    'quantity': '56.000',
                    'warehouse': {'number': 'WH-01'},
                  },
                ],
                '_count': {},
                'receipts': [],
              },
              {
                'id': 'item-rebar-2',
                'name': 'Арматура A240',
                'unit': 'шт.',
                'quantity': '24.000',
                'attributes': {
                  'Марка': 'A240',
                  'Стандарт': 'СТБ 1704-2012',
                  'Диаметр': '10',
                },
                'attributeUnits': {'Диаметр': 'мм'},
                'balances': [],
                '_count': {},
                'receipts': [],
              },
            ],
            '/stock/overview' => {
              'positions': 12,
              'unitTotals': [
                {'unit': 'шт.', 'quantity': '224'},
              ],
              'movementCountThisMonth': 28,
              'problemItemCount': 2,
              'movements': [
                {
                  'id': 'movement-1',
                  'type': 'RECEIPT',
                  'occurredAt': '2026-12-29T10:24:00.000Z',
                  'itemName': 'Арматура A500C',
                  'categoryName': 'Арматура',
                  'quantity': '56',
                  'unit': 'шт.',
                  'warehouseNumber': 'WH-01',
                  'documentNumber': 'ПН № 1523',
                },
                {
                  'id': 'movement-2',
                  'type': 'ISSUE',
                  'occurredAt': '2026-12-28T14:17:00.000Z',
                  'itemName': 'Арматура A240',
                  'categoryName': 'Арматура',
                  'quantity': '8',
                  'unit': 'шт.',
                  'warehouseNumber': 'WH-01',
                  'documentNumber': 'ТТН № 2233',
                },
              ],
            },
            _ => [],
          };
          return http.Response(
            jsonEncode(response),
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
              canWrite: false,
              canOperate: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Категории материалов'), findsOneWidget);
      expect(find.text('Позиции на складе'), findsOneWidget);
      expect(find.text('Общий остаток'), findsOneWidget);
      expect(find.text('Движений за месяц'), findsOneWidget);
      expect(find.text('Нет остатка'), findsOneWidget);
      expect(find.text('224 шт.'), findsOneWidget);
      expect(find.text('Марка'), findsOneWidget);
      expect(find.text('Стандарт'), findsOneWidget);
      expect(find.text('Диаметр'), findsOneWidget);
      expect(find.text('Последние складские операции'), findsOneWidget);
      expect(find.text('ПН № 1523'), findsOneWidget);
      expect(find.text('ТТН № 2233'), findsOneWidget);
      expect(find.text('Отгрузка / Списание'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('inventory-search')),
        'A500C',
      );
      await tester.pumpAndSettle();
      expect(find.text('Стандарт'), findsOneWidget);
      expect(find.text('Арматура A500C'), findsOneWidget);
    },
  );

  testWidgets('shows category picker and stock cards on mobile', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient((request) async {
        final response = switch (request.url.path) {
          '/stock/categories' => [
            {
              'id': 'category-rebar',
              'name': 'Арматура',
              '_count': {'items': 1},
            },
          ],
          '/stock/categories/category-rebar/items' => [
            {
              'id': 'item-rebar-1',
              'name': 'Арматура A500C',
              'unit': 'шт.',
              'quantity': '56.000',
              'attributes': {'Диаметр': '12'},
              'attributeUnits': {'Диаметр': 'мм'},
              'balances': [],
              '_count': {},
              'receipts': [],
            },
          ],
          '/stock/overview' => {
            'positions': 1,
            'unitTotals': [
              {'unit': 'шт.', 'quantity': '56'},
            ],
            'movementCountThisMonth': 0,
            'problemItemCount': 0,
            'movements': [],
          },
          _ => [],
        };
        return http.Response(
          jsonEncode(response),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPage(authService: authService, canWrite: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Арматура A500C'), findsOneWidget);
    expect(find.byType(DataTable), findsNothing);
    await tester.tap(find.byTooltip('Показать категории'));
    await tester.pumpAndSettle();
    expect(find.text('Поиск категорий'), findsOneWidget);
    expect(find.text('Арматура'), findsOneWidget);
  });

  testWidgets('loads MBP items and employees from decoded API lists', (
    tester,
  ) async {
    final authService = AuthService(
      client: MockClient((request) async {
        final response = switch (request.url.path) {
          '/stock/mbp' => [
            {
              'id': 'mbp-1',
              'name': 'Круг отрезной',
              'unit': 'шт.',
              'quantity': '15.000',
            },
          ],
          '/stock/mbp/employees' => [
            {'id': 'employee-1', 'fullName': 'Иванов Иван'},
          ],
          '/stock/mbp/movements' => [
            {
              'id': 'issue-1',
              'type': 'ISSUE',
              'quantity': '2.000',
              'note': 'Резка труб',
              'occurredAt': '2026-12-29T08:00:00.000Z',
              'employee': {'id': 'employee-1', 'fullName': 'Иванов Иван'},
              'item': {'id': 'mbp-1', 'name': 'Круг отрезной', 'unit': 'шт.'},
            },
            {
              'id': 'receipt-1',
              'type': 'RECEIPT',
              'quantity': '15.000',
              'note': 'Накладная 12',
              'occurredAt': '2026-12-28T08:00:00.000Z',
              'employee': null,
              'item': {'id': 'mbp-1', 'name': 'Круг отрезной', 'unit': 'шт.'},
            },
          ],
          _ => throw StateError('Unexpected API path: ${request.url.path}'),
        };
        return http.Response(
          jsonEncode(response),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MbpPage(authService: authService)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Принять на учет'), findsOneWidget);
    expect(find.text('Наличие'), findsWidgets);
    expect(find.text('Списание'), findsWidgets);
    expect(find.text('Движения'), findsOneWidget);
    expect(find.text('Количество для списания'), findsOneWidget);
    expect(find.text('Круг отрезной'), findsWidgets);
    final employeeDropdown = find.byKey(
      const ValueKey('mbp-employee-mbp-1-null'),
    );
    await tester.ensureVisible(employeeDropdown);
    await tester.tap(employeeDropdown);
    await tester.pumpAndSettle();
    expect(find.text('Иванов Иван'), findsOneWidget);
    await tester.tap(find.text('Иванов Иван'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Движения'));
    await tester.tap(find.text('Движения'));
    await tester.pumpAndSettle();
    expect(find.text('Поступление'), findsOneWidget);
    expect(find.text('Резка труб'), findsOneWidget);
    await tester.ensureVisible(find.text('Фильтры'));
    await tester.tap(find.text('Фильтры'));
    await tester.pumpAndSettle();
    expect(find.text('Фильтр по позиции МБП'), findsOneWidget);
    expect(find.text('Фильтр по получателю'), findsOneWidget);
  });

  testWidgets('dashboard opens the MBP section from its card', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(home: OverviewPage(onOpenMbp: () => opened = true)),
    );

    await tester.tap(find.text('МБП'));

    expect(opened, isTrue);
  });

  testWidgets('receives MBP with a selected unit of measure', (tester) async {
    Map<String, dynamic>? receipt;
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/stock/mbp/receipts') {
          receipt = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response('{}', 201);
        }
        return http.Response(
          jsonEncode(switch (request.url.path) {
            '/stock/mbp' => [],
            '/stock/mbp/employees' => [],
            '/stock/mbp/movements' => [],
            _ => throw StateError('Unexpected API path: ${request.url.path}'),
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MbpPage(authService: authService)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Принять на учет'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('mbp-receipt-name')),
      'Перчатки рабочие',
    );
    await tester.tap(find.byKey(const ValueKey('mbp-receipt-unit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('упак. — упаковка'));
    await tester.enterText(
      find.byKey(const ValueKey('mbp-receipt-quantity')),
      '4',
    );
    await tester.enterText(
      find.byKey(const ValueKey('mbp-receipt-document')),
      'Накладная 18',
    );
    await tester.tap(find.byKey(const ValueKey('mbp-receipt-submit')));
    await tester.pumpAndSettle();

    expect(receipt, {
      'name': 'Перчатки рабочие',
      'unit': 'упак.',
      'quantity': 4,
      'documentNumber': 'Накладная 18',
    });
  });

  testWidgets('edits and archives an MBP position', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var itemName = 'Перчатки';
    var archived = false;
    Map<String, dynamic>? update;
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.method == 'PATCH' &&
            request.url.path == '/stock/mbp/mbp-zero') {
          update = jsonDecode(request.body) as Map<String, dynamic>;
          itemName = update!['name'] as String;
          return http.Response('{}', 200);
        }
        if (request.method == 'DELETE' &&
            request.url.path == '/stock/mbp/mbp-zero') {
          archived = true;
          return http.Response('{"deleted":true}', 200);
        }
        return http.Response(
          jsonEncode(switch (request.url.path) {
            '/stock/mbp' =>
              archived
                  ? []
                  : [
                      {
                        'id': 'mbp-zero',
                        'name': itemName,
                        'unit': 'шт.',
                        'quantity': '0.000',
                      },
                    ],
            '/stock/mbp/employees' => [],
            '/stock/mbp/movements' => [],
            _ => throw StateError('Unexpected API path: ${request.url.path}'),
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MbpPage(authService: authService)),
      ),
    );
    await tester.pumpAndSettle();
    final editButton = find.byKey(const ValueKey('mbp-edit-mbp-zero'));
    await tester.ensureVisible(editButton);
    await tester.tap(editButton);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('mbp-edit-name')),
      'Перчатки защитные',
    );
    await tester.tap(find.byKey(const ValueKey('mbp-edit-save')));
    await tester.pumpAndSettle();
    expect(update, {'name': 'Перчатки защитные', 'unit': 'шт.'});
    expect(find.text('Изменить позицию МБП'), findsNothing);

    final deleteButton = find.byKey(const ValueKey('mbp-delete-mbp-zero'));
    await tester.ensureVisible(deleteButton);
    expect(tester.widget<IconButton>(deleteButton).onPressed, isNotNull);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await tester.pumpAndSettle();
    expect(archived, isTrue);
    expect(
      find.text('По заданным условиям позиции МБП не найдены.'),
      findsOneWidget,
    );
  });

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

  testWidgets('hides shipment prices from storekeepers', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode([_shipmentFixture(priced: true)]),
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
            canOperate: true,
            currentUserId: 'storekeeper-1',
            showShipmentsOnly: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final expandShipment = find.byTooltip('Показать детали отгрузки');
    if (expandShipment.evaluate().isNotEmpty) {
      await tester.tap(expandShipment);
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('987.65'), findsNothing);
    expect(find.text('Не оценено'), findsNothing);
  });

  testWidgets('shows prices to storekeepers for cash shipments', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode([_shipmentFixture(priced: true, paymentMethod: 'CASH')]),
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
            canOperate: true,
            currentUserId: 'storekeeper-1',
            showShipmentsOnly: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Показать детали отгрузки'));
    await tester.pumpAndSettle();

    expect(find.text('987.65 BYN'), findsWidgets);
  });

  testWidgets('lets an accountant enter prices for an unpriced shipment', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var isPriced = false;
    var pricingRequestBody = '';
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/stock/shipments/shipment-1/pricing') {
          pricingRequestBody = request.body;
          isPriced = true;
          return http.Response('{}', 200);
        }
        return http.Response(
          jsonEncode([_shipmentFixture(priced: isPriced)]),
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
            canPriceShipments: true,
            showShipmentsOnly: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Указать цены'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Цена за единицу, BYN'),
      '12.5',
    );
    await tester.tap(find.text('Сохранить цены'));
    await tester.pumpAndSettle();

    expect(pricingRequestBody, contains('"id":"line-1"'));
    expect(pricingRequestBody, contains('"unitPrice":12.5'));
    expect(find.text('987.65 BYN'), findsOneWidget);
  });

  testWidgets('shipment managers can open the shipment creation form', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient((request) async {
        final response = switch (request.url.path) {
          '/stock/warehouse-options' =>
            '[{"id":"warehouse-1","number":"WH-01","address":"Минск"}]',
          '/stock/shipment-items' =>
            '[{"id":"item-1","name":"Труба","unit":"м",'
                '"categoryName":"Трубы","balances":['
                '{"warehouseId":"warehouse-1","quantity":"10"}]}]',
          '/buyers' =>
            '[{"id":"buyer-1","name":"ООО Покупатель",'
                '"taxId":"123456789","registrationCountry":"RB"}]',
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
            canWrite: false,
            canManageShipments: true,
            canReadBuyers: true,
            showShipmentsOnly: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать отгрузку'));
    await tester.pumpAndSettle();

    expect(find.text('Новая отгрузка'), findsOneWidget);
    expect(find.text('Покупатель из справочника'), findsOneWidget);
    expect(find.text('Цена за единицу, BYN'), findsOneWidget);
    expect(find.text('Документы отгрузки'), findsOneWidget);
    expect(find.text('Вид документа'), findsOneWidget);
    expect(find.text('Номер документа'), findsOneWidget);
    expect(find.text('Дата документа'), findsOneWidget);
    expect(find.text('Добавить документ'), findsOneWidget);
    final formScrollable = find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(
      tester.state<ScrollableState>(formScrollable).position.maxScrollExtent,
      0,
    );
  });

  testWidgets('fills warehouse phone when selecting a storekeeper', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient((request) async {
        final response = switch (request.url.path) {
          '/stock/storekeepers' =>
            '[{"id":"user-1","fullName":"Анна Кладовщик",'
                '"phone":"+375 29 123-45-67"}]',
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
            canManageWarehouses: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Склады'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Добавить склад'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Анна Кладовщик').last);
    await tester.pumpAndSettle();

    final phoneField = tester.widget<TextFormField>(
      find.byKey(const ValueKey('warehouse-phone')),
    );
    expect(phoneField.controller?.text, '+375 29 123-45-67');
  });

  testWidgets(
    'keeps receipt open and preserves values after server validation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1920, 1080);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var receiptRequests = 0;
      final authService = AuthService(
        client: MockClient((request) async {
          if (request.url.path == '/stock/receipts') {
            receiptRequests++;
            return receiptRequests == 1
                ? http.Response(
                    '{"message":"Проверьте спецификацию"}',
                    400,
                    headers: {
                      'content-type': 'application/json; charset=utf-8',
                    },
                  )
                : http.Response('{}', 201);
          }
          final response = switch (request.url.path) {
            '/stock/categories' =>
              '[{"id":"category-1","name":"Арматура","_count":{"items":0}}]',
            '/stock/warehouse-options' =>
              '[{"id":"warehouse-1","number":"WH-01",'
                  '"storekeeperUserId":"storekeeper-1"}]',
            '/stock/suppliers' => '[{"id":"supplier-1","name":"Поставщик"}]',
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
              canWrite: false,
              canManageItems: true,
              canOperate: true,
              currentUserId: 'storekeeper-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Арматура'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Оформить приемку'));
      await tester.pumpAndSettle();

      final receiptScroll = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      expect(receiptScroll, findsOneWidget);
      expect(
        tester.state<ScrollableState>(receiptScroll).position.maxScrollExtent,
        0,
      );
      await tester.tap(find.byTooltip('Копировать позицию'));
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(receiptScroll).position.maxScrollExtent,
        greaterThan(0),
      );
      await tester.tap(find.byTooltip('Удалить позицию').last);
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(receiptScroll).position.maxScrollExtent,
        0,
      );

      expect(find.text('Добавить позицию').first, findsOneWidget);
      expect(find.byTooltip('Добавить категорию'), findsNothing);
      final nameField = find.ancestor(
        of: find.text('Наименование товара *'),
        matching: find.byType(TextFormField),
      );
      final quantityField = find.ancestor(
        of: find.text('Количество *'),
        matching: find.byType(TextFormField),
      );
      final markField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Например: A500C, A240',
      );
      final standardField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Например: ГОСТ 5781-82',
      );
      final diameterField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Например: 57',
      );
      expect(markField, findsOneWidget);
      expect(standardField, findsOneWidget);
      expect(diameterField, findsOneWidget);
      await tester.enterText(nameField, 'Арматура A500C');
      await tester.enterText(quantityField, '10');
      await tester.enterText(markField, 'A500C');
      await tester.enterText(standardField, 'ГОСТ 5781-82');
      await tester.enterText(diameterField, '12');

      await tester.tap(find.text('Принять'));
      await tester.pumpAndSettle();

      expect(receiptRequests, 1);
      expect(
        find.text('Не удалось сохранить приемку: Проверьте спецификацию'),
        findsOneWidget,
      );
      expect(find.text('Приемка по накладной'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(nameField).controller?.text,
        'Арматура A500C',
      );
      expect(
        tester.widget<TextFormField>(quantityField).controller?.text,
        '10',
      );
      expect(tester.widget<TextField>(markField).controller?.text, 'A500C');

      await tester.tap(find.text('Принять'));
      await tester.pumpAndSettle();

      expect(receiptRequests, 2);
      expect(find.text('Приемка по накладной'), findsNothing);
    },
  );

  testWidgets('shows suppliers as cards on narrow screens', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient(
        (request) async => http.Response(
          request.url.path == '/suppliers/archive'
              ? '[]'
              : '[{"id":"supplier-1","name":"Supplier Co","registrationCountry":"RB",'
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
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsNothing);
    expect(find.text('Supplier Co'), findsOneWidget);
    expect(find.text('Страна регистрации'), findsNWidgets(2));
    expect(find.text('Belarus Bank'), findsOneWidget);
    expect(find.text('BY00ACCOUNT'), findsOneWidget);
    expect(find.text('BANKBY2X'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Добавить поставщика'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить поставщика'));
    await tester.pumpAndSettle();
    expect(find.text('Наименование банка'), findsOneWidget);
    expect(find.text('IBAN / расчетный счет'), findsOneWidget);
    expect(find.text('БИК / SWIFT'), findsNWidgets(2));
  });

  testWidgets('filters, opens details, and restores archived suppliers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var restored = false;
    final suppliers = [
      {
        'id': 'supplier-active',
        'name': 'Активный поставщик',
        'registrationCountry': 'RB',
        'isActive': true,
        'taxId': '123',
      },
      {
        'id': 'supplier-inactive',
        'name': 'Неактивный поставщик',
        'registrationCountry': 'RU',
        'isActive': false,
        'taxId': '456',
      },
    ];
    final archived = [
      {
        'id': 'supplier-archived',
        'name': 'Архивный поставщик',
        'registrationCountry': 'RB',
        'isActive': true,
        'taxId': '789',
      },
    ];
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/suppliers/archive') {
          return http.Response(
            jsonEncode(restored ? <Object?>[] : archived),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/suppliers/supplier-archived/restore') {
          restored = true;
          return http.Response('{"restored":true}', 200);
        }
        return http.Response(
          jsonEncode(suppliers),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuppliersPage(authService: authService, canWrite: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Всего поставщиков'), findsOneWidget);
    expect(find.text('Резиденты РБ'), findsOneWidget);
    expect(find.text('Иностранные'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('supplier-status-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Неактивные').last);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Неактивный поставщик'), findsOneWidget);
    expect(find.text('Активный поставщик'), findsNothing);
    await tester.tap(find.text('Неактивный поставщик'));
    await tester.pumpAndSettle();
    expect(find.text('Карточка поставщика'), findsOneWidget);
    expect(find.text('456'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Архив (1)'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Архивный поставщик'), findsOneWidget);
    await tester.tap(find.byTooltip('Восстановить'));
    await tester.pumpAndSettle();
    expect(restored, isTrue);
    expect(find.text('В архиве пока нет поставщиков.'), findsOneWidget);
  });

  testWidgets('shows buyer bank details and bank fields in the edit form', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient(
        (request) async => http.Response(
          request.url.path == '/buyers/archive'
              ? '[]'
              : '[{"id":"buyer-1","name":"Buyer Co","registrationCountry":"RB",'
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

    await tester.tap(find.text('Buyer Co'));
    await tester.pumpAndSettle();
    expect(find.text('Карточка покупателя'), findsOneWidget);
    expect(find.text('Example Bank'), findsOneWidget);
    expect(find.text('BY00BUYER'), findsOneWidget);
    expect(find.text('BUYERBIC'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Добавить покупателя'));
    await tester.pumpAndSettle();
    expect(find.text('Наименование банка'), findsOneWidget);
    expect(find.text('IBAN / расчетный счет'), findsOneWidget);
    expect(find.text('БИК / SWIFT'), findsOneWidget);
  });

  testWidgets('creates, edits, and deletes buyers from the directory', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1900, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Map<String, dynamic>? buyer;
    Map<String, dynamic>? createdBuyer;
    Map<String, dynamic>? updatedBuyer;
    var deleted = false;
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/buyers' && request.method == 'GET') {
          return http.Response(
            jsonEncode(buyer == null || deleted ? [] : [buyer]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/buyers/archive' && request.method == 'GET') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/buyers' && request.method == 'POST') {
          createdBuyer = jsonDecode(request.body) as Map<String, dynamic>;
          buyer = {'id': 'buyer-1', ...createdBuyer!};
          return http.Response(
            jsonEncode(buyer),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/buyers/buyer-1' &&
            request.method == 'PATCH') {
          updatedBuyer = jsonDecode(request.body) as Map<String, dynamic>;
          buyer = {...buyer!, ...updatedBuyer!};
          return http.Response(
            jsonEncode(buyer),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/buyers/buyer-1' &&
            request.method == 'DELETE') {
          deleted = true;
          return http.Response(
            '{"deleted":true}',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BuyersPage(authService: authService, canWrite: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить покупателя'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'ООО Первый покупатель',
    );
    await tester.enterText(
      find.byType(TextFormField).at(4),
      'office@example.by',
    );
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect(createdBuyer?['name'], 'ООО Первый покупатель');
    expect(createdBuyer?['email'], 'office@example.by');
    expect(createdBuyer?['registrationCountry'], 'RB');
    expect(find.text('ООО Первый покупатель'), findsOneWidget);

    await tester.tap(find.byTooltip('Копировать'));
    await tester.pumpAndSettle();
    expect(find.text('Копирование покупателя'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).at(1))
          .controller
          ?.text,
      isEmpty,
    );
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'ООО Копия покупателя',
    );
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(createdBuyer?['name'], 'ООО Копия покупателя');
    expect(createdBuyer?['taxId'], isEmpty);

    await tester.tap(find.byTooltip('Редактировать'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'ООО Обновленный покупатель',
    );
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(updatedBuyer?['name'], 'ООО Обновленный покупатель');
    expect(find.text('ООО Обновленный покупатель'), findsOneWidget);

    await tester.tap(find.byTooltip('Удалить').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
    expect(find.text('Список пока пуст.'), findsOneWidget);
  });

  testWidgets('filters buyer statuses, opens details, and restores archive', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final activeBuyer = <String, dynamic>{
      'id': 'buyer-active',
      'name': 'Активный покупатель',
      'taxId': '111',
      'registrationCountry': 'RB',
      'address': 'Минск',
      'contactPerson': 'Анна',
      'email': 'active@example.by',
      'phone': '+375 29 1111111',
      'bankName': 'Белбанк',
      'bankAccount': 'BY00ACTIVE',
      'bankBic': 'ACTIVE',
      'isActive': true,
    };
    final inactiveBuyer = <String, dynamic>{
      'id': 'buyer-inactive',
      'name': 'Неактивный покупатель',
      'taxId': '222',
      'registrationCountry': 'RU',
      'address': 'Москва',
      'contactPerson': 'Иван',
      'email': 'inactive@example.ru',
      'phone': '+7 900 2222222',
      'bankName': 'Российский банк',
      'bankAccount': 'RU00INACTIVE',
      'bankBic': 'INACTIVE',
      'isActive': false,
    };
    final archivedBuyer = <String, dynamic>{
      ...activeBuyer,
      'id': 'buyer-archived',
      'name': 'Архивный покупатель',
    };
    var restored = false;
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/buyers') {
          return http.Response(
            jsonEncode([
              activeBuyer,
              inactiveBuyer,
              if (restored) archivedBuyer,
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/buyers/archive') {
          return http.Response(
            jsonEncode(restored ? [] : [archivedBuyer]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/buyers/buyer-archived/restore') {
          restored = true;
          return http.Response('{"restored":true}', 200);
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BuyersPage(authService: authService, canWrite: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Всего покупателей'), findsOneWidget);
    expect(find.text('Резиденты РБ'), findsOneWidget);
    expect(find.text('Иностранные'), findsOneWidget);
    expect(find.text('Контакты'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('buyer-status-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Неактивные').last);
    await tester.pumpAndSettle();
    expect(find.text('Неактивный покупатель'), findsOneWidget);
    expect(find.text('Активный покупатель'), findsNothing);

    await tester.tap(find.text('Неактивный покупатель'));
    await tester.pumpAndSettle();
    expect(find.text('Карточка покупателя'), findsOneWidget);
    expect(find.text('RU00INACTIVE'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Архив (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Архивный покупатель'), findsOneWidget);
    await tester.tap(find.byTooltip('Восстановить'));
    await tester.pumpAndSettle();
    expect(restored, isTrue);
    expect(find.text('В архиве пока нет покупателей.'), findsOneWidget);
  });

  testWidgets('paginates buyer rows and changes page size', (tester) async {
    tester.view.physicalSize = const Size(1800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final buyers = List.generate(
      26,
      (index) => {
        'id': 'buyer-$index',
        'name': 'Покупатель $index',
        'registrationCountry': index.isEven ? 'RB' : 'RU',
        'isActive': true,
      },
    );
    final authService = AuthService(
      client: MockClient((request) async {
        final response = request.url.path == '/buyers' ? buyers : <Object?>[];
        return http.Response(
          jsonEncode(response),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BuyersPage(authService: authService, canWrite: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1–25 из 26'), findsOneWidget);
    final pageSize = find.byKey(const ValueKey('buyer-page-size'));
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    await tester.tap(pageSize);
    await tester.pumpAndSettle();
    await tester.tap(find.text('10').last);
    await tester.pumpAndSettle();
    expect(find.text('1–10 из 26'), findsOneWidget);
    await tester.tap(find.byTooltip('Следующая страница'));
    await tester.pumpAndSettle();
    expect(find.text('11–20 из 26'), findsOneWidget);
  });

  testWidgets('loads inventory and shipments when switching between pages', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var categoryRequests = 0;
    var shipmentRequests = 0;
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/stock/categories') {
          categoryRequests++;
          return http.Response(
            '[{"id":"category-1","name":"Трубы","_count":{"items":1}}]',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/stock/shipments') {
          shipmentRequests++;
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

    Finder railIcon(IconData icon) => find.descendant(
      of: find.byType(NavigationRail),
      matching: find.byIcon(icon),
    );
    await tester.tap(railIcon(Icons.warehouse_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Трубы'), findsOneWidget);
    expect(categoryRequests, 1);

    await tester.tap(railIcon(Icons.warehouse));
    await tester.pumpAndSettle();
    expect(categoryRequests, 2);

    await tester.tap(railIcon(Icons.local_shipping_outlined));
    await tester.pumpAndSettle();
    expect(shipmentRequests, 2);
    expect(find.textContaining('ООО Строй'), findsOneWidget);
    expect(find.text('Позиции отгрузки'), findsNothing);
    await tester.tap(railIcon(Icons.local_shipping));
    await tester.pumpAndSettle();
    expect(shipmentRequests, 3);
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
  });

  testWidgets('notifies shipment managers when a status changes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var status = 'WAITING_STOREKEEPER';
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/stock/shipments') {
          return http.Response(
            jsonEncode([_shipmentFixture(priced: status == 'SHIPPED')]),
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
            id: 'manager-1',
            email: 'manager@example.com',
            fullName: 'Manager',
            roles: [],
            permissions: {'stock:read', 'stock:shipment:manage'},
          ),
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    status = 'SHIPPED';
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final notification = find.byKey(
      const ValueKey('shipment-status-notification'),
    );
    expect(notification, findsOneWidget);
    expect(
      find.descendant(
        of: notification,
        matching: find.text('Отгрузка подтверждена'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: notification,
        matching: find.textContaining('отгрузки №15'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows pending correction requests when a manager opens app', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final shipment = _shipmentFixture(priced: false)
      ..['status'] = 'CORRECTION_REQUESTED';
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/stock/shipments') {
          return http.Response(
            jsonEncode([shipment]),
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
            id: 'manager-1',
            email: 'manager@example.com',
            fullName: 'Manager',
            roles: [],
            permissions: {'stock:read', 'stock:shipment:manage'},
          ),
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Запрошена корректировка'), findsOneWidget);
    expect(find.text('Отгрузка №15 ожидает обработки.'), findsOneWidget);
  });

  testWidgets('notifies the assigned storekeeper about a new shipment', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var shipmentCreated = false;
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/stock/shipments') {
          return http.Response(
            jsonEncode(
              shipmentCreated ? [_shipmentFixture(priced: false)] : [],
            ),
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
            id: 'storekeeper-1',
            email: 'storekeeper@example.com',
            fullName: 'Storekeeper',
            roles: [UserRole(code: 'STOREKEEPER', name: 'Кладовщик')],
            permissions: {'stock:read', 'stock:operate'},
          ),
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    shipmentCreated = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('Новая отгрузка'), findsOneWidget);
    expect(find.text('Отгрузка №15 ожидает вашей сверки.'), findsOneWidget);
  });

  testWidgets('notifies storekeeper when an updated shipment returns', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var status = 'CORRECTION_REQUESTED';
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/stock/shipments') {
          final shipment = _shipmentFixture(priced: false)..['status'] = status;
          return http.Response(
            jsonEncode([shipment]),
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
            id: 'storekeeper-1',
            email: 'storekeeper@example.com',
            fullName: 'Storekeeper',
            roles: [UserRole(code: 'STOREKEEPER', name: 'Кладовщик')],
            permissions: {'stock:read', 'stock:operate'},
          ),
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    status = 'WAITING_STOREKEEPER';
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('Отгрузка скорректирована'), findsOneWidget);
    expect(
      find.textContaining('В отгрузке №15 появились изменения'),
      findsOneWidget,
    );
  });

  testWidgets('allows storekeepers to create and manage own shipments', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const warehouseId = '00000000-0000-4000-8000-000000000011';
    const itemId = '00000000-0000-4000-8000-000000000012';
    const buyerId = '00000000-0000-4000-8000-000000000013';
    var shipmentBuyerOptionsRequested = false;
    var buyerDirectoryRequested = false;
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/buyers') buyerDirectoryRequested = true;
        final response = switch (request.url.path) {
          '/stock/warehouse-options' =>
            '[{"id":"$warehouseId","number":"WH-01","address":"Минск",'
                '"storekeeperUserId":"storekeeper-1"}]',
          '/stock/shipment-items' =>
            '[{"id":"$itemId","name":"Труба","unit":"м",'
                '"categoryName":"Трубы","balances":['
                '{"warehouseId":"$warehouseId","quantity":"10"}]}]',
          '/stock/shipment-buyers' => () {
            shipmentBuyerOptionsRequested = true;
            return '[{"id":"$buyerId","name":"ООО Покупатель",'
                '"taxId":"123456789","registrationCountry":"RB",'
                '"address":"Минск","contactPerson":"Иван Иванов",'
                '"email":"buyer@example.by","phone":"+375291234567"}]';
          }(),
          '/stock/shipments' =>
            '[{"id":"shipment-1","shipmentNumber":42,'
                '"shipmentDate":"2026-12-23","buyerId":"$buyerId",'
                '"counterpartyType":"LEGAL_ENTITY",'
                '"counterpartyName":"ООО Покупатель",'
                '"warehouseId":"$warehouseId","warehouseNumber":"WH-01",'
                '"warehouse":{"storekeeperUserId":"storekeeper-1"},'
                '"storekeeperName":"Кладовщик","currency":"BYN",'
                '"paymentMethod":"CASHLESS","status":"WAITING_STOREKEEPER",'
                '"totalAmount":null,'
                '"lines":[],"documents":[]}]',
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
            canWrite: false,
            canOperate: true,
            currentUserId: 'storekeeper-1',
            showShipmentsOnly: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Сверить позиции'), findsOneWidget);
    expect(find.byTooltip('Удалить отгрузку'), findsOneWidget);
    await tester.tap(find.text('Создать отгрузку').first);
    await tester.pumpAndSettle();

    expect(find.text('Новая отгрузка'), findsOneWidget);
    expect(find.text('Покупатель из справочника'), findsOneWidget);
    expect(shipmentBuyerOptionsRequested, isTrue);
    expect(buyerDirectoryRequested, isFalse);
    expect(find.text('Отгрузок пока нет'), findsNothing);
    final paymentDropdown = find.ancestor(
      of: find.text('Способ оплаты'),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    final paymentField = tester.widget<DropdownButtonFormField<String>>(
      paymentDropdown,
    );
    expect(paymentField.initialValue, 'CASH');
    final cashlessMatches = find.text('Безнал').evaluate().length;
    final eripMatches = find.text('ЕРИП').evaluate().length;
    await tester.ensureVisible(paymentDropdown);
    await tester.tap(paymentDropdown);
    await tester.pumpAndSettle();
    expect(find.text('Безнал'), findsNWidgets(cashlessMatches));
    expect(find.text('ЕРИП'), findsNWidgets(eripMatches));
  });

  testWidgets(
    'storekeepers can send a correction request from the check form',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var correctionRequested = false;
      var confirmationBody = '';
      final authService = AuthService(
        client: MockClient((request) async {
          if (request.url.path == '/stock/shipments/shipment-1/confirmation') {
            confirmationBody = request.body;
            correctionRequested = true;
            return http.Response('{}', 200);
          }
          final shipment = _shipmentFixture(priced: false);
          final lines = (shipment['lines'] as List)
              .cast<Map<String, Object?>>();
          lines.single['unit'] = 'м';
          if (correctionRequested) {
            shipment['status'] = 'CORRECTION_REQUESTED';
            lines.single['checkedQuantity'] = '0.500';
            lines.single['isChecked'] = true;
          }
          return http.Response(
            jsonEncode([shipment]),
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
              canWrite: false,
              canOperate: true,
              currentUserId: 'storekeeper-1',
              showShipmentsOnly: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Сверить позиции'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Фактическое количество, м'),
        '0.5',
      );
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Корректировка'));
      await tester.pumpAndSettle();

      expect(confirmationBody, contains('"action":"REQUEST_CORRECTION"'));
      expect(confirmationBody, contains('"actualQuantity":0.5'));
      expect(correctionRequested, isTrue);
      final statusNotification = find.byKey(
        const ValueKey('shipment-status-notification'),
      );
      expect(statusNotification, findsOneWidget);
      expect(
        find.descendant(
          of: statusNotification,
          matching: find.text('Запрошена корректировка'),
        ),
        findsOneWidget,
      );
      expect(tester.getTopRight(statusNotification).dx, greaterThan(1100));
      await tester.tap(find.byTooltip('Закрыть уведомление'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Показать детали отгрузки'));
      await tester.pumpAndSettle();
      expect(find.text('Запрос кладовщика на корректировку'), findsOneWidget);
      expect(
        find.text('Арматура: план 1.000 м, фактически 0.500 м'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StockPage(
              authService: authService,
              canWrite: false,
              canManageShipments: true,
              canPriceShipments: true,
              canReadBuyers: true,
              showShipmentsOnly: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final managerExpand = find.byTooltip('Показать детали отгрузки');
      if (managerExpand.evaluate().isNotEmpty) {
        await tester.tap(managerExpand);
        await tester.pumpAndSettle();
      }

      expect(find.text('Запрос кладовщика на корректировку'), findsOneWidget);
      expect(find.byTooltip('Изменить отгрузку'), findsOneWidget);
    },
  );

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
          '/stock/warehouse-options' =>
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
            canOperate: true,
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
    await tester.ensureVisible(paymentDropdown);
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

  testWidgets(
    'retail forms prefill material, supplier, and buyer from existing directories',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(700, 1200);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final warehouseId = '00000000-0000-4000-8000-000000000101';
      final categoryId = '00000000-0000-4000-8000-000000000102';
      final unitId = '00000000-0000-4000-8000-000000000103';
      Map<String, dynamic>? createdReceipt;
      final authService = AuthService(
        client: MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path == '/stock/retail/receipts') {
            createdReceipt = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response('{}', 201);
          }
          final response = switch (request.url.path) {
            '/stock/retail/warehouses' => [
              {'id': warehouseId, 'number': 'WH-01', 'address': 'Минск'},
            ],
            '/stock/retail/units' => [
              {
                'id': unitId,
                'registryNumber': 7,
                'warehouseId': warehouseId,
                'categoryName': 'Трубы',
                'itemName': 'Труба 57×3',
                'attributes': {'Диаметр': '57', 'Толщина стенки': '3'},
                'diameterMm': '57',
                'wallMm': '3',
                'originalLengthM': '6',
                'remainingLengthM': '6',
                'status': 'WHOLE',
                'note': '',
                'createdAt': '2026-12-30T00:00:00.000Z',
                'warehouse': {'number': 'WH-01'},
                'receipt': null,
              },
            ],
            '/stock/retail/summary' => {
              'unitCount': 1,
              'problemUnitCount': 0,
              'availableLengthM': 6,
              'categories': [],
            },
            '/stock/retail/receipts' => [],
            '/stock/retail/shipments' => [],
            '/stock/retail/consumables' => [],
            '/stock/categories' => [
              {
                'id': categoryId,
                'name': 'Трубы',
                '_count': {'items': 1},
              },
            ],
            _ when request.url.path.endsWith('/items') => [
              {
                'id': '00000000-0000-4000-8000-000000000104',
                'name': 'Труба 57×3',
                'unit': 'м',
                'quantity': '0',
                'attributes': {'Диаметр': '57 мм', 'Толщина стенки': '3 мм'},
                'attributeUnits': {},
                'receipts': [],
                'balances': [],
                '_count': {},
                'canManage': true,
              },
            ],
            '/stock/suppliers' => [
              {'id': 'supplier-1', 'name': 'ООО Тест Поставщик'},
            ],
            '/stock/shipment-buyers' => [
              {
                'id': '00000000-0000-4000-8000-000000000105',
                'name': 'ООО Тест Покупатель',
                'taxId': '123456789',
                'registrationCountry': 'RB',
                'address': 'Минск',
                'contactPerson': '',
                'email': '',
                'phone': '',
              },
            ],
            _ => <Object?>[],
          };
          return http.Response(
            jsonEncode(response),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RetailStockPage(
              authService: authService,
              canOperate: true,
              canManagePayroll: false,
              canManagePrices: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Приёмка').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Оформить поступление'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('retail-receipt-item')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Труба 57×3').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('retail-receipt-item-name')),
            )
            .controller
            ?.text,
        'Труба 57×3',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('retail-receipt-diameter')),
            )
            .controller
            ?.text,
        '57',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('retail-receipt-wall')),
            )
            .controller
            ?.text,
        '3',
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('retail-receipt-supplier')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('retail-receipt-supplier')),
        'ООО Тест',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('ООО Тест Поставщик').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('retail-receipt-supplier')),
            )
            .controller
            ?.text,
        'ООО Тест Поставщик',
      );

      await tester.tap(find.text('Принять'));
      await tester.pumpAndSettle();
      expect(createdReceipt?['supplierName'], 'ООО Тест Поставщик');
      final receivedUnits = createdReceipt?['units'] as List;
      final receivedUnit = receivedUnits.single as Map<String, dynamic>;
      expect(receivedUnit['categoryName'], 'Трубы');
      expect(receivedUnit['itemName'], 'Труба 57×3');
      expect(receivedUnit['diameterMm'], 57);
      expect(receivedUnit['wallMm'], 3);
      expect(
        (receivedUnit['attributes'] as Map<String, dynamic>)['Диаметр'],
        '57',
      );
      await tester.tap(find.text('Остатки').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Отгрузить / Рез').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('retail-shipment-buyer')),
        'ООО Тест',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('ООО Тест Покупатель').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('retail-shipment-buyer')),
            )
            .controller
            ?.text,
        'ООО Тест Покупатель',
      );
    },
  );
}
