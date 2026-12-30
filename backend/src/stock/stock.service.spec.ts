import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
} from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { StockService } from './stock.service.js';

describe('StockService', () => {
  const operatorId = '00000000-0000-4000-8000-000000000010';
  const transaction = {
    stockItem: {
      create: vi.fn(),
      findMany: vi.fn(),
      findUnique: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
      upsert: vi.fn(),
      delete: vi.fn(),
    },
    stockBalance: {
      create: vi.fn(),
      deleteMany: vi.fn(),
      updateMany: vi.fn(),
      upsert: vi.fn(),
    },
    userRole: { findFirst: vi.fn() },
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
    stockShipmentLine: { update: vi.fn() },
    mbpItem: {
      upsert: vi.fn(),
      findUnique: vi.fn(),
      findMany: vi.fn(),
      updateMany: vi.fn(),
    },
    mbpReceipt: { create: vi.fn() },
    mbpIssue: { create: vi.fn(), findMany: vi.fn() },
    user: { findFirst: vi.fn(), findMany: vi.fn() },
  };
  const prisma = {
    buyer: { findMany: vi.fn() },
    user: { findFirst: vi.fn(), findMany: vi.fn() },
    userRole: { findFirst: vi.fn() },
    stockCategory: { create: vi.fn(), findFirst: vi.fn() },
    supplier: { findFirst: vi.fn(), findMany: vi.fn() },
    stockWarehouse: {
      findFirst: vi.fn(),
      findMany: vi.fn(),
      update: vi.fn(),
    },
    stockReceipt: { count: vi.fn(), findMany: vi.fn() },
    stockIssue: { count: vi.fn(), findMany: vi.fn() },
    stockItem: {
      count: vi.fn(),
      groupBy: vi.fn(),
      create: vi.fn(),
      findMany: vi.fn(),
      findFirst: vi.fn(),
      findUnique: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
    },
    stockShipment: {
      count: vi.fn(),
      findMany: vi.fn(),
      findUnique: vi.fn(),
      update: vi.fn(),
    },
    mbpItem: {
      findFirst: vi.fn(),
      findMany: vi.fn(),
      update: vi.fn(),
    },
    mbpReceipt: { findMany: vi.fn() },
    mbpIssue: { findMany: vi.fn() },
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
    prisma.stockItem.count.mockResolvedValue(0);
    prisma.stockItem.groupBy.mockResolvedValue([]);
    prisma.stockReceipt.findMany.mockResolvedValue([]);
    prisma.stockIssue.findMany.mockResolvedValue([]);
    prisma.stockShipment.count.mockResolvedValue(0);
    prisma.userRole.findFirst.mockResolvedValue(null);
    transaction.userRole.findFirst.mockResolvedValue(null);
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
    transaction.mbpItem.upsert.mockResolvedValue({
      id: 'mbp-item-id',
      name: 'Круг отрезной',
      unit: 'шт.',
      quantity: new Prisma.Decimal(10),
    });
    transaction.mbpItem.findUnique.mockResolvedValue({ id: 'mbp-item-id' });
    transaction.mbpItem.findMany.mockResolvedValue([{ id: 'mbp-item-id' }]);
    transaction.mbpItem.updateMany.mockResolvedValue({ count: 1 });
    prisma.mbpItem.findFirst.mockResolvedValue({
      id: 'mbp-item-id',
      name: 'Круг отрезной',
      unit: 'шт.',
      quantity: new Prisma.Decimal(0),
      _count: { receipts: 0, issues: 0 },
    });
    prisma.mbpItem.update.mockResolvedValue({
      id: 'mbp-item-id',
      name: 'Круг отрезной усиленный',
      unit: 'шт.',
      quantity: new Prisma.Decimal(0),
    });
    transaction.mbpReceipt.create.mockResolvedValue({ id: 'mbp-receipt-id' });
    transaction.mbpIssue.create.mockResolvedValue({ id: 'mbp-issue-id' });
    transaction.user.findFirst.mockResolvedValue({ id: 'employee-id' });
    transaction.user.findMany.mockResolvedValue([{ id: 'employee-id' }]);
    prisma.stockShipment.findMany.mockResolvedValue([]);
    prisma.$transaction.mockImplementation(
      async (callback: (tx: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
    );
  });

  it('returns inventory totals and the latest receipt and issue movements', async () => {
    prisma.stockItem.count.mockResolvedValueOnce(2).mockResolvedValueOnce(1);
    prisma.stockItem.groupBy.mockResolvedValue([
      { unit: 'шт.', _sum: { quantity: new Prisma.Decimal(12) } },
    ]);
    prisma.stockReceipt.count.mockResolvedValue(2);
    prisma.stockIssue.count.mockResolvedValue(1);
    prisma.stockShipment.count.mockResolvedValue(1);
    prisma.stockReceipt.findMany.mockResolvedValue([
      {
        id: 'receipt-id',
        createdAt: new Date('2026-12-29T10:00:00.000Z'),
        item: {
          name: 'Арматура',
          unit: 'шт.',
          category: { name: 'Металлопрокат' },
        },
        quantity: new Prisma.Decimal(5),
        warehouse: { number: 'WH-01' },
        ttnCmr: 'ТН-123',
        contractNumber: 'Д-5',
      },
    ]);
    prisma.stockIssue.findMany.mockResolvedValue([
      {
        id: 'issue-id',
        issuedAt: new Date('2026-12-29T11:00:00.000Z'),
        item: {
          name: 'Арматура',
          unit: 'шт.',
          category: { name: 'Металлопрокат' },
        },
        quantity: new Prisma.Decimal(2),
        warehouse: { number: 'WH-01' },
        documentNumber: 'АКТ-2',
        reason: 'Списание',
      },
    ]);
    prisma.stockShipment.findMany.mockResolvedValue([
      {
        id: 'shipment-id',
        shipmentNumber: 15,
        shipmentDate: new Date('2026-12-29T12:00:00.000Z'),
        ttnNumber: '',
        warehouse: { number: 'WH-01' },
        documents: [{ number: 'ТН-15' }],
        lines: [
          {
            id: 'shipment-line-id',
            quantity: new Prisma.Decimal(3),
            checkedQuantity: new Prisma.Decimal(3),
            item: {
              name: 'Арматура',
              unit: 'шт.',
              category: { name: 'Металлопрокат' },
            },
          },
        ],
      },
    ]);

    const result = await service.getInventoryOverview();

    expect(result.positions).toBe(2);
    expect(result.unitTotals).toEqual([{ unit: 'шт.', quantity: '12' }]);
    expect(result.movementCountThisMonth).toBe(4);
    expect(result.problemItemCount).toBe(1);
    expect(result.movements.map(({ type }) => type)).toEqual([
      'SHIPMENT',
      'ISSUE',
      'RECEIPT',
    ]);
    expect(result.movements[0]).toMatchObject({
      itemName: 'Арматура',
      categoryName: 'Металлопрокат',
      warehouseNumber: 'WH-01',
      documentNumber: 'ТН-15',
    });
  });

  it('lists only active suppliers for stock operations', async () => {
    prisma.supplier.findMany.mockResolvedValue([]);

    await service.listSuppliers();

    expect(prisma.supplier.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { deletedAt: null, isActive: true },
        orderBy: { name: 'asc' },
      }),
    );
  });

  it('records an MBP receipt and increases the matching item stock', async () => {
    const item = await service.receiveMbp(
      {
        name: ' Круг отрезной ',
        unit: 'шт.',
        quantity: 10,
        documentNumber: ' накладная 1 ',
      },
      operatorId,
    );

    expect(item.id).toBe('mbp-item-id');
    expect(transaction.mbpItem.upsert).toHaveBeenCalledWith(
      expect.objectContaining({
        create: expect.objectContaining({
          name: 'Круг отрезной',
          unit: 'шт.',
          quantity: new Prisma.Decimal(10),
        }),
        update: {
          quantity: { increment: new Prisma.Decimal(10) },
          deletedAt: null,
        },
      }),
    );
    expect(transaction.mbpReceipt.create).toHaveBeenCalledWith({
      data: {
        itemId: 'mbp-item-id',
        quantity: new Prisma.Decimal(10),
        documentNumber: 'накладная 1',
        createdById: operatorId,
      },
    });
  });

  it('updates an MBP position without changing its stock', async () => {
    await service.updateMbpItem('mbp-item-id', {
      name: 'Круг отрезной усиленный',
    });

    expect(prisma.mbpItem.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'mbp-item-id' },
        data: expect.objectContaining({
          name: 'Круг отрезной усиленный',
          unit: 'шт.',
          identityKey: expect.any(String),
        }),
      }),
    );
  });

  it('prevents changing the unit of an MBP position with movement history', async () => {
    prisma.mbpItem.findFirst.mockResolvedValueOnce({
      id: 'mbp-item-id',
      name: 'Круг отрезной',
      unit: 'шт.',
      quantity: new Prisma.Decimal(0),
      _count: { receipts: 1, issues: 0 },
    });

    await expect(
      service.updateMbpItem('mbp-item-id', { unit: 'упак.' }),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(prisma.mbpItem.update).not.toHaveBeenCalled();
  });

  it('archives an MBP position with no remaining stock', async () => {
    await expect(service.removeMbpItem('mbp-item-id')).resolves.toEqual({
      deleted: true,
    });
    expect(transaction.mbpItem.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          id: 'mbp-item-id',
          deletedAt: null,
          quantity: new Prisma.Decimal(0),
        },
        data: { deletedAt: expect.any(Date) },
      }),
    );
  });

  it('rejects archiving an MBP position with remaining stock', async () => {
    transaction.mbpItem.updateMany.mockResolvedValueOnce({ count: 0 });
    prisma.mbpItem.findFirst.mockResolvedValueOnce({ id: 'mbp-item-id' });

    await expect(service.removeMbpItem('mbp-item-id')).rejects.toBeInstanceOf(
      ConflictException,
    );
  });

  it('rejects MBP issue when stock is insufficient', async () => {
    transaction.mbpItem.updateMany.mockResolvedValueOnce({ count: 0 });

    await expect(
      service.issueMbp(
        {
          itemId: 'mbp-item-id',
          employeeUserId: 'employee-id',
          quantity: 11,
        },
        operatorId,
      ),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(transaction.mbpIssue.create).not.toHaveBeenCalled();
  });

  it('lists active users assigned the storekeeper role', async () => {
    prisma.user.findMany.mockResolvedValue([]);

    await service.listStorekeepers();

    expect(prisma.user.findMany).toHaveBeenCalledWith({
      where: {
        isActive: true,
        deletedAt: null,
        roles: { some: { role: { code: 'STOREKEEPER' } } },
      },
      orderBy: { fullName: 'asc' },
      select: { id: true, fullName: true, phone: true },
    });
  });

  it('lists active internal employees for MBP issue forms', async () => {
    prisma.user.findMany.mockResolvedValue([]);

    await service.listMbpEmployees();

    expect(prisma.user.findMany).toHaveBeenCalledWith({
      where: {
        deletedAt: null,
        isActive: true,
        roles: {
          none: { role: { code: { in: ['SUPPLIER', 'BUYER'] } } },
        },
      },
      orderBy: { fullName: 'asc' },
      select: { id: true, fullName: true },
    });
  });

  it('lists the MBP write-off journal with item and employee details', async () => {
    prisma.mbpIssue.findMany.mockResolvedValue([]);

    await service.listMbpIssues();

    expect(prisma.mbpIssue.findMany).toHaveBeenCalledWith({
      orderBy: { issuedAt: 'desc' },
      select: {
        id: true,
        quantity: true,
        reason: true,
        issuedAt: true,
        employee: { select: { id: true, fullName: true } },
        item: { select: { id: true, name: true, unit: true } },
      },
    });
  });

  it('lists MBP receipts and issues together in descending date order', async () => {
    prisma.mbpReceipt.findMany.mockResolvedValue([
      {
        id: 'receipt-id',
        quantity: new Prisma.Decimal(5),
        documentNumber: 'накладная',
        receivedAt: new Date('2026-12-29T10:00:00Z'),
        item: { id: 'item-id', name: 'Круг', unit: 'шт.' },
      },
    ]);
    prisma.mbpIssue.findMany.mockResolvedValue([
      {
        id: 'issue-id',
        quantity: new Prisma.Decimal(2),
        reason: 'Резка',
        issuedAt: new Date('2026-12-29T11:00:00Z'),
        employee: { id: 'employee-id', fullName: 'Иванов Иван' },
        item: { id: 'item-id', name: 'Круг', unit: 'шт.' },
      },
    ]);

    const movements = await service.listMbpMovements();

    expect(movements.map(({ type }) => type)).toEqual(['ISSUE', 'RECEIPT']);
    expect(movements[0].employee).toEqual({
      id: 'employee-id',
      fullName: 'Иванов Иван',
    });
    expect(movements[1].employee).toBeNull();
  });

  it('lists only shipment buyer fields without bank details', async () => {
    prisma.buyer.findMany.mockResolvedValue([]);

    await service.listShipmentBuyers();

    expect(prisma.buyer.findMany).toHaveBeenCalledWith({
      where: { deletedAt: null, isActive: true },
      orderBy: { name: 'asc' },
      select: {
        id: true,
        name: true,
        taxId: true,
        registrationCountry: true,
        address: true,
        contactPerson: true,
        email: true,
        phone: true,
      },
    });
  });

  it('hides non-cash shipment prices from storekeepers at the API layer', async () => {
    prisma.userRole.findFirst.mockResolvedValueOnce({ userId: operatorId });
    prisma.stockShipment.findMany.mockResolvedValueOnce([
      {
        id: 'cash-shipment',
        paymentMethod: 'CASH',
        totalAmount: new Prisma.Decimal(25),
        lines: [
          {
            id: 'cash-line',
            unitPrice: new Prisma.Decimal(5),
            lineTotal: new Prisma.Decimal(25),
          },
        ],
      },
      {
        id: 'cashless-shipment',
        paymentMethod: 'CASHLESS',
        totalAmount: new Prisma.Decimal(50),
        ttnVatAmount: new Prisma.Decimal(10),
        lines: [
          {
            id: 'cashless-line',
            unitPrice: new Prisma.Decimal(10),
            lineTotal: new Prisma.Decimal(50),
          },
        ],
      },
    ] as never);

    const shipments = await service.listShipments(operatorId);

    expect(shipments[0].totalAmount).toEqual(new Prisma.Decimal(25));
    expect(shipments[0].lines[0].lineTotal).toEqual(new Prisma.Decimal(25));
    expect(shipments[1].totalAmount).toBeNull();
    expect(shipments[1].ttnVatAmount).toBeNull();
    expect(shipments[1].lines[0].unitPrice).toBeNull();
    expect(shipments[1].lines[0].lineTotal).toBeNull();
  });

  it('saves trimmed TTN details on an existing shipment', async () => {
    prisma.stockShipment.findUnique.mockResolvedValue({ id: 'shipment-id' });
    prisma.stockShipment.update.mockResolvedValue({ id: 'shipment-id' });

    await service.updateShipmentTtnDetails('shipment-id', {
      ttnNumber: '  AB 000123 ',
      ttnShipperName: '  ООО Отправитель ',
      ttnLoadingPoint: ' Минск, склад ',
      vehicleNumber: ' 1234 AB-7 ',
      ttnPackageCount: 2,
      ttnGrossWeight: 125.5,
      ttnVatAmount: 25.5,
    });

    expect(prisma.stockShipment.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'shipment-id' },
        data: expect.objectContaining({
          ttnNumber: 'AB 000123',
          ttnShipperName: 'ООО Отправитель',
          ttnLoadingPoint: 'Минск, склад',
          vehicleNumber: '1234 AB-7',
          ttnPackageCount: 2,
          ttnGrossWeight: new Prisma.Decimal(125.5),
          ttnVatAmount: new Prisma.Decimal(25.5),
        }),
      }),
    );
  });

  it('lists minimal warehouse options for stock operations', async () => {
    prisma.stockWarehouse.findMany.mockResolvedValue([]);

    await service.listWarehouseOptions();

    expect(prisma.stockWarehouse.findMany).toHaveBeenCalledWith({
      where: { deletedAt: null },
      orderBy: { number: 'asc' },
      select: {
        id: true,
        number: true,
        storekeeperUserId: true,
        storekeeperName: true,
      },
    });
  });

  it('marks only positions exclusive to a storekeeper warehouse as manageable', async () => {
    prisma.userRole.findFirst.mockResolvedValueOnce({ userId: operatorId });
    prisma.stockWarehouse.findFirst.mockResolvedValueOnce({
      id: 'warehouse-id',
    });
    prisma.stockItem.findMany
      .mockResolvedValueOnce([{ id: 'local-item' }, { id: 'shared-item' }])
      .mockResolvedValueOnce([{ id: 'local-item' }]);

    const items = await service.listItems('category-id', operatorId);

    expect(items).toEqual([
      { id: 'local-item', canManage: true },
      { id: 'shared-item', canManage: false },
    ]);
    expect(prisma.stockItem.findMany).toHaveBeenLastCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          categoryId: 'category-id',
          AND: expect.any(Array),
        }),
        select: { id: true },
      }),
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
    const result = await service.receive(
      {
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
      },
      operatorId,
    );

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

  it('rejects storekeeper operations on unassigned warehouses', async () => {
    transaction.userRole.findFirst.mockResolvedValue({ userId: operatorId });
    transaction.stockWarehouse.findFirst.mockResolvedValueOnce(null);

    await expect(
      service.receive(
        {
          categoryId: 'category-id',
          name: 'Труба',
          unit: 'м',
          quantity: 1,
          attributes: {
            Марка: 'Сталь 20',
            Стандарт: 'ГОСТ 10704-91',
            Диаметр: '80',
          },
          attributeUnits: { Диаметр: 'мм' },
          supplierId: 'supplier-id',
          deliveryDate: '2026-07-12',
          warehouseId: 'other-warehouse-id',
        },
        operatorId,
      ),
    ).rejects.toBeInstanceOf(ForbiddenException);

    expect(transaction.stockBalance.upsert).not.toHaveBeenCalled();
    expect(transaction.stockReceipt.create).not.toHaveBeenCalled();
  });

  it('receives multiple lines with the same invoice details atomically', async () => {
    const result = await service.receive(
      {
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
      },
      operatorId,
    );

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

    await service.receive(
      {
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
      },
      operatorId,
    );

    expect(transaction.stockItem.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'existing-item-id' },
        data: { quantity: { increment: new Prisma.Decimal(3) } },
      }),
    );
    expect(transaction.stockItem.upsert).not.toHaveBeenCalled();
  });

  it('decreases warehouse and total balances in the stock issue transaction', async () => {
    const result = await service.issue(
      {
        itemId: 'item-id',
        warehouseId: 'warehouse-id',
        quantity: 2.5,
        reason: 'Отгрузка заказчику',
        documentNumber: 'УПД-17',
      },
      operatorId,
    );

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
      service.issue(
        {
          itemId: 'item-id',
          warehouseId: 'warehouse-id',
          quantity: 2,
        },
        operatorId,
      ),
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

    const result = await service.createShipment(
      {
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
        documents: [
          {
            type: 'WAYBILL',
            number: 'ТН-41',
            documentDate: '2026-12-22',
          },
        ],
      },
      operatorId,
    );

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
              expect.objectContaining({
                type: 'WAYBILL',
                number: 'ТН-41',
                documentDate: new Date('2026-12-22T00:00:00.000Z'),
              }),
            ],
          },
        }),
      }),
    );
  });

  it('allows an accountant to create a shipment without pricing it yet', async () => {
    transaction.stockItem.findMany.mockResolvedValueOnce([
      {
        id: 'item-id',
        name: 'Труба',
        unit: 'м',
        attributes: {},
        attributeUnits: {},
      },
    ]);
    transaction.stockShipment.create.mockResolvedValueOnce({
      id: 'shipment-id',
      totalAmount: null,
    });

    await service.createShipment(
      {
        shipmentDate: '2026-12-23',
        counterpartyType: 'LEGAL_ENTITY',
        buyerId: 'buyer-id',
        warehouseId: 'warehouse-id',
        lines: [{ itemId: 'item-id', quantity: 2 }],
      },
      operatorId,
    );

    expect(transaction.stockShipment.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          totalAmount: null,
          lines: {
            create: [
              expect.objectContaining({
                unitPrice: null,
                lineTotal: null,
              }),
            ],
          },
        }),
      }),
    );
  });

  it('rejects non-cash shipments created by storekeepers', async () => {
    transaction.userRole.findFirst.mockResolvedValue({
      userId: operatorId,
    });

    await expect(
      service.createShipment(
        {
          shipmentDate: '2026-12-23',
          counterpartyType: 'LEGAL_ENTITY',
          buyerId: 'buyer-id',
          warehouseId: 'warehouse-id',
          paymentMethod: 'CASHLESS',
          lines: [{ itemId: 'item-id', quantity: 2 }],
        },
        operatorId,
      ),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.stockShipment.create).not.toHaveBeenCalled();
  });

  it('allows storekeepers to save shipments without prices', async () => {
    transaction.userRole.findFirst.mockResolvedValue({
      userId: operatorId,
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
    transaction.stockShipment.create.mockResolvedValueOnce({
      id: 'shipment-id',
      totalAmount: null,
    });

    await service.createShipment(
      {
        shipmentDate: '2026-12-23',
        counterpartyType: 'LEGAL_ENTITY',
        buyerId: 'buyer-id',
        warehouseId: 'warehouse-id',
        paymentMethod: 'CASH',
        lines: [{ itemId: 'item-id', quantity: 2 }],
      },
      operatorId,
    );

    expect(transaction.stockShipment.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          paymentMethod: 'CASH',
          totalAmount: null,
          lines: {
            create: [
              expect.objectContaining({
                itemId: 'item-id',
                quantity: new Prisma.Decimal(2),
                unitPrice: null,
                lineTotal: null,
              }),
            ],
          },
        }),
      }),
    );
  });

  it('prices all shipment lines and rounds each line before calculating the total', async () => {
    transaction.stockShipment.findUnique.mockResolvedValueOnce({
      id: 'shipment-id',
      totalAmount: null,
      lines: [
        { id: 'line-one', quantity: new Prisma.Decimal(3) },
        { id: 'line-two', quantity: new Prisma.Decimal(1.5) },
      ],
    });

    await service.priceShipment('shipment-id', {
      lines: [
        { id: 'line-one', unitPrice: 2.3456 },
        { id: 'line-two', unitPrice: 10.1256 },
      ],
    });

    expect(transaction.stockShipmentLine.update).toHaveBeenNthCalledWith(1, {
      where: { id: 'line-one' },
      data: {
        unitPrice: new Prisma.Decimal(2.3456),
        lineTotal: new Prisma.Decimal(7.04),
      },
    });
    expect(transaction.stockShipmentLine.update).toHaveBeenNthCalledWith(2, {
      where: { id: 'line-two' },
      data: {
        unitPrice: new Prisma.Decimal(10.1256),
        lineTotal: new Prisma.Decimal(15.19),
      },
    });
    expect(transaction.stockShipment.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'shipment-id' },
        data: { totalAmount: new Prisma.Decimal(22.23) },
      }),
    );
  });

  it('marks a shipment as shipped only when every checked quantity matches', async () => {
    transaction.userRole.findFirst.mockResolvedValue({
      userId: operatorId,
    });
    transaction.stockShipment.findUnique.mockResolvedValueOnce({
      id: 'shipment-id',
      status: 'WAITING_STOREKEEPER',
      warehouseId: 'warehouse-id',
      paymentMethod: 'CASH',
      lines: [
        { id: 'line-one', quantity: new Prisma.Decimal(2) },
        { id: 'line-two', quantity: new Prisma.Decimal(1.5) },
      ],
    });

    await service.confirmShipment(
      'shipment-id',
      {
        action: 'SHIP',
        lines: [
          { id: 'line-one', actualQuantity: 2, checked: true },
          { id: 'line-two', actualQuantity: 1.5, checked: true },
        ],
      },
      operatorId,
    );

    expect(transaction.stockShipmentLine.update).toHaveBeenCalledTimes(2);
    expect(transaction.stockShipmentLine.update).toHaveBeenCalledWith({
      where: { id: 'line-one' },
      data: { checkedQuantity: new Prisma.Decimal(2), isChecked: true },
    });
    expect(transaction.stockShipment.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'shipment-id' },
        data: { status: 'SHIPPED' },
      }),
    );
  });

  it('creates a correction request when checked quantities differ', async () => {
    transaction.userRole.findFirst.mockResolvedValue({
      userId: operatorId,
    });
    transaction.stockShipment.findUnique.mockResolvedValueOnce({
      id: 'shipment-id',
      status: 'WAITING_STOREKEEPER',
      warehouseId: 'warehouse-id',
      paymentMethod: 'CASH',
      lines: [{ id: 'line-one', quantity: new Prisma.Decimal(2) }],
    });

    await service.confirmShipment(
      'shipment-id',
      {
        action: 'REQUEST_CORRECTION',
        lines: [{ id: 'line-one', actualQuantity: 1, checked: true }],
      },
      operatorId,
    );

    expect(transaction.stockShipmentLine.update).toHaveBeenCalledWith({
      where: { id: 'line-one' },
      data: { checkedQuantity: new Prisma.Decimal(1), isChecked: true },
    });
    expect(transaction.stockShipment.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: { status: 'CORRECTION_REQUESTED' },
      }),
    );
  });

  it('does not return cashless prices in a storekeeper confirmation response', async () => {
    transaction.userRole.findFirst.mockResolvedValue({
      userId: operatorId,
    });
    transaction.stockShipment.findUnique.mockResolvedValueOnce({
      id: 'shipment-id',
      status: 'WAITING_STOREKEEPER',
      warehouseId: 'warehouse-id',
      paymentMethod: 'CASHLESS',
      lines: [{ id: 'line-one', quantity: new Prisma.Decimal(2) }],
    });
    transaction.stockShipment.update.mockResolvedValueOnce({
      id: 'shipment-id',
      totalAmount: new Prisma.Decimal(10),
      lines: [
        {
          id: 'line-one',
          unitPrice: new Prisma.Decimal(5),
          lineTotal: new Prisma.Decimal(10),
        },
      ],
    });

    const result = await service.confirmShipment(
      'shipment-id',
      {
        action: 'SHIP',
        lines: [{ id: 'line-one', actualQuantity: 2, checked: true }],
      },
      operatorId,
    );

    expect(result.totalAmount).toBeNull();
    expect(result.lines[0].unitPrice).toBeNull();
    expect(result.lines[0].lineTotal).toBeNull();
  });

  it('rejects shipped confirmation when any quantity differs', async () => {
    transaction.userRole.findFirst.mockResolvedValue({
      userId: operatorId,
    });
    transaction.stockShipment.findUnique.mockResolvedValueOnce({
      id: 'shipment-id',
      status: 'WAITING_STOREKEEPER',
      warehouseId: 'warehouse-id',
      lines: [{ id: 'line-one', quantity: new Prisma.Decimal(2) }],
    });

    await expect(
      service.confirmShipment(
        'shipment-id',
        {
          action: 'SHIP',
          lines: [{ id: 'line-one', actualQuantity: 1, checked: true }],
        },
        operatorId,
      ),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.stockShipmentLine.update).not.toHaveBeenCalled();
    expect(transaction.stockShipment.update).not.toHaveBeenCalled();
  });

  it('prevents non-storekeepers from confirming warehouse shipments', async () => {
    transaction.stockShipment.findUnique.mockResolvedValueOnce({
      id: 'shipment-id',
      status: 'WAITING_STOREKEEPER',
      warehouseId: 'warehouse-id',
      lines: [{ id: 'line-one', quantity: new Prisma.Decimal(2) }],
    });
    transaction.userRole.findFirst.mockResolvedValueOnce(null);

    await expect(
      service.confirmShipment(
        'shipment-id',
        {
          action: 'SHIP',
          lines: [{ id: 'line-one', actualQuantity: 2, checked: true }],
        },
        operatorId,
      ),
    ).rejects.toBeInstanceOf(ForbiddenException);

    expect(transaction.stockShipmentLine.update).not.toHaveBeenCalled();
    expect(transaction.stockShipment.update).not.toHaveBeenCalled();
  });

  it('does not overwrite prices on an already evaluated shipment', async () => {
    transaction.stockShipment.findUnique.mockResolvedValueOnce({
      id: 'shipment-id',
      totalAmount: new Prisma.Decimal(20),
      lines: [{ id: 'line-one', quantity: new Prisma.Decimal(1) }],
    });

    await expect(
      service.priceShipment('shipment-id', {
        lines: [{ id: 'line-one', unitPrice: 25 }],
      }),
    ).rejects.toBeInstanceOf(ConflictException);

    expect(transaction.stockShipmentLine.update).not.toHaveBeenCalled();
    expect(transaction.stockShipment.update).not.toHaveBeenCalled();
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
      service.createShipment(
        {
          shipmentDate: '2026-12-23',
          counterpartyType: 'INDIVIDUAL',
          buyerId: 'buyer-id',
          warehouseId: 'warehouse-id',
          lines: [{ itemId: 'item-id', quantity: 1, unitPrice: 0 }],
        },
        operatorId,
      ),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.stockShipment.create).not.toHaveBeenCalled();
    expect(transaction.stockItem.updateMany).not.toHaveBeenCalled();
  });

  it('updates shipment details and rebalances stock in the same transaction', async () => {
    transaction.stockShipment.findUnique.mockResolvedValue({
      warehouseId: 'warehouse-id',
      status: 'CORRECTION_REQUESTED',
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

    await service.updateShipment(
      'shipment-id',
      {
        shipmentDate: '2026-12-24',
        counterpartyType: 'LEGAL_ENTITY',
        buyerId: 'buyer-id',
        warehouseId: 'warehouse-id',
        lines: [{ itemId: 'item-id', quantity: 2, unitPrice: 10 }],
        documents: [
          {
            type: 'WAYBILL',
            number: 'ТН-42',
            documentDate: '2026-12-24',
          },
        ],
      },
      operatorId,
    );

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
          status: 'WAITING_STOREKEEPER',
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

    await expect(
      service.removeShipment('shipment-id', operatorId),
    ).resolves.toEqual({ deleted: true });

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
      service.receive(
        {
          categoryId: 'category-id',
          name: 'Труба',
          unit: 'м',
          quantity: 1,
          attributes: { diameter: null },
          supplierId: 'supplier-id',
          deliveryDate: '2026-07-12',
          warehouseId: 'warehouse-id',
        },
        operatorId,
      ),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('creates products with optional parameter units and a zero default quantity', async () => {
    transaction.stockItem.findUnique.mockResolvedValue({ id: 'item-id' });

    await service.createItem(
      'category-id',
      {
        name: 'Труба',
        unit: 'м',
        attributes: {
          'марка стали': 'Сталь 20',
          'стандарт / гост': 'ГОСТ 10704-91',
          diameter: '80',
        },
        attributeUnits: { diameter: 'мм' },
      },
      operatorId,
    );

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

    await service.createItem(
      'category-id',
      {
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
      },
      operatorId,
    );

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

  it('creates a zero-balance position on the assigned storekeeper warehouse', async () => {
    prisma.userRole.findFirst.mockResolvedValueOnce({ userId: operatorId });
    prisma.stockWarehouse.findFirst.mockResolvedValueOnce({
      id: 'warehouse-id',
    });
    transaction.userRole.findFirst.mockResolvedValueOnce({
      userId: operatorId,
    });
    transaction.stockWarehouse.findFirst.mockResolvedValueOnce({
      id: 'warehouse-id',
    });

    await service.createItem(
      'category-id',
      {
        name: 'Труба',
        unit: 'м',
        quantity: 0,
        initialWarehouseId: 'warehouse-id',
        attributes: {
          Марка: 'Сталь 20',
          Стандарт: 'ГОСТ 10704-91',
          Диаметр: '80',
        },
        attributeUnits: { Диаметр: 'мм' },
      },
      operatorId,
    );

    expect(transaction.stockBalance.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: {
          itemId: 'item-id',
          warehouseId: 'warehouse-id',
          quantity: new Prisma.Decimal(0),
        },
      }),
    );
  });

  it('rejects a second catalog item with the same normalized parameters', async () => {
    prisma.stockItem.findMany.mockResolvedValueOnce([{ id: 'existing-id' }]);

    await expect(
      service.createItem(
        'category-id',
        {
          name: 'Альтернативное название',
          unit: 'м',
          attributes: {
            Марка: 'сталь 20',
            Стандарт: 'гост 10704-91',
            Диаметр: '80.0',
          },
          attributeUnits: { Диаметр: 'мм' },
        },
        operatorId,
      ),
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

    await service.updateItem('item-id', { name: 'Труба стальная' }, operatorId);

    expect(prisma.stockItem.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Труба стальная',
          attributeUnits: { Диаметр: 'мм' },
        }),
      }),
    );
  });

  it('prevents storekeepers from editing positions shared with another warehouse', async () => {
    prisma.userRole.findFirst.mockResolvedValueOnce({ userId: operatorId });
    prisma.stockWarehouse.findFirst.mockResolvedValueOnce({
      id: 'warehouse-id',
    });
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
    prisma.stockItem.findFirst.mockResolvedValueOnce(null);

    await expect(
      service.updateItem('item-id', { name: 'Труба стальная' }, operatorId),
    ).rejects.toBeInstanceOf(ForbiddenException);

    expect(prisma.stockItem.update).not.toHaveBeenCalled();
  });

  it('prevents deleting products that have stock or receipt history', async () => {
    prisma.stockItem.findUnique.mockResolvedValue({
      id: 'item-id',
      quantity: new Prisma.Decimal(1),
      _count: { receipts: 1, balances: 1 },
    });

    await expect(
      service.removeItem('item-id', operatorId),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(prisma.stockItem.delete).not.toHaveBeenCalled();
  });

  it('prevents deleting products referenced by shipments', async () => {
    prisma.stockItem.findUnique.mockResolvedValueOnce({
      id: 'item-id',
      quantity: new Prisma.Decimal(0),
      _count: { receipts: 0, balances: 0, shipmentLines: 1 },
    });

    await expect(
      service.removeItem('item-id', operatorId),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(prisma.stockItem.delete).not.toHaveBeenCalled();
  });

  it('allows a storekeeper to delete an unused zero-balance position at their warehouse', async () => {
    prisma.userRole.findFirst.mockResolvedValueOnce({ userId: operatorId });
    prisma.stockWarehouse.findFirst.mockResolvedValueOnce({
      id: 'warehouse-id',
    });
    prisma.stockItem.findUnique.mockResolvedValueOnce({
      id: 'item-id',
      quantity: new Prisma.Decimal(0),
      _count: { receipts: 0, balances: 1, issues: 0, shipmentLines: 0 },
    });
    prisma.stockItem.findFirst.mockResolvedValueOnce({ id: 'item-id' });

    await service.removeItem('item-id', operatorId);

    expect(transaction.stockBalance.deleteMany).toHaveBeenCalledWith({
      where: { itemId: 'item-id', warehouseId: 'warehouse-id' },
    });
    expect(transaction.stockItem.delete).toHaveBeenCalledWith({
      where: { id: 'item-id' },
    });
  });

  it('keeps warehouses that have shipment history', async () => {
    prisma.stockShipment.count.mockResolvedValueOnce(1);

    await expect(
      service.removeWarehouse('warehouse-id'),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(prisma.stockWarehouse.update).not.toHaveBeenCalled();
  });
});
