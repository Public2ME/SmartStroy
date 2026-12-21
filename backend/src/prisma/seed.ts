import 'dotenv/config';
import { readFile } from 'node:fs/promises';
import { PrismaPg } from '@prisma/adapter-pg';
import * as argon2 from 'argon2';
import { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { requiredEnv } from './required-env.js';

const databaseUrl = requiredEnv('DATABASE_URL');
const adminEmail = requiredEnv('SEED_ADMIN_EMAIL');
const adminPassword = requiredEnv('SEED_ADMIN_PASSWORD');

const prisma = new PrismaClient({
  adapter: new PrismaPg({ connectionString: databaseUrl }),
});

interface ImportedPositionPrice {
  id: string;
  sourceKey: string;
  unit: string;
  currency: 'BYN' | 'RUB';
  amount: string;
  amountWithVat: string | null;
  amountWithoutVat: string | null;
  minAmount: string | null;
  maxAmount: string | null;
}

interface ImportedPositionItem {
  id: string;
  categoryId: string;
  sourceKey: string;
  sourceKind: 'MANUAL' | 'PRICE_LIST' | 'SITE_REFERENCE';
  sourceFile: string;
  name: string;
  unit: string | null;
  attributes: Prisma.InputJsonValue;
  prices: ImportedPositionPrice[];
}

const PERMISSIONS = [
  'user:manage',
  'role:manage',
  'audit:read',
  'project:read',
  'project:write',
  'supplier:read',
  'supplier:write',
  'buyer:read',
  'buyer:write',
  'position:read',
  'position:write',
  'requisition:create',
  'requisition:approve',
  'po:create',
  'po:approve',
  'receipt:create',
  'invoice:approve',
];

const ROLES: Record<string, { name: string; perms: string[] | 'all' }> = {
  ADMIN: { name: 'Администратор', perms: 'all' },
  SITE_MANAGER: {
    name: 'Прораб',
    perms: [
      'project:read',
      'supplier:read',
      'buyer:read',
      'position:read',
      'requisition:create',
      'receipt:create',
    ],
  },
  PROCUREMENT: {
    name: 'Снабженец',
    perms: [
      'project:read',
      'supplier:read',
      'supplier:write',
      'buyer:read',
      'buyer:write',
      'position:read',
      'position:write',
      'requisition:create',
      'po:create',
      'receipt:create',
    ],
  },
  APPROVER: {
    name: 'Согласующий',
    perms: [
      'project:read',
      'supplier:read',
      'buyer:read',
      'position:read',
      'requisition:approve',
      'po:approve',
    ],
  },
  ACCOUNTANT: {
    name: 'Бухгалтер',
    perms: [
      'project:read',
      'supplier:read',
      'buyer:read',
      'position:read',
      'invoice:approve',
    ],
  },
  SUPPLIER: { name: 'Поставщик', perms: [] },
  BUYER: { name: 'Покупатель', perms: [] },
};

async function main() {
  for (const code of PERMISSIONS) {
    await prisma.permission.upsert({
      where: { code },
      update: {},
      create: { code },
    });
  }
  const allPerms = await prisma.permission.findMany();

  for (const [code, def] of Object.entries(ROLES)) {
    const role = await prisma.role.upsert({
      where: { code },
      update: { name: def.name },
      create: { code, name: def.name, isSystem: true },
    });
    const ids =
      def.perms === 'all'
        ? allPerms.map((p) => p.id)
        : allPerms.filter((p) => def.perms.includes(p.code)).map((p) => p.id);
    await prisma.rolePermission.deleteMany({ where: { roleId: role.id } });
    await prisma.rolePermission.createMany({
      data: ids.map((permissionId) => ({ roleId: role.id, permissionId })),
    });
  }

  const admin = await prisma.user.upsert({
    where: { email: adminEmail },
    update: {},
    create: {
      email: adminEmail,
      fullName: 'Администратор',
      passwordHash: await argon2.hash(adminPassword, { type: argon2.argon2id }),
    },
  });
  const adminRole = await prisma.role.findUniqueOrThrow({
    where: { code: 'ADMIN' },
  });
  await prisma.userRole.upsert({
    where: { userId_roleId: { userId: admin.id, roleId: adminRole.id } },
    update: {},
    create: { userId: admin.id, roleId: adminRole.id },
  });

  const assortment = JSON.parse(
    await readFile(
      new URL(
        '../../prisma/seed-data/position-assortment.json',
        import.meta.url,
      ),
      'utf8',
    ),
  ) as ImportedPositionItem[];
  await prisma.$transaction(
    async (transaction) => {
      await transaction.positionItem.deleteMany({
        where: { sourceKind: { in: ['PRICE_LIST', 'SITE_REFERENCE'] } },
      });
      await transaction.positionItem.createMany({
        data: assortment.map((item) => ({
          id: item.id,
          categoryId: item.categoryId,
          sourceKey: item.sourceKey,
          sourceKind: item.sourceKind,
          sourceFile: item.sourceFile,
          name: item.name,
          unit: item.unit,
          attributes: item.attributes,
        })),
      });
      await transaction.positionPrice.createMany({
        data: assortment.flatMap((item) =>
          item.prices.map((price) => ({ ...price, itemId: item.id })),
        ),
      });
    },
    { maxWait: 10_000, timeout: 60_000 },
  );
}

try {
  await main();
} finally {
  await prisma.$disconnect();
}
