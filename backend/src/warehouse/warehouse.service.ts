import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateIncomingDto } from './dto/create-incoming.dto.js';
import { CreateShipmentDto } from './dto/create-shipment.dto.js';
import { MoveConsumableDto } from './dto/move-consumable.dto.js';
import { SaveSalaryDto } from './dto/save-salary.dto.js';
import { UpdatePipeDto } from './dto/update-pipe.dto.js';
import { initialStock } from './initial-stock.js';

export type PipeStatus = 'WHOLE' | 'PIECE' | 'REMNANT' | 'SCRAP' | 'SHIPPED';

export interface PipeRecord {
  id: number;
  diam: number;
  wall: number;
  length: number;
  expense: number;
  status: PipeStatus;
  [key: string]: string | number | undefined;
}

export interface ShipmentRecord {
  uid: string;
  pipeId: number;
  diam: number;
  wall: number;
  shippedLen: number;
  remnantAfter: number;
  weightTons: number;
  ship_date: string;
  cuts: number;
  oxygen: number;
  oxygen_cost: number;
  propane: number;
  propane_cost: number;
  cut_cost: number;
  pipe_cost: number;
  delivery: number;
  client: string;
  client_type: string;
  transport_type: string;
  driver: string;
  carrier: string;
  vehicle: string;
  poa: string;
  ttn: string;
  contract: string;
  base_calc: number;
  note: string;
  [key: string]: string | number;
}

export interface IncomingRecord {
  uid: string;
  date: string;
  supplier: string;
  doc: string;
  diam: number | string;
  wall: number | string;
  qty: number;
  totalLen: number;
  totalTons: number;
  idsRange: string;
}

export interface ConsumableRecord {
  name: string;
  unit: string;
  balance: number;
}

export interface MovementRecord {
  uid: string;
  date: string;
  itemKey: string;
  itemName: string;
  type: 'in' | 'out';
  qty: number;
  note: string;
}

export interface SalaryRecord {
  employeeId: string;
  employeeName: string;
  base: number;
  rateCut: number;
  rateShip: number;
  bonus: number;
  deduct: number;
  advance: number;
  paid: boolean;
  note: string;
}

interface WarehouseState {
  activeMonth: string;
  pipes: PipeRecord[];
  shipments: ShipmentRecord[];
  incomingLogs: IncomingRecord[];
  consumables: Record<string, ConsumableRecord>;
  consumableLogs: MovementRecord[];
  salary: Record<string, SalaryRecord[]>;
  salaryBase: Record<string, { ship: number; cut: number }>;
}

const employeeDefaults = [
  { employeeId: 'gorbach', employeeName: 'Горбач В.В.' },
  { employeeId: 'hirevich', employeeName: 'Хиревич Е.С.' },
  { employeeId: 'goncharuk', employeeName: 'Гончарук О.Г.' },
];

const consumableDefaults: Record<string, ConsumableRecord> = {
  oxygen: { name: 'Кислород технический', unit: 'бал.', balance: 0 },
  propane: { name: 'Пропан-бутан', unit: 'бал.', balance: 0 },
  inert: { name: 'Инертный газ', unit: 'бал.', balance: 0 },
  discs: { name: 'Круги отрезные 230/400 мм', unit: 'шт.', balance: 0 },
  electrodes: { name: 'Электроды сварочные', unit: 'пач.', balance: 0 },
};

const money = (value: number) =>
  Math.round((value + Number.EPSILON) * 100) / 100;
const round3 = (value: number) =>
  Math.round((value + Number.EPSILON) * 1000) / 1000;
const weightTons = (diam: number, wall: number, length: number) =>
  (0.0246615 * wall * (diam - wall) * length) / 1000;
const remaining = (pipe: PipeRecord) =>
  Math.max(0, money(pipe.length - pipe.expense));
const isValidMonth = (month: string) => /^\d{4}-(0[1-9]|1[0-2])$/.test(month);

@Injectable()
export class WarehouseService {
  constructor(private readonly prisma: PrismaService) {}

