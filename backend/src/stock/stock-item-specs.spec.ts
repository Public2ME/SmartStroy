import { BadRequestException } from '@nestjs/common';
import { normalizeStockItemSpecification } from './stock-item-specs.js';

describe('normalizeStockItemSpecification', () => {
  it('accepts valid pipe dimensions regardless of price catalog entries', () => {
    expect(() =>
      normalizeStockItemSpecification(
        'Труба электросварная',
        {
          Марка: 'CUSTOM STEEL GRADE',
          Стандарт: 'ГОСТ 10704-91',
          'Диаметр и стенка': '220 x 6',
        },
        { 'Диаметр и стенка': 'мм' },
      ),
    ).not.toThrow();
  });

  it('still requires category-specific mandatory dimensions', () => {
    expect(() =>
      normalizeStockItemSpecification(
        'Труба электросварная',
        {
          Марка: '17Г1С-У',
          Стандарт: 'ГОСТ 10704-91',
          Длина: '12',
        },
        { Длина: 'м' },
      ),
    ).toThrow(BadRequestException);
  });

  it('accepts valid armature marks and diameters not listed in a catalog', () => {
    expect(() =>
      normalizeStockItemSpecification(
        'Арматура',
        { Марка: 'A999', Стандарт: 'ГОСТ 5781-82', Диаметр: '12' },
        { Диаметр: 'мм' },
      ),
    ).not.toThrow();
  });

  it('accepts category-specific beam and pipe table attributes', () => {
    expect(() =>
      normalizeStockItemSpecification(
        'Балка',
        {
          Марка: 'Ст3',
          Стандарт: 'ГОСТ 8239-89',
          'Тип профиля': 'Двутавр',
          Номер: '20',
        },
        {},
      ),
    ).not.toThrow();
    expect(() =>
      normalizeStockItemSpecification(
        'Труба',
        {
          Марка: 'Ст20',
          Стандарт: 'ГОСТ 8732-78',
          Диаметр: '57',
          'Толщина стенки': '3.5',
          Длина: '12',
        },
        { Диаметр: 'мм', 'Толщина стенки': 'мм', Длина: 'м' },
      ),
    ).not.toThrow();
  });

  it('requires square millimeters for cross-section', () => {
    const attributes = {
      Марка: 'Ст3',
      Стандарт: 'ГОСТ 19903-2015',
      Сечение: '100',
    };

    expect(() =>
      normalizeStockItemSpecification('Металлопрокат', attributes, {
        Сечение: 'мм²',
      }),
    ).not.toThrow();
    expect(() =>
      normalizeStockItemSpecification('Металлопрокат', attributes, {
        Сечение: 'мм',
      }),
    ).toThrow(BadRequestException);
  });

  it('matches legacy rail profile notation to the catalog profile', () => {
    const result = normalizeStockItemSpecification(
      'Рельсы',
      {
        Марка: 'Р24',
        Стандарт: 'ГОСТ 6368-82',
        Профиль: 'P-24',
      },
      {},
    );

    expect(result.attributes['Профиль']).toBe('Р24');
    expect(() =>
      normalizeStockItemSpecification(
        'Рельсы',
        {
          Марка: 'Р24',
          Стандарт: 'ГОСТ 6368-82',
          Профиль: 'P-24',
        },
        {},
      ),
    ).not.toThrow();
  });
});
