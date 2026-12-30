import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  Prisma,
  RetailConsumableMovementType,
  RetailPriceBasis,
  RetailStockStatus,
} from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import {
  CreateRetailConsumableMovementDto,
  CreateRetailReceiptDto,
  CreateRetailShipmentDto,
  UpdateRetailPayrollBaseDto,
  UpdateRetailPayrollRecordDto,
  UpdateRetailUnitStatusDto,
} from './dto/retail-stock.dto.js';

const unitSelect = {
  id: true,
  registryNumber: true,
  warehouseId: true,
  categoryName: true,
  itemName: true,
  attributes: true,
  diameterMm: true,
  wallMm: true,
  originalLengthM: true,
  remainingLengthM: true,
  status: true,
  note: true,
  createdAt: true,
  warehouse: { select: { number: true } },
  receipt: { select: { supplierName: true, documentNumber: true } },
} as const;

@Injectable()
export class RetailStockService {
  constructor(private readonly prisma: PrismaService) {}

  async listWarehouses(userId: string) {
    const isStorekeeper = await this.isStorekeeper(userId);
    return this.prisma.stockWarehouse.findMany({
      where: {
        deletedAt: null,
        ...(isStorekeeper ? { storekeeperUserId: userId } : {}),
      },
      orderBy: { number: 'asc' },
      select: { id: true, number: true, address: true },
    });
  }

  async listUnits(userId: string) {
    const warehouseIds = await this.getWarehouseScope(userId);
    return this.prisma.retailStockUnit.findMany({
      where: warehouseIds ? { warehouseId: { in: warehouseIds } } : {},
      orderBy: [{ status: 'asc' }, { registryNumber: 'desc' }],
      select: unitSelect,
    });
  }

  async getSummary(userId: string) {
    const warehouseIds = await this.getWarehouseScope(userId);
    const units = await this.prisma.retailStockUnit.findMany({
      where: warehouseIds ? { warehouseId: { in: warehouseIds } } : {},
      select: {
        categoryName: true,
        diameterMm: true,
        wallMm: true,
        status: true,
        remainingLengthM: true,
        originalLengthM: true,
      },
    });
    const groups = new Map<
      string,
      {
        categoryName: string;
        diameterMm: number | null;
        wallMm: number | null;
        units: number;
        totalLengthM: number;
        statuses: Record<string, number>;
      }
    >();
    for (const unit of units) {
      const diameterMm = unit.diameterMm ? Number(unit.diameterMm) : null;
      const wallMm = unit.wallMm ? Number(unit.wallMm) : null;
      const key = `${unit.categoryName}|${diameterMm ?? ''}|${wallMm ?? ''}`;
      const group = groups.get(key) ?? {
        categoryName: unit.categoryName,
        diameterMm,
        wallMm,
        units: 0,
        totalLengthM: 0,
        statuses: {},
      };
      group.units += 1;
      if (unit.status !== RetailStockStatus.SCRAP) {
        group.totalLengthM += Number(unit.remainingLengthM);
      }
      group.statuses[unit.status] = (group.statuses[unit.status] ?? 0) + 1;
      groups.set(key, group);
    }
    return {
      unitCount: units.length,
      problemUnitCount: units.filter(
        (unit) => unit.status === RetailStockStatus.SCRAP,
      ).length,
      availableLengthM: units.reduce(
        (total, unit) =>
          total +
          (unit.status === RetailStockStatus.SCRAP
            ? 0
            : Number(unit.remainingLengthM)),
        0,
      ),
      categories: [...groups.values()],
    };
  }

  async listReceipts(userId: string) {
    const warehouseIds = await this.getWarehouseScope(userId);
    return this.prisma.retailReceipt.findMany({
      where: warehouseIds
        ? { units: { some: { warehouseId: { in: warehouseIds } } } }
        : {},
      orderBy: { receivedAt: 'desc' },
      include: {
        _count: { select: { units: true } },
        units: { select: { warehouse: { select: { number: true } } }, take: 1 },
      },
    });
  }

