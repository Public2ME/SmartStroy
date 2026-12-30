import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { createHash } from 'node:crypto';
import {
  Prisma,
  StockShipmentPaymentMethod,
  StockShipmentStatus,
} from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateStockCategoryDto } from './dto/create-stock-category.dto.js';
import {
  CreateMbpIssueBatchDto,
  CreateMbpIssueDto,
} from './dto/create-mbp-issue.dto.js';
import { CreateMbpReceiptDto } from './dto/create-mbp-receipt.dto.js';
import { UpdateMbpItemDto } from './dto/update-mbp-item.dto.js';
import { CreateStockItemDto } from './dto/create-stock-item.dto.js';
import { CreateStockIssueDto } from './dto/create-stock-issue.dto.js';
import {
  ConfirmStockShipmentDto,
  CreateStockShipmentDto,
  StockShipmentConfirmationAction,
  UpdateShipmentTtnDetailsDto,
  UpdateStockShipmentPricingDto,
} from './dto/create-stock-shipment.dto.js';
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
  storekeeperUserId: true,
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

  async getInventoryOverview() {
    const now = new Date();
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
    const [
      positions,
      unitTotals,
      receiptCount,
      issueCount,
      shipmentCount,
      receipts,
      issues,
      shipments,
    ] = await Promise.all([
      this.prisma.stockItem.count(),
      this.prisma.stockItem.groupBy({
        by: ['unit'],
        _sum: { quantity: true },
        orderBy: { unit: 'asc' },
      }),
      this.prisma.stockReceipt.count({
        where: { createdAt: { gte: monthStart } },
      }),
      this.prisma.stockIssue.count({
        where: { issuedAt: { gte: monthStart } },
      }),
      this.prisma.stockShipment.count({
        where: {
          status: StockShipmentStatus.SHIPPED,
          shipmentDate: { gte: monthStart },
        },
      }),
      this.prisma.stockReceipt.findMany({
        orderBy: { createdAt: 'desc' },
        take: 20,
        include: {
          item: {
            select: {
              name: true,
              unit: true,
              category: { select: { name: true } },
            },
          },
          warehouse: { select: { number: true } },
        },
      }),
      this.prisma.stockIssue.findMany({
        orderBy: { issuedAt: 'desc' },
        take: 20,
        include: {
          item: {
            select: {
              name: true,
              unit: true,
              category: { select: { name: true } },
            },
          },
          warehouse: { select: { number: true } },
        },
      }),
      this.prisma.stockShipment.findMany({
        where: { status: StockShipmentStatus.SHIPPED },
        orderBy: { shipmentDate: 'desc' },
        take: 20,
        include: {
          warehouse: { select: { number: true } },
          documents: {
            where: { type: 'WAYBILL' },
            orderBy: { documentDate: 'desc' },
            take: 1,
            select: { number: true },
          },
          lines: {
            include: {
              item: {
                select: {
                  name: true,
                  unit: true,
                  category: { select: { name: true } },
                },
              },
            },
          },
        },
      }),
    ]);
    const movements = [
      ...receipts.map((receipt) => ({
        id: receipt.id,
        type: 'RECEIPT' as const,
        occurredAt: receipt.createdAt,
        itemName: receipt.item.name,
        categoryName: receipt.item.category.name,
        quantity: receipt.quantity,
        unit: receipt.item.unit,
        warehouseNumber: receipt.warehouse.number,
        documentNumber: receipt.ttnCmr || receipt.contractNumber,
      })),
      ...issues.map((issue) => ({
        id: issue.id,
        type: 'ISSUE' as const,
        occurredAt: issue.issuedAt,
        itemName: issue.item.name,
        categoryName: issue.item.category.name,
        quantity: issue.quantity,
        unit: issue.item.unit,
        warehouseNumber: issue.warehouse.number,
        documentNumber: issue.documentNumber || issue.reason,
      })),
      ...shipments.flatMap((shipment) =>
        shipment.lines.map((line) => ({
          id: `${shipment.id}:${line.id}`,
          type: 'SHIPMENT' as const,
          occurredAt: shipment.shipmentDate,
          itemName: line.item.name,
          categoryName: line.item.category.name,
          quantity: line.checkedQuantity ?? line.quantity,
          unit: line.item.unit,
          warehouseNumber: shipment.warehouse.number,
          documentNumber:
            shipment.ttnNumber ||
            shipment.documents[0]?.number ||
            `Отгрузка № ${shipment.shipmentNumber}`,
        })),
      ),
    ]
      .sort(
        (left, right) => right.occurredAt.getTime() - left.occurredAt.getTime(),
      )
      .slice(0, 12);

    return {
      positions,
      unitTotals: unitTotals.map(({ unit, _sum }) => ({
        unit,
        quantity: _sum.quantity?.toString() ?? '0',
      })),
      movementCountThisMonth: receiptCount + issueCount + shipmentCount,
      problemItemCount: await this.prisma.stockItem.count({
        where: { quantity: { lte: 0 } },
      }),
      movements,
    };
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

  async listItems(categoryId: string, userId: string) {
    await this.ensureCategoryExists(categoryId);
    const items = await this.prisma.stockItem.findMany({
      where: { categoryId },
      orderBy: { name: 'asc' },
      include: {
        _count: {
          select: {
            receipts: true,
            balances: true,
            issues: true,
            shipmentLines: true,
          },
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
    const warehouseId = await this.getStorekeeperWarehouseId(userId);
    if (warehouseId === undefined) {
      return items.map((item) => ({ ...item, canManage: true }));
    }
    if (warehouseId === null) {
      return items.map((item) => ({ ...item, canManage: false }));
    }
    const manageableItems = await this.prisma.stockItem.findMany({
      where: {
        categoryId,
        ...this.storekeeperItemScope(warehouseId),
      },
      select: { id: true },
    });
    const manageableItemIds = new Set(manageableItems.map(({ id }) => id));
    return items.map((item) => ({
      ...item,
      canManage: manageableItemIds.has(item.id),
    }));
  }

  async createItem(
    categoryId: string,
    input: CreateStockItemDto,
    actorId: string,
  ) {
    const category = await this.ensureCategoryExists(categoryId);
    const name = input.name.trim();
    if (!name) throw new BadRequestException('Укажите наименование товара.');
    const storekeeperWarehouseId =
      await this.getStorekeeperWarehouseId(actorId);
    if (storekeeperWarehouseId !== undefined) {
      if (!storekeeperWarehouseId) {
        throw new ForbiddenException(
          'Для управления товарами назначьте вам склад.',
        );
      }
      if (!input.initialWarehouseId) {
        throw new BadRequestException('Выберите ваш склад для позиции.');
      }
      if (input.initialWarehouseId !== storekeeperWarehouseId) {
        throw new ForbiddenException(
          'Создавать позиции можно только на закрепленном за вами складе.',
        );
      }
    }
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
        if (quantity.greaterThan(0) || storekeeperWarehouseId !== undefined) {
          const warehouse = await transaction.stockWarehouse.findFirst({
            where: { id: input.initialWarehouseId, deletedAt: null },
            select: { id: true },
          });
          if (!warehouse) throw new NotFoundException('Склад не найден.');
          await this.ensureStorekeeperWarehouseAccess(
            transaction,
            actorId,
            warehouse.id,
          );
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

  async updateItem(id: string, input: UpdateStockItemDto, actorId: string) {
    if (Object.values(input).every((value) => value === undefined)) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    const current = await this.prisma.stockItem.findUnique({
      where: { id },
    });
    if (!current) throw new NotFoundException('Товар не найден.');
    await this.ensureStorekeeperItemAccess(id, actorId);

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

  async removeItem(id: string, actorId: string) {
    const item = await this.prisma.stockItem.findUnique({
      where: { id },
      select: {
        id: true,
        quantity: true,
        _count: {
          select: {
            receipts: true,
            balances: true,
            issues: true,
            shipmentLines: true,
          },
        },
      },
    });
    if (!item) throw new NotFoundException('Товар не найден.');
    const storekeeperWarehouseId = await this.ensureStorekeeperItemAccess(
      id,
      actorId,
    );
    if (
      item.quantity.greaterThan(0) ||
      item._count.receipts > 0 ||
      item._count.issues > 0 ||
      item._count.shipmentLines > 0 ||
      (storekeeperWarehouseId === undefined && item._count.balances > 0)
    ) {
      throw new ConflictException(
        'Нельзя удалить товар с остатком или историей складских операций.',
      );
    }
    if (storekeeperWarehouseId) {
      await this.prisma.$transaction(async (transaction) => {
        await transaction.stockBalance.deleteMany({
          where: { itemId: id, warehouseId: storekeeperWarehouseId },
        });
        await transaction.stockItem.delete({ where: { id } });
      });
    } else {
      await this.prisma.stockItem.delete({ where: { id } });
    }
    return { deleted: true };
  }

  listWarehouses() {
    return this.prisma.stockWarehouse.findMany({
      where: { deletedAt: null },
      orderBy: { number: 'asc' },
      select: warehouseSelect,
    });
  }

  listWarehouseOptions() {
    return this.prisma.stockWarehouse.findMany({
      where: { deletedAt: null },
      orderBy: { number: 'asc' },
      select: {
        id: true,
        number: true,
        storekeeperUserId: true,
        storekeeperName: true,
      },
    });
  }

  listStorekeepers() {
    return this.prisma.user.findMany({
      where: {
        isActive: true,
        deletedAt: null,
        roles: { some: { role: { code: 'STOREKEEPER' } } },
      },
      orderBy: { fullName: 'asc' },
      select: { id: true, fullName: true, phone: true },
    });
  }

  async createWarehouse(input: CreateStockWarehouseDto) {
    await this.ensureActiveStorekeeper(input.storekeeperUserId);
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
          storekeeperUserId: input.storekeeperUserId,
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
    const current = await this.ensureWarehouseExists(id);
    if (
      input.storekeeperUserId !== undefined &&
      input.storekeeperUserId !== current.storekeeperUserId
    ) {
      await this.ensureActiveStorekeeper(input.storekeeperUserId);
    }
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
          ...(input.storekeeperUserId === undefined
            ? {}
            : { storekeeperUserId: input.storekeeperUserId }),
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
      where: { deletedAt: null, isActive: true },
      orderBy: { name: 'asc' },
      select: { id: true, name: true },
    });
  }

  listMbpItems() {
    return this.prisma.mbpItem.findMany({
      where: { deletedAt: null },
      orderBy: { name: 'asc' },
      select: {
        id: true,
        name: true,
        unit: true,
        quantity: true,
      },
    });
  }

  async updateMbpItem(id: string, input: UpdateMbpItemDto) {
    if (input.name === undefined && input.unit === undefined) {
      throw new BadRequestException('Укажите данные для изменения.');
    }
    const current = await this.prisma.mbpItem.findFirst({
      where: { id, deletedAt: null },
      include: { _count: { select: { receipts: true, issues: true } } },
    });
    if (!current) throw new NotFoundException('Позиция МБП не найдена.');

    const name = input.name?.trim() ?? current.name;
    const unit = input.unit?.trim() ?? current.unit;
    if (!name || !unit) {
      throw new BadRequestException(
        'Укажите наименование и единицу измерения.',
      );
    }
    if (
      unit !== current.unit &&
      (current.quantity.greaterThan(0) ||
        current._count.receipts > 0 ||
        current._count.issues > 0)
    ) {
      throw new ConflictException(
        'Нельзя менять единицу измерения позиции с остатком или историей движений.',
      );
    }
    try {
      return await this.prisma.mbpItem.update({
        where: { id },
        data: { name, unit, identityKey: mbpIdentityKey(name, unit) },
        select: { id: true, name: true, unit: true, quantity: true },
      });
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      ) {
        throw new ConflictException(
          'Позиция МБП с таким наименованием и единицей уже существует.',
        );
      }
      throw error;
    }
  }

  async removeMbpItem(id: string) {
    const result = await this.prisma.$transaction((transaction) =>
      transaction.mbpItem.updateMany({
        where: {
          id,
          deletedAt: null,
          quantity: new Prisma.Decimal(0),
        },
        data: { deletedAt: new Date() },
      }),
    );
    if (result.count === 1) return { deleted: true };

    const item = await this.prisma.mbpItem.findFirst({
      where: { id, deletedAt: null },
      select: { id: true },
    });
    if (!item) throw new NotFoundException('Позиция МБП не найдена.');
    throw new ConflictException(
      'Нельзя удалить позицию МБП с ненулевым остатком. Сначала спишите остаток.',
    );
  }

  listMbpEmployees() {
    return this.prisma.user.findMany({
      where: {
        deletedAt: null,
        isActive: true,
        roles: {
          none: { role: { code: { in: ['SUPPLIER', 'BUYER'] } } },
        },
      },
      orderBy: { fullName: 'asc' },
      select: { id: true, fullName: true },
    });
  }

  listMbpIssues() {
    return this.prisma.mbpIssue.findMany({
      orderBy: { issuedAt: 'desc' },
      select: {
        id: true,
        quantity: true,
        reason: true,
        issuedAt: true,
        employee: { select: { id: true, fullName: true } },
        item: { select: { id: true, name: true, unit: true } },
      },
    });
  }

  async listMbpMovements() {
    const [receipts, issues] = await Promise.all([
      this.prisma.mbpReceipt.findMany({
        orderBy: { receivedAt: 'desc' },
        select: {
          id: true,
          quantity: true,
          documentNumber: true,
          receivedAt: true,
          item: { select: { id: true, name: true, unit: true } },
        },
      }),
      this.prisma.mbpIssue.findMany({
        orderBy: { issuedAt: 'desc' },
        select: {
          id: true,
          quantity: true,
          reason: true,
          issuedAt: true,
          employee: { select: { id: true, fullName: true } },
          item: { select: { id: true, name: true, unit: true } },
        },
      }),
    ]);

    return [
      ...receipts.map((receipt) => ({
        id: receipt.id,
        type: 'RECEIPT' as const,
        quantity: receipt.quantity,
        note: receipt.documentNumber,
        occurredAt: receipt.receivedAt,
        employee: null,
        item: receipt.item,
      })),
      ...issues.map((issue) => ({
        id: issue.id,
        type: 'ISSUE' as const,
        quantity: issue.quantity,
        note: issue.reason,
        occurredAt: issue.issuedAt,
        employee: issue.employee,
        item: issue.item,
      })),
    ].sort((a, b) => b.occurredAt.getTime() - a.occurredAt.getTime());
  }

  async receiveMbp(input: CreateMbpReceiptDto, actorId: string) {
    const name = input.name.trim();
    const unit = input.unit.trim();
    if (!name || !unit) {
      throw new BadRequestException(
        'Укажите наименование и единицу измерения.',
      );
    }
    const identityKey = mbpIdentityKey(name, unit);
    const quantity = new Prisma.Decimal(input.quantity);

    return this.prisma.$transaction(async (transaction) => {
      const item = await transaction.mbpItem.upsert({
        where: { identityKey },
        create: { identityKey, name, unit, quantity },
        update: {
          quantity: { increment: quantity },
          deletedAt: null,
        },
        select: { id: true, name: true, unit: true, quantity: true },
      });
      await transaction.mbpReceipt.create({
        data: {
          itemId: item.id,
          quantity,
          documentNumber: input.documentNumber?.trim() ?? '',
          createdById: actorId,
        },
      });
      return item;
    });
  }

  async issueMbp(input: CreateMbpIssueDto, actorId: string) {
    const [issue] = await this.issueMbpBatch({ items: [input] }, actorId);
    return issue;
  }

  async issueMbpBatch(input: CreateMbpIssueBatchDto, actorId: string) {
    return this.prisma.$transaction(async (transaction) => {
      const itemIds = input.items.map((line) => line.itemId);
      const employeeIds = [
        ...new Set(input.items.map((line) => line.employeeUserId)),
      ];
      const [items, employees] = await Promise.all([
        transaction.mbpItem.findMany({
          where: { id: { in: itemIds }, deletedAt: null },
          select: { id: true },
        }),
        transaction.user.findMany({
          where: {
            id: { in: employeeIds },
            deletedAt: null,
            isActive: true,
            roles: {
              none: { role: { code: { in: ['SUPPLIER', 'BUYER'] } } },
            },
          },
          select: { id: true },
        }),
      ]);
      const itemsById = new Set(items.map((item) => item.id));
      const employeesById = new Set(employees.map((employee) => employee.id));
      if (itemsById.size !== itemIds.length) {
        throw new NotFoundException('Одна из позиций МБП не найдена.');
      }
      if (employeesById.size !== employeeIds.length) {
        throw new NotFoundException(
          'Один из сотрудников не найден или неактивен.',
        );
      }

      const issues = [];
      for (const line of input.items) {
        const quantity = new Prisma.Decimal(line.quantity);
        const updated = await transaction.mbpItem.updateMany({
          where: {
            id: line.itemId,
            deletedAt: null,
            quantity: { gte: quantity },
          },
          data: { quantity: { decrement: quantity } },
        });
        if (updated.count !== 1) {
          throw new BadRequestException(
            `Недостаточно остатка МБП «${line.itemId}» для списания.`,
          );
        }
        issues.push(
          await transaction.mbpIssue.create({
            data: {
              itemId: line.itemId,
              employeeUserId: line.employeeUserId,
              quantity,
              reason: line.reason?.trim() ?? '',
              issuedById: actorId,
            },
            select: {
              id: true,
              quantity: true,
              issuedAt: true,
              employee: { select: { id: true, fullName: true } },
              item: { select: { id: true, name: true, unit: true } },
            },
          }),
        );
      }
      return issues;
    });
  }

  async receive(input: CreateStockReceiptDto, userId: string) {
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
      await this.ensureStorekeeperWarehouseAccess(
        transaction,
        userId,
        input.warehouseId,
      );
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

  async issue(input: CreateStockIssueDto, userId: string) {
    const quantity = new Prisma.Decimal(input.quantity);
    const reason = input.reason?.trim() ?? '';
    const documentNumber = input.documentNumber?.trim() ?? '';

    return this.prisma.$transaction(async (transaction) => {
      await this.ensureStorekeeperWarehouseAccess(
        transaction,
        userId,
        input.warehouseId,
      );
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

  listShipmentBuyers() {
    return this.prisma.buyer.findMany({
      where: { deletedAt: null, isActive: true },
      orderBy: { name: 'asc' },
      select: {
        id: true,
        name: true,
        taxId: true,
        registrationCountry: true,
        address: true,
        contactPerson: true,
        email: true,
        phone: true,
      },
    });
  }

  async listShipments(userId: string) {
    const shipments = await this.prisma.stockShipment.findMany({
      orderBy: [{ shipmentDate: 'desc' }, { createdAt: 'desc' }],
      include: {
        lines: { orderBy: { id: 'asc' } },
        documents: { orderBy: [{ documentDate: 'desc' }, { number: 'asc' }] },
        warehouse: {
          select: {
            id: true,
            number: true,
            address: true,
            storekeeperUserId: true,
          },
        },
      },
    });
    const isStorekeeper = await this.prisma.userRole.findFirst({
      where: { userId, role: { code: 'STOREKEEPER' } },
      select: { userId: true },
    });
    if (!isStorekeeper) return shipments;

    return shipments.map((shipment) =>
      shipment.paymentMethod === StockShipmentPaymentMethod.CASH
        ? shipment
        : {
            ...shipment,
            totalAmount: null,
            ttnVatAmount: null,
            lines: shipment.lines.map((line) => ({
              ...line,
              unitPrice: null,
              lineTotal: null,
            })),
          },
    );
  }

  async updateShipmentTtnDetails(
    id: string,
    input: UpdateShipmentTtnDetailsDto,
  ) {
    if (Object.values(input).every((value) => value === undefined)) {
      throw new BadRequestException('Укажите реквизиты ТТН-1 для сохранения.');
    }

    const shipment = await this.prisma.stockShipment.findUnique({
      where: { id },
      select: { id: true },
    });
    if (!shipment) throw new NotFoundException('Отгрузка не найдена.');

    await this.prisma.stockShipment.update({
      where: { id },
      data: {
        ...(input.ttnNumber === undefined
          ? {}
          : { ttnNumber: input.ttnNumber.trim() }),
        ...(input.ttnShipperName === undefined
          ? {}
          : { ttnShipperName: input.ttnShipperName.trim() }),
        ...(input.ttnShipperTaxId === undefined
          ? {}
          : { ttnShipperTaxId: input.ttnShipperTaxId.trim() }),
        ...(input.ttnShipperAddress === undefined
          ? {}
          : { ttnShipperAddress: input.ttnShipperAddress.trim() }),
        ...(input.ttnPayerName === undefined
          ? {}
          : { ttnPayerName: input.ttnPayerName.trim() }),
        ...(input.ttnPayerAddress === undefined
          ? {}
          : { ttnPayerAddress: input.ttnPayerAddress.trim() }),
        ...(input.ttnCarrierName === undefined
          ? {}
          : { ttnCarrierName: input.ttnCarrierName.trim() }),
        ...(input.ttnCarrierTaxId === undefined
          ? {}
          : { ttnCarrierTaxId: input.ttnCarrierTaxId.trim() }),
        ...(input.ttnCarrierAddress === undefined
          ? {}
          : { ttnCarrierAddress: input.ttnCarrierAddress.trim() }),
        ...(input.ttnLoadingPoint === undefined
          ? {}
          : { ttnLoadingPoint: input.ttnLoadingPoint.trim() }),
        ...(input.ttnUnloadingPoint === undefined
          ? {}
          : { ttnUnloadingPoint: input.ttnUnloadingPoint.trim() }),
        ...(input.vehicleNumber === undefined
          ? {}
          : { vehicleNumber: input.vehicleNumber.trim() }),
        ...(input.driverName === undefined
          ? {}
          : { driverName: input.driverName.trim() }),
        ...(input.ttnTrailerNumber === undefined
          ? {}
          : { ttnTrailerNumber: input.ttnTrailerNumber.trim() }),
        ...(input.ttnTripSheetNumber === undefined
          ? {}
          : { ttnTripSheetNumber: input.ttnTripSheetNumber.trim() }),
        ...(input.ttnBasis === undefined
          ? {}
          : { ttnBasis: input.ttnBasis.trim() }),
        ...(input.ttnPackageCount === undefined
          ? {}
          : { ttnPackageCount: input.ttnPackageCount }),
        ...(input.ttnGrossWeight === undefined
          ? {}
          : {
              ttnGrossWeight:
                input.ttnGrossWeight === null
                  ? null
                  : new Prisma.Decimal(input.ttnGrossWeight),
            }),
        ...(input.ttnVatAmount === undefined
          ? {}
          : {
              ttnVatAmount:
                input.ttnVatAmount === null
                  ? null
                  : new Prisma.Decimal(input.ttnVatAmount),
            }),
      },
      select: { id: true },
    });
    return { saved: true };
  }

  async createShipment(input: CreateStockShipmentDto, userId: string) {
    return this.prisma.$transaction(async (transaction) => {
      await this.ensureStorekeeperWarehouseAccess(
        transaction,
        userId,
        input.warehouseId,
      );
      const prepared = await this.prepareShipment(transaction, input, userId);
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

  async updateShipment(
    id: string,
    input: CreateStockShipmentDto,
    userId: string,
  ) {
    return this.prisma.$transaction(async (transaction) => {
      const existing = await transaction.stockShipment.findUnique({
        where: { id },
        select: {
          warehouseId: true,
          status: true,
          lines: { select: { itemId: true, quantity: true } },
        },
      });
      if (!existing) throw new NotFoundException('Отгрузка не найдена.');
      if (existing.status === StockShipmentStatus.SHIPPED) {
        throw new ConflictException('Отгруженную отгрузку нельзя изменить.');
      }
      const isStorekeeper = await transaction.userRole.findFirst({
        where: { userId, role: { code: 'STOREKEEPER' } },
        select: { userId: true },
      });
      if (isStorekeeper) {
        throw new ForbiddenException(
          'План отгрузки может изменить только бухгалтер.',
        );
      }
      await this.ensureStorekeeperWarehouseAccess(
        transaction,
        userId,
        existing.warehouseId,
      );
      const prepared = await this.prepareShipment(transaction, input, userId);
      await this.ensureStorekeeperWarehouseAccess(
        transaction,
        userId,
        prepared.warehouseId,
      );

      await this.changeShipmentInventory(
        transaction,
        existing.warehouseId,
        existing.lines,
        'restore',
      );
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
          status: StockShipmentStatus.WAITING_STOREKEEPER,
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

  async confirmShipment(
    id: string,
    input: ConfirmStockShipmentDto,
    userId: string,
  ) {
    return this.prisma.$transaction(async (transaction) => {
      const shipment = await transaction.stockShipment.findUnique({
        where: { id },
        select: {
          id: true,
          status: true,
          warehouseId: true,
          paymentMethod: true,
          lines: { select: { id: true, quantity: true } },
        },
      });
      if (!shipment) throw new NotFoundException('Отгрузка не найдена.');
      const isStorekeeper = await transaction.userRole.findFirst({
        where: { userId, role: { code: 'STOREKEEPER' } },
        select: { userId: true },
      });
      if (!isStorekeeper) {
        throw new ForbiddenException(
          'Подтвердить отгрузку может только кладовщик.',
        );
      }
      await this.ensureStorekeeperWarehouseAccess(
        transaction,
        userId,
        shipment.warehouseId,
      );
      if (shipment.status !== StockShipmentStatus.WAITING_STOREKEEPER) {
        throw new ConflictException(
          'Эта отгрузка сейчас не ожидает проверки кладовщиком.',
        );
      }

      const checkedLines = new Map(input.lines.map((line) => [line.id, line]));
      if (
        checkedLines.size !== shipment.lines.length ||
        shipment.lines.some((line) => !checkedLines.has(line.id))
      ) {
        throw new BadRequestException(
          'Укажите фактическое количество для каждой позиции.',
        );
      }
      if (input.lines.some((line) => !line.checked)) {
        throw new BadRequestException('Отметьте проверку каждой позиции.');
      }

      const mismatches = shipment.lines.filter((line) => {
        const checkedLine = checkedLines.get(line.id);
        return (
          checkedLine === undefined ||
          !line.quantity.equals(new Prisma.Decimal(checkedLine.actualQuantity))
        );
      });
      if (
        input.action === StockShipmentConfirmationAction.SHIP &&
        mismatches.length > 0
      ) {
        throw new BadRequestException(
          'Есть расхождения по количеству. Запросите корректировку отгрузки.',
        );
      }
      if (
        input.action === StockShipmentConfirmationAction.REQUEST_CORRECTION &&
        mismatches.length === 0
      ) {
        throw new BadRequestException(
          'Расхождений нет. Используйте кнопку «Отгружено».',
        );
      }

      for (const line of shipment.lines) {
        const checkedLine = checkedLines.get(line.id);
        if (!checkedLine) continue;
        await transaction.stockShipmentLine.update({
          where: { id: line.id },
          data: {
            checkedQuantity: new Prisma.Decimal(checkedLine.actualQuantity),
            isChecked: checkedLine.checked,
          },
        });
      }

      const updatedShipment = await transaction.stockShipment.update({
        where: { id },
        data: {
          status:
            input.action === StockShipmentConfirmationAction.SHIP
              ? StockShipmentStatus.SHIPPED
              : StockShipmentStatus.CORRECTION_REQUESTED,
        },
        include: {
          lines: { orderBy: { id: 'asc' } },
          documents: { orderBy: [{ documentDate: 'desc' }, { number: 'asc' }] },
          warehouse: { select: { id: true, number: true } },
        },
      });
      if (shipment.paymentMethod === StockShipmentPaymentMethod.CASH) {
        return updatedShipment;
      }
      return {
        ...updatedShipment,
        totalAmount: null,
        lines: updatedShipment.lines.map((line) => ({
          ...line,
          unitPrice: null,
          lineTotal: null,
        })),
      };
    });
  }

  async priceShipment(id: string, input: UpdateStockShipmentPricingDto) {
    return this.prisma.$transaction(async (transaction) => {
      const shipment = await transaction.stockShipment.findUnique({
        where: { id },
        select: {
          id: true,
          totalAmount: true,
          lines: { select: { id: true, quantity: true } },
        },
      });
      if (!shipment) throw new NotFoundException('Отгрузка не найдена.');
      if (shipment.totalAmount !== null) {
        throw new ConflictException('Отгрузка уже оценена.');
      }

      const pricesByLineId = new Map(
        input.lines.map((line) => [line.id, line.unitPrice]),
      );
      if (
        pricesByLineId.size !== shipment.lines.length ||
        shipment.lines.some((line) => !pricesByLineId.has(line.id))
      ) {
        throw new BadRequestException(
          'Укажите цену для каждой позиции отгрузки.',
        );
      }

      let totalAmount = new Prisma.Decimal(0);
      for (const line of shipment.lines) {
        const unitPrice = new Prisma.Decimal(pricesByLineId.get(line.id)!);
        const lineTotal = line.quantity
          .mul(unitPrice)
          .toDecimalPlaces(2, Prisma.Decimal.ROUND_HALF_UP);
        totalAmount = totalAmount.plus(lineTotal);
        await transaction.stockShipmentLine.update({
          where: { id: line.id },
          data: { unitPrice, lineTotal },
        });
      }

      return transaction.stockShipment.update({
        where: { id },
        data: { totalAmount },
        include: {
          lines: { orderBy: { id: 'asc' } },
          documents: { orderBy: [{ documentDate: 'desc' }, { number: 'asc' }] },
          warehouse: { select: { id: true, number: true } },
        },
      });
    });
  }

  async removeShipment(id: string, userId: string) {
    return this.prisma.$transaction(async (transaction) => {
      const shipment = await transaction.stockShipment.findUnique({
        where: { id },
        select: {
          warehouseId: true,
          status: true,
          lines: { select: { itemId: true, quantity: true } },
        },
      });
      if (!shipment) throw new NotFoundException('Отгрузка не найдена.');
      const isStorekeeper = await transaction.userRole.findFirst({
        where: { userId, role: { code: 'STOREKEEPER' } },
        select: { userId: true },
      });
      if (isStorekeeper && shipment.status === StockShipmentStatus.SHIPPED) {
        throw new ForbiddenException(
          'Кладовщик не может удалить уже отгруженную позицию.',
        );
      }
      await this.ensureStorekeeperWarehouseAccess(
        transaction,
        userId,
        shipment.warehouseId,
      );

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
    userId: string,
  ) {
    const isStorekeeper = await transaction.userRole.findFirst({
      where: { userId, role: { code: 'STOREKEEPER' } },
      select: { userId: true },
    });
    const pricedLineCount = input.lines.filter(
      (line) => line.unitPrice !== undefined && line.unitPrice !== null,
    ).length;
    if (pricedLineCount > 0 && pricedLineCount !== input.lines.length) {
      throw new BadRequestException(
        'Укажите цену для всех позиций или оставьте всю отгрузку без оценки.',
      );
    }
    if (isStorekeeper && pricedLineCount > 0) {
      throw new ForbiddenException(
        'Кладовщик не может указывать стоимость отгрузки.',
      );
    }
    if (
      isStorekeeper &&
      (input.paymentMethod ?? StockShipmentPaymentMethod.CASHLESS) !==
        StockShipmentPaymentMethod.CASH
    ) {
      throw new BadRequestException(
        'Кладовщик может оформить только отгрузку за наличный расчет.',
      );
    }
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
      const unitPrice =
        line.unitPrice === undefined || line.unitPrice === null
          ? null
          : new Prisma.Decimal(line.unitPrice);
      const lineTotal =
        unitPrice === null
          ? null
          : quantity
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
      documentDate: new Date(
        `${document.documentDate.slice(0, 10)}T00:00:00.000Z`,
      ),
    }));
    const totalAmount =
      lines[0].lineTotal === null
        ? null
        : lines.reduce(
            (total, line) => total.plus(line.lineTotal!),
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
      paymentMethod: input.paymentMethod ?? StockShipmentPaymentMethod.CASHLESS,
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
      select: { id: true, storekeeperUserId: true },
    });
    if (!warehouse) throw new NotFoundException('Склад не найден.');
    return warehouse;
  }

  private async ensureActiveStorekeeper(userId: string | null) {
    if (!userId) {
      throw new BadRequestException(
        'Выберите пользователя с ролью «Кладовщик».',
      );
    }
    const storekeeper = await this.prisma.user.findFirst({
      where: {
        id: userId,
        isActive: true,
        deletedAt: null,
        roles: { some: { role: { code: 'STOREKEEPER' } } },
      },
      select: { id: true },
    });
    if (!storekeeper) {
      throw new BadRequestException(
        'Выберите активного пользователя с ролью «Кладовщик».',
      );
    }
  }

  private async ensureStorekeeperWarehouseAccess(
    transaction: Prisma.TransactionClient,
    userId: string,
    warehouseId: string,
  ) {
    const assignment = await transaction.userRole.findFirst({
      where: { userId, role: { code: 'STOREKEEPER' } },
      select: { userId: true },
    });
    if (!assignment) return;

    const warehouse = await transaction.stockWarehouse.findFirst({
      where: {
        id: warehouseId,
        storekeeperUserId: userId,
        deletedAt: null,
      },
      select: { id: true },
    });
    if (!warehouse) {
      throw new ForbiddenException(
        'Складские операции доступны только на закрепленном за вами складе.',
      );
    }
  }

  private async getStorekeeperWarehouseId(
    userId: string,
  ): Promise<string | null | undefined> {
    const assignment = await this.prisma.userRole.findFirst({
      where: { userId, role: { code: 'STOREKEEPER' } },
      select: { userId: true },
    });
    if (!assignment) return undefined;

    const warehouse = await this.prisma.stockWarehouse.findFirst({
      where: { storekeeperUserId: userId, deletedAt: null },
      select: { id: true },
    });
    return warehouse?.id ?? null;
  }

  private storekeeperItemScope(warehouseId: string) {
    return {
      AND: [
        {
          OR: [
            { balances: { some: { warehouseId } } },
            { receipts: { some: { warehouseId } } },
            { issues: { some: { warehouseId } } },
            { shipmentLines: { some: { shipment: { warehouseId } } } },
          ],
        },
        { balances: { none: { warehouseId: { not: warehouseId } } } },
        { receipts: { none: { warehouseId: { not: warehouseId } } } },
        { issues: { none: { warehouseId: { not: warehouseId } } } },
        {
          shipmentLines: {
            none: { shipment: { warehouseId: { not: warehouseId } } },
          },
        },
      ],
    };
  }

  private async ensureStorekeeperItemAccess(
    itemId: string,
    userId: string,
  ): Promise<string | undefined> {
    const warehouseId = await this.getStorekeeperWarehouseId(userId);
    if (warehouseId === undefined) return undefined;
    if (!warehouseId) {
      throw new ForbiddenException(
        'Для управления товарами назначьте вам склад.',
      );
    }

    const item = await this.prisma.stockItem.findFirst({
      where: { id: itemId, ...this.storekeeperItemScope(warehouseId) },
      select: { id: true },
    });
    if (!item) {
      throw new ForbiddenException(
        'Изменять товар можно только если он относится к вашему складу.',
      );
    }
    return warehouseId;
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

function mbpIdentityKey(name: string, unit: string): string {
  return createHash('sha256')
    .update(
      `${name.toLocaleLowerCase('ru-RU')}\u0000${unit.toLocaleLowerCase('ru-RU')}`,
    )
    .digest('hex');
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
