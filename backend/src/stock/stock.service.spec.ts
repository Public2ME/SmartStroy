import { BadRequestException, ConflictException } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { StockService } from './stock.service.js';

describe('StockService', () => {
  const transaction = {
    stockItem: { upsert: vi.fn() },
    stockBalance: { upsert: vi.fn() },
    stockReceipt: { create: vi.fn() },
  };
  const prisma = {
    stockCategory: { findFirst: vi.fn() },
    supplier: { findFirst: vi.fn() },
    stockWarehouse: { findFirst: vi.fn() },
    stockItem: {
      create: vi.fn(),
      findUnique: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
    },
    $transaction: vi.fn(),
  };
  const service = new StockService(prisma as unknown as PrismaService);

  beforeEach(() => {
    vi.clearAllMocks();
    prisma.stockCategory.findFirst.mockResolvedValue({ id: 'category-id' });
    prisma.supplier.findFirst.mockResolvedValue({ id: 'supplier-id' });
    prisma.stockWarehouse.findFirst.mockResolvedValue({ id: 'warehouse-id' });
    transaction.stockItem.upsert.mockResolvedValue({ id: 'item-id' });
    transaction.stockReceipt.create.mockResolvedValue({
      id: 'receipt-id',
      itemId: 'item-id',
    });
    prisma.$transaction.mockImplementation(
      async (callback: (tx: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
    );
  });

  it('updates total and per-warehouse balances in the receipt transaction', async () => {
    const result = await service.receive({
      categoryId: 'category-id',
      name: '  Труба  ',
      unit: 'м',
      quantity: 12.5,
      attributes: { thickness: '4', diameter: '80' },
      attributeUnits: { thickness: 'мм' },
      supplierId: 'supplier-id',
      contractNumber: ' Д-17 ',
      deliveryDate: '2026-07-12',
      vehicleNumber: '1234 AB-7',
      driverName: 'Иванов Иван',
      ttnCmr: 'ТТН-42',
      warehouseId: 'warehouse-id',
    });

    expect(result).toEqual({ id: 'receipt-id', itemId: 'item-id' });
    expect(transaction.stockItem.upsert).toHaveBeenCalledWith(
      expect.objectContaining({
        create: expect.objectContaining({
          name: 'Труба',
          quantity: new Prisma.Decimal(12.5),
          attributes: { diameter: '80', thickness: '4' },
          attributeUnits: { thickness: 'мм' },
        }),
        update: { quantity: { increment: new Prisma.Decimal(12.5) } },
      }),
    );
    expect(transaction.stockBalance.upsert).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          itemId_warehouseId: {
            itemId: 'item-id',
            warehouseId: 'warehouse-id',
          },
        },
        update: { quantity: { increment: new Prisma.Decimal(12.5) } },
      }),
    );
    expect(transaction.stockReceipt.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          contractNumber: 'Д-17',
          supplierId: 'supplier-id',
          warehouseId: 'warehouse-id',
        }),
      }),
    );
  });

  it('receives multiple lines with the same invoice details atomically', async () => {
    const result = await service.receive({
      items: [
        {
          categoryId: 'category-id',
          name: 'Труба 80',
          unit: 'м',
          quantity: 12,
        },
        {
          categoryId: 'category-two',
          name: 'Лист стальной',
          unit: 'шт.',
          quantity: 5,
        },
      ],
      supplierId: 'supplier-id',
      contractNumber: 'Д-17',
      deliveryDate: '2026-07-12',
      vehicleNumber: '1234 AB-7',
      driverName: 'Иванов Иван',
      ttnCmr: 'ТТН-42',
      warehouseId: 'warehouse-id',
    });

    expect(result).toMatchObject({ receiptCount: 2 });
    expect(transaction.stockItem.upsert).toHaveBeenCalledTimes(2);
    expect(
      transaction.stockItem.upsert.mock.calls[0][0].create.categoryId,
    ).toBe('category-id');
    expect(
      transaction.stockItem.upsert.mock.calls[1][0].create.categoryId,
    ).toBe('category-two');
    expect(transaction.stockBalance.upsert).toHaveBeenCalledTimes(2);
    expect(transaction.stockReceipt.create).toHaveBeenCalledTimes(2);
    for (const [call] of transaction.stockReceipt.create.mock.calls) {
      expect(call.data).toMatchObject({
        supplierId: 'supplier-id',
        warehouseId: 'warehouse-id',
        contractNumber: 'Д-17',
        vehicleNumber: '1234 AB-7',
        driverName: 'Иванов Иван',
        ttnCmr: 'ТТН-42',
      });
    }
  });

  it('rejects malformed product parameters before creating a receipt', async () => {
    await expect(
      service.receive({
        categoryId: 'category-id',
        name: 'Труба',
        unit: 'м',
        quantity: 1,
        attributes: { diameter: null },
        supplierId: 'supplier-id',
        deliveryDate: '2026-07-12',
        warehouseId: 'warehouse-id',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('creates products with optional parameter units and zero stock', async () => {
    prisma.stockItem.create.mockResolvedValue({ id: 'item-id' });

    await service.createItem('category-id', {
      name: 'Труба',
      unit: 'м',
      attributes: { diameter: '80' },
      attributeUnits: { diameter: 'мм' },
    });

    expect(prisma.stockItem.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Труба',
          quantity: new Prisma.Decimal(0),
          attributes: { diameter: '80' },
          attributeUnits: { diameter: 'мм' },
        }),
      }),
    );
  });

  it('preserves parameter units when editing product names', async () => {
    prisma.stockItem.findUnique.mockResolvedValue({
      id: 'item-id',
      categoryId: 'category-id',
      name: 'Труба',
      unit: 'м',
      quantity: new Prisma.Decimal(8),
      attributes: { diameter: '80' },
      attributeUnits: { diameter: 'мм' },
    });
    prisma.stockItem.update.mockResolvedValue({ id: 'item-id' });

    await service.updateItem('item-id', { name: 'Труба стальная' });

    expect(prisma.stockItem.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Труба стальная',
          attributeUnits: { diameter: 'мм' },
        }),
      }),
    );
  });

  it('prevents deleting products that have stock or receipt history', async () => {
    prisma.stockItem.findUnique.mockResolvedValue({
      id: 'item-id',
      quantity: new Prisma.Decimal(1),
      _count: { receipts: 1, balances: 1 },
    });

    await expect(service.removeItem('item-id')).rejects.toBeInstanceOf(
      ConflictException,
    );
    expect(prisma.stockItem.delete).not.toHaveBeenCalled();
  });
});