  async snapshot(month: string) {
    if (!isValidMonth(month)) {
      throw new BadRequestException('Месяц должен быть в формате ГГГГ-ММ.');
    }

    return this.withState((state) => {
      const monthShipments = state.shipments.filter((shipment) =>
        shipment.ship_date.startsWith(month),
      );
      const salaryBase = state.salaryBase[month] ?? {
        ship: money(
          monthShipments.reduce(
            (sum, shipment) =>
              sum + Math.max(0, shipment.base_calc - shipment.cut_cost),
            0,
          ),
        ),
        cut: money(
          monthShipments.reduce((sum, shipment) => sum + shipment.cut_cost, 0),
        ),
      };
      return {
        ...state,
        consumables: Object.entries(state.consumables).map(([key, item]) => ({
          key,
          ...item,
        })),
        salary:
          state.salary[month] ??
          employeeDefaults.map((employee) => ({
            ...employee,
            base: 0,
            rateCut: 0,
            rateShip: 0,
            bonus: 0,
            deduct: 0,
            advance: 0,
            paid: false,
            note: '',
          })),
        salaryBase,
      };
    });
  }

  async receive(input: CreateIncomingDto) {
    return this.withState((state) => {
      const startId =
        state.pipes.reduce((max, pipe) => Math.max(max, pipe.id), 0) + 1;
      const lengths = input.lengths.map((length) => money(length));
      const status = input.status ?? 'AUTO';
      let totalLength = 0;

      for (const [index, length] of lengths.entries()) {
        totalLength += length;
        const pipeId = startId + index;
        const pipeStatus =
          status === 'AUTO' ? (length < 6 ? 'PIECE' : 'WHOLE') : status;
        state.pipes.push({
          id: pipeId,
          diam: input.diam,
          wall: input.wall,
          length,
          expense: 0,
          status: pipeStatus as PipeStatus,
          ship_date: '',
          cuts: 0,
          oxygen: 0,
          propane: 0,
          delivery: 0,
          client: '',
          vehicle: '',
          client_type: '',
          ttn: '',
          base_calc: 0,
          note: `Приход: ${input.supplier} (${input.doc})`,
          contract: '',
          supplier: input.supplier.trim(),
          incoming_doc: input.doc.trim(),
          incoming_date: input.date,
          purchase_price_per_ton: input.pricePerTon ?? 0,
          pipe_cost: money(
            weightTons(input.diam, input.wall, length) *
              (input.pricePerTon ?? 0),
          ),
          poa: '',
          transport_type: '',
          driver: '',
          carrier: '',
          oxygen_cost: 0,
          propane_cost: 0,
          cut_cost: 0,
        });
      }

      state.incomingLogs.unshift({
        uid: `inc-${crypto.randomUUID()}`,
        date: input.date,
        supplier: input.supplier.trim(),
        doc: input.doc.trim(),
        diam: input.diam,
        wall: input.wall,
        qty: lengths.length,
        totalLen: money(totalLength),
        totalTons: round3(weightTons(input.diam, input.wall, totalLength)),
        idsRange:
          lengths.length === 1
            ? `№${startId}`
            : `№${startId} – №${startId + lengths.length - 1}`,
      });

      return { created: lengths.length, firstPipeId: startId };
    });
  }

  async changePipe(pipeId: number, input: UpdatePipeDto) {
    return this.withState((state) => {
      const pipe = state.pipes.find((item) => item.id === pipeId);
      if (!pipe) throw new NotFoundException('Труба не найдена.');

      const nextLength = input.length ?? pipe.length;
      const nextExpense = input.expense ?? pipe.expense;
      if (nextExpense > nextLength) {
        throw new BadRequestException(
          'Отгруженная длина не может превышать исходную.',
        );
      }

      Object.assign(pipe, input);
      return pipe;
    });
  }

