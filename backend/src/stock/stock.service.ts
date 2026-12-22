import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { createHash } from 'node:crypto';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateStockCategoryDto } from './dto/create-stock-category.dto.js';
import { CreateStockItemDto } from './dto/create-stock-item.dto.js';
import {
  CreateStockReceiptDto,
  type StockReceiptLineDto,
} from './dto/create-stock-receipt.dto.js';
import { CreateStockWarehouseDto } from './dto/create-stock-warehouse.dto.js';
import { UpdateStockCategoryDto } from './dto/update-stock-category.dto.js';
import { UpdateStockItemDto } from './dto/update-stock-item.dto.js';
import { UpdateStockWarehouseDto } from './dto/update-stock-warehouse.dto.js';
import {
  removeStockImage,
  saveStockImage,
  type UploadedStockImage,
} from './stock-image.storage.js';

const categorySelect = {
  id: true,
  name: true,
  description: true,
  imageUrl: true,
  createdAt: true,
  updatedAt: true,
  _count: { select: { items: true } },
} as const;

const warehouseSelect = {
  id: true,
  number: true,
  address: true,
  storekeeperName: true,
  phone: true,
  createdAt: true,
  updatedAt: true,
} as const;

type StockCategoryView = Prisma.StockCategoryGetPayload<{
  select: typeof categorySelect;
}>;

@Injectable()
export class StockService {
  constructor(private readonly prisma: PrismaService) {}

  listCategories() {
    return this.prisma.stockCategory.findMany({
      orderBy: { name: 'asc' },
      select: categorySelect,
    });
  }

  async createCategory(
    input: CreateStockCategoryDto,
    file?: UploadedStockImage,
  ) {
    const name = input.name.trim();
    if (!name) throw new BadRequestException('Укажите название категории.');
    const imageUrl = await saveStockImage(file);
    try {
      return await this.prisma.stockCategory.create({
        data: {
          name,
          nameKey: categoryNameKey(name),
          description: input.description.trim(),
          imageUrl,
        },
        select: categorySelect,
      });
    } catch (error) {
      await removeStockImage(imageUrl);
      this.throwForDuplicateCategory(error);
      throw error;
    }
  }

  async updateCategory(
    id: string,
    input: UpdateStockCategoryDto,
    file?: UploadedStockImage,
  ) {
    if (Object.values(input).every((value) => value === undefined) && !file) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    const current = await this.ensureCategoryExists(id);
    if (input.name !== undefined && !input.name.trim()) {
      throw new BadRequestException('Укажите название категории.');
    }
    const newImageUrl = file ? await saveStockImage(file) : undefined;
    let updated: StockCategoryView;
    try {
      updated = await this.prisma.stockCategory.update({
        where: { id },
        data: {
          ...(input.name === undefined ? {} : { name: input.name.trim() }),
          ...(input.name === undefined
            ? {}
            : { nameKey: categoryNameKey(input.name) }),
          ...(input.description === undefined
            ? {}
            : { description: input.description.trim() }),
          ...(newImageUrl === undefined ? {} : { imageUrl: newImageUrl }),
        },
        select: categorySelect,
      });
    } catch (error) {
      if (newImageUrl) await removeStockImage(newImageUrl);
      this.throwForDuplicateCategory(error);
      throw error;
    }
    if (newImageUrl) await removeStockImage(current.imageUrl);
    return updated;
  }

  async removeCategory(id: string) {
    const category = await this.ensureCategoryExists(id);
    const itemCount = await this.prisma.stockItem.count({
      where: { categoryId: id },
    });
    if (itemCount > 0) {
      throw new ConflictException(
        'Нельзя удалить категорию, пока в ней есть товары.',
      );
    }
    await this.prisma.stockCategory.delete({ where: { id } });
    await removeStockImage(category.imageUrl);
    return { deleted: true };
  }

  async listItems(categoryId: string) {
    await this.ensureCategoryExists(categoryId);
    return this.prisma.stockItem.findMany({
      where: { categoryId },
      orderBy: { name: 'asc' },
      include: {
        _count: { select: { receipts: true, balances: true } },
        balances: {
          where: { quantity: { gt: 0 } },
          include: { warehouse: { select: { id: true, number: true } } },
          orderBy: { warehouse: { number: 'asc' } },
        },
        receipts: {
          orderBy: { createdAt: 'desc' },
          take: 1,
          include: {
            supplier: { select: { id: true, name: true } },
            warehouse: { select: { id: true, number: true } },
          },
        },
      },
    });
  }

