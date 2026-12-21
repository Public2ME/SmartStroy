import { BadRequestException } from '@nestjs/common';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { PrismaService } from '../prisma/prisma.service.js';
import { WarehouseService } from './warehouse.service.js';

describe('WarehouseService', () => {
  let service: WarehouseService;
  let storedState: unknown;

  beforeEach(() => {
    storedState = undefined;
    const transaction = {
      warehouseState: {
        upsert: vi.fn(async ({ create }: { create: { data: unknown } }) => {
          storedState ??= create.data;
          return {};
        }),
        update: vi.fn(async ({ data }: { data: { data: unknown } }) => {
          storedState = data.data;
          return {};
        }),
      },
      $queryRaw: vi.fn(async () => [{ data: storedState }]),
    };
    const prisma = {
      $transaction: vi.fn(
        async <T>(operation: (tx: typeof transaction) => Promise<T>) =>
          operation(transaction),
      ),
    } as unknown as PrismaService;
    service = new WarehouseService(prisma);
  });

  it('initializes the warehouse from all 80 source pipe records', async () => {
    const snapshot = await service.snapshot('2026-11');

    expect(snapshot.pipes).toHaveLength(80);
    expect(snapshot.incomingLogs[0]?.idsRange).toBe('№1 – №80');
  });

  it('rejects shipments longer than the current pipe remainder', async () => {
    await expect(
      service.ship({
        pipeId: 1,
        shippedLen: 20,
        ship_date: '2026-11-20',
        client: 'Покупатель',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
  });

  it('does not allow consumable balances to become negative', async () => {
    await expect(
      service.moveConsumable({
        itemKey: 'oxygen',
        type: 'out',
        qty: 1,
        date: '2026-11-20',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);

    const snapshot = await service.snapshot('2026-11');
    expect(
      snapshot.consumables.find((item) => item.key === 'oxygen')?.balance,
    ).toBe(0);
  });

  it('records a partial shipment and updates stock balances atomically', async () => {
    await service.moveConsumable({
      itemKey: 'oxygen',
      type: 'in',
      qty: 2,
      date: '2026-11-20',
    });

    await service.ship({
      pipeId: 1,
      shippedLen: 2,
      ship_date: '2026-11-20',
      client: 'Покупатель',
      oxygen: 1,
      oxygenPrice: 3,
      cuts: 1,
      remnantStatus: 'REMNANT',
    });

    const snapshot = await service.snapshot('2026-11');
    const pipe = snapshot.pipes.find((item) => item.id === 1);
    expect(pipe?.expense).toBe(2);
    expect(pipe?.status).toBe('REMNANT');
    expect(
      snapshot.consumables.find((item) => item.key === 'oxygen')?.balance,
    ).toBe(1);
    expect(snapshot.shipments[0]?.oxygen_cost).toBe(3);
  });
});
