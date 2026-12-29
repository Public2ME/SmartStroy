import 'package:material_ui/material_ui.dart';
import 'package:smartstroy_frontend/app/app_theme.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({
    this.isExternal = false,
    this.externalRole,
    this.onOpenSuppliers,
    this.onOpenBuyers,
    this.onOpenStock,
    this.onOpenShipments,
    this.onOpenMbp,
    super.key,
  });

  final bool isExternal;
  final String? externalRole;
  final VoidCallback? onOpenSuppliers;
  final VoidCallback? onOpenBuyers;
  final VoidCallback? onOpenStock;
  final VoidCallback? onOpenShipments;
  final VoidCallback? onOpenMbp;

  @override
  Widget build(BuildContext context) {
    if (isExternal) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_user_outlined, size: 40),
                    const SizedBox(height: 12),
                    Text(
                      'Аккаунт: ${externalRole ?? 'Контрагент'}',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Для работы с внутренними разделами обратитесь к администратору организации.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Управляйте строительными проектами',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Рабочее пространство SmartStroy готово к настройке.',
                style: textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              Card(
                color: AppColors.slate900,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.construction_outlined,
                        color: AppColors.amber500,
                        size: 32,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Каркас приложения готов',
                              style: textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Рабочее пространство подготовлено для '
                              'подключения проектных процессов.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.slate300,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Разделы',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  _SectionCard(
                    icon: Icons.folder_outlined,
                    title: 'Проекты',
                    description: 'Проекты и участники',
                  ),
                  if (onOpenSuppliers != null)
                    _SectionCard(
                      icon: Icons.business_outlined,
                      title: 'Поставщики',
                      description: 'Справочник поставщиков',
                      onTap: onOpenSuppliers,
                    ),
                  if (onOpenBuyers != null)
                    _SectionCard(
                      icon: Icons.person_search_outlined,
                      title: 'Покупатели',
                      description: 'Справочник покупателей',
                      onTap: onOpenBuyers,
                    ),
                  if (onOpenStock != null)
                    _SectionCard(
                      icon: Icons.warehouse_outlined,
                      title: 'Складской учет',
                      description: 'Категории товаров и остатки',
                      onTap: onOpenStock,
                    ),
                  if (onOpenShipments != null)
                    _SectionCard(
                      icon: Icons.local_shipping_outlined,
                      title: 'Отгрузки',
                      description: 'Оформление и журнал отгрузок',
                      onTap: onOpenShipments,
                    ),
                  if (onOpenMbp != null)
                    _SectionCard(
                      icon: Icons.inventory_2_outlined,
                      title: 'МБП',
                      description: 'Поступление и выдача сотрудникам',
                      onTap: onOpenMbp,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.description,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: 320,
      child: Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.amber500, size: 28),
                const SizedBox(height: 16),
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
