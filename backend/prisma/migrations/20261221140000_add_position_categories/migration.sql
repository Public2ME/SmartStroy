CREATE TABLE "PositionCategory" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "iconKey" TEXT NOT NULL DEFAULT 'category',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "deletedAt" TIMESTAMP(3),
    CONSTRAINT "PositionCategory_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "PositionCategory_name_idx" ON "PositionCategory"("name");
CREATE INDEX "PositionCategory_deletedAt_idx" ON "PositionCategory"("deletedAt");
CREATE UNIQUE INDEX "PositionCategory_active_name_key"
    ON "PositionCategory"(LOWER("name"))
    WHERE "deletedAt" IS NULL;

INSERT INTO "PositionCategory" ("id", "name", "description", "iconKey", "updatedAt")
VALUES
    ('00000000-0000-4000-8000-000000000001', 'Металлопрокат', 'Трубы, листы, балки и профильный прокат для объектов.', 'materials', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000002', 'ВУС, ППУ и ПИ', 'Изоляция и трубы для инженерных сетей.', 'shield', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000003', 'Арматура', 'Арматурный прокат для железобетонных конструкций.', 'construction', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000004', 'Рельсы', 'Рельсовый прокат для промышленных задач.', 'train', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000005', 'Балка', 'Двутавры и балки для несущих конструкций.', 'beam', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000006', 'Детали трубопроводов', 'Отводы, переходы, тройники и фасонный прокат.', 'components', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000007', 'Спецтрубы', 'Специальные трубы и полимерные системы.', 'factory', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000008', 'Трубы малого диаметра', 'Трубный прокат для инженерных и производственных задач.', 'water', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000009', 'Промышленное и б/у сырьё', 'Трубы б/у, лом и материалы вторичного рынка.', 'recycling', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000010', 'Шпунт', 'Шпунтовой прокат для котлованов и укрепления грунта.', 'foundation', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000011', 'Скользящие опоры', 'Опоры и элементы для прокладки трубопроводов.', 'support', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000012', 'Труба электросварная', 'Стальные электросварные трубы для строительства и производства.', 'horizontalRule', CURRENT_TIMESTAMP),
    ('00000000-0000-4000-8000-000000000013', 'Труба б/у', 'Лежалые и восстановленные трубы для строительных задач.', 'recycling', CURRENT_TIMESTAMP);

INSERT INTO "Permission" ("id", "code", "description")
VALUES
    (gen_random_uuid()::text, 'position:read', 'Просмотр категорий позиций'),
    (gen_random_uuid()::text, 'position:write', 'Управление категориями позиций')
ON CONFLICT ("code") DO NOTHING;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE
    (permission."code" = 'position:read' AND role."code" IN (
        'ADMIN', 'SITE_MANAGER', 'PROCUREMENT', 'APPROVER', 'ACCOUNTANT'
    ))
    OR (permission."code" = 'position:write' AND role."code" IN (
        'ADMIN', 'PROCUREMENT'
    ))
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
