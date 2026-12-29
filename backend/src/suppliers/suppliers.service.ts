import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateSupplierDto } from './dto/create-supplier.dto.js';
import { UpdateSupplierDto } from './dto/update-supplier.dto.js';

const supplierSelect = {
  id: true,
  name: true,
  taxId: true,
  registrationCountry: true,
  address: true,
  contactPerson: true,
  email: true,
  phone: true,
  bankName: true,
  bankAccount: true,
  bankBic: true,
  isActive: true,
  createdAt: true,
  updatedAt: true,
} as const;

const nullableText = (value: string | null | undefined) => {
  if (value === undefined || value === null) return null;
  return value.trim() || null;
};

@Injectable()
export class SuppliersService {
  constructor(private readonly prisma: PrismaService) {}

  list() {
    return this.prisma.supplier.findMany({
      where: { deletedAt: null },
      orderBy: { name: 'asc' },
      select: supplierSelect,
    });
  }

  listArchive() {
    return this.prisma.supplier.findMany({
      where: { deletedAt: { not: null } },
      orderBy: { name: 'asc' },
      select: supplierSelect,
    });
  }

  async create(input: CreateSupplierDto) {
    const name = input.name.trim();
    if (!name) throw new BadRequestException('Укажите наименование поставщика.');
    try {
      return await this.prisma.supplier.create({
        data: {
          name,
          taxId: nullableText(input.taxId),
          registrationCountry: input.registrationCountry ?? 'RB',
          isActive: input.isActive ?? true,
          address: nullableText(input.address),
          contactPerson: nullableText(input.contactPerson),
          email: nullableText(input.email)?.toLowerCase() ?? null,
          phone: nullableText(input.phone),
          bankName: nullableText(input.bankName),
          bankAccount: nullableText(input.bankAccount),
          bankBic: nullableText(input.bankBic),
        },
        select: supplierSelect,
      });
    } catch (error) {
      this.throwForDuplicateTaxId(error);
      throw error;
    }
  }

  async update(id: string, input: UpdateSupplierDto) {
    if (Object.values(input).every((value) => value === undefined)) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    if (input.name !== undefined && !input.name.trim()) {
      throw new BadRequestException('Укажите наименование поставщика.');
    }

    await this.ensureSupplierExists(id);
    try {
      return await this.prisma.supplier.update({
        where: { id },
        data: {
          ...(input.name === undefined ? {} : { name: input.name.trim() }),
          ...(input.taxId === undefined
            ? {}
            : { taxId: nullableText(input.taxId) }),
          ...(input.registrationCountry === undefined
            ? {}
            : { registrationCountry: input.registrationCountry }),
          ...(input.isActive === undefined
            ? {}
            : { isActive: input.isActive }),
          ...(input.address === undefined
            ? {}
            : { address: nullableText(input.address) }),
          ...(input.contactPerson === undefined
            ? {}
            : { contactPerson: nullableText(input.contactPerson) }),
          ...(input.email === undefined
            ? {}
            : { email: nullableText(input.email)?.toLowerCase() ?? null }),
          ...(input.phone === undefined
            ? {}
            : { phone: nullableText(input.phone) }),
          ...(input.bankName === undefined
            ? {}
            : { bankName: nullableText(input.bankName) }),
          ...(input.bankAccount === undefined
            ? {}
            : { bankAccount: nullableText(input.bankAccount) }),
          ...(input.bankBic === undefined
            ? {}
            : { bankBic: nullableText(input.bankBic) }),
        },
        select: supplierSelect,
      });
    } catch (error) {
      this.throwForDuplicateTaxId(error);
      throw error;
    }
  }

  async remove(id: string) {
    await this.ensureSupplierExists(id);
    await this.prisma.supplier.update({
      where: { id },
      data: { deletedAt: new Date(), taxId: null },
      select: { id: true },
    });
    return { deleted: true };
  }

  async restore(id: string) {
    const result = await this.prisma.supplier.updateMany({
      where: { id, deletedAt: { not: null } },
      data: { deletedAt: null },
    });
    if (result.count !== 1) {
      throw new NotFoundException('Поставщик в архиве не найден.');
    }
    return { restored: true };
  }

  private async ensureSupplierExists(id: string) {
    const supplier = await this.prisma.supplier.findFirst({
      where: { id, deletedAt: null },
      select: { id: true },
    });
    if (!supplier) throw new NotFoundException('Поставщик не найден.');
  }

  private throwForDuplicateTaxId(error: unknown): void {
    if (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === 'P2002'
    ) {
      throw new ConflictException('Поставщик с таким УНП/ИНН уже существует.');
    }
  }
}