  async createReceipt(input: CreateRetailReceiptDto, userId: string) {
    return this.prisma.$transaction(async (transaction) => {
      await this.ensureWarehouseAccess(transaction, userId, input.warehouseId);
      const receipt = await transaction.retailReceipt.create({
        data: {
          receivedAt: new Date(input.receivedAt),
          supplierName: input.supplierName.trim(),
          documentNumber: input.documentNumber.trim(),
          note: input.note.trim(),
        },
      });
      await transaction.retailStockUnit.createMany({
        data: input.units.map((unit) => ({
          warehouseId: input.warehouseId,
          receiptId: receipt.id,
          categoryName: unit.categoryName.trim(),
          itemName: unit.itemName.trim(),
          attributes: unit.attributes ?? {},
          diameterMm: unit.diameterMm,
          wallMm: unit.wallMm,
          originalLengthM: unit.lengthM,
          remainingLengthM: unit.lengthM,
          status:
            unit.lengthM < 6
              ? RetailStockStatus.PIECE
              : RetailStockStatus.WHOLE,
          note: unit.note?.trim() ?? '',
        })),
      });
      return transaction.retailReceipt.findUniqueOrThrow({
        where: { id: receipt.id },
        include: { units: { select: unitSelect } },
      });
    });
  }

  async updateUnitStatus(
    unitId: string,
    input: UpdateRetailUnitStatusDto,
    userId: string,
  ) {
    return this.prisma.$transaction(async (transaction) => {
      const unit = await transaction.retailStockUnit.findUnique({
        where: { id: unitId },
        select: { id: true, warehouseId: true, remainingLengthM: true },
      });
      if (!unit) throw new NotFoundException('Позиция не найдена.');
      await this.ensureWarehouseAccess(transaction, userId, unit.warehouseId);
      const isEmpty = Number(unit.remainingLengthM) <= 0;
      if (input.status === RetailStockStatus.SHIPPED && !isEmpty) {
        throw new ConflictException(
          'Нельзя присвоить статус «Отгружена», пока есть остаток.',
        );
      }
      if (input.status !== RetailStockStatus.SHIPPED && isEmpty) {
        throw new ConflictException(
          'У позиции без остатка можно сохранить только статус «Отгружена».',
        );
      }
      return transaction.retailStockUnit.update({
        where: { id: unitId },
        data: { status: input.status },
        select: unitSelect,
      });
    });
  }

  async listShipments(userId: string) {
    const warehouseIds = await this.getWarehouseScope(userId);
    const shipments = await this.prisma.retailShipment.findMany({
      where: warehouseIds
        ? { unit: { warehouseId: { in: warehouseIds } } }
        : {},
      orderBy: [{ shipmentDate: 'desc' }, { createdAt: 'desc' }],
      include: {
        unit: { select: unitSelect },
      },
    });
    if (await this.hasShipmentPricePermission(userId)) return shipments;
    return shipments.map((shipment) => ({
      ...shipment,
      pricePerUnit: new Prisma.Decimal(0),
      pipeCost: new Prisma.Decimal(0),
      deliveryCost: new Prisma.Decimal(0),
      cutCost: new Prisma.Decimal(0),
      oxygenUnitPrice: new Prisma.Decimal(0),
      oxygenCost: new Prisma.Decimal(0),
      propaneUnitPrice: new Prisma.Decimal(0),
      propaneCost: new Prisma.Decimal(0),
      baseCalculation: new Prisma.Decimal(0),
    }));
  }

