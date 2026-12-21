import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';

class LandingPage extends StatelessWidget {
  const LandingPage({
    required this.onLogin,
    required this.onRegister,
    super.key,
  });

  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 32 : 20,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(context, isWide),
                      const SizedBox(height: 24),
                      _hero(context, isWide),
                      const SizedBox(height: 44),
                      Text(
                        'Инструменты для строительной команды',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Рабочее пространство для учета, снабжения и контроля объектов.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: AppColors.slate600),
                      ),
                      const SizedBox(height: 24),
                      _features(isWide),
                      const SizedBox(height: 24),
                      _closingCard(context, isWide),
                      const SizedBox(height: 24),
                      Text(
                        'SmartStroy · Презентационная версия',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.slate600),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _header(BuildContext context, bool isWide) => Row(
    children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.amber500,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.construction, color: AppColors.slate900),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          'SmartStroy',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: AppColors.slate900,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      TextButton(onPressed: onLogin, child: const Text('Войти')),
      const SizedBox(width: 8),
      FilledButton(
        onPressed: onRegister,
        child: Text(isWide ? 'Создать аккаунт' : 'Регистрация'),
      ),
    ],
  );

  Widget _hero(BuildContext context, bool isWide) {
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFF334155),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'ЦИФРОВОЕ РАБОЧЕЕ ПРОСТРАНСТВО',
            style: TextStyle(
              color: AppColors.amber400,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Стройте уверенно.\nУправляйте прозрачно.',
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
            color: Colors.white,
            height: 1.08,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'SmartStroy объединяет команду и процессы на одной платформе — '
          'от учета материалов до контроля поставок.',
          style: TextStyle(
            color: Color(0xFFCBD5E1),
            fontSize: 16,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.amber500,
                foregroundColor: AppColors.slate900,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
              ),
              onPressed: onRegister,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Начать работу'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFF64748B)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
              ),
              onPressed: onLogin,
              icon: const Icon(Icons.login),
              label: const Text('Войти в систему'),
            ),
          ],
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(isWide ? 48 : 24),
      decoration: BoxDecoration(
        color: AppColors.slate900,
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppColors.slate900, Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(flex: 6, child: copy),
                const SizedBox(width: 40),
                const Expanded(flex: 4, child: _WorkspacePreview()),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                copy,
                const SizedBox(height: 28),
                const _WorkspacePreview(),
              ],
            ),
    );
  }

  Widget _features(bool isWide) {
    const items = [
      (
        Icons.inventory_2_outlined,
        'Учет материалов',
        'Остатки, поступления и движение материалов в одном месте.',
      ),
      (
        Icons.local_shipping_outlined,
        'Снабжение и поставки',
        'Прозрачная работа с поставщиками и снабжением объектов.',
      ),
      (
        Icons.analytics_outlined,
        'Контроль процессов',
        'Понятная информация для команды и управленческих решений.',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = isWide
            ? (constraints.maxWidth - 32) / 3
            : constraints.maxWidth;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final item in items)
              SizedBox(
                width: cardWidth,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(item.$1, size: 28, color: AppColors.slate900),
                        const SizedBox(height: 14),
                        Text(
                          item.$2,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.$3,
                          style: const TextStyle(
                            color: AppColors.slate600,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _closingCard(BuildContext context, bool isWide) => Container(
    padding: EdgeInsets.symmetric(horizontal: isWide ? 32 : 20, vertical: 24),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFBEB),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFFDE68A)),
    ),
    child: isWide
        ? Row(
            children: [
              const Expanded(child: _ClosingCopy()),
              const SizedBox(width: 20),
              FilledButton(
                onPressed: onRegister,
                child: const Text('Зарегистрироваться'),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _ClosingCopy(),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onRegister,
                child: const Text('Зарегистрироваться'),
              ),
            ],
          ),
  );
}

class _WorkspacePreview extends StatelessWidget {
  const _WorkspacePreview();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: const Color(0xFF334155),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF475569)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.dashboard_outlined, color: AppColors.amber400),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Ваш рабочий обзор',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFF34D399),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const _PreviewMetric(
          icon: Icons.warehouse_outlined,
          label: 'Складской учет',
          value: 'Материалы под контролем',
        ),
        const SizedBox(height: 12),
        const _PreviewMetric(
          icon: Icons.receipt_long_outlined,
          label: 'Поставки',
          value: 'Понятный статус операций',
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: const LinearProgressIndicator(
            value: 0.72,
            minHeight: 7,
            backgroundColor: Color(0xFF475569),
            valueColor: AlwaysStoppedAnimation(AppColors.amber500),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Единое пространство для ежедневной работы',
          style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
        ),
      ],
    ),
  );
}

class _PreviewMetric extends StatelessWidget {
  const _PreviewMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF1E293B),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppColors.amber400),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right, color: Color(0xFF94A3B8)),
      ],
    ),
  );
}

class _ClosingCopy extends StatelessWidget {
  const _ClosingCopy();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Готовы подключиться?',
        style: TextStyle(
          color: AppColors.slate900,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      SizedBox(height: 6),
      Text(
        'Создайте заявку — администратор проверит данные и откроет доступ.',
        style: TextStyle(color: AppColors.slate600, height: 1.4),
      ),
    ],
  );
}
