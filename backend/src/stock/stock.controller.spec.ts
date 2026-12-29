import { Reflector } from '@nestjs/core';
import { StockController } from './stock.controller.js';

describe('StockController warehouse permissions', () => {
  const reflector = new Reflector();
  const permissionFor = (method: keyof StockController) =>
    reflector.getAllAndOverride<string | string[]>('stock.permission', [
      StockController.prototype[method],
      StockController,
    ]);

  it.each([
    'listWarehouses',
    'createWarehouse',
    'updateWarehouse',
    'removeWarehouse',
  ] as const)('requires warehouse:manage for %s', (method) => {
    expect(permissionFor(method)).toBe('warehouse:manage');
  });

  it('keeps warehouse options available to stock readers', () => {
    expect(permissionFor('listWarehouseOptions')).toBe('stock:read');
  });

  it('allows stock operators to read buyer details for shipment forms', () => {
    expect(permissionFor('listShipmentBuyers')).toBe('stock:operate');
  });

  it.each(['createItem', 'updateItem', 'removeItem'] as const)(
    'allows stock writers and item managers to manage items in %s',
    (method) => {
      expect(permissionFor(method)).toEqual([
        'stock:write',
        'stock:item:manage',
      ]);
    },
  );

  it.each(['receive', 'issue', 'confirmShipment'] as const)(
    'requires stock:operate for %s',
    (method) => {
      expect(permissionFor(method)).toBe('stock:operate');
    },
  );

  it.each(['createShipment', 'updateShipment', 'removeShipment'] as const)(
    'allows stock operators and shipment managers to use %s',
    (method) => {
      expect(permissionFor(method)).toEqual([
        'stock:operate',
        'stock:shipment:manage',
      ]);
    },
  );

  it('requires stock:shipment:price to price shipments', () => {
    expect(permissionFor('updateShipmentPricing')).toBe('stock:shipment:price');
  });

  it.each([
    'listMbpItems',
    'listMbpEmployees',
    'listMbpIssues',
    'listMbpMovements',
    'receiveMbp',
    'updateMbpItem',
    'removeMbpItem',
    'issueMbp',
    'issueMbpBatch',
  ] as const)('requires stock:mbp:manage for %s', (method) => {
    expect(permissionFor(method)).toBe('stock:mbp:manage');
  });
});
