import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import * as argon2 from 'argon2';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateUserDto } from './dto/create-user.dto.js';
import { UpdateUserDto } from './dto/update-user.dto.js';

const userListSelect = {
  id: true,
  email: true,
  fullName: true,
  isActive: true,
  accountType: true,
  companyName: true,
  taxId: true,
  registrationCountry: true,
  phone: true,
  createdAt: true,
  roles: {
    select: {
      role: { select: { code: true, name: true } },
    },
  },
} as const;

type UserListRecord = Prisma.UserGetPayload<{
  select: typeof userListSelect;
}>;

type DirectoryData = {
  name: string;
  taxId: string | null;
  registrationCountry: string;
  contactPerson: string;
  email: string;
  phone: string | null;
};

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async list() {
    const users = await this.prisma.user.findMany({
      where: { deletedAt: null },
      orderBy: { createdAt: 'desc' },
      select: userListSelect,
    });

    return users.map(({ roles, ...user }) => ({
      ...user,
      roles: roles.map(({ role }) => role),
    }));
  }

  async create(input: CreateUserDto) {
    try {
      return await this.prisma.$transaction(async (transaction) => {
        const user = await transaction.user.create({
          data: {
            email: input.email.trim().toLowerCase(),
            fullName: input.fullName.trim(),
            passwordHash: await argon2.hash(input.password, {
              type: argon2.argon2id,
            }),
            roles: {
              create: {
                role: { connect: { code: input.roleCode } },
              },
            },
          },
          select: userListSelect,
        });

        await this.syncDirectoryProfile(transaction, user, input.roleCode);
        return this.toManagedUser(user);
      });
    } catch (error) {
      this.throwForUserConflict(error);
      throw error;
    }
  }

  async update(userId: string, input: UpdateUserDto, actorId: string) {
    if (
      input.email === undefined &&
      input.fullName === undefined &&
      input.roleCode === undefined
    ) {
      throw new BadRequestException('Укажите данные для изменения.');
    }

    const existing = await this.prisma.user.findUnique({
      where: { id: userId, deletedAt: null },
      select: {
        id: true,
        roles: {
          select: { role: { select: { code: true } } },
        },
      },
    });
    if (!existing) {
      throw new NotFoundException('Пользователь не найден.');
    }

    const isAdmin = existing.roles.some(({ role }) => role.code === 'ADMIN');
    if (isAdmin && input.roleCode !== undefined) {
      if (userId === actorId) {
        throw new ConflictException(
          'Нельзя изменить собственную роль администратора.',
        );
      }

      const adminCount = await this.prisma.userRole.count({
        where: { role: { code: 'ADMIN' } },
      });
      if (adminCount <= 1) {
        throw new ConflictException(
          'Нельзя изменить роль последнего администратора.',
        );
      }
    }

    try {
      return await this.prisma.$transaction(async (transaction) => {
        const user = await transaction.user.update({
          where: { id: userId },
          data: {
            ...(input.email === undefined
              ? {}
              : { email: input.email.trim().toLowerCase() }),
            ...(input.fullName === undefined
              ? {}
              : { fullName: input.fullName.trim() }),
            ...(input.roleCode === undefined
              ? {}
              : {
                  roles: {
                    deleteMany: {},
                    create: {
                      role: { connect: { code: input.roleCode } },
                    },
                  },
                }),
          },
          select: userListSelect,
        });

        const previousRoleCode = existing.roles[0]?.role.code ?? '';
        const roleCode = input.roleCode ?? previousRoleCode;
        if (roleCode !== previousRoleCode) {
          await this.archivePreviousDirectoryProfile(
            transaction,
            userId,
            previousRoleCode,
            roleCode,
          );
          if (
            previousRoleCode === 'STOREKEEPER' &&
            roleCode !== 'STOREKEEPER'
          ) {
            await transaction.stockWarehouse.updateMany({
              where: { storekeeperUserId: userId },
              data: { storekeeperUserId: null },
            });
          }
        }
        await this.syncDirectoryProfile(transaction, user, roleCode);
        return this.toManagedUser(user);
      });
    } catch (error) {
      this.throwForUserConflict(error);
      throw error;
    }
  }

  async setActive(userId: string, isActive: boolean, actorId: string) {
    if (userId === actorId && !isActive) {
      throw new ConflictException(
        'Нельзя отключить собственную учётную запись.',
      );
    }

    const existing = await this.prisma.user.findUnique({
      where: { id: userId, deletedAt: null },
      select: {
        id: true,
        roles: { select: { role: { select: { code: true } } } },
      },
    });
    if (!existing) {
      throw new NotFoundException('Пользователь не найден.');
    }
    if (isActive && existing.roles.length === 0) {
      throw new ConflictException(
        'Сначала назначьте пользователю роль, затем активируйте доступ.',
      );
    }

    const user = await this.prisma.user.update({
      where: { id: userId },
      data: { isActive },
      select: userListSelect,
    });

    if (!isActive) {
      await this.prisma.refreshToken.updateMany({
        where: { userId, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    }

    return {
      ...user,
      roles: user.roles.map(({ role }) => role),
    };
  }

  private toManagedUser(user: UserListRecord) {
    return {
      ...user,
      roles: user.roles.map(({ role }) => role),
    };
  }

  private async syncDirectoryProfile(
    transaction: Prisma.TransactionClient,
    user: UserListRecord,
    roleCode: string,
  ): Promise<void> {
    if (roleCode !== 'SUPPLIER' && roleCode !== 'BUYER') return;

    const data: DirectoryData = {
      name: user.companyName?.trim() || user.fullName,
      taxId: user.taxId?.trim() || null,
      registrationCountry: user.registrationCountry,
      contactPerson: user.fullName,
      email: user.email,
      phone: user.phone?.trim() || null,
    };

    if (roleCode === 'SUPPLIER') {
      await this.syncSupplierProfile(transaction, user.id, data);
    } else {
      await this.syncBuyerProfile(transaction, user.id, data);
    }
  }

  private async archivePreviousDirectoryProfile(
    transaction: Prisma.TransactionClient,
    userId: string,
    previousRoleCode: string,
    nextRoleCode: string,
  ): Promise<void> {
    if (previousRoleCode === 'SUPPLIER' && nextRoleCode !== 'SUPPLIER') {
      await transaction.supplier.updateMany({
        where: { userId, deletedAt: null },
        data: { deletedAt: new Date(), taxId: null },
      });
    } else if (previousRoleCode === 'BUYER' && nextRoleCode !== 'BUYER') {
      await transaction.buyer.updateMany({
        where: { userId, deletedAt: null },
        data: { deletedAt: new Date(), taxId: null },
      });
    }
  }

  private async syncSupplierProfile(
    transaction: Prisma.TransactionClient,
    userId: string,
    data: DirectoryData,
  ): Promise<void> {
    const linked = await transaction.supplier.findUnique({
      where: { userId },
      select: { id: true },
    });
    const matchingTaxId = data.taxId
      ? await transaction.supplier.findUnique({
          where: { taxId: data.taxId },
          select: { id: true, userId: true },
        })
      : null;

    if (matchingTaxId && matchingTaxId.userId !== null) {
      if (matchingTaxId.userId !== userId) {
        throw new ConflictException(
          'Поставщик с таким УНП/ИНН уже связан с другой учетной записью.',
        );
      }
    }
    if (linked && matchingTaxId && linked.id !== matchingTaxId.id) {
      throw new ConflictException(
        'Учетная запись уже связана с другим поставщиком.',
      );
    }

    const recordId = linked?.id ?? matchingTaxId?.id;
    if (recordId) {
      await transaction.supplier.update({
        where: { id: recordId },
        data: { ...data, userId, deletedAt: null },
      });
    } else {
      await transaction.supplier.create({
        data: { ...data, userId },
      });
    }
  }

  private async syncBuyerProfile(
    transaction: Prisma.TransactionClient,
    userId: string,
    data: DirectoryData,
  ): Promise<void> {
    const linked = await transaction.buyer.findUnique({
      where: { userId },
      select: { id: true },
    });
    const matchingTaxId = data.taxId
      ? await transaction.buyer.findUnique({
          where: { taxId: data.taxId },
          select: { id: true, userId: true },
        })
      : null;

    if (matchingTaxId && matchingTaxId.userId !== null) {
      if (matchingTaxId.userId !== userId) {
        throw new ConflictException(
          'Покупатель с таким УНП/ИНН уже связан с другой учетной записью.',
        );
      }
    }
    if (linked && matchingTaxId && linked.id !== matchingTaxId.id) {
      throw new ConflictException(
        'Учетная запись уже связана с другим покупателем.',
      );
    }

    const recordId = linked?.id ?? matchingTaxId?.id;
    if (recordId) {
      await transaction.buyer.update({
        where: { id: recordId },
        data: { ...data, userId, deletedAt: null },
      });
    } else {
      await transaction.buyer.create({
        data: { ...data, userId },
      });
    }
  }

  private throwForUserConflict(error: unknown): void {
    if (
      !(error instanceof Prisma.PrismaClientKnownRequestError) ||
      error.code !== 'P2002'
    ) {
      return;
    }

    const target = error.meta?.target;
    if (
      Array.isArray(target) &&
      target.some((field) => String(field).includes('email'))
    ) {
      throw new ConflictException('Пользователь с таким email уже существует.');
    }

    throw new ConflictException(
      'Email или УНП/ИНН уже используется в справочниках.',
    );
  }
}
