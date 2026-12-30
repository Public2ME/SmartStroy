import { ConflictException } from '@nestjs/common';
import { Prisma, RetailStockStatus } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { RetailStockService } from './retail-stock.service.js';

describe('RetailStockService', () => {
  const transaction = {
    retailStockUnit: {
      findUnique: vi.fn(),
      findUniqueOrThrow: vi.fn(),
      updateMany: vi.fn(),
      update: vi.fn(),
    },
    stockWarehouse: { findFirst: vi.fn() },
    userRole: { findFirst: vi.fn() },
    retailShipment: {
      create: vi.fn(),
      findUniqueOrThrow: vi.fn(),
    },
    retailConsumable: {
      findUnique: vi.fn(),
      updateMany: vi.fn(),
    },
    retailConsumableMovement: { create: vi.fn() },
  };
  const prisma = {
    userRole: { findFirst: vi.fn() },
    $transaction: vi.fn(),
  };
  const service = new RetailStockService(prisma as unknown as PrismaService);
  const input = {
    shipmentDate: '2026-12-30',
    shippedLengthM: 4,
    remnantStatus: RetailStockStatus.REMNANT,
  } as const;

  beforeEach(() => {
    vi.clearAllMocks();
    prisma.userRole.findFirst.mockResolvedValue(null);
    prisma.$transaction.mockImplementation(
      async (callback: (tx: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
    );
    transaction.userRole.findFirst.mockResolvedValue(null);
    transaction.stockWarehouse.findFirst.mockResolvedValue({
      id: 'warehouse-id',
      storekeeperUserId: null,
    });
    transaction.retailStockUnit.findUnique.mockResolvedValue({
      id: 'unit-id',
      warehouseId: 'warehouse-id',
      remainingLengthM: new Prisma.Decimal(6),
      status: 'WHOLE',
    });
    transaction.retailStockUnit.updateMany.mockResolvedValue({ count: 1 });
    transaction.retailStockUnit.findUniqueOrThrow.mockResolvedValue({
      remainingLengthM: new Prisma.Decimal(2),
    });
    transaction.retailStockUnit.update.mockResolvedValue({ id: 'unit-id' });
    transaction.retailShipment.create.mockResolvedValue({ id: 'shipment-id' });
    transaction.retailShipment.findUniqueOrThrow.mockResolvedValue({
      id: 'shipment-id',
    });
    transaction.retailConsumable.findUnique.mockResolvedValue({
      id: 'oxygen-id',
    });
    transaction.retailConsumable.updateMany.mockResolvedValue({ count: 1 });
    transaction.retailConsumableMovement.create.mockResolvedValue({
      id: 'movement-id',
    });
  });

  it('records a partial cut and keeps the selected remnant status', async () => {
    await service.createShipment('unit-id', input, 'user-id');

    expect(transaction.retailStockUnit.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          id: 'unit-id',
          remainingLengthM: { gte: 4 },
        },
        data: { remainingLengthM: { decrement: 4 } },
      }),
    );
    expect(transaction.retailStockUnit.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: { status: 'REMNANT' },
      }),
    );
    expect(transaction.retailShipment.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          shippedLengthM: 4,
          remnantStatus: 'REMNANT',
        }),
      }),
    );
  });

  it('rejects a shipment longer than the current available piece', async () => {
    transaction.retailStockUnit.findUnique.mockResolvedValue({
      id: 'unit-id',
      warehouseId: 'warehouse-id',
      remainingLengthM: new Prisma.Decimal(3),
      status: 'WHOLE',
    });

    await expect(
      service.createShipment('unit-id', input, 'user-id'),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(transaction.retailStockUnit.updateMany).not.toHaveBeenCalled();
  });
});
