import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:http/testing.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/auth/login_page.dart';
import 'package:smartstroy_frontend/features/auth/registration_page.dart';
import 'package:smartstroy_frontend/features/public/landing_page.dart';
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
}
