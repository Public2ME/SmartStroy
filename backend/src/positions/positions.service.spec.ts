import { BadRequestException, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { PositionsService } from './positions.service.js';

describe('PositionsService', () => {
  const prisma = {
    positionCategory: {
      findMany: vi.fn(),
      create: vi.fn(),
      findFirst: vi.fn(),
      update: vi.fn(),
    },
    positionItem: {
      findMany: vi.fn(),
      count: vi.fn(),
      create: vi.fn(),
      findFirst: vi.fn(),
      updateMany: vi.fn(),
    },
    positionPrice: {
      deleteMany: vi.fn(),
      createMany: vi.fn(),
    },
    $transaction: vi.fn(),
  };
  const transaction = {
    positionItem: {
      update: vi.fn(),
      findUniqueOrThrow: vi.fn(),
    },
    positionPrice: {
      deleteMany: vi.fn(),
      createMany: vi.fn(),
      updateMany: vi.fn(),
    },
  };
  const service = new PositionsService(prisma as unknown as PrismaService);

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('lists active categories alphabetically', async () => {
    prisma.positionCategory.findMany.mockResolvedValue([]);

    await service.list();

    expect(prisma.positionCategory.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { deletedAt: null },
        orderBy: { name: 'asc' },
      }),
    );
  });

  it('lists paginated items from a category and its subcategories', async () => {
    prisma.positionCategory.findFirst.mockResolvedValue({ id: 'category-id' });
    prisma.positionItem.findMany.mockResolvedValue([]);
    prisma.positionItem.count.mockResolvedValue(0);

    await expect(
      service.listItems('category-id', {
        offset: 10,
        limit: 20,
        search: '  труба  ',
      }),
    ).resolves.toEqual({ items: [], total: 0, offset: 10, limit: 20 });

    expect(prisma.positionItem.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          deletedAt: null,
          category: {
            OR: [{ id: 'category-id' }, { parentId: 'category-id' }],
          },
          name: { contains: 'труба', mode: 'insensitive' },
        },
        skip: 10,
        take: 20,
      }),
    );
  });

  it('creates a position with validated price data under its category', async () => {
    prisma.positionCategory.findFirst.mockResolvedValue({ id: 'category-id' });
    prisma.positionItem.create.mockResolvedValue({ id: 'item-id' });

    await service.createItem('category-id', {
      name: '  Арматура Ø12  ',
      unit: 'т',
      attributes: { diameterMm: 12 },
      prices: [
        {
          unit: 'м',
          currency: 'BYN',
          amount: '2500.00',
          amountWithoutVat: '2083.33',
        },
      ],
    });

    expect(prisma.positionItem.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          categoryId: 'category-id',
          name: 'Арматура Ø12',
          unit: 'т',
          attributes: { diameterMm: 12 },
          prices: {
            create: [
              expect.objectContaining({
                unit: 'т',
                currency: 'BYN',
                amount: '2500.00',
                amountWithoutVat: '2083.33',
              }),
            ],
          },
        }),
      }),
    );
  });

  it('rejects price ranges where the minimum exceeds the maximum', async () => {
    prisma.positionCategory.findFirst.mockResolvedValue({ id: 'category-id' });
    prisma.positionItem.create.mockClear();

    await expect(
      service.createItem('category-id', {
        name: 'Арматура',
        unit: 'т',
        prices: [
          {
            unit: 'т',
            currency: 'BYN',
            amount: '100',
            minAmount: '150',
            maxAmount: '120',
          },
        ],
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(prisma.positionItem.create).not.toHaveBeenCalled();
  });

  it('updates position and replaces price rows atomically', async () => {
    prisma.positionCategory.findFirst.mockResolvedValue({ id: 'category-id' });
    prisma.positionItem.findFirst.mockResolvedValue({
      id: 'item-id',
      unit: 'т',
    });
    transaction.positionItem.findUniqueOrThrow.mockResolvedValue({
      id: 'item-id',
    });
    prisma.$transaction.mockImplementation(
      async (callback: (tx: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
    );

    await service.updateItem('category-id', 'item-id', {
      name: 'Новое название',
      prices: [{ currency: 'BYN', amount: '3200.00' }],
    });

    expect(transaction.positionItem.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'item-id' },
        data: expect.objectContaining({ name: 'Новое название' }),
      }),
    );
    expect(transaction.positionPrice.deleteMany).toHaveBeenCalledWith({
      where: { itemId: 'item-id' },
    });
    expect(transaction.positionPrice.createMany).toHaveBeenCalledWith({
      data: [
        expect.objectContaining({
          itemId: 'item-id',
          unit: 'т',
          amount: '3200.00',
          currency: 'BYN',
        }),
      ],
    });
  });

  it('updates existing price units when the item unit changes', async () => {
    prisma.positionCategory.findFirst.mockResolvedValue({ id: 'category-id' });
    prisma.positionItem.findFirst.mockResolvedValue({
      id: 'item-id',
      unit: 'т',
    });
    transaction.positionItem.findUniqueOrThrow.mockResolvedValue({
      id: 'item-id',
    });
    prisma.$transaction.mockImplementation(
      async (callback: (tx: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
    );

    await service.updateItem('category-id', 'item-id', { unit: 'м' });

    expect(transaction.positionPrice.updateMany).toHaveBeenCalledWith({
      where: { itemId: 'item-id' },
      data: { unit: 'м' },
    });
  });

  it('soft-deletes a position only within the requested category tree', async () => {
    prisma.positionCategory.findFirst.mockResolvedValue({ id: 'category-id' });
    prisma.positionItem.findFirst.mockResolvedValue({ id: 'item-id' });
    prisma.positionItem.updateMany.mockResolvedValue({ count: 1 });

    await expect(service.removeItem('category-id', 'item-id')).resolves.toEqual(
      { deleted: true },
    );
    expect(prisma.positionItem.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          id: 'item-id',
          category: {
            OR: [{ id: 'category-id' }, { parentId: 'category-id' }],
          },
        }),
      }),
    );
  });

  it('trims category fields when creating', async () => {
    prisma.positionCategory.create.mockResolvedValue({ id: 'category-id' });

    await service.create({
      name: '  Арматура  ',
      description: '  Прокат  ',
      iconKey: 'construction',
    });

    expect(prisma.positionCategory.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: {
          name: 'Арматура',
          description: 'Прокат',
          iconKey: 'construction',
        },
      }),
    );
  });

  it('rejects a whitespace-only category name', async () => {
    await expect(
      service.create({
        name: '   ',
        description: '',
        iconKey: 'category',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(prisma.positionCategory.create).not.toHaveBeenCalled();
  });

  it('rejects empty updates', async () => {
    await expect(service.update('category-id', {})).rejects.toBeInstanceOf(
      BadRequestException,
    );
    expect(prisma.positionCategory.findFirst).not.toHaveBeenCalled();
  });

  it('rejects a whitespace-only updated name', async () => {
    await expect(
      service.update('category-id', { name: '   ' }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(prisma.positionCategory.findFirst).not.toHaveBeenCalled();
  });

  it('does not update a deleted or missing category', async () => {
    prisma.positionCategory.findFirst.mockResolvedValue(null);

    await expect(
      service.update('category-id', { name: 'Новое название' }),
    ).rejects.toBeInstanceOf(NotFoundException);
    expect(prisma.positionCategory.update).not.toHaveBeenCalled();
  });

  it('soft-deletes active categories', async () => {
    prisma.positionCategory.findFirst.mockResolvedValue({ id: 'category-id' });
    prisma.positionCategory.update.mockResolvedValue({ id: 'category-id' });

    await expect(service.remove('category-id')).resolves.toEqual({
      deleted: true,
    });
    expect(prisma.positionCategory.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'category-id' },
        data: expect.objectContaining({ deletedAt: expect.any(Date) }),
      }),
    );
  });
});
