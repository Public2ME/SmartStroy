import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/features/auth/auth_models.dart';
import 'package:smartstroy_frontend/features/auth/auth_service.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({required this.authService, super.key});

  final AuthService authService;

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  List<ManagedUser> _users = const [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _updatingUserId;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      _users = await widget.authService.getUsers();
    } on AuthException catch (error) {
      _errorMessage = error.message;
    } catch (_) {
      _errorMessage = 'Не удалось загрузить пользователей.';
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openCreateDialog() async {
    final user = await showDialog<ManagedUser>(
      context: context,
      builder: (context) => _UserFormDialog(authService: widget.authService),
    );
    if (user != null && mounted) {
      setState(() => _users = [user, ..._users]);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Пользователь создан.')));
    }
  }

  Future<void> _openEditDialog(ManagedUser currentUser) async {
    final user = await showDialog<ManagedUser>(
      context: context,
      builder: (context) =>
          _UserFormDialog(authService: widget.authService, user: currentUser),
    );
    if (user != null && mounted) {
      setState(() {
        _users = [
          for (final item in _users)
            if (item.id == user.id) user else item,
        ];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Данные пользователя обновлены.')),
      );
    }
  }

  Future<void> _setActive(ManagedUser user, bool isActive) async {
    setState(() => _updatingUserId = user.id);
    try {
      final updated = await widget.authService.setUserActive(user.id, isActive);
      if (!mounted) return;
      setState(() {
        _users = [
          for (final item in _users)
            if (item.id == updated.id) updated else item,
        ];
      });
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('Не удалось изменить статус пользователя.');
    } finally {
      if (mounted) setState(() => _updatingUserId = null);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadUsers,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Управление пользователями',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              FilledButton.icon(
                onPressed: _openCreateDialog,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Добавить'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Создавайте учётные записи и управляйте доступом.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.error_outline),
                title: Text(_errorMessage!),
                trailing: IconButton(
                  onPressed: _loadUsers,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Повторить',
                ),
              ),
            )
          else if (_users.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Пользователей пока нет.'),
              ),
            )
          else
            ..._users.map(
              (user) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      user.fullName.isEmpty
                          ? '?'
                          : user.fullName.characters.first.toUpperCase(),
                    ),
                  ),
                  title: Text(user.fullName),
                  subtitle: Text(
                    '${user.email}${user.phone.isEmpty ? '' : ' · ${user.phone}'}\n'
                    '${user.accountType == 'LEGAL_ENTITY' ? '${user.companyName} · ${user.taxId} · ${user.registrationCountry == 'RB' ? 'РБ' : 'РФ'}' : 'Физическое лицо'}\n'
                    '${user.roles.isEmpty ? 'Роль не назначена' : user.roles.map((role) => role.name).join(', ')} · '
                    '${user.isActive
                        ? 'Активен'
                        : user.roles.isEmpty
                        ? 'Ожидает проверки'
                        : 'Отключен'}',
                  ),
                  isThreeLine: true,
                  trailing: _updatingUserId == user.id
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => _openEditDialog(user),
                              tooltip: 'Редактировать ${user.fullName}',
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            Semantics(
                              label: 'Активен: ${user.fullName}',
                              child: Switch.adaptive(
                                value: user.isActive,
                                onChanged: user.roles.isEmpty
                                    ? null
                                    : (value) => _setActive(user, value),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UserFormDialog extends StatefulWidget {
  const _UserFormDialog({required this.authService, this.user});

  final AuthService authService;
  final ManagedUser? user;

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _initialRoleCode = 'SITE_MANAGER';
  String? _selectedRoleCode;
  String? _errorMessage;
  bool _isSaving = false;

  static const _roles = <(String, String)>[
    ('SITE_MANAGER', 'Прораб'),
    ('PROCUREMENT', 'Снабженец'),
    ('APPROVER', 'Согласующий'),
    ('ACCOUNTANT', 'Бухгалтер'),
    ('STOREKEEPER', 'Кладовщик'),
    ('DRIVER', 'Водитель'),
    ('WORKER', 'Рабочий'),
    ('SUPPLIER', 'Поставщик'),
    ('BUYER', 'Покупатель'),
  ];

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    if (user != null) {
      _nameController.text = user.fullName;
      _emailController.text = user.email;
      _initialRoleCode = user.roles.isEmpty
          ? null
          : user.roles.any((role) => role.code == 'ADMIN')
          ? 'ADMIN'
          : user.roles.firstOrNull?.code ?? 'SITE_MANAGER';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final currentUser = widget.user;
      final user = currentUser == null
          ? await widget.authService.createUser(
              email: _emailController.text,
              fullName: _nameController.text,
              password: _passwordController.text,
              roleCode: _selectedRoleCode ?? _initialRoleCode ?? 'SITE_MANAGER',
            )
          : await widget.authService.updateUser(
              userId: currentUser.id,
              email: _emailController.text,
              fullName: _nameController.text,
              roleCode: _selectedRoleCode,
            );
      if (mounted) Navigator.of(context).pop(user);
    } on AuthException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Не удалось сохранить пользователя.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.user == null
            ? 'Новый пользователь'
            : 'Редактировать пользователя',
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Имя'),
                  validator: (value) {
                    if ((value?.trim().length ?? 0) < 2) {
                      return 'Укажите имя (минимум 2 символа)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (!email.contains('@') || !email.contains('.')) {
                      return 'Введите корректный email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                if (widget.user == null) ...[
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Пароль (минимум 12 символов)',
                    ),
                    validator: (value) {
                      if ((value?.length ?? 0) < 12) {
                        return 'Пароль должен содержать минимум 12 символов';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _selectedRoleCode ?? _initialRoleCode,
                  decoration: const InputDecoration(
                    labelText: 'Роль',
                    hintText: 'Выберите роль',
                  ),
                  items: [
                    if (_initialRoleCode == 'ADMIN')
                      const DropdownMenuItem(
                        value: 'ADMIN',
                        child: Text('Администратор'),
                      ),
                    for (final role in _roles)
                      DropdownMenuItem(value: role.$1, child: Text(role.$2)),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _selectedRoleCode = value == _initialRoleCode
                            ? null
                            : value;
                      });
                    }
                  },
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.user == null ? 'Создать' : 'Сохранить'),
        ),
      ],
    );
  }
}
