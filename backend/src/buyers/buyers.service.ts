import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateBuyerDto } from './dto/create-buyer.dto.js';
import { UpdateBuyerDto } from './dto/update-buyer.dto.js';

const buyerSelect = {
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
export class BuyersService {
  constructor(private readonly prisma: PrismaService) {}

  list() {
    return this.prisma.buyer.findMany({
      where: { deletedAt: null },
      orderBy: { name: 'asc' },
      select: buyerSelect,
    });
  }

  listArchive() {
    return this.prisma.buyer.findMany({
      where: { deletedAt: { not: null } },
      orderBy: { name: 'asc' },
      select: buyerSelect,
    });
  }

  async create(input: CreateBuyerDto) {
    const name = input.name.trim();
    if (!name)
      throw new BadRequestException('Укажите наименование покупателя.');
    try {
      return await this.prisma.buyer.create({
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
        select: buyerSelect,
      });
    } catch (error) {
      this.throwForDuplicateTaxId(error);
      throw error;
    }
  }

  async update(id: string, input: UpdateBuyerDto) {
    if (Object.values(input).every((value) => value === undefined)) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    if (input.name !== undefined && !input.name.trim()) {
      throw new BadRequestException('Укажите наименование покупателя.');
    }

    await this.ensureBuyerExists(id);
    try {
      return await this.prisma.buyer.update({
        where: { id },
        data: {
          ...(input.name === undefined ? {} : { name: input.name.trim() }),
          ...(input.taxId === undefined
            ? {}
            : { taxId: nullableText(input.taxId) }),
          ...(input.registrationCountry === undefined
            ? {}
            : { registrationCountry: input.registrationCountry }),
          ...(input.isActive === undefined ? {} : { isActive: input.isActive }),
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
        select: buyerSelect,
      });
    } catch (error) {
      this.throwForDuplicateTaxId(error);
      throw error;
    }
  }

  async remove(id: string) {
    await this.ensureBuyerExists(id);
    await this.prisma.buyer.update({
      where: { id },
      data: { deletedAt: new Date(), taxId: null },
      select: { id: true },
    });
    return { deleted: true };
  }

  async restore(id: string) {
    const result = await this.prisma.buyer.updateMany({
      where: { id, deletedAt: { not: null } },
      data: { deletedAt: null },
    });
    if (result.count !== 1) {
      throw new NotFoundException('Покупатель в архиве не найден.');
    }
    return { restored: true };
  }

  private async ensureBuyerExists(id: string) {
    const buyer = await this.prisma.buyer.findFirst({
      where: { id, deletedAt: null },
      select: { id: true },
    });
    if (!buyer) throw new NotFoundException('Покупатель не найден.');
  }

  private throwForDuplicateTaxId(error: unknown): void {
    if (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === 'P2002'
    ) {
      throw new ConflictException('Покупатель с таким УНП/ИНН уже существует.');
    }
  }
}