  async createShipment(
    unitId: string,
    input: CreateRetailShipmentDto,
    userId: string,
  ) {
    if (
      !(await this.hasShipmentPricePermission(userId)) &&
      [
        input.pricePerUnit,
        input.pipeCost,
        input.deliveryCost,
        input.cutCost,
        input.oxygenUnitPrice,
        input.oxygenCost,
        input.propaneUnitPrice,
        input.propaneCost,
        input.baseCalculation,
      ].some((value) => value !== undefined && value > 0)
    ) {
      throw new ForbiddenException(
        'У вас нет разрешения на просмотр и ввод цен отгрузки.',
      );
    }
    return this.prisma.$transaction(async (transaction) => {
      const current = await transaction.retailStockUnit.findUnique({
        where: { id: unitId },
        select: {
          id: true,
          warehouseId: true,
          remainingLengthM: true,
          status: true,
        },
      });
      if (!current) throw new NotFoundException('Позиция не найдена.');
      await this.ensureWarehouseAccess(
        transaction,
        userId,
        current.warehouseId,
      );
      if (current.status === RetailStockStatus.SCRAP) {
        throw new ConflictException(
          'Позицию со статусом «Брак» нельзя отгрузить.',
        );
      }
      if (input.shippedLengthM > Number(current.remainingLengthM) + 0.0005) {
        throw new ConflictException(
          'Длины отгрузки больше доступного остатка.',
        );
      }

      const remainingUpdate = await transaction.retailStockUnit.updateMany({
        where: {
          id: unitId,
          remainingLengthM: { gte: input.shippedLengthM },
        },
        data: { remainingLengthM: { decrement: input.shippedLengthM } },
      });
      if (remainingUpdate.count !== 1) {
        throw new ConflictException(
          'Остаток уже изменился. Обновите список и повторите операцию.',
        );
      }

      const unitAfterCut = await transaction.retailStockUnit.findUniqueOrThrow({
        where: { id: unitId },
        select: { remainingLengthM: true },
      });
      const remaining = Number(unitAfterCut.remainingLengthM);
      const isFullyShipped = remaining <= 0.0005;
      if (!isFullyShipped && !input.remnantStatus) {
        throw new BadRequestException(
          'Укажите статус оставшегося делового остатка.',
        );
      }
      if (
        input.remnantStatus === RetailStockStatus.SHIPPED ||
        input.remnantStatus === RetailStockStatus.WHOLE
      ) {
        throw new BadRequestException(
          'Для остатка выберите «Кусок», «Деловой остаток» или «Брак».',
        );
      }
      const remnantStatus = isFullyShipped
        ? RetailStockStatus.SHIPPED
        : input.remnantStatus!;
      await transaction.retailStockUnit.update({
        where: { id: unitId },
        data: { status: remnantStatus },
      });

      const shipment = await transaction.retailShipment.create({
        data: {
          unitId,
          shipmentDate: new Date(input.shipmentDate),
          shippedLengthM: input.shippedLengthM,
          remnantStatus: isFullyShipped ? null : remnantStatus,
          customerName: input.customerName?.trim() ?? '',
          customerType: input.customerType?.trim() ?? '',
          ttnNumber: input.ttnNumber?.trim() ?? '',
          eripNumber: input.eripNumber?.trim() ?? '',
          contractNumber: input.contractNumber?.trim() ?? '',
          powerOfAttorney: input.powerOfAttorney?.trim() ?? '',
          carrierName: input.carrierName?.trim() ?? '',
          transportType: input.transportType?.trim() ?? '',
          driverName: input.driverName?.trim() ?? '',
          vehicleNumber: input.vehicleNumber?.trim() ?? '',
          priceBasis: input.priceBasis ?? RetailPriceBasis.TON,
          pricePerUnit: input.pricePerUnit ?? 0,
          pipeCost: input.pipeCost ?? 0,
          deliveryCost: input.deliveryCost ?? 0,
          cutCount: input.cutCount ?? 0,
          cutCost: input.cutCost ?? 0,
          oxygenQuantity: input.oxygenQuantity ?? 0,
          oxygenUnitPrice: input.oxygenUnitPrice ?? 0,
          oxygenCost: input.oxygenCost ?? 0,
          propaneQuantity: input.propaneQuantity ?? 0,
          propaneUnitPrice: input.propaneUnitPrice ?? 0,
          propaneCost: input.propaneCost ?? 0,
          baseCalculation: input.baseCalculation ?? 0,
          note: input.note?.trim() ?? '',
        },
      });

      await this.issueShipmentConsumable(
        transaction,
        shipment.id,
        'oxygen',
        input.oxygenQuantity ?? 0,
        input.shipmentDate,
      );
      await this.issueShipmentConsumable(
        transaction,
        shipment.id,
        'propane',
        input.propaneQuantity ?? 0,
        input.shipmentDate,
      );

      return transaction.retailShipment.findUniqueOrThrow({
        where: { id: shipment.id },
        include: { unit: { select: unitSelect } },
      });
    });
  }

