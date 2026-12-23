import { BadRequestException } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { stockItemCatalog } from './stock-item-catalog.js';

const commonFields = ['Марка', 'Стандарт'];
const catalogRequiredFields: Record<string, string[]> = {
  арматура: ['Диаметр'],
  спецтрубы: ['Диаметр и стенка'],
  'труба электросварная': ['Диаметр и стенка'],
  'вус, ппу и пи': ['Диаметр и стенка', 'Тип изоляции'],
  рельсы: ['Профиль'],
  шпунт: ['Профиль'],
};
const categoryFields: Record<string, string[]> = {
  металлопрокат: [
    'Диаметр',
    'Диаметр и стенка',
    'Длина',
    'Размер',
    'Профиль',
    'Сечение',
    'Толщина',
    'Толщина стенки',
    'Типоразмер',
    'Ширина',
  ],
  'вус, ппу и пи': [
    'Диаметр',
    'Диаметр и стенка',
    'Диаметр условный',
    'Толщина стенки',
    'Толщина изоляции',
    'Тип изоляции',
  ],
  арматура: ['Диаметр', 'Длина', 'Класс арматуры', 'Типоразмер'],
  рельсы: ['Длина', 'Профиль', 'Типоразмер'],
  балка: ['Длина', 'Типоразмер'],
  'детали трубопроводов': [
    'Диаметр условный',
    'Давление',
    'Тип детали',
    'Угол',
  ],
  спецтрубы: [
    'Диаметр',
    'Диаметр и стенка',
    'Размер',
    'Сечение',
    'Толщина стенки',
    'Тип трубы',
  ],
  'трубы малого диаметра': [
    'Диаметр',
    'Диаметр и стенка',
    'Диаметр условный',
    'Толщина стенки',
  ],
  'промышленное и б/у сырьё': [
    'Диаметр и стенка',
    'Размер',
    'Состояние',
    'Тип материала',
  ],
  шпунт: ['Длина', 'Профиль', 'Типоразмер'],
  'скользящие опоры': ['Диаметр', 'Диаметр условный', 'Размер', 'Тип опоры'],
  'труба электросварная': ['Диаметр', 'Диаметр и стенка', 'Толщина стенки'],
  'труба б/у': [
    'Диаметр',
    'Диаметр и стенка',
    'Диаметр условный',
    'Состояние',
    'Толщина стенки',
  ],
};

const fieldAliases: Record<string, string> = {
  'марка стали': 'Марка',
  сталь: 'Марка',
  'гост / стандарт': 'Стандарт',
  'стандарт / гост': 'Стандарт',
  'диаметр и толщина': 'Диаметр и стенка',
  diameter: 'Диаметр',
  thickness: 'Толщина стенки',
  'wall thickness': 'Толщина стенки',
  length: 'Длина',
  width: 'Ширина',
  height: 'Высота',
};

const unitByField: Record<string, string> = {
  Диаметр: 'мм',
  'Диаметр условный': 'мм',
  'Толщина стенки': 'мм',
  Толщина: 'мм',
  'Толщина изоляции': 'мм',
  Длина: 'м',
  Ширина: 'мм',
  Высота: 'мм',
  Размер: 'мм',
  Масса: 'кг',
  Давление: 'МПа',
  Угол: '°',
  'Диаметр и стенка': 'мм',
  Сечение: 'мм²',
};

const characteristicFields = [...new Set(Object.values(categoryFields).flat())];

export function normalizeStockItemSpecification(
  categoryName: string,
  rawAttributes: Record<string, unknown>,
  rawUnits: Record<string, unknown>,
) {
  const allowedFields = new Set([
    ...commonFields,
    ...(categoryFields[normalizeCategoryName(categoryName)] ??
      characteristicFields),
  ]);
  const attributes: Record<string, Prisma.InputJsonValue> = {};

  for (const [rawKey, rawValue] of Object.entries(rawAttributes)) {
    const key = canonicalFieldName(rawKey);
    if (!allowedFields.has(key)) {
      throw new BadRequestException(
        `Параметр «${rawKey}» не используется для категории «${categoryName}».`,
      );
    }
    if (
      typeof rawValue !== 'string' &&
      typeof rawValue !== 'number' &&
      typeof rawValue !== 'boolean'
    ) {
      throw new BadRequestException('Укажите корректные значения параметров.');
    }
    const value = normalizeFieldValue(key, String(rawValue));
    if (Object.hasOwn(attributes, key)) {
      throw new BadRequestException(`Параметр «${key}» указан дважды.`);
    }
    attributes[key] = value;
  }

  if (!attributes['Марка']) {
    throw new BadRequestException('Укажите марку стали или материала.');
  }
  if (!attributes['Стандарт']) {
    throw new BadRequestException('Укажите ГОСТ, ОСТ или ТУ.');
  }
  if (
    !Object.keys(attributes).some(
      (key) => allowedFields.has(key) && !commonFields.includes(key),
    )
  ) {
    throw new BadRequestException(
      'Укажите хотя бы один типоразмер или характеристику категории.',
    );
  }

  validateCatalogSpecification(normalizeCategoryName(categoryName), attributes);

  const units: Record<string, Prisma.InputJsonValue> = {};
  for (const [rawKey, rawUnit] of Object.entries(rawUnits)) {
    const key = canonicalFieldName(rawKey);
    if (!Object.hasOwn(attributes, key) || typeof rawUnit !== 'string') {
      throw new BadRequestException(
        'Единица измерения должна относиться к указанному параметру.',
      );
    }
    const expectedUnit = unitByField[key];
    if (
      !expectedUnit ||
      normalizeUnit(rawUnit) !== normalizeUnit(expectedUnit)
    ) {
      throw new BadRequestException(
        `Для параметра «${key}» используйте единицу «${expectedUnit ?? 'без единицы'}».`,
      );
    }
    units[key] = expectedUnit;
  }

  for (const [key, expectedUnit] of Object.entries(unitByField)) {
    if (Object.hasOwn(attributes, key) && units[key] !== expectedUnit) {
      throw new BadRequestException(
        `Для параметра «${key}» укажите единицу измерения «${expectedUnit}».`,
      );
    }
  }

  return {
    attributes: Object.fromEntries(
      Object.entries(attributes).sort(([a], [b]) => a.localeCompare(b, 'ru')),
    ) as Prisma.InputJsonObject,
    attributeUnits: Object.fromEntries(
      Object.entries(units).sort(([a], [b]) => a.localeCompare(b, 'ru')),
    ) as Prisma.InputJsonObject,
  };
}

