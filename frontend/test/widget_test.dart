import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:http/testing.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/auth/login_page.dart';
import 'package:smartstroy_frontend/features/auth/registration_page.dart';
import 'package:smartstroy_frontend/features/public/landing_page.dart';
import 'package:smartstroy_frontend/features/positions/positions_page.dart';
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
          '[{"id":"supplier-1","name":"Supplier Co","registrationCountry":"RB"}]',
          200,
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuppliersPage(authService: authService, canWrite: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DataTable), findsNothing);
    expect(find.text('Supplier Co'), findsOneWidget);
    expect(find.text('Страна регистрации'), findsOneWidget);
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

  testWidgets('positions page loads categories and exposes CRUD controls', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final authService = AuthService(
      client: MockClient((request) async {
        if (request.url.path == '/position-categories') {
          return http.Response(
            '[{"id":"category-1","name":"Арматура","description":"Арматурный прокат","iconKey":"construction"}]',
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path.endsWith('/items')) {
          return http.Response(
            '{"items":[{"id":"item-1","categoryId":"category-1","category":{"name":"Арматура"},"name":"Арматура Ø12","unit":"т","sourceKind":"PRICE_LIST","attributes":{"diameterMm":12},"prices":[{"unit":"т","currency":"BYN","amount":"2500.00","amountWithoutVat":"2083.33"}]}],"total":1}',
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('', 404);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PositionsPage(authService: authService, canWrite: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Категорий: 1'), findsOneWidget);
    expect(find.text('Арматура'), findsOneWidget);
    expect(find.text('Добавить категорию'), findsOneWidget);
    expect(find.byTooltip('Редактировать'), findsOneWidget);
    expect(find.byTooltip('Удалить'), findsOneWidget);

    await tester.tap(find.text('Арматура'));
    await tester.pumpAndSettle();

    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('Арматура Ø12'), findsOneWidget);
    expect(find.text('2500.00 BYN / т (без НДС: 2083.33)'), findsOneWidget);
    expect(find.byTooltip('Редактировать позицию'), findsOneWidget);
    expect(find.byTooltip('Удалить позицию'), findsOneWidget);
  });

  testWidgets('creates a position from the assortment form', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final requests = <http.Request>[];
    var items = <Map<String, Object?>>[];
    final authService = AuthService(
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/position-categories') {
          return http.Response(
            '[{"id":"category-1","name":"Арматура","description":"Каталог","iconKey":"construction","parentId":null}]',
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path.endsWith('/items') && request.method == 'GET') {
          return http.Response(
            jsonEncode({'items': items, 'total': items.length}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path.endsWith('/items') && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          items = [
            {
              'id': 'new-item',
              'categoryId': 'category-1',
              'category': {'name': 'Арматура'},
              'name': body['name'],
              'unit': body['unit'],
              'sourceKind': 'MANUAL',
              'attributes': body['attributes'],
              'prices': body['prices'],
            },
          ];
          return http.Response(
            jsonEncode(items.single),
            201,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('', 404);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PositionsPage(authService: authService, canWrite: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Арматура'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить позицию'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Арматура Ø16');
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('т').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить поле'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '16');
    await tester.tap(find.text('Добавить цену'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(2), '3200.00');
    expect(find.text('Единица цены'), findsNothing);
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect(find.text('Арматура Ø16'), findsOneWidget);
    final createRequest = requests.firstWhere(
      (request) => request.method == 'POST',
    );
    final createBody = jsonDecode(createRequest.body) as Map<String, dynamic>;
    expect(createBody['name'], 'Арматура Ø16');
    expect(createBody['attributes'], {'diameterMm': 16});
    expect(createBody['prices'], [
      {'unit': 'т', 'currency': 'BYN', 'amount': '3200.00'},
    ]);
  });
}