  async ship(input: CreateShipmentDto) {
    return this.withState((state) => {
      const pipe = state.pipes.find((item) => item.id === input.pipeId);
      if (!pipe) throw new NotFoundException('Труба не найдена.');

      const available = remaining(pipe);
      const shippedLen = money(input.shippedLen);
      if (shippedLen <= 0 || shippedLen > available) {
        throw new BadRequestException(
          `Доступная длина трубы — ${available.toFixed(2)} м.`,
        );
      }

      const oxygen = input.oxygen ?? 0;
      const propane = input.propane ?? 0;
      this.assertConsumableBalance(state, 'oxygen', oxygen);
      this.assertConsumableBalance(state, 'propane', propane);

      const oxygenCost = money(
        input.oxygen_cost ?? oxygen * (input.oxygenPrice ?? 0),
      );
      const propaneCost = money(
        input.propane_cost ?? propane * (input.propanePrice ?? 0),
      );
      const cutCost = money(input.cut_cost ?? 0);
      const pipeCost = money(input.pipe_cost ?? 0);
      const delivery = money(input.delivery ?? 0);
      const base = money(
        input.base_calc ??
          pipeCost + delivery + oxygenCost + propaneCost + cutCost,
      );
      const remnantAfter = money(available - shippedLen);
      const shipment: ShipmentRecord = {
        uid: `ship-${crypto.randomUUID()}`,
        pipeId: pipe.id,
        diam: pipe.diam,
        wall: pipe.wall,
        shippedLen,
        remnantAfter,
        weightTons: round3(weightTons(pipe.diam, pipe.wall, shippedLen)),
        ship_date: input.ship_date,
        cuts: input.cuts ?? 0,
        oxygen,
        oxygen_cost: oxygenCost,
        propane,
        propane_cost: propaneCost,
        cut_cost: cutCost,
        pipe_cost: pipeCost,
        delivery,
        client: input.client.trim(),
        client_type: input.client_type ?? 'Организация',
        transport_type: input.transport_type ?? 'Организация',
        driver: input.driver ?? '',
        carrier: input.carrier ?? '',
        vehicle: input.vehicle ?? '',
        poa: input.poa ?? '',
        ttn: input.ttn ?? '',
        contract: input.contract ?? '',
        base_calc: base,
        note: input.note ?? '',
      };

      pipe.expense = money(pipe.expense + shippedLen);
      pipe.ship_date = input.ship_date;
      pipe.cuts = Number(pipe.cuts ?? 0) + shipment.cuts;
      pipe.oxygen = money(Number(pipe.oxygen ?? 0) + oxygen);
      pipe.oxygen_cost = money(Number(pipe.oxygen_cost ?? 0) + oxygenCost);
      pipe.propane = money(Number(pipe.propane ?? 0) + propane);
      pipe.propane_cost = money(Number(pipe.propane_cost ?? 0) + propaneCost);
      pipe.cut_cost = money(Number(pipe.cut_cost ?? 0) + cutCost);
      pipe.pipe_cost = money(Number(pipe.pipe_cost ?? 0) + pipeCost);
      pipe.delivery = money(Number(pipe.delivery ?? 0) + delivery);
      pipe.base_calc = money(Number(pipe.base_calc ?? 0) + base);
      pipe.client = appendUnique(String(pipe.client ?? ''), shipment.client);
      pipe.ttn = appendUnique(String(pipe.ttn ?? ''), shipment.ttn);
      pipe.client_type = shipment.client_type;
      pipe.transport_type = shipment.transport_type;
      pipe.driver = shipment.driver || String(pipe.driver ?? '');
      pipe.carrier = shipment.carrier || String(pipe.carrier ?? '');
      pipe.vehicle = shipment.vehicle || String(pipe.vehicle ?? '');
      pipe.poa = shipment.poa || String(pipe.poa ?? '');
      pipe.contract = shipment.contract || String(pipe.contract ?? '');
      pipe.note = appendUnique(String(pipe.note ?? ''), shipment.note);
      pipe.status =
        remnantAfter <= 0.001
          ? 'SHIPPED'
          : ((input.remnantStatus ?? 'REMNANT') as PipeStatus);
      state.shipments.unshift(shipment);

      if (oxygen > 0) {
        this.applyMovement(state, {
          itemKey: 'oxygen',
          type: 'out',
          qty: oxygen,
          date: input.ship_date,
          note: `Отгрузка/рез трубы №${pipe.id} (${shipment.client})`,
        });
      }
      if (propane > 0) {
        this.applyMovement(state, {
          itemKey: 'propane',
          type: 'out',
          qty: propane,
          date: input.ship_date,
          note: `Отгрузка/рез трубы №${pipe.id} (${shipment.client})`,
        });
      }
      return shipment;
    });
  }

