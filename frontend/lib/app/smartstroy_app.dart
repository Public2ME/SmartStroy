import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:smartstroy_frontend/app/app_shell.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';
import 'package:smartstroy_frontend/features/auth/auth_models.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/auth/login_page.dart';
import 'package:smartstroy_frontend/features/auth/registration_page.dart';
import 'package:smartstroy_frontend/features/public/landing_page.dart';

enum _PublicView { landing, login, registration }

void runSmartStroyApp() {
  runApp(const SmartStroyApp());
}

class SmartStroyApp extends StatefulWidget {
  const SmartStroyApp({super.key, AuthService? authService})
    : _providedAuthService = authService;

  final AuthService? _providedAuthService;

  @override
  State<SmartStroyApp> createState() => _SmartStroyAppState();
}

class _SmartStroyAppState extends State<SmartStroyApp> {
  late final AuthService _authService =
      widget._providedAuthService ?? AuthService();
  AuthUser? _user;
  Object? _restoreError;
  bool _isRestoring = true;
  _PublicView _publicView = _PublicView.landing;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    setState(() {
      _isRestoring = true;
      _restoreError = null;
    });
    try {
      _user = await _authService.restoreSession();
    } catch (error) {
      _restoreError = error;
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<void> _login(String email, String password) async {
    final user = await _authService.login(email, password);
    if (!mounted) return;
    TextInput.finishAutofillContext(shouldSave: true);
    setState(() => _user = user);
  }

  Future<void> _register(RegistrationDetails details) =>
      _authService.register(details);

  void _showPublicView(_PublicView view) {
    setState(() => _publicView = view);
  }

  Future<void> _logout() async {
    try {
      await _authService.logout();
    } finally {
      if (mounted) setState(() => _user = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartStroy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: _isRestoring
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _restoreError != null
          ? _SessionRestoreError(onRetry: _restoreSession)
          : _user == null
          ? switch (_publicView) {
              _PublicView.landing => LandingPage(
                onLogin: () => _showPublicView(_PublicView.login),
                onRegister: () => _showPublicView(_PublicView.registration),
              ),
              _PublicView.login => LoginPage(
                onLogin: _login,
                onBack: () => _showPublicView(_PublicView.landing),
                onRegister: () => _showPublicView(_PublicView.registration),
              ),
              _PublicView.registration => RegistrationPage(
                onRegister: _register,
                onBack: () => _showPublicView(_PublicView.landing),
                onLogin: () => _showPublicView(_PublicView.login),
              ),
            }
          : AppShell(
              authService: _authService,
              currentUser: _user!,
              onLogout: _logout,
            ),
    );
  }
}

class _SessionRestoreError extends StatelessWidget {
  const _SessionRestoreError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Не удалось восстановить сессию.'),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Повторить')),
            ],
          ),
        ),
      ),
    );
  }
}