  async listConsumables() {
    return this.prisma.retailConsumable.findMany({
      orderBy: { name: 'asc' },
      include: {
        movements: {
          orderBy: [{ movedAt: 'desc' }, { createdAt: 'desc' }],
          take: 50,
          include: {
            shipment: { select: { customerName: true, ttnNumber: true } },
          },
        },
      },
    });
  }

  async createConsumableMovement(
    code: string,
    input: CreateRetailConsumableMovementDto,
  ) {
    return this.prisma.$transaction(async (transaction) => {
      const consumable = await transaction.retailConsumable.findUnique({
        where: { code },
        select: { id: true },
      });
      if (!consumable)
        throw new NotFoundException('Расходный материал не найден.');

      if (input.movementType === RetailConsumableMovementType.ISSUE) {
        const updated = await transaction.retailConsumable.updateMany({
          where: { id: consumable.id, balance: { gte: input.quantity } },
          data: { balance: { decrement: input.quantity } },
        });
        if (updated.count !== 1) {
          throw new ConflictException(
            'Недостаточно остатка расходного материала.',
          );
        }
      } else {
        await transaction.retailConsumable.update({
          where: { id: consumable.id },
          data: { balance: { increment: input.quantity } },
        });
      }

      await transaction.retailConsumableMovement.create({
        data: {
          consumableId: consumable.id,
          movementType: input.movementType,
          quantity: input.quantity,
          movedAt: new Date(input.movedAt),
          note: input.note?.trim() ?? '',
        },
      });
      return transaction.retailConsumable.findUniqueOrThrow({
        where: { id: consumable.id },
      });
    });
  }

  async getPayroll(month: string) {
    this.validateMonth(month);
    const [users, records, base, shipmentTotals, previous] = await Promise.all([
      this.prisma.user.findMany({
        where: {
          isActive: true,
          deletedAt: null,
          roles: { none: { role: { code: { in: ['SUPPLIER', 'BUYER'] } } } },
        },
        orderBy: { fullName: 'asc' },
        select: { id: true, fullName: true },
      }),
      this.prisma.retailPayrollRecord.findMany({ where: { month } }),
      this.prisma.retailPayrollBase.findUnique({ where: { month } }),
      this.getMonthlyShipmentTotals(month),
      this.prisma.retailPayrollRecord.findMany({
        where: { month: { lt: month } },
        orderBy: { month: 'desc' },
      }),
    ]);
    const currentByUser = new Map(
      records.map((record) => [record.employeeUserId, record]),
    );
    const previousByUser = new Map<string, (typeof previous)[number]>();
    for (const record of previous) {
      if (!previousByUser.has(record.employeeUserId)) {
        previousByUser.set(record.employeeUserId, record);
      }
    }
    const shipmentBase =
      base?.shipmentBase === null || base?.shipmentBase === undefined
        ? shipmentTotals.shipmentBase
        : Number(base.shipmentBase);
    const cuttingBase =
      base?.cuttingBase === null || base?.cuttingBase === undefined
        ? shipmentTotals.cuttingBase
        : Number(base.cuttingBase);
    return {
      month,
      shipmentBase,
      cuttingBase,
      shipmentBaseOverride:
        base?.shipmentBase === null || base?.shipmentBase === undefined
          ? null
          : Number(base.shipmentBase),
      cuttingBaseOverride:
        base?.cuttingBase === null || base?.cuttingBase === undefined
          ? null
          : Number(base.cuttingBase),
      employees: users.map((user) => {
        const record = currentByUser.get(user.id);
        const prior = previousByUser.get(user.id);
        const values = {
          base: Number(record?.base ?? prior?.base ?? 0),
          cuttingRate: Number(record?.cuttingRate ?? prior?.cuttingRate ?? 0),
          shipmentRate: Number(
            record?.shipmentRate ?? prior?.shipmentRate ?? 0,
          ),
          bonus: Number(record?.bonus ?? 0),
          extra: Number(record?.extra ?? 0),
          deduction: Number(record?.deduction ?? 0),
          advance: Number(record?.advance ?? 0),
          paid: record?.paid ?? false,
          note: record?.note ?? '',
        };
        const salary =
          values.base +
          (cuttingBase * values.cuttingRate) / 100 +
          (shipmentBase * values.shipmentRate) / 100 +
          values.bonus +
          values.extra -
          values.deduction -
          values.advance;
        return { ...user, ...values, salary };
      }),
    };
  }