  async moveConsumable(input: MoveConsumableDto) {
    return this.withState((state) => {
      if (!state.consumables[input.itemKey]) {
        throw new BadRequestException('Неизвестный материал.');
      }
      this.applyMovement(state, input);
      return state.consumables[input.itemKey];
    });
  }

  async saveSalary(month: string, input: SaveSalaryDto) {
    if (!isValidMonth(month)) {
      throw new BadRequestException('Месяц должен быть в формате ГГГГ-ММ.');
    }
    return this.withState((state) => {
      state.salary[month] = input.employees.map((employee) => ({
        employeeId: employee.employeeId,
        employeeName: employee.employeeName,
        base: money(employee.base),
        rateCut: employee.rateCut,
        rateShip: employee.rateShip,
        bonus: money(employee.bonus),
        deduct: money(employee.deduct),
        advance: money(employee.advance),
        paid: employee.paid,
        note: employee.note ?? '',
      }));
      state.salaryBase[month] = {
        ship: money(input.shipBase),
        cut: money(input.cutBase),
      };
      return {
        salary: state.salary[month],
        salaryBase: state.salaryBase[month],
      };
    });
  }

  private assertConsumableBalance(
    state: WarehouseState,
    itemKey: string,
    quantity: number,
  ) {
    const balance = state.consumables[itemKey]?.balance;
    if (balance === undefined || balance < quantity) {
      throw new BadRequestException(
        `Недостаточно материала «${state.consumables[itemKey]?.name ?? itemKey}». Остаток: ${balance ?? 0}.`,
      );
    }
  }

  private applyMovement(
    state: WarehouseState,
    input: Pick<
      MoveConsumableDto,
      'itemKey' | 'type' | 'qty' | 'date' | 'note'
    >,
  ) {
    const item = state.consumables[input.itemKey];
    if (!item) throw new BadRequestException('Неизвестный материал.');
    if (input.type === 'out') {
      this.assertConsumableBalance(state, input.itemKey, input.qty);
    }

    item.balance = money(
      item.balance + (input.type === 'in' ? input.qty : -input.qty),
    );
    state.consumableLogs.unshift({
      uid: `cons-${crypto.randomUUID()}`,
      date: input.date,
      itemKey: input.itemKey,
      itemName: `${item.name} (${item.unit})`,
      type: input.type as 'in' | 'out',
      qty: money(input.qty),
      note:
        input.note?.trim() ||
        (input.type === 'in'
          ? 'Пополнение запасов'
          : 'Расход на участке резки'),
    });
  }

  private async withState<T>(
    operation: (state: WarehouseState) => T,
  ): Promise<T> {
    return this.prisma.$transaction(async (transaction) => {
      await transaction.warehouseState.upsert({
        where: { id: 'default' },
        create: {
          id: 'default',
          data: this.initialState() as unknown as Prisma.InputJsonValue,
        },
        update: {},
      });
      const rows = await transaction.$queryRaw<Array<{ data: unknown }>>`
        SELECT "data" FROM "WarehouseState" WHERE "id" = 'default' FOR UPDATE
      `;
      const state = this.parseState(rows[0]?.data);
      const result = operation(state);
      await transaction.warehouseState.update({
        where: { id: 'default' },
        data: { data: state as unknown as Prisma.InputJsonValue },
      });
      return result;
    });
  }

  private parseState(value: unknown): WarehouseState {
    if (
      typeof value !== 'object' ||
      value === null ||
      !('pipes' in value) ||
      !Array.isArray(value.pipes) ||
      !('shipments' in value) ||
      !Array.isArray(value.shipments)
    ) {
      throw new Error('Warehouse state in database is malformed.');
    }
    return value as WarehouseState;
  }

