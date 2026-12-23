import { BadRequestException } from '@nestjs/common';
import { normalizeStockItemSpecification } from './stock-item-specs.js';

describe('normalizeStockItemSpecification catalog validation', () => {
  it('accepts a complete pipe specification present in the local price catalog', () => {
    expect(() =>
      normalizeStockItemSpecification(
        'Труба электросварная',
        {
          Марка: '17Г1С-У',
          Стандарт: 'ГОСТ 10704-91',
          'Диаметр и стенка': '219 x 6',
        },
        { 'Диаметр и стенка': 'мм' },
      ),
    ).not.toThrow();
  });

  it('rejects a pipe size missing from the catalog even if its format is valid', () => {
    expect(() =>
      normalizeStockItemSpecification(
        'Труба электросварная',
        {
          Марка: '17Г1С-У',
          Стандарт: 'ГОСТ 10704-91',
          'Диаметр и стенка': '220x6',
        },
        { 'Диаметр и стенка': 'мм' },
      ),
    ).toThrow(BadRequestException);
  });

  it('uses the armature catalog for marks and diameters without inventing a standard', () => {
    expect(() =>
      normalizeStockItemSpecification(
        'Арматура',
        { Марка: 'A240', Стандарт: 'ГОСТ 5781-82', Диаметр: '12' },
        { Диаметр: 'мм' },
      ),
    ).not.toThrow();
    expect(() =>
      normalizeStockItemSpecification(
        'Арматура',
        { Марка: 'A999', Стандарт: 'ГОСТ 5781-82', Диаметр: '12' },
        { Диаметр: 'мм' },
      ),
    ).toThrow(BadRequestException);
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