  async updatePayrollBase(month: string, input: UpdateRetailPayrollBaseDto) {
    this.validateMonth(month);
    return this.prisma.retailPayrollBase.upsert({
      where: { month },
      create: {
        month,
        shipmentBase: input.shipmentBase,
        cuttingBase: input.cuttingBase,
      },
      update: {
        ...(input.shipmentBase === undefined
          ? {}
          : { shipmentBase: input.shipmentBase }),
        ...(input.cuttingBase === undefined
          ? {}
          : { cuttingBase: input.cuttingBase }),
      },
    });
  }

  async updatePayrollRecord(
    month: string,
    employeeId: string,
    input: UpdateRetailPayrollRecordDto,
  ) {
    this.validateMonth(month);
    const employee = await this.prisma.user.findFirst({
      where: {
        id: employeeId,
        isActive: true,
        deletedAt: null,
        roles: { none: { role: { code: { in: ['SUPPLIER', 'BUYER'] } } } },
      },
      select: { id: true },
    });
    if (!employee) throw new NotFoundException('Сотрудник не найден.');
    const existing = await this.prisma.retailPayrollRecord.findUnique({
      where: { month_employeeUserId: { month, employeeUserId: employeeId } },
    });
    const previous = existing
      ? null
      : await this.prisma.retailPayrollRecord.findFirst({
          where: { employeeUserId: employeeId, month: { lt: month } },
          orderBy: { month: 'desc' },
        });
    return this.prisma.retailPayrollRecord.upsert({
      where: { month_employeeUserId: { month, employeeUserId: employeeId } },
      create: {
        month,
        employeeUserId: employeeId,
        base: input.base ?? previous?.base ?? 0,
        cuttingRate: input.cuttingRate ?? previous?.cuttingRate ?? 0,
        shipmentRate: input.shipmentRate ?? previous?.shipmentRate ?? 0,
        bonus: input.bonus ?? 0,
        extra: input.extra ?? 0,
        deduction: input.deduction ?? 0,
        advance: input.advance ?? 0,
        paid: input.paid ?? false,
        note: input.note?.trim() ?? '',
      },
      update: {
        ...(input.base === undefined ? {} : { base: input.base }),
        ...(input.cuttingRate === undefined
          ? {}
          : { cuttingRate: input.cuttingRate }),
        ...(input.shipmentRate === undefined
          ? {}
          : { shipmentRate: input.shipmentRate }),
        ...(input.bonus === undefined ? {} : { bonus: input.bonus }),
        ...(input.extra === undefined ? {} : { extra: input.extra }),
        ...(input.deduction === undefined
          ? {}
          : { deduction: input.deduction }),
        ...(input.advance === undefined ? {} : { advance: input.advance }),
        ...(input.paid === undefined ? {} : { paid: input.paid }),
        ...(input.note === undefined ? {} : { note: input.note.trim() }),
      },
    });
  }

