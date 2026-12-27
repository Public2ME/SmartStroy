ALTER TABLE "StockShipment"
    ALTER COLUMN "totalAmount" DROP NOT NULL;

ALTER TABLE "StockShipmentLine"
    ALTER COLUMN "unitPrice" DROP NOT NULL,
    ALTER COLUMN "lineTotal" DROP NOT NULL;

INSERT INTO "Permission" ("id", "code", "description")
VALUES (
    gen_random_uuid()::text,
    'stock:shipment:price',
    'Указание стоимости отгрузок'
)
ON CONFLICT ("code") DO NOTHING;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE role."code" IN ('ADMIN', 'ACCOUNTANT')
    AND permission."code" = 'stock:shipment:price'
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
