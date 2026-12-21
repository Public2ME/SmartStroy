import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreatePositionCategoryDto } from './dto/create-position-category.dto.js';
import { CreatePositionItemDto } from './dto/create-position-item.dto.js';
import { ListPositionItemsDto } from './dto/list-position-items.dto.js';
import { PositionItemPriceDto } from './dto/position-item-price.dto.js';
import { UpdatePositionItemDto } from './dto/update-position-item.dto.js';
import { UpdatePositionCategoryDto } from './dto/update-position-category.dto.js';

const positionCategorySelect = {
  id: true,
  name: true,
  description: true,
  iconKey: true,
  parentId: true,
  createdAt: true,
  updatedAt: true,
} satisfies Prisma.PositionCategorySelect;

const positionItemSelect = {
  id: true,
  categoryId: true,
  category: { select: { name: true } },
  name: true,
  unit: true,
  sourceKind: true,
  sourceFile: true,
  attributes: true,
  prices: {
    orderBy: [{ currency: 'asc' }, { unit: 'asc' }],
    select: {
      id: true,
      unit: true,
      currency: true,
      amount: true,
      amountWithVat: true,
      amountWithoutVat: true,
      minAmount: true,
      maxAmount: true,
    },
  },
} satisfies Prisma.PositionItemSelect;

@Injectable()
export class PositionsService {
  constructor(private readonly prisma: PrismaService) {}

  list() {
    return this.prisma.positionCategory.findMany({
      where: { deletedAt: null },
      orderBy: { name: 'asc' },
      select: positionCategorySelect,
    });
  }

  async listItems(categoryId: string, query: ListPositionItemsDto) {
    await this.ensureCategoryExists(categoryId);
    const search = query.search?.trim();
    const where: Prisma.PositionItemWhereInput = {
      deletedAt: null,
      category: {
        OR: [{ id: categoryId }, { parentId: categoryId }],
      },
      ...(search ? { name: { contains: search, mode: 'insensitive' } } : {}),
    };
    const offset = query.offset ?? 0;
    const limit = query.limit ?? 50;

    const [items, total] = await Promise.all([
      this.prisma.positionItem.findMany({
        where,
        orderBy: [{ name: 'asc' }, { categoryId: 'asc' }],
        skip: offset,
        take: limit,
        select: positionItemSelect,
      }),
      this.prisma.positionItem.count({ where }),
    ]);

    return { items, total, offset, limit };
  }

  async createItem(categoryId: string, input: CreatePositionItemDto) {
    await this.ensureCategoryExists(categoryId);
    const name = input.name.trim();
    if (!name) throw new BadRequestException('Укажите название позиции.');
    const unit = this.nullableText(input.unit);

    return this.prisma.positionItem.create({
      data: {
        categoryId,
        name,
        unit,
        attributes: (input.attributes ?? {}) as Prisma.InputJsonValue,
        prices: {
          create: this.pricesData(input.prices ?? [], unit),
        },
      },
      select: positionItemSelect,
    });
  }

  async updateItem(
    categoryId: string,
    itemId: string,
    input: UpdatePositionItemDto,
  ) {
    if (Object.values(input).every((value) => value === undefined)) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    await this.ensureCategoryExists(categoryId);
    const itemWhere: Prisma.PositionItemWhereInput = {
      id: itemId,
      deletedAt: null,
      category: { OR: [{ id: categoryId }, { parentId: categoryId }] },
    };
    const item = await this.prisma.positionItem.findFirst({
      where: itemWhere,
      select: { id: true, unit: true },
    });
    if (!item) throw new NotFoundException('Позиция не найдена.');

    const name = input.name?.trim();
    if (input.name !== undefined && !name) {
      throw new BadRequestException('Укажите название позиции.');
    }
    const { prices, ...fields } = input;
    if (fields.categoryId !== undefined) {
      await this.ensureCategoryExists(fields.categoryId);
    }
    const unit =
      fields.unit === undefined ? item.unit : this.nullableText(fields.unit);
    const priceData =
      prices === undefined ? undefined : this.pricesData(prices, unit);
    if (fields.unit !== undefined && unit === null && prices === undefined) {
      throw new BadRequestException(
        'Удалите цены перед удалением единицы измерения.',
      );
    }

    return this.prisma.$transaction(async (transaction) => {
      await transaction.positionItem.update({
        where: { id: itemId },
        data: {
          ...(fields.categoryId === undefined
            ? {}
            : { categoryId: fields.categoryId }),
          ...(name === undefined ? {} : { name }),
          ...(fields.unit === undefined
            ? {}
            : { unit: this.nullableText(fields.unit) }),
          ...(fields.attributes === undefined
            ? {}
            : {
                attributes: fields.attributes as Prisma.InputJsonValue,
              }),
        },
      });
      if (prices !== undefined) {
        await transaction.positionPrice.deleteMany({ where: { itemId } });
        if (priceData && priceData.length > 0) {
          await transaction.positionPrice.createMany({
            data: priceData.map((price) => ({
              ...price,
              itemId,
            })),
          });
        }
      } else if (fields.unit !== undefined && unit !== null) {
        await transaction.positionPrice.updateMany({
          where: { itemId },
          data: { unit },
        });
      }

      return transaction.positionItem.findUniqueOrThrow({
        where: { id: itemId },
        select: positionItemSelect,
      });
    });
  }