  async createItem(categoryId: string, input: CreateStockItemDto) {
    await this.ensureCategoryExists(categoryId);
    const name = input.name.trim();
    if (!name) throw new BadRequestException('Укажите наименование товара.');
    const attributes = normalizeAttributes(input.attributes ?? {});
    const attributeUnits = normalizeAttributeUnits(
      input.attributeUnits ?? {},
      attributes,
    );
    try {
      return await this.prisma.stockItem.create({
        data: {
          identityKey: stockItemIdentityKey(
            categoryId,
            name,
            input.unit,
            attributes,
            attributeUnits,
          ),
          categoryId,
          name,
          unit: input.unit,
          quantity: new Prisma.Decimal(0),
          attributes,
          attributeUnits,
        },
        include: {
          balances: {
            include: { warehouse: { select: { id: true, number: true } } },
          },
        },
      });
    } catch (error) {
      this.throwForDuplicateItem(error);
      throw error;
    }
  }

  async updateItem(id: string, input: UpdateStockItemDto) {
    if (Object.values(input).every((value) => value === undefined)) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    const current = await this.prisma.stockItem.findUnique({
      where: { id },
    });
    if (!current) throw new NotFoundException('Товар не найден.');

    const name = input.name?.trim() ?? current.name;
    if (!name) throw new BadRequestException('Укажите наименование товара.');
    const attributes = normalizeAttributes(
      input.attributes ?? readJsonObject(current.attributes),
    );
    const previousUnits = normalizeAttributeUnits(
      readJsonObject(current.attributeUnits),
      normalizeAttributes(readJsonObject(current.attributes)),
    );
    const attributeUnits = normalizeAttributeUnits(
      input.attributeUnits ??
        Object.fromEntries(
          Object.entries(previousUnits).filter(([key]) =>
            Object.hasOwn(attributes, key),
          ),
        ),
      attributes,
    );
    const unit = input.unit ?? current.unit;

    try {
      return await this.prisma.stockItem.update({
        where: { id },
        data: {
          name,
          unit,
          attributes,
          attributeUnits,
          identityKey: stockItemIdentityKey(
            current.categoryId,
            name,
            unit,
            attributes,
            attributeUnits,
          ),
        },
        include: {
          balances: {
            include: { warehouse: { select: { id: true, number: true } } },
          },
        },
      });
    } catch (error) {
      this.throwForDuplicateItem(error);
      throw error;
    }
  }

  async removeItem(id: string) {
    const item = await this.prisma.stockItem.findUnique({
      where: { id },
      select: {
        id: true,
        quantity: true,
        _count: { select: { receipts: true, balances: true } },
      },
    });
    if (!item) throw new NotFoundException('Товар не найден.');
    if (
      item.quantity.greaterThan(0) ||
      item._count.receipts > 0 ||
      item._count.balances > 0
    ) {
      throw new ConflictException(
        'Нельзя удалить товар с остатком или историей приемок.',
      );
    }
    await this.prisma.stockItem.delete({ where: { id } });
    return { deleted: true };
  }

  listWarehouses() {
    return this.prisma.stockWarehouse.findMany({
      where: { deletedAt: null },
      orderBy: { number: 'asc' },
      select: warehouseSelect,
    });
  }

  async createWarehouse(input: CreateStockWarehouseDto) {
    if (
      !input.number.trim() ||
      !input.address.trim() ||
      !input.storekeeperName.trim() ||
      !input.phone.trim()
    ) {
      throw new BadRequestException('Заполните все поля склада.');
    }
    try {
      return await this.prisma.stockWarehouse.create({
        data: {
          number: input.number.trim(),
          address: input.address.trim(),
          storekeeperName: input.storekeeperName.trim(),
          phone: input.phone.trim(),
        },
        select: warehouseSelect,
      });
    } catch (error) {
      this.throwForDuplicateWarehouse(error);
      throw error;
    }
  }

  async updateWarehouse(id: string, input: UpdateStockWarehouseDto) {
    if (Object.values(input).every((value) => value === undefined)) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    if (
      Object.values(input).some((value) => value !== undefined && !value.trim())
    ) {
      throw new BadRequestException('Заполните все поля склада.');
    }
    await this.ensureWarehouseExists(id);
    try {
      return await this.prisma.stockWarehouse.update({
        where: { id },
        data: {
          ...(input.number === undefined
            ? {}
            : { number: input.number.trim() }),
          ...(input.address === undefined
            ? {}
            : { address: input.address.trim() }),
          ...(input.storekeeperName === undefined
            ? {}
            : { storekeeperName: input.storekeeperName.trim() }),
          ...(input.phone === undefined ? {} : { phone: input.phone.trim() }),
        },
        select: warehouseSelect,
      });
    } catch (error) {
      this.throwForDuplicateWarehouse(error);
      throw error;
    }
  }

