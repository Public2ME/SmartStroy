import { ConflictException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { UsersService } from './users.service.js';

describe('UsersService', () => {
  const adminId = '00000000-0000-4000-8000-000000000001';
  const prisma = {
    user: {
      findUnique: vi.fn(),
      update: vi.fn(),
    },
    userRole: {
      count: vi.fn(),
    },
    $transaction: vi.fn(),
  };
  const transaction = {
    user: { update: vi.fn() },
    supplier: {
      findUnique: vi.fn(),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
    },
    buyer: {
      findUnique: vi.fn(),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
    },
    stockWarehouse: { updateMany: vi.fn() },
  };
  const service = new UsersService(prisma as unknown as PrismaService);

  beforeEach(() => {
    vi.clearAllMocks();
    prisma.$transaction.mockImplementation((operation) =>
      operation(transaction),
    );
    prisma.user.findUnique.mockResolvedValue({
      id: adminId,
      roles: [{ role: { code: 'ADMIN' } }],
    });
    prisma.userRole.count.mockResolvedValue(1);
  });

  it('prevents demoting the last administrator', async () => {
    await expect(
      service.update(
        adminId,
        { roleCode: 'SITE_MANAGER' },
        '00000000-0000-4000-8000-000000000002',
      ),
    ).rejects.toBeInstanceOf(ConflictException);

    expect(prisma.user.update).not.toHaveBeenCalled();
  });

  it('prevents an administrator from changing their own role', async () => {
    await expect(
      service.update(adminId, { roleCode: 'SITE_MANAGER' }, adminId),
    ).rejects.toBeInstanceOf(ConflictException);

    expect(prisma.userRole.count).not.toHaveBeenCalled();
    expect(prisma.user.update).not.toHaveBeenCalled();
  });

  it('does not activate an account until a role is assigned', async () => {
    prisma.user.findUnique.mockResolvedValueOnce({
      id: adminId,
      roles: [],
    });

    await expect(
      service.setActive(adminId, true, '00000000-0000-4000-8000-000000000002'),
    ).rejects.toBeInstanceOf(ConflictException);

    expect(prisma.user.update).not.toHaveBeenCalled();
  });

  it('unassigns warehouses when a user loses the storekeeper role', async () => {
    const userId = '00000000-0000-4000-8000-000000000005';
    prisma.user.findUnique.mockResolvedValueOnce({
      id: userId,
      roles: [{ role: { code: 'STOREKEEPER' } }],
    });
    transaction.user.update.mockResolvedValue({
      id: userId,
      email: 'user@example.by',
      fullName: 'Иван Иванов',
      isActive: true,
      accountType: 'INDIVIDUAL',
      companyName: null,
      taxId: null,
      registrationCountry: 'RB',
      phone: null,
      createdAt: new Date(),
      roles: [{ role: { code: 'ACCOUNTANT', name: 'Бухгалтер' } }],
    });

    await service.update(userId, { roleCode: 'ACCOUNTANT' }, adminId);

    expect(transaction.stockWarehouse.updateMany).toHaveBeenCalledWith({
      where: { storekeeperUserId: userId },
      data: { storekeeperUserId: null },
    });
  });

  it('creates a supplier directory entry when an admin assigns the supplier role', async () => {
    const userId = '00000000-0000-4000-8000-000000000003';
    prisma.user.findUnique.mockResolvedValueOnce({
      id: userId,
      roles: [{ role: { code: 'ACCOUNTANT' } }],
    });
    transaction.user.update.mockResolvedValue({
      id: userId,
      email: 'supplier@example.by',
      fullName: 'Иван Иванов',
      isActive: false,
      accountType: 'LEGAL_ENTITY',
      companyName: 'Поставщик ООО',
      taxId: '123456789',
      registrationCountry: 'RB',
      phone: '+375291234567',
      createdAt: new Date(),
      roles: [{ role: { code: 'SUPPLIER', name: 'Поставщик' } }],
    });
    transaction.supplier.findUnique.mockResolvedValue(null);
    transaction.supplier.create.mockResolvedValue({});

    await service.update(userId, { roleCode: 'SUPPLIER' }, adminId);

    expect(transaction.supplier.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          userId,
          name: 'Поставщик ООО',
          taxId: '123456789',
          contactPerson: 'Иван Иванов',
          email: 'supplier@example.by',
        }),
      }),
    );
    expect(transaction.buyer.create).not.toHaveBeenCalled();
  });

  it('creates a buyer directory entry when an admin assigns the buyer role', async () => {
    const userId = '00000000-0000-4000-8000-000000000004';
    prisma.user.findUnique.mockResolvedValueOnce({
      id: userId,
      roles: [{ role: { code: 'SUPPLIER' } }],
    });
    transaction.user.update.mockResolvedValue({
      id: userId,
      email: 'buyer@example.by',
      fullName: 'Петр Петров',
      isActive: false,
      accountType: 'LEGAL_ENTITY',
      companyName: 'Покупатель ООО',
      taxId: '987654321',
      registrationCountry: 'RU',
      phone: '+79161234567',
      createdAt: new Date(),
      roles: [{ role: { code: 'BUYER', name: 'Покупатель' } }],
    });
    transaction.buyer.findUnique.mockResolvedValue(null);
    transaction.buyer.create.mockResolvedValue({});

    await service.update(userId, { roleCode: 'BUYER' }, adminId);

    expect(transaction.supplier.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { userId, deletedAt: null },
        data: expect.objectContaining({
          deletedAt: expect.any(Date),
          taxId: null,
        }),
      }),
    );
    expect(transaction.buyer.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          userId,
          name: 'Покупатель ООО',
          taxId: '987654321',
          registrationCountry: 'RU',
          contactPerson: 'Петр Петров',
          email: 'buyer@example.by',
        }),
      }),
    );
    expect(transaction.supplier.create).not.toHaveBeenCalled();
  });
});