  async removeItem(categoryId: string, itemId: string) {
    await this.ensureCategoryExists(categoryId);
    const item = await this.prisma.positionItem.findFirst({
      where: {
        id: itemId,
        deletedAt: null,
        category: { OR: [{ id: categoryId }, { parentId: categoryId }] },
      },
      select: { id: true },
    });
    if (!item) throw new NotFoundException('Позиция не найдена.');
    const result = await this.prisma.positionItem.updateMany({
      where: { id: item.id, deletedAt: null },
      data: { deletedAt: new Date() },
    });
    if (result.count === 0) throw new NotFoundException('Позиция не найдена.');
    return { deleted: true };
  }

  async create(input: CreatePositionCategoryDto) {
    const name = input.name.trim();
    if (!name) {
      throw new BadRequestException('Укажите название категории.');
    }

    try {
      return await this.prisma.positionCategory.create({
        data: {
          name,
          description: input.description.trim(),
          iconKey: input.iconKey,
        },
        select: positionCategorySelect,
      });
    } catch (error) {
      this.throwForDuplicateName(error);
      throw error;
    }
  }

  async update(id: string, input: UpdatePositionCategoryDto) {
    if (Object.values(input).every((value) => value === undefined)) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    const name = input.name?.trim();
    if (input.name !== undefined && !name) {
      throw new BadRequestException('Укажите название категории.');
    }

    await this.ensureCategoryExists(id);
    try {
      return await this.prisma.positionCategory.update({
        where: { id },
        data: {
          ...(name === undefined ? {} : { name }),
          ...(input.description === undefined
            ? {}
            : { description: input.description.trim() }),
          ...(input.iconKey === undefined ? {} : { iconKey: input.iconKey }),
        },
        select: positionCategorySelect,
      });
    } catch (error) {
      this.throwForDuplicateName(error);
      throw error;
    }
  }

  async remove(id: string) {
    await this.ensureCategoryExists(id);
    await this.prisma.positionCategory.update({
      where: { id },
      data: { deletedAt: new Date() },
      select: { id: true },
    });
    return { deleted: true };
  }

  private async ensureCategoryExists(id: string) {
    const category = await this.prisma.positionCategory.findFirst({
      where: { id, deletedAt: null },
      select: { id: true },
    });
    if (!category) throw new NotFoundException('Категория не найдена.');
  }

  private nullableText(value: string | null | undefined): string | null {
    return value?.trim() || null;
  }

  private pricesData(prices: PositionItemPriceDto[], unit: string | null) {
    const priceUnit = unit ?? '';
    if (prices.length > 0 && !priceUnit) {
      throw new BadRequestException(
        'Укажите единицу измерения перед добавлением цен.',
      );
    }
    for (const price of prices) {
      if (
        price.minAmount !== undefined &&
        price.maxAmount !== undefined &&
        Number(price.minAmount) > Number(price.maxAmount)
      ) {
        throw new BadRequestException(
          'Минимальная цена не может превышать максимальную.',
        );
      }
    }
    return prices.map((price) => ({
      unit: priceUnit,
      currency: price.currency,
      amount: price.amount,
      amountWithVat: price.amountWithVat ?? null,
      amountWithoutVat: price.amountWithoutVat ?? null,
      minAmount: price.minAmount ?? null,
      maxAmount: price.maxAmount ?? null,
    }));
  }

  private throwForDuplicateName(error: unknown): void {
    if (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === 'P2002'
    ) {
      throw new ConflictException(
        'Категория с таким названием уже существует.',
      );
    }
  }
}