  async removeWarehouse(id: string) {
    await this.ensureWarehouseExists(id);
    const receiptCount = await this.prisma.stockReceipt.count({
      where: { warehouseId: id },
    });
    if (receiptCount > 0) {
      throw new ConflictException(
        'Нельзя удалить склад, связанный с приемками.',
      );
    }
    await this.prisma.stockWarehouse.update({
      where: { id },
      data: { deletedAt: new Date() },
    });
    return { deleted: true };
  }

  listSuppliers() {
    return this.prisma.supplier.findMany({
      where: { deletedAt: null },
      orderBy: { name: 'asc' },
      select: { id: true, name: true },
    });
  }

  async receive(input: CreateStockReceiptDto) {
    const receiptItems = input.items ?? [legacyReceiptLine(input)];
    if (receiptItems.length === 0 || receiptItems.length > 100) {
      throw new BadRequestException(
        'В приемке должна быть от 1 до 100 товарных позиций.',
      );
    }
    if (receiptItems.some((line) => !line.categoryId)) {
      throw new BadRequestException(
        'Для каждой товарной позиции выберите категорию.',
      );
    }

    const categories = await Promise.all(
      [...new Set(receiptItems.map((line) => line.categoryId))].map((id) =>
        this.prisma.stockCategory.findFirst({
          where: { id },
          select: { id: true },
        }),
      ),
    );
    if (categories.some((category) => !category)) {
      throw new NotFoundException('Одна из категорий не найдена.');
    }

    const [supplier, warehouse] = await Promise.all([
      this.prisma.supplier.findFirst({
        where: { id: input.supplierId, deletedAt: null },
        select: { id: true },
      }),
      this.prisma.stockWarehouse.findFirst({
        where: { id: input.warehouseId, deletedAt: null },
        select: { id: true },
      }),
    ]);
    if (!supplier) throw new NotFoundException('Поставщик не найден.');
    if (!warehouse) throw new NotFoundException('Склад не найден.');

    const preparedItems = receiptItems.map((line) => {
      const name = line.name.trim();
      if (!name) {
        throw new BadRequestException('Укажите наименование товара.');
      }
      const attributes = normalizeAttributes(line.attributes ?? {});
      const attributeUnits = normalizeAttributeUnits(
        line.attributeUnits ?? {},
        attributes,
      );
      return {
        categoryId: line.categoryId,
        name,
        unit: line.unit,
        quantity: new Prisma.Decimal(line.quantity),
        attributes,
        attributeUnits,
        identityKey: stockItemIdentityKey(
          line.categoryId,
          name,
          line.unit,
          attributes,
          attributeUnits,
        ),
      };
    });

    return this.prisma.$transaction(async (transaction) => {
      const receipts = [];
      for (const line of preparedItems) {
        const item = await transaction.stockItem.upsert({
          where: { identityKey: line.identityKey },
          create: {
            identityKey: line.identityKey,
            categoryId: line.categoryId,
            name: line.name,
            unit: line.unit,
            quantity: line.quantity,
            attributes: line.attributes,
            attributeUnits: line.attributeUnits,
          },
          update: { quantity: { increment: line.quantity } },
        });
        await transaction.stockBalance.upsert({
          where: {
            itemId_warehouseId: {
              itemId: item.id,
              warehouseId: input.warehouseId,
            },
          },
          create: {
            itemId: item.id,
            warehouseId: input.warehouseId,
            quantity: line.quantity,
          },
          update: { quantity: { increment: line.quantity } },
        });
        receipts.push(
          await transaction.stockReceipt.create({
            data: {
              itemId: item.id,
              supplierId: input.supplierId,
              warehouseId: input.warehouseId,
              quantity: line.quantity,
              contractNumber: input.contractNumber?.trim() ?? '',
              deliveryDate: new Date(
                `${input.deliveryDate.slice(0, 10)}T00:00:00.000Z`,
              ),
              vehicleNumber: input.vehicleNumber?.trim() ?? '',
              driverName: input.driverName?.trim() ?? '',
              ttnCmr: input.ttnCmr?.trim() ?? '',
            },
            include: {
              item: true,
              supplier: { select: { id: true, name: true } },
              warehouse: { select: { id: true, number: true } },
            },
          }),
        );
      }
      return input.items === undefined
        ? receipts[0]
        : { receiptCount: receipts.length, receipts };
    });
  }

