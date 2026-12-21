import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';
import 'package:smartstroy_frontend/features/auth/auth_models.dart';

class RegistrationPage extends StatefulWidget {
  const RegistrationPage({
    required this.onRegister,
    required this.onBack,
    required this.onLogin,
    super.key,
  });

  final Future<void> Function(RegistrationDetails details) onRegister;
  final VoidCallback onBack;
  final VoidCallback onLogin;

  @override
  State<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _companyController = TextEditingController();
  final _taxIdController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  String _accountType = 'INDIVIDUAL';
  String _registrationCountry = 'RB';
  String? _errorMessage;
  bool _isSubmitting = false;
  bool _isSubmitted = false;
  bool _obscurePassword = true;

  bool get _isLegalEntity => _accountType == 'LEGAL_ENTITY';

  @override
  void dispose() {
    _nameController.dispose();
    _companyController.dispose();
    _taxIdController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await widget.onRegister(
        RegistrationDetails(
          accountType: _accountType,
          fullName: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          companyName: _isLegalEntity ? _companyController.text.trim() : null,
          taxId: _isLegalEntity ? _taxIdController.text.trim() : null,
          registrationCountry: _isLegalEntity ? _registrationCountry : null,
        ),
      );
      if (mounted) setState(() => _isSubmitted = true);
    } on AuthException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Не удалось отправить заявку: $error');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'На главную',
        onPressed: widget.onBack,
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Регистрация'),
      actions: [
        TextButton(
          onPressed: widget.onLogin,
          child: const Text('Войти', style: TextStyle(color: Colors.white)),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: _isSubmitted ? _successCard() : _registrationCard(context),
        ),
      ),
    ),
  );

  Widget _successCard() => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.mark_email_read_outlined,
            color: Color(0xFF047857),
            size: 52,
          ),
          const SizedBox(height: 16),
          Text(
            'Заявка отправлена',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          const Text(
            'Администратор проверит данные, назначит доступ и сообщит, '
            'когда вы сможете войти.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.slate600, height: 1.5),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: widget.onBack,
            child: const Text('На главную'),
          ),
        ],
      ),
    ),
  );

  Widget _registrationCard(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Создать аккаунт SmartStroy',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Выберите тип заявителя и заполните контактные данные. '
              'Доступ откроется после проверки администратором.',
              style: TextStyle(color: AppColors.slate600, height: 1.45),
            ),
            const SizedBox(height: 22),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'INDIVIDUAL',
                  label: Text('Физлицо'),
                  icon: Icon(Icons.person_outline),
                ),
                ButtonSegment(
                  value: 'LEGAL_ENTITY',
                  label: Text('Юрлицо'),
                  icon: Icon(Icons.business_outlined),
                ),
              ],
              selected: {_accountType},
              onSelectionChanged: (selection) =>
                  setState(() => _accountType = selection.first),
            ),
            const SizedBox(height: 18),
            if (_isLegalEntity) ...[
              _field(
                _companyController,
                'Наименование организации',
                key: const ValueKey('registration-company'),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 12),
              _field(
                _taxIdController,
                'УНП / ИНН',
                key: const ValueKey('registration-tax-id'),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _registrationCountry,
                decoration: const InputDecoration(
                  labelText: 'Страна регистрации',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'RB',
                    child: Text('Республика Беларусь'),
                  ),
                  DropdownMenuItem(
                    value: 'RU',
                    child: Text('Российская Федерация'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _registrationCountry = value);
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
            _field(
              _nameController,
              _isLegalEntity ? 'Контактное лицо' : 'ФИО',
              key: const ValueKey('registration-name'),
              validator: _requiredValidator,
              autofillHints: const [AutofillHints.name],
            ),
            const SizedBox(height: 12),
            _field(
              _phoneController,
              'Телефон',
              key: const ValueKey('registration-phone'),
              keyboardType: TextInputType.phone,
              validator: (value) {
                if ((value?.trim().length ?? 0) < 7) {
                  return 'Укажите номер телефона';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _field(
              _emailController,
              'Email',
              key: const ValueKey('registration-email'),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: (value) {
                final email = value?.trim() ?? '';
                if (!email.contains('@') || !email.contains('.')) {
                  return 'Введите корректный email';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('registration-password'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'Пароль (минимум 12 символов)',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Показать пароль'
                      : 'Скрыть пароль',
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (value) {
                if ((value?.length ?? 0) < 12) {
                  return 'Пароль должен содержать минимум 12 символов';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('registration-confirm-password'),
              controller: _confirmPasswordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Повторите пароль',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value != _passwordController.text) {
                  return 'Пароли не совпадают';
                }
                return null;
              },
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Отправить заявку'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: widget.onLogin,
              child: const Text('Уже есть аккаунт? Войти'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    Key? key,
    TextInputType? keyboardType,
    Iterable<String>? autofillHints,
    String? Function(String?)? validator,
  }) => TextFormField(
    key: key,
    controller: controller,
    keyboardType: keyboardType,
    autofillHints: autofillHints,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    validator: validator,
  );

  String? _requiredValidator(String? value) =>
      (value?.trim().length ?? 0) < 2 ? 'Заполните это поле' : null;
}
