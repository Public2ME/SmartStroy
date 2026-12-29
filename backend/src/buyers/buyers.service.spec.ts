import { BadRequestException, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { BuyersService } from './buyers.service.js';

describe('BuyersService', () => {
  const prisma = {
    buyer: {
      findMany: vi.fn(),
      create: vi.fn(),
      findFirst: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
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

  it('lists archived buyers separately', async () => {
    prisma.buyer.findMany.mockResolvedValue([]);

    await service.listArchive();

    expect(prisma.buyer.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { deletedAt: { not: null } },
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
      bankName: '  Банк  ',
      bankAccount: ' BY00 9876 ',
      bankBic: ' BICBY22 ',
    });

    expect(prisma.buyer.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Покупатель',
          taxId: '123456789',
          registrationCountry: 'RB',
          email: 'buyer@example.by',
          bankName: 'Банк',
          bankAccount: 'BY00 9876',
          bankBic: 'BICBY22',
        }),
      }),
    );
  });

  it('rejects a buyer name that is blank after trimming', async () => {
    await expect(service.create({ name: '   ' })).rejects.toBeInstanceOf(
      BadRequestException,
    );
    expect(prisma.buyer.create).not.toHaveBeenCalled();
  });

  it('updates buyer bank details and allows clearing them', async () => {
    prisma.buyer.findFirst.mockResolvedValue({ id: 'buyer-id' });
    prisma.buyer.update.mockResolvedValue({ id: 'buyer-id' });

    await service.update('buyer-id', {
      bankName: '  ',
      bankAccount: ' BY00 1234 ',
      bankBic: ' BIC123 ',
    });

    expect(prisma.buyer.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: {
          bankName: null,
          bankAccount: 'BY00 1234',
          bankBic: 'BIC123',
        },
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

  it('updates buyer active status', async () => {
    prisma.buyer.findFirst.mockResolvedValue({ id: 'buyer-id' });
    prisma.buyer.update.mockResolvedValue({ id: 'buyer-id', isActive: false });

    await service.update('buyer-id', { isActive: false });

    expect(prisma.buyer.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'buyer-id' },
        data: { isActive: false },
      }),
    );
  });

  it('restores a buyer from the archive', async () => {
    prisma.buyer.updateMany.mockResolvedValue({ count: 1 });

    await expect(service.restore('buyer-id')).resolves.toEqual({
      restored: true,
    });
    expect(prisma.buyer.updateMany).toHaveBeenCalledWith({
      where: { id: 'buyer-id', deletedAt: { not: null } },
      data: { deletedAt: null },
    });
  });

  it('rejects a blank buyer name when updating', async () => {
    await expect(
      service.update('buyer-id', { name: '  ' }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(prisma.buyer.findFirst).not.toHaveBeenCalled();
  });
});
