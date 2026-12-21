import { NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { BuyersService } from './buyers.service.js';

describe('BuyersService', () => {
  const prisma = {
    buyer: {
      findMany: vi.fn(),
      create: vi.fn(),
      findFirst: vi.fn(),
      update: vi.fn(),
    },
  };
  const service = new BuyersService(prisma as unknown as PrismaService);

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('lists only active buyers alphabetically', async () => {
    prisma.buyer.findMany.mockResolvedValue([]);

    await service.list();

    expect(prisma.buyer.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { deletedAt: null },
        orderBy: { name: 'asc' },
      }),
    );
  });

  it('trims buyer fields and defaults country to Belarus', async () => {
    prisma.buyer.create.mockResolvedValue({ id: 'buyer-id' });

    await service.create({
      name: '  Покупатель  ',
      taxId: ' 123456789 ',
      email: 'BUYER@EXAMPLE.BY',
    });

    expect(prisma.buyer.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Покупатель',
          taxId: '123456789',
          registrationCountry: 'RB',
          email: 'buyer@example.by',
        }),
      }),
    );
  });

  it('rejects updates for a buyer that is not active', async () => {
    prisma.buyer.findFirst.mockResolvedValue(null);

    await expect(
      service.update('missing-id', { name: 'Новое имя' }),
    ).rejects.toBeInstanceOf(NotFoundException);
    expect(prisma.buyer.update).not.toHaveBeenCalled();
  });
});