  private async ensureCategoryExists(id: string) {
    const category = await this.prisma.stockCategory.findFirst({
      where: { id },
      select: { id: true, imageUrl: true },
    });
    if (!category) throw new NotFoundException('Категория не найдена.');
    return category;
  }

  private async ensureWarehouseExists(id: string) {
    const warehouse = await this.prisma.stockWarehouse.findFirst({
      where: { id, deletedAt: null },
      select: { id: true },
    });
    if (!warehouse) throw new NotFoundException('Склад не найден.');
    return warehouse;
  }

  private throwForDuplicateCategory(error: unknown): void {
    if (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === 'P2002'
    ) {
      throw new ConflictException(
        'Категория с таким названием уже существует.',
      );
    }
  }

  private throwForDuplicateWarehouse(error: unknown): void {
    if (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === 'P2002'
    ) {
      throw new ConflictException('Склад с таким номером уже существует.');
    }
  }

  private throwForDuplicateItem(error: unknown): void {
    if (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === 'P2002'
    ) {
      throw new ConflictException(
        'Товар с такими параметрами уже существует в категории.',
      );
    }
  }
}

function categoryNameKey(name: string) {
  return name.trim().replace(/\s+/g, ' ').toLocaleLowerCase('ru');
}

function legacyReceiptLine(input: CreateStockReceiptDto): StockReceiptLineDto {
  if (
    input.categoryId === undefined ||
    input.name === undefined ||
    input.unit === undefined ||
    input.quantity === undefined
  ) {
    throw new BadRequestException('Добавьте хотя бы одну позицию товара.');
  }
  return {
    categoryId: input.categoryId,
    name: input.name,
    unit: input.unit,
    quantity: input.quantity,
    attributes: input.attributes,
    attributeUnits: input.attributeUnits,
  };
}

function normalizeAttributes(
  input: Record<string, unknown>,
): Prisma.InputJsonObject {
  const attributes: Record<string, Prisma.InputJsonValue> = {};
  for (const [rawKey, rawValue] of Object.entries(input)) {
    const key = rawKey.trim();
    const value = typeof rawValue === 'string' ? rawValue.trim() : rawValue;
    if (
      !key ||
      key.length > 100 ||
      (typeof value !== 'string' &&
        typeof value !== 'number' &&
        typeof value !== 'boolean') ||
      (typeof value === 'string' && (!value.trim() || value.length > 200)) ||
      (typeof value === 'number' && !Number.isFinite(value))
    ) {
      throw new BadRequestException(
        'Параметры должны содержать название и текстовое или числовое значение.',
      );
    }
    attributes[key] = value;
  }
  return Object.fromEntries(
    Object.entries(attributes).sort(([first], [second]) =>
      first.localeCompare(second, 'ru'),
    ),
  ) as Prisma.InputJsonObject;
}

function normalizeAttributeUnits(
  input: Record<string, unknown>,
  attributes: Prisma.InputJsonObject,
): Prisma.InputJsonObject {
  const units: Record<string, Prisma.InputJsonValue> = {};
  for (const [rawKey, rawValue] of Object.entries(input)) {
    const key = rawKey.trim();
    if (
      !key ||
      key.length > 100 ||
      !Object.hasOwn(attributes, key) ||
      typeof rawValue !== 'string' ||
      !rawValue.trim() ||
      rawValue.trim().length > 20
    ) {
      throw new BadRequestException(
        'Единица измерения должна быть текстом и относиться к существующему параметру.',
      );
    }
    units[key] = rawValue.trim();
  }
  return Object.fromEntries(
    Object.entries(units).sort(([first], [second]) =>
      first.localeCompare(second, 'ru'),
    ),
  ) as Prisma.InputJsonObject;
}

function readJsonObject(value: Prisma.JsonValue): Record<string, unknown> {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) {
    return {};
  }
  return value;
}

function stockItemIdentityKey(
  categoryId: string,
  name: string,
  unit: string,
  attributes: Prisma.InputJsonObject,
  attributeUnits: Prisma.InputJsonObject,
) {
  const identity: Record<string, unknown> = {
    categoryId,
    name: name.toLocaleLowerCase('ru'),
    unit,
    attributes,
  };
  if (Object.keys(attributeUnits).length > 0) {
    identity.attributeUnits = attributeUnits;
  }
  return createHash('sha256').update(JSON.stringify(identity)).digest('hex');
}
