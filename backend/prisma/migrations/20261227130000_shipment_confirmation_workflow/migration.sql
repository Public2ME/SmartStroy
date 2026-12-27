CREATE TYPE "StockShipmentStatus" AS ENUM (
    'WAITING_STOREKEEPER',
    'SHIPPED',
    'CORRECTION_REQUESTED'
);

ALTER TABLE "StockShipment"
    ADD COLUMN "status" "StockShipmentStatus";

UPDATE "StockShipment"
SET "status" = 'SHIPPED';

ALTER TABLE "StockShipment"
    ALTER COLUMN "status" SET DEFAULT 'WAITING_STOREKEEPER',
    ALTER COLUMN "status" SET NOT NULL;

ALTER TABLE "StockShipmentLine"
    ADD COLUMN "checkedQuantity" DECIMAL(14, 3),
    ADD COLUMN "isChecked" BOOLEAN NOT NULL DEFAULT false;

INSERT INTO "Permission" ("id", "code", "description")
VALUES (
    gen_random_uuid()::text,
    'stock:shipment:manage',
    'Создание и корректировка отгрузок'
)
ON CONFLICT ("code") DO NOTHING;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE role."code" IN ('ADMIN', 'ACCOUNTANT')
    AND permission."code" = 'stock:shipment:manage'
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
