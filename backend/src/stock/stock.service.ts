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
import { CreateStockIssueDto } from './dto/create-stock-issue.dto.js';
import { CreateStockShipmentDto } from './dto/create-stock-shipment.dto.js';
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
import { normalizeStockItemSpecification } from './stock-item-specs.js';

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
    const imageUrl = file ? await saveStockImage(file) : '';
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
      if (imageUrl) await removeStockImage(imageUrl);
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
        _count: {
          select: { receipts: true, balances: true, shipmentLines: true },
        },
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
    const category = await this.ensureCategoryExists(categoryId);
    const name = input.name.trim();
    if (!name) throw new BadRequestException('Укажите наименование товара.');
    const { attributes, attributeUnits } = normalizeStockItemSpecification(
      category.name,
      input.attributes ?? {},
      input.attributeUnits ?? {},
    );
    const matches = await this.findItemsBySpecification(
      this.prisma,
      categoryId,
      input.unit,
      attributes,
      attributeUnits,
    );
    if (matches.length > 0) {
      throw new ConflictException(
        'Позиция с такими характеристиками уже есть в категории. Оформите приемку на существующую позицию.',
      );
    }
    const quantity = new Prisma.Decimal(input.quantity ?? 0);
    if (quantity.greaterThan(0) && !input.initialWarehouseId) {
      throw new BadRequestException('Для начального остатка выберите склад.');
    }
    try {
      return await this.prisma.$transaction(async (transaction) => {
        let warehouseId: string | undefined;
        if (quantity.greaterThan(0)) {
          const warehouse = await transaction.stockWarehouse.findFirst({
            where: { id: input.initialWarehouseId, deletedAt: null },
            select: { id: true },
          });
          if (!warehouse) throw new NotFoundException('Склад не найден.');
          warehouseId = warehouse.id;
        }

        const item = await transaction.stockItem.create({
          data: {
            identityKey: stockItemIdentityKey(
              categoryId,
              input.unit,
              attributes,
              attributeUnits,
            ),
            categoryId,
            name,
            unit: input.unit,
            quantity,
            attributes,
            attributeUnits,
          },
        });
        if (warehouseId) {
          await transaction.stockBalance.create({
            data: {
              itemId: item.id,
              warehouseId,
              quantity,
            },
          });
        }
        return transaction.stockItem.findUnique({
          where: { id: item.id },
          include: {
            balances: {
              include: { warehouse: { select: { id: true, number: true } } },
            },
          },
        });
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
    const category = await this.ensureCategoryExists(current.categoryId);
    const existingAttributes = readJsonObject(current.attributes);
    const existingUnits = readJsonObject(current.attributeUnits);
    const { attributes, attributeUnits } = normalizeStockItemSpecification(
      category.name,
      input.attributes ?? existingAttributes,
      input.attributeUnits ?? existingUnits,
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
        _count: {
          select: { receipts: true, balances: true, shipmentLines: true },
        },
      },
    });
    if (!item) throw new NotFoundException('Товар не найден.');
    if (
      item.quantity.greaterThan(0) ||
      item._count.receipts > 0 ||
      item._count.balances > 0 ||
      item._count.shipmentLines > 0
    ) {
      throw new ConflictException(
        'Нельзя удалить товар с остатком или историей складских операций.',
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
    const [receiptCount, issueCount, shipmentCount] = await Promise.all([
      this.prisma.stockReceipt.count({ where: { warehouseId: id } }),
      this.prisma.stockIssue.count({ where: { warehouseId: id } }),
      this.prisma.stockShipment.count({ where: { warehouseId: id } }),
    ]);
    if (receiptCount > 0 || issueCount > 0 || shipmentCount > 0) {
      throw new ConflictException(
        'Нельзя удалить склад, связанный с приемками или отгрузками.',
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
          select: { id: true, name: true },
        }),
      ),
    );
    if (categories.some((category) => !category)) {
      throw new NotFoundException('Одна из категорий не найдена.');
    }
    const categoryNames = new Map(
      categories.map((category) => [category!.id, category!.name]),
    );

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
      const { attributes, attributeUnits } = normalizeStockItemSpecification(
        categoryNames.get(line.categoryId)!,
        line.attributes ?? {},
        line.attributeUnits ?? {},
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
          line.unit,
          attributes,
          attributeUnits,
        ),
      };
    });

    return this.prisma.$transaction(async (transaction) => {
      const receipts = [];
      for (const line of preparedItems) {
        const matchingItems = await this.findItemsBySpecification(
          transaction,
          line.categoryId,
          line.unit,
          line.attributes,
          line.attributeUnits,
        );
        if (matchingItems.length > 1) {
          throw new ConflictException(
            'В каталоге есть несколько позиций с одинаковыми характеристиками. Объедините дубликаты перед приемкой.',
          );
        }
        const item =
          matchingItems.length === 1
            ? await transaction.stockItem.update({
                where: { id: matchingItems[0].id },
                data: { quantity: { increment: line.quantity } },
              })
            : await transaction.stockItem.upsert({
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

  async issue(input: CreateStockIssueDto) {
    const quantity = new Prisma.Decimal(input.quantity);
    const reason = input.reason?.trim() ?? '';
    const documentNumber = input.documentNumber?.trim() ?? '';

    return this.prisma.$transaction(async (transaction) => {
      const [item, warehouse] = await Promise.all([
        transaction.stockItem.findUnique({
          where: { id: input.itemId },
          select: { id: true },
        }),
        transaction.stockWarehouse.findFirst({
          where: { id: input.warehouseId, deletedAt: null },
          select: { id: true },
        }),
      ]);
      if (!item) throw new NotFoundException('Позиция не найдена.');
      if (!warehouse) throw new NotFoundException('Склад не найден.');

      const balance = await transaction.stockBalance.updateMany({
        where: {
          itemId: item.id,
          warehouseId: warehouse.id,
          quantity: { gte: quantity },
        },
        data: { quantity: { decrement: quantity } },
      });
      if (balance.count !== 1) {
        throw new BadRequestException(
          'На выбранном складе недостаточно остатка для отгрузки.',
        );
      }

      const total = await transaction.stockItem.updateMany({
        where: { id: item.id, quantity: { gte: quantity } },
        data: { quantity: { decrement: quantity } },
      });
      if (total.count !== 1) {
        throw new ConflictException(
          'Общий остаток не совпадает с остатками по складам. Проверьте складской учет.',
        );
      }

      return transaction.stockIssue.create({
        data: {
          itemId: item.id,
          warehouseId: warehouse.id,
          quantity,
          reason,
          documentNumber,
        },
        include: {
          item: true,
          warehouse: { select: { id: true, number: true } },
        },
      });
    });
  }

  listShipmentItems() {
    return this.prisma.stockItem
      .findMany({
        where: { balances: { some: { quantity: { gt: 0 } } } },
        orderBy: { name: 'asc' },
        select: {
          id: true,
          name: true,
          unit: true,
          category: { select: { name: true } },
          balances: {
            where: { quantity: { gt: 0 } },
            select: { warehouseId: true, quantity: true },
          },
        },
      })
      .then((items) =>
        items.map((item) => ({
          id: item.id,
          name: item.name,
          unit: item.unit,
          categoryName: item.category.name,
          balances: item.balances.map((balance) => ({
            warehouseId: balance.warehouseId,
            quantity: balance.quantity.toString(),
          })),
        })),
      );
  }

  listShipments() {
    return this.prisma.stockShipment.findMany({
      orderBy: [{ shipmentDate: 'desc' }, { createdAt: 'desc' }],
      include: {
        lines: { orderBy: { id: 'asc' } },
        documents: { orderBy: [{ documentDate: 'desc' }, { number: 'asc' }] },
        warehouse: { select: { id: true, number: true } },
      },
    });
  }

  async createShipment(input: CreateStockShipmentDto) {
    return this.prisma.$transaction(async (transaction) => {
      const prepared = await this.prepareShipment(transaction, input);
      await this.changeShipmentInventory(
        transaction,
        prepared.warehouseId,
        prepared.lines,
        'deduct',
      );
      const { lines, documents, ...data } = prepared;
      return transaction.stockShipment.create({
        data: {
          ...data,
          lines: { create: lines },
          ...(documents.length === 0
            ? {}
            : { documents: { create: documents } }),
        },
        include: {
          lines: true,
          documents: true,
          warehouse: { select: { id: true, number: true } },
        },
      });
    });
  }

  async updateShipment(id: string, input: CreateStockShipmentDto) {
    return this.prisma.$transaction(async (transaction) => {
      const existing = await transaction.stockShipment.findUnique({
        where: { id },
        select: {
          warehouseId: true,
          lines: { select: { itemId: true, quantity: true } },
        },
      });
      if (!existing) throw new NotFoundException('Отгрузка не найдена.');

      await this.changeShipmentInventory(
        transaction,
        existing.warehouseId,
        existing.lines,
        'restore',
      );
      const prepared = await this.prepareShipment(transaction, input);
      await this.changeShipmentInventory(
        transaction,
        prepared.warehouseId,
        prepared.lines,
        'deduct',
      );
      const { lines, documents, ...data } = prepared;
      return transaction.stockShipment.update({
        where: { id },
        data: {
          ...data,
          lines: { deleteMany: {}, create: lines },
          documents: {
            deleteMany: {},
            ...(documents.length === 0 ? {} : { create: documents }),
          },
        },
        include: {
          lines: true,
          documents: true,
          warehouse: { select: { id: true, number: true } },
        },
      });
    });
  }

  async removeShipment(id: string) {
    return this.prisma.$transaction(async (transaction) => {
      const shipment = await transaction.stockShipment.findUnique({
        where: { id },
        select: {
          warehouseId: true,
          lines: { select: { itemId: true, quantity: true } },
        },
      });
      if (!shipment) throw new NotFoundException('Отгрузка не найдена.');

      await this.changeShipmentInventory(
        transaction,
        shipment.warehouseId,
        shipment.lines,
        'restore',
      );
      await transaction.stockShipment.delete({ where: { id } });
      return { deleted: true };
    });
  }

  private async prepareShipment(
    transaction: Prisma.TransactionClient,
    input: CreateStockShipmentDto,
  ) {
    const [warehouse, buyer] = await Promise.all([
      transaction.stockWarehouse.findFirst({
        where: { id: input.warehouseId, deletedAt: null },
        select: { id: true, number: true, storekeeperName: true },
      }),
      transaction.buyer.findFirst({
        where: { id: input.buyerId, deletedAt: null },
        select: {
          id: true,
          name: true,
          taxId: true,
          contactPerson: true,
          address: true,
          phone: true,
        },
      }),
    ]);
    if (!warehouse) throw new NotFoundException('Склад не найден.');
    if (!buyer) throw new NotFoundException('Покупатель не найден.');

    const itemIds = [...new Set(input.lines.map((line) => line.itemId))];
    const items = await transaction.stockItem.findMany({
      where: { id: { in: itemIds } },
      select: {
        id: true,
        name: true,
        unit: true,
        attributes: true,
        attributeUnits: true,
      },
    });
    if (items.length !== itemIds.length) {
      throw new NotFoundException('Одна или несколько позиций не найдены.');
    }
    const itemsById = new Map(items.map((item) => [item.id, item]));
    const lines = input.lines.map((line) => {
      const item = itemsById.get(line.itemId);
      if (!item) throw new NotFoundException('Позиция не найдена.');
      const quantity = new Prisma.Decimal(line.quantity);
      const unitPrice = new Prisma.Decimal(line.unitPrice);
      const lineTotal = quantity
        .mul(unitPrice)
        .toDecimalPlaces(2, Prisma.Decimal.ROUND_HALF_UP);
      return {
        itemId: item.id,
        itemName: item.name,
        unit: item.unit,
        attributes: JSON.parse(
          JSON.stringify(item.attributes),
        ) as Prisma.InputJsonValue,
        attributeUnits: JSON.parse(
          JSON.stringify(item.attributeUnits),
        ) as Prisma.InputJsonValue,
        quantity,
        unitPrice,
        lineTotal,
      };
    });
    const documents = (input.documents ?? []).map((document) => ({
      type: document.type,
      number: document.number.trim(),
      documentDate: document.documentDate
        ? new Date(`${document.documentDate.slice(0, 10)}T00:00:00.000Z`)
        : null,
    }));
    const totalAmount = lines.reduce(
      (total, line) => total.plus(line.lineTotal),
      new Prisma.Decimal(0),
    );

    return {
      shipmentDate: new Date(
        `${input.shipmentDate.slice(0, 10)}T00:00:00.000Z`,
      ),
      counterpartyType: input.counterpartyType,
      counterpartyName: buyer.name,
      counterpartyUnp: buyer.taxId ?? '',
      counterpartyContactPerson: buyer.contactPerson ?? '',
      counterpartyAddress: buyer.address ?? '',
      counterpartyPhone: buyer.phone ?? '',
      buyerId: buyer.id,
      warehouseId: warehouse.id,
      warehouseNumber: warehouse.number,
      storekeeperName: warehouse.storekeeperName,
      vehicleNumber: input.vehicleNumber?.trim() ?? '',
      driverName: input.driverName?.trim() ?? '',
      currency: 'BYN',
      paymentMethod: input.paymentMethod ?? 'CASHLESS',
      totalAmount,
      lines,
      documents,
    };
  }

  private async changeShipmentInventory(
    transaction: Prisma.TransactionClient,
    warehouseId: string,
    lines: readonly { itemId: string; quantity: Prisma.Decimal }[],
    direction: 'deduct' | 'restore',
  ) {
    const quantitiesByItem = new Map<string, Prisma.Decimal>();
    for (const line of lines) {
      quantitiesByItem.set(
        line.itemId,
        (quantitiesByItem.get(line.itemId) ?? new Prisma.Decimal(0)).plus(
          line.quantity,
        ),
      );
    }

    for (const [itemId, quantity] of [...quantitiesByItem.entries()].sort(
      ([left], [right]) => left.localeCompare(right),
    )) {
      const restoring = direction === 'restore';
      const balanceChange = restoring
        ? { quantity: { increment: quantity } }
        : { quantity: { decrement: quantity } };
      const balanceGuard = restoring ? {} : { quantity: { gte: quantity } };
      const balance = await transaction.stockBalance.updateMany({
        where: {
          itemId,
          warehouseId,
          ...balanceGuard,
        },
        data: balanceChange,
      });
      if (balance.count !== 1) {
        if (restoring) {
          throw new ConflictException(
            'Не найден складской остаток для возврата отгрузки.',
          );
        }
        throw new BadRequestException(
          'На выбранном складе недостаточно остатка для одной или нескольких позиций.',
        );
      }

      const totalGuard = restoring ? {} : { quantity: { gte: quantity } };
      const total = await transaction.stockItem.updateMany({
        where: {
          id: itemId,
          ...totalGuard,
        },
        data: balanceChange,
      });
      if (total.count !== 1) {
        throw new ConflictException(
          'Общий остаток не совпадает с остатками по складам. Проверьте складской учет.',
        );
      }
    }
  }

  private findItemsBySpecification(
    client: Pick<Prisma.TransactionClient, 'stockItem'>,
    categoryId: string,
    unit: string,
    attributes: Prisma.InputJsonObject,
    attributeUnits: Prisma.InputJsonObject,
  ) {
    return client.stockItem.findMany({
      where: {
        categoryId,
        unit,
        attributes: { equals: attributes },
        attributeUnits: { equals: attributeUnits },
      },
      take: 2,
      select: { id: true },
    });
  }

  private async ensureCategoryExists(id: string) {
    const category = await this.prisma.stockCategory.findFirst({
      where: { id },
      select: { id: true, name: true, imageUrl: true },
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
  unit: string,
  attributes: Prisma.InputJsonObject,
  attributeUnits: Prisma.InputJsonObject,
) {
  const identity: Record<string, unknown> = {
    categoryId,
    unit,
    attributes: Object.fromEntries(
      Object.entries(attributes).map(([key, value]) => [
        key,
        typeof value === 'string' ? value.toLocaleLowerCase('ru') : value,
      ]),
    ),
  };
  if (Object.keys(attributeUnits).length > 0) {
    identity.attributeUnits = attributeUnits;
  }
  return createHash('sha256').update(JSON.stringify(identity)).digest('hex');
}