function validateCatalogSpecification(
  categoryName: string,
  attributes: Record<string, Prisma.InputJsonValue>,
) {
  const entries = stockItemCatalog[categoryName];
  if (!entries) return;

  for (const field of catalogRequiredFields[categoryName] ?? []) {
    if (!attributes[field]) {
      throw new BadRequestException(`Укажите параметр «${field}».`);
    }
  }

  const catalogFields = new Set(entries.flatMap((entry) => Object.keys(entry)));
  const specifiedFields = Object.keys(attributes).filter((field) =>
    catalogFields.has(field),
  );
  const matchesCatalog = entries.some((entry) =>
    specifiedFields.every(
      (field) =>
        entry[field] !== undefined &&
        normalizeCatalogValue(field, String(attributes[field])) ===
          normalizeCatalogValue(field, entry[field]),
    ),
  );
  if (!matchesCatalog) {
    throw new BadRequestException(
      'Сочетание марки, стандарта и характеристик отсутствует в прайс-справочнике.',
    );
  }
}

function normalizeCatalogValue(field: string, value: string) {
  const normalized = value
    .trim()
    .normalize('NFKC')
    .replace(/\s+/g, ' ')
    .replace(/,/g, '.')
    .toLocaleUpperCase('ru');
  if (field === 'Профиль') {
    return normalized.replace(/[\s-]/g, '').replace(/^P(?=\d)/, 'Р');
  }
  return normalized;
}

function normalizeCategoryName(name: string) {
  return name.trim().replace(/\s+/g, ' ').toLocaleLowerCase('ru');
}

function canonicalFieldName(rawName: string) {
  const normalized = rawName
    .trim()
    .replace(/\s+/g, ' ')
    .toLocaleLowerCase('ru');
  return (
    fieldAliases[normalized] ??
    [...commonFields, ...characteristicFields].find(
      (field) => field.toLocaleLowerCase('ru') === normalized,
    ) ??
    rawName.trim().replace(/\s+/g, ' ')
  );
}

function normalizeFieldValue(field: string, rawValue: string): string {
  const value = rawValue.trim().normalize('NFKC').replace(/\s+/g, ' ');
  if (!value || value.length > 200) {
    throw new BadRequestException(`Укажите корректное значение «${field}».`);
  }

  if (field === 'Стандарт') {
    if (!/^(ГОСТ|ОСТ|ТУ)\s+[\p{L}\d][\p{L}\d./ -]*$/iu.test(value)) {
      throw new BadRequestException(
        'Стандарт укажите в формате ГОСТ, ОСТ или ТУ с номером.',
      );
    }
    return value.toLocaleUpperCase('ru');
  }

  if (field === 'Марка') {
    return value.toLocaleUpperCase('ru');
  }

  if (field === 'Профиль') {
    const railProfile = value.match(/^[PР]\s*-?\s*(\d+)$/iu);
    return railProfile ? `Р${railProfile[1]}` : value;
  }

  if (['Диаметр и стенка', 'Размер'].includes(field)) {
    const compact = value
      .replace(/[хХ×*]/g, 'x')
      .replace(/\s*x\s*/g, 'x')
      .replace(/,/g, '.');
    if (!/^\d+(?:\.\d{1,3})?(?:x\d+(?:\.\d{1,3})?){1,2}$/i.test(compact)) {
      throw new BadRequestException(
        `Параметр «${field}» укажите размерами через «x», например 60x40x3.`,
      );
    }
    return compact;
  }

  if (Object.hasOwn(unitByField, field)) {
    const number = value.replace(',', '.');
    if (!/^\d+(?:\.\d{1,3})?$/.test(number) || Number(number) <= 0) {
      throw new BadRequestException(
        `Параметр «${field}» должен быть положительным числом с точностью до 3 знаков.`,
      );
    }
    return Number(number).toString();
  }

  return value;
}

function normalizeUnit(unit: string) {
  return unit.trim().toLocaleLowerCase('ru').replace(/\s+/g, '');
}
