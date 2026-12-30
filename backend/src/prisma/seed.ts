import 'dotenv/config';
import { PrismaPg } from '@prisma/adapter-pg';
import * as argon2 from 'argon2';
import { PrismaClient } from '../generated/prisma/client.js';
import { requiredEnv } from './required-env.js';

const databaseUrl = requiredEnv('DATABASE_URL');
const adminEmail = requiredEnv('SEED_ADMIN_EMAIL');
const adminPassword = requiredEnv('SEED_ADMIN_PASSWORD');

const prisma = new PrismaClient({
  adapter: new PrismaPg({ connectionString: databaseUrl }),
});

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
  'stock:read',
  'stock:write',
  'stock:item:manage',
  'stock:operate',
  'stock:shipment:price',
  'stock:shipment:manage',
  'stock:mbp:manage',
  'stock:retail:payroll',
  'warehouse:manage',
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
      'stock:read',
      'stock:write',
      'stock:operate',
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
      'stock:read',
      'stock:write',
      'stock:item:manage',
      'stock:operate',
      'stock:shipment:price',
      'stock:shipment:manage',
      'stock:mbp:manage',
      'warehouse:manage',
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
      'stock:read',
      'stock:item:manage',
      'requisition:approve',
      'po:approve',
      'warehouse:manage',
    ],
  },
  ACCOUNTANT: {
    name: 'Бухгалтер',
    perms: [
      'project:read',
      'supplier:read',
      'buyer:read',
      'stock:read',
      'stock:item:manage',
      'stock:shipment:price',
      'stock:shipment:manage',
      'stock:retail:payroll',
      'invoice:approve',
      'warehouse:manage',
    ],
  },
  STOREKEEPER: {
    name: 'Кладовщик',
    perms: ['stock:read', 'stock:item:manage', 'stock:operate'],
  },
  DRIVER: {
    name: 'Водитель',
    perms: ['stock:read'],
  },
  WORKER: { name: 'Рабочий', perms: [] },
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
}

try {
  await main();
} finally {
  await prisma.$disconnect();
}
