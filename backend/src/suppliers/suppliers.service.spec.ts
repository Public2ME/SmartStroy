import { NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { SuppliersService } from './suppliers.service.js';

describe('SuppliersService', () => {
  const prisma = {
    supplier: {
      findMany: vi.fn(),
      create: vi.fn(),
      findFirst: vi.fn(),
      update: vi.fn(),
    },
  };
  const service = new SuppliersService(prisma as unknown as PrismaService);

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('lists only active suppliers alphabetically', async () => {
    prisma.supplier.findMany.mockResolvedValue([]);

    await service.list();

    expect(prisma.supplier.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { deletedAt: null },
        orderBy: { name: 'asc' },
      }),
    );
  });

  it('trims fields and defaults the registration country to Belarus', async () => {
    prisma.supplier.create.mockResolvedValue({ id: 'supplier-id' });

    await service.create({
      name: '  Поставщик  ',
      taxId: '  ',
      email: 'SUPPLIER@EXAMPLE.BY',
      bankName: '  Банк развития  ',
      bankAccount: ' BY00 BANK 0000 ',
      bankBic: ' BANKBY2X ',
    });

    expect(prisma.supplier.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          name: 'Поставщик',
          taxId: null,
          registrationCountry: 'RB',
          email: 'supplier@example.by',
          bankName: 'Банк развития',
          bankAccount: 'BY00 BANK 0000',
          bankBic: 'BANKBY2X',
        }),
      }),
    );
  });

  it('updates supplier bank details and allows clearing them', async () => {
    prisma.supplier.findFirst.mockResolvedValue({ id: 'supplier-id' });
    prisma.supplier.update.mockResolvedValue({ id: 'supplier-id' });

    await service.update('supplier-id', {
      bankName: '  ',
      bankAccount: ' BY00 1234 ',
      bankBic: ' BIC123 ',
    });

    expect(prisma.supplier.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: {
          bankName: null,
          bankAccount: 'BY00 1234',
          bankBic: 'BIC123',
        },
      }),
    );
  });

  it('soft-deletes a supplier and releases its tax identifier', async () => {
    prisma.supplier.findFirst.mockResolvedValue({ id: 'supplier-id' });
    prisma.supplier.update.mockResolvedValue({ id: 'supplier-id' });

    await expect(service.remove('supplier-id')).resolves.toEqual({
      deleted: true,
    });
    expect(prisma.supplier.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'supplier-id' },
        data: expect.objectContaining({
          deletedAt: expect.any(Date),
          taxId: null,
        }),
      }),
    );
  });

  it('rejects updates for a supplier that is not active', async () => {
    prisma.supplier.findFirst.mockResolvedValue(null);

    await expect(
      service.update('missing-id', { name: 'Новое имя' }),
    ).rejects.toBeInstanceOf(NotFoundException);
    expect(prisma.supplier.update).not.toHaveBeenCalled();
  });
});