  private initialState(): WarehouseState {
    const pipes: PipeRecord[] = initialStock.map((record) => {
      const pipe = { ...record } as unknown as PipeRecord;
      pipe.status =
        remaining(pipe) <= 0.001
          ? 'SHIPPED'
          : pipe.expense > 0
            ? 'REMNANT'
            : pipe.length < 6
              ? 'PIECE'
              : 'WHOLE';
      pipe.poa = pipe.poa ?? '';
      pipe.transport_type =
        pipe.transport_type ?? (pipe.expense > 0 ? 'Организация' : '');
      pipe.driver = pipe.driver ?? '';
      pipe.carrier = pipe.carrier ?? '';
      pipe.pipe_cost = pipe.pipe_cost ?? 0;
      pipe.oxygen_cost = pipe.oxygen_cost ?? 0;
      pipe.propane_cost = pipe.propane_cost ?? 0;
      pipe.cut_cost = pipe.cut_cost ?? 0;
      return pipe;
    });
    const shipments: ShipmentRecord[] = [];

    for (const pipe of pipes) {
      if (pipe.expense <= 0) continue;
      const source = pipe as Record<string, string | number | undefined>;
      const vehicle = String(source.vehicle ?? '');
      const [vehicleInfo, driverInfo] = vehicle.split('Водитель');
      if (!pipe.driver && driverInfo) {
        pipe.vehicle = vehicleInfo.trim().replace(/,\s*$/, '');
        pipe.driver = driverInfo.trim();
      }
      shipments.push({
        uid: `init-${pipe.id}`,
        pipeId: pipe.id,
        diam: pipe.diam,
        wall: pipe.wall,
        shippedLen: pipe.expense,
        remnantAfter: remaining(pipe),
        weightTons: round3(weightTons(pipe.diam, pipe.wall, pipe.expense)),
        ship_date: String(pipe.ship_date || '2026-11-11'),
        cuts: Number(pipe.cuts || 0),
        oxygen: Number(pipe.oxygen || 0),
        oxygen_cost: Number(pipe.oxygen_cost || 0),
        propane: Number(pipe.propane || 0),
        propane_cost: Number(pipe.propane_cost || 0),
        cut_cost: Number(pipe.cut_cost || 0),
        pipe_cost: Number(pipe.pipe_cost || 0),
        delivery: Number(pipe.delivery || 0),
        client: String(pipe.client || ''),
        client_type: String(pipe.client_type || 'Организация'),
        transport_type: String(pipe.transport_type || 'Организация'),
        driver: String(pipe.driver || ''),
        carrier: String(pipe.carrier || ''),
        vehicle: String(pipe.vehicle || ''),
        poa: String(pipe.poa || ''),
        ttn: String(pipe.ttn || ''),
        contract: String(pipe.contract || ''),
        base_calc: Number(pipe.base_calc || 0),
        note: String(pipe.note || ''),
      });
    }

    const totalLength = pipes.reduce((sum, pipe) => sum + pipe.length, 0);
    const totalTons = pipes.reduce(
      (sum, pipe) => sum + weightTons(pipe.diam, pipe.wall, pipe.length),
      0,
    );
    return {
      activeMonth: '2026-11',
      pipes,
      shipments,
      incomingLogs: [
        {
          uid: 'inc-init',
          date: '2026-11-01',
          supplier: 'Стартовый остаток (Ноябрь 26)',
          doc: 'Расчетная таблица_Розница_12.11.26',
          diam: '89–1220',
          wall: 'разные',
          qty: pipes.length,
          totalLen: money(totalLength),
          totalTons: round3(totalTons),
          idsRange: '№1 – №80',
        },
      ],
      consumables: structuredClone(consumableDefaults),
      consumableLogs: [],
      salary: {},
      salaryBase: {},
    };
  }
}

function appendUnique(existing: string, value: string) {
  if (!value) return existing;
  if (!existing) return value;
  return existing.split('; ').includes(value)
    ? existing
    : `${existing}; ${value}`;
}
