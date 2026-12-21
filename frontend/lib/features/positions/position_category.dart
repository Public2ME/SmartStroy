import 'package:material_ui/material_ui.dart';

const positionCategoryIcons = <String, IconData>{
  'category': Icons.category_outlined,
  'materials': Icons.view_in_ar_outlined,
  'shield': Icons.shield_outlined,
  'construction': Icons.construction_outlined,
  'train': Icons.train_outlined,
  'beam': Icons.vertical_align_center,
  'components': Icons.settings_input_component_outlined,
  'factory': Icons.precision_manufacturing_outlined,
  'water': Icons.water_outlined,
  'recycling': Icons.recycling_outlined,
  'foundation': Icons.foundation_outlined,
  'support': Icons.support_outlined,
  'horizontalRule': Icons.horizontal_rule,
};

const positionCategoryIconLabels = <String, String>{
  'category': 'Категория',
  'materials': 'Металлопрокат',
  'shield': 'Защита',
  'construction': 'Строительство',
  'train': 'Рельсы',
  'beam': 'Балка',
  'components': 'Комплектующие',
  'factory': 'Производство',
  'water': 'Трубы',
  'recycling': 'Вторсырьё',
  'foundation': 'Фундамент',
  'support': 'Опоры',
  'horizontalRule': 'Труба',
};

class PositionCategory {
  const PositionCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.iconKey,
    this.parentId,
  });

  factory PositionCategory.fromJson(Map<String, dynamic> json) =>
      PositionCategory(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        iconKey: json['iconKey']?.toString() ?? 'category',
        parentId: json['parentId']?.toString(),
      );

  final String id;
  final String name;
  final String description;
  final String iconKey;
  final String? parentId;

  IconData get icon =>
      positionCategoryIcons[iconKey] ?? Icons.category_outlined;
}