  private async issueShipmentConsumable(
    transaction: Prisma.TransactionClient,
    shipmentId: string,
    code: string,
    quantity: number,
    movedAt: string,
  ) {
    if (quantity <= 0) return;
    const consumable = await transaction.retailConsumable.findUnique({
      where: { code },
      select: { id: true },
    });
    if (!consumable) {
      throw new ConflictException(
        `Не настроен расходный материал «${code}» для отгрузки.`,
      );
    }
    const updated = await transaction.retailConsumable.updateMany({
      where: { id: consumable.id, balance: { gte: quantity } },
      data: { balance: { decrement: quantity } },
    });
    if (updated.count !== 1) {
      throw new ConflictException(
        `Недостаточно остатка для автоматического списания: ${code}.`,
      );
    }
    await transaction.retailConsumableMovement.create({
      data: {
        consumableId: consumable.id,
        shipmentId,
        movementType: RetailConsumableMovementType.ISSUE,
        quantity,
        movedAt: new Date(movedAt),
        note: 'Списание при оформлении отгрузки',
      },
    });
  }

  private async getMonthlyShipmentTotals(month: string) {
    const start = new Date(`${month}-01T00:00:00.000Z`);
    const end = new Date(
      Date.UTC(start.getUTCFullYear(), start.getUTCMonth() + 1),
    );
    const totals = await this.prisma.retailShipment.aggregate({
      where: { shipmentDate: { gte: start, lt: end } },
      _sum: { baseCalculation: true, cutCost: true },
    });
    return {
      shipmentBase: Number(totals._sum.baseCalculation ?? 0),
      cuttingBase: Number(totals._sum.cutCost ?? 0),
    };
  }

  private validateMonth(month: string) {
    if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) {
      throw new BadRequestException('Укажите месяц в формате ГГГГ-ММ.');
    }
  }

  private async isStorekeeper(userId: string) {
    return Boolean(
      await this.prisma.userRole.findFirst({
        where: { userId, role: { code: 'STOREKEEPER' } },
        select: { userId: true },
      }),
    );
  }

  private async hasShipmentPricePermission(userId: string) {
    return Boolean(
      await this.prisma.userRole.findFirst({
        where: {
          userId,
          role: {
            permissions: {
              some: {
                permission: { code: 'stock:shipment:price' },
              },
            },
          },
        },
        select: { userId: true },
      }),
    );
  }

  private async getWarehouseScope(userId: string): Promise<string[] | null> {
    if (!(await this.isStorekeeper(userId))) return null;
    const warehouses = await this.prisma.stockWarehouse.findMany({
      where: { storekeeperUserId: userId, deletedAt: null },
      select: { id: true },
    });
    return warehouses.map((warehouse) => warehouse.id);
  }

  private async ensureWarehouseAccess(
    transaction: Prisma.TransactionClient,
    userId: string,
    warehouseId: string,
  ) {
    const warehouse = await transaction.stockWarehouse.findFirst({
      where: { id: warehouseId, deletedAt: null },
      select: { id: true, storekeeperUserId: true },
    });
    if (!warehouse) throw new NotFoundException('Склад не найден.');
    const isStorekeeper = await transaction.userRole.findFirst({
      where: { userId, role: { code: 'STOREKEEPER' } },
      select: { userId: true },
    });
    if (isStorekeeper && warehouse.storekeeperUserId !== userId) {
      throw new ForbiddenException(
        'Складские операции доступны только на закрепленном за вами складе.',
      );
    }
  }
}
