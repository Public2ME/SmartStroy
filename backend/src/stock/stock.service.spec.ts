import { BadRequestException, ConflictException } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { StockService } from './stock.service.js';

describe('StockService', () => {
  const transaction = {
    stockItem: {
      create: vi.fn(),
      findMany: vi.fn(),
      findUnique: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
      upsert: vi.fn(),
    },
    stockBalance: { create: vi.fn(), updateMany: vi.fn(), upsert: vi.fn() },
    stockWarehouse: { findFirst: vi.fn() },
    buyer: { findFirst: vi.fn() },
    stockReceipt: { create: vi.fn() },
    stockIssue: { create: vi.fn() },
    stockShipment: {
      create: vi.fn(),
      findUnique: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
    },
  };
  const prisma = {
    stockCategory: { create: vi.fn(), findFirst: vi.fn() },
    supplier: { findFirst: vi.fn() },
    stockWarehouse: { findFirst: vi.fn(), update: vi.fn() },
    stockReceipt: { count: vi.fn() },
    stockIssue: { count: vi.fn() },
    stockItem: {
      create: vi.fn(),
      findMany: vi.fn(),
      findUnique: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
    },
    stockShipment: { count: vi.fn(), findMany: vi.fn() },
    $transaction: vi.fn(),
  };
  const service = new StockService(prisma as unknown as PrismaService);

  beforeEach(() => {
    vi.clearAllMocks();
    prisma.stockCategory.findFirst.mockImplementation(
      async ({ where }: { where: { id: string } }) => ({
        id: where.id,
        name: 'Металлопрокат',
      }),
    );
    prisma.supplier.findFirst.mockResolvedValue({ id: 'supplier-id' });
    prisma.stockWarehouse.findFirst.mockResolvedValue({ id: 'warehouse-id' });
    prisma.stockReceipt.count.mockResolvedValue(0);
    prisma.stockIssue.count.mockResolvedValue(0);
    prisma.stockShipment.count.mockResolvedValue(0);
    transaction.stockItem.upsert.mockResolvedValue({ id: 'item-id' });
    transaction.stockItem.findMany.mockResolvedValue([]);
    transaction.stockItem.update.mockResolvedValue({ id: 'item-id' });
    transaction.stockItem.create.mockResolvedValue({ id: 'item-id' });
    transaction.stockItem.findUnique.mockResolvedValue({ id: 'item-id' });
    transaction.stockItem.updateMany.mockResolvedValue({ count: 1 });
    transaction.stockBalance.updateMany.mockResolvedValue({ count: 1 });
    transaction.stockBalance.create.mockResolvedValue({ id: 'balance-id' });
    transaction.stockWarehouse.findFirst.mockResolvedValue({
      id: 'warehouse-id',
      number: 'WH-01',
      storekeeperName: 'Иванов Иван',
    });
    transaction.buyer.findFirst.mockResolvedValue({
      id: 'buyer-id',
      name: 'ООО Строй',
      taxId: '123456789',
      contactPerson: 'Петров Петр',
      address: 'Минск',
      phone: '+375 29 123-45-67',
    });
    prisma.stockItem.findMany.mockResolvedValue([]);
    transaction.stockReceipt.create.mockResolvedValue({
      id: 'receipt-id',
      itemId: 'item-id',
    });
    transaction.stockIssue.create.mockResolvedValue({
      id: 'issue-id',
      itemId: 'item-id',
      warehouseId: 'warehouse-id',
    });
    transaction.stockShipment.create.mockResolvedValue({
      id: 'shipment-id',
      totalAmount: new Prisma.Decimal(23.77),
    });
    transaction.stockShipment.update.mockResolvedValue({
      id: 'shipment-id',
      totalAmount: new Prisma.Decimal(23.77),
    });
    prisma.stockShipment.findMany.mockResolvedValue([]);
    prisma.$transaction.mockImplementation(
      async (callback: (tx: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
    );
  });

  it('creates stock categories without an image', async () => {
    prisma.stockCategory.create.mockResolvedValue({
      id: 'category-id',
      name: 'Арматура',
      description: '',
      imageUrl: '',
    });

    await service.createCategory({ name: ' Арматура ', description: '' });

    expect(prisma.stockCategory.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Арматура',
          description: '',
          imageUrl: '',
        }),
      }),
    );
  });

  it('updates total and per-warehouse balances in the receipt transaction', async () => {
    const result = await service.receive({
      categoryId: 'category-id',
      name: '  Труба  ',
      unit: 'м',
      quantity: 12.5,
      attributes: {
        'марка стали': 'Сталь 20',
        'стандарт / гост': 'ГОСТ 10704-91',
        diameter: '80',
      },
      attributeUnits: { diameter: 'мм' },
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
          attributes: {
            Диаметр: '80',
            Марка: 'СТАЛЬ 20',
            Стандарт: 'ГОСТ 10704-91',
          },
          attributeUnits: { Диаметр: 'мм' },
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
          attributes: {
            Марка: 'Сталь 20',
            Стандарт: 'ГОСТ 10704-91',
            Диаметр: '80',
          },
          attributeUnits: { Диаметр: 'мм' },
        },
        {
          categoryId: 'category-two',
          name: 'Лист стальной',
          unit: 'т',
          quantity: 5,
          attributes: {
            Марка: 'Ст3сп',
            Стандарт: 'ГОСТ 19903-2015',
            Толщина: '4',
          },
          attributeUnits: { Толщина: 'мм' },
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

  it('matches a receipt to an existing catalog item by normalized specification', async () => {
    transaction.stockItem.findMany.mockResolvedValueOnce([
      { id: 'existing-item-id' },
    ]);
    transaction.stockItem.update.mockResolvedValue({
      id: 'existing-item-id',
    });

    await service.receive({
      categoryId: 'category-id',
      name: 'Поступившее по накладной название',
      unit: 'м',
      quantity: 3,
      attributes: {
        Марка: 'сталь 20',
        Стандарт: 'гост 10704-91',
        Диаметр: '80.0',
      },
      attributeUnits: { Диаметр: 'мм' },
      supplierId: 'supplier-id',
      deliveryDate: '2026-07-12',
      warehouseId: 'warehouse-id',
    });

    expect(transaction.stockItem.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'existing-item-id' },
        data: { quantity: { increment: new Prisma.Decimal(3) } },
      }),
    );
    expect(transaction.stockItem.upsert).not.toHaveBeenCalled();
  });

  it('decreases warehouse and total balances in the stock issue transaction', async () => {
    const result = await service.issue({
      itemId: 'item-id',
      warehouseId: 'warehouse-id',
      quantity: 2.5,
      reason: 'Отгрузка заказчику',
      documentNumber: 'УПД-17',
    });

    expect(result).toMatchObject({ id: 'issue-id' });
    expect(transaction.stockBalance.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          itemId: 'item-id',
          warehouseId: 'warehouse-id',
          quantity: { gte: new Prisma.Decimal(2.5) },
        },
        data: { quantity: { decrement: new Prisma.Decimal(2.5) } },
      }),
    );
    expect(transaction.stockItem.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          id: 'item-id',
          quantity: { gte: new Prisma.Decimal(2.5) },
        },
        data: { quantity: { decrement: new Prisma.Decimal(2.5) } },
      }),
    );
    expect(transaction.stockIssue.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: {
          itemId: 'item-id',
          warehouseId: 'warehouse-id',
          quantity: new Prisma.Decimal(2.5),
          reason: 'Отгрузка заказчику',
          documentNumber: 'УПД-17',
        },
      }),
    );
  });

  it('rejects issues that exceed the selected warehouse balance', async () => {
    transaction.stockBalance.updateMany.mockResolvedValueOnce({ count: 0 });

    await expect(
      service.issue({
        itemId: 'item-id',
        warehouseId: 'warehouse-id',
        quantity: 2,
      }),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.stockItem.updateMany).not.toHaveBeenCalled();
    expect(transaction.stockIssue.create).not.toHaveBeenCalled();
  });

  it('creates a multi-item shipment and calculates the BYN total server-side', async () => {
    transaction.stockItem.findMany.mockResolvedValueOnce([
      {
        id: 'item-id',
        name: 'Труба 219x6',
        unit: 'т',
        attributes: { Марка: '17Г1С-У' },
        attributeUnits: {},
      },
      {
        id: 'item-two-id',
        name: 'Арматура 12',
        unit: 'т',
        attributes: { Марка: 'A240' },
        attributeUnits: {},
      },
    ]);

    const result = await service.createShipment({
      shipmentDate: '2026-12-23',
      counterpartyType: 'LEGAL_ENTITY',
      buyerId: 'buyer-id',
      warehouseId: 'warehouse-id',
      paymentMethod: 'ERIP',
      vehicleNumber: '1234 AB-7',
      driverName: 'Иванов Иван',
      lines: [
        { itemId: 'item-id', quantity: 1.5, unitPrice: 2.3456 },
        { itemId: 'item-two-id', quantity: 2, unitPrice: 10.1256 },
      ],
      documents: [{ type: 'WAYBILL', number: 'ТН-41' }],
    });

    expect(result).toMatchObject({ id: 'shipment-id' });
    expect(transaction.stockBalance.updateMany).toHaveBeenCalledTimes(2);
    expect(transaction.stockItem.updateMany).toHaveBeenCalledTimes(2);
    expect(transaction.stockShipment.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          warehouseNumber: 'WH-01',
          storekeeperName: 'Иванов Иван',
          buyerId: 'buyer-id',
          counterpartyName: 'ООО Строй',
          counterpartyUnp: '123456789',
          counterpartyContactPerson: 'Петров Петр',
          counterpartyAddress: 'Минск',
          counterpartyPhone: '+375 29 123-45-67',
          paymentMethod: 'ERIP',
          totalAmount: new Prisma.Decimal(23.77),
          lines: {
            create: expect.arrayContaining([
              expect.objectContaining({
                quantity: new Prisma.Decimal(1.5),
                unitPrice: new Prisma.Decimal(2.3456),
                lineTotal: new Prisma.Decimal(3.52),
              }),
            ]),
          },
          documents: {
            create: [
              expect.objectContaining({ type: 'WAYBILL', number: 'ТН-41' }),
            ],
          },
        }),
      }),
    );
  });

  it('does not save a shipment when any line exceeds warehouse stock', async () => {
    transaction.stockItem.findMany.mockResolvedValueOnce([
      {
        id: 'item-id',
        name: 'Труба',
        unit: 'т',
        attributes: {},
        attributeUnits: {},
      },
    ]);
    transaction.stockBalance.updateMany.mockResolvedValueOnce({ count: 0 });

    await expect(
      service.createShipment({
        shipmentDate: '2026-12-23',
        counterpartyType: 'INDIVIDUAL',
        buyerId: 'buyer-id',
        warehouseId: 'warehouse-id',
        lines: [{ itemId: 'item-id', quantity: 1, unitPrice: 0 }],
      }),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.stockShipment.create).not.toHaveBeenCalled();
    expect(transaction.stockItem.updateMany).not.toHaveBeenCalled();
  });

  it('updates shipment details and rebalances stock in the same transaction', async () => {
    transaction.stockShipment.findUnique.mockResolvedValue({
      warehouseId: 'warehouse-id',
      lines: [{ itemId: 'item-id', quantity: new Prisma.Decimal(1) }],
    });
    transaction.stockItem.findMany.mockResolvedValueOnce([
      {
        id: 'item-id',
        name: 'Труба',
        unit: 'м',
        attributes: {},
        attributeUnits: {},
      },
    ]);

    await service.updateShipment('shipment-id', {
      shipmentDate: '2026-12-24',
      counterpartyType: 'LEGAL_ENTITY',
      buyerId: 'buyer-id',
      warehouseId: 'warehouse-id',
      lines: [{ itemId: 'item-id', quantity: 2, unitPrice: 10 }],
      documents: [{ type: 'WAYBILL', number: 'ТН-42' }],
    });

    expect(transaction.stockBalance.updateMany).toHaveBeenNthCalledWith(
      1,
      expect.objectContaining({
        where: { itemId: 'item-id', warehouseId: 'warehouse-id' },
        data: { quantity: { increment: new Prisma.Decimal(1) } },
      }),
    );
    expect(transaction.stockBalance.updateMany).toHaveBeenNthCalledWith(
      2,
      expect.objectContaining({
        where: {
          itemId: 'item-id',
          warehouseId: 'warehouse-id',
          quantity: { gte: new Prisma.Decimal(2) },
        },
        data: { quantity: { decrement: new Prisma.Decimal(2) } },
      }),
    );
    expect(transaction.stockShipment.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'shipment-id' },
        data: expect.objectContaining({
          lines: {
            deleteMany: {},
            create: [expect.objectContaining({ itemId: 'item-id' })],
          },
          documents: {
            deleteMany: {},
            create: [expect.objectContaining({ number: 'ТН-42' })],
          },
        }),
      }),
    );
  });

  it('restores stock when deleting a shipment', async () => {
    transaction.stockShipment.findUnique.mockResolvedValue({
      warehouseId: 'warehouse-id',
      lines: [{ itemId: 'item-id', quantity: new Prisma.Decimal(2.5) }],
    });

    await expect(service.removeShipment('shipment-id')).resolves.toEqual({
      deleted: true,
    });

    expect(transaction.stockBalance.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { itemId: 'item-id', warehouseId: 'warehouse-id' },
        data: { quantity: { increment: new Prisma.Decimal(2.5) } },
      }),
    );
    expect(transaction.stockItem.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'item-id' },
        data: { quantity: { increment: new Prisma.Decimal(2.5) } },
      }),
    );
    expect(transaction.stockShipment.delete).toHaveBeenCalledWith({
      where: { id: 'shipment-id' },
    });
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

  it('creates products with optional parameter units and a zero default quantity', async () => {
    transaction.stockItem.findUnique.mockResolvedValue({ id: 'item-id' });

    await service.createItem('category-id', {
      name: 'Труба',
      unit: 'м',
      attributes: {
        'марка стали': 'Сталь 20',
        'стандарт / гост': 'ГОСТ 10704-91',
        diameter: '80',
      },
      attributeUnits: { diameter: 'мм' },
    });

    expect(transaction.stockItem.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Труба',
          quantity: new Prisma.Decimal(0),
          attributes: {
            Диаметр: '80',
            Марка: 'СТАЛЬ 20',
            Стандарт: 'ГОСТ 10704-91',
          },
          attributeUnits: { Диаметр: 'мм' },
        }),
      }),
    );
  });

  it('creates products with the entered initial quantity', async () => {
    transaction.stockItem.findUnique.mockResolvedValue({ id: 'item-id' });

    await service.createItem('category-id', {
      name: 'Арматура',
      unit: 'т',
      quantity: 2.5,
      initialWarehouseId: 'warehouse-id',
      attributes: {
        Марка: 'А500С',
        Стандарт: 'ГОСТ 34028-2016',
        Диаметр: '12',
      },
      attributeUnits: { Диаметр: 'мм' },
    });

    expect(transaction.stockItem.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Арматура',
          quantity: new Prisma.Decimal(2.5),
        }),
      }),
    );
    expect(transaction.stockBalance.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: {
          itemId: 'item-id',
          warehouseId: 'warehouse-id',
          quantity: new Prisma.Decimal(2.5),
        },
      }),
    );
  });

  it('rejects a second catalog item with the same normalized parameters', async () => {
    prisma.stockItem.findMany.mockResolvedValueOnce([{ id: 'existing-id' }]);

    await expect(
      service.createItem('category-id', {
        name: 'Альтернативное название',
        unit: 'м',
        attributes: {
          Марка: 'сталь 20',
          Стандарт: 'гост 10704-91',
          Диаметр: '80.0',
        },
        attributeUnits: { Диаметр: 'мм' },
      }),
    ).rejects.toBeInstanceOf(ConflictException);

    expect(transaction.stockItem.create).not.toHaveBeenCalled();
  });

  it('preserves parameter units when editing product names', async () => {
    prisma.stockItem.findUnique.mockResolvedValue({
      id: 'item-id',
      categoryId: 'category-id',
      name: 'Труба',
      unit: 'м',
      quantity: new Prisma.Decimal(8),
      attributes: {
        Диаметр: '80',
        Марка: 'Сталь 20',
        Стандарт: 'ГОСТ 10704-91',
      },
      attributeUnits: { Диаметр: 'мм' },
    });
    prisma.stockItem.update.mockResolvedValue({ id: 'item-id' });

    await service.updateItem('item-id', { name: 'Труба стальная' });

    expect(prisma.stockItem.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Труба стальная',
          attributeUnits: { Диаметр: 'мм' },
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

  it('prevents deleting products referenced by shipments', async () => {
    prisma.stockItem.findUnique.mockResolvedValueOnce({
      id: 'item-id',
      quantity: new Prisma.Decimal(0),
      _count: { receipts: 0, balances: 0, shipmentLines: 1 },
    });

    await expect(service.removeItem('item-id')).rejects.toBeInstanceOf(
      ConflictException,
    );
    expect(prisma.stockItem.delete).not.toHaveBeenCalled();
  });

  it('keeps warehouses that have shipment history', async () => {
    prisma.stockShipment.count.mockResolvedValueOnce(1);

    await expect(
      service.removeWarehouse('warehouse-id'),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(prisma.stockWarehouse.update).not.toHaveBeenCalled();
  });
});
