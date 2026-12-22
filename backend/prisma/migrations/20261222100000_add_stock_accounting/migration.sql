CREATE TABLE "StockCategory" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "nameKey" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "imageUrl" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "StockCategory_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockCategory_name_nonempty_check" CHECK (length(trim("name")) > 0)
);

CREATE UNIQUE INDEX "StockCategory_nameKey_key" ON "StockCategory"("nameKey");

CREATE TABLE "StockWarehouse" (
    "id" TEXT NOT NULL,
    "number" TEXT NOT NULL,
    "address" TEXT NOT NULL,
    "storekeeperName" TEXT NOT NULL,
    "phone" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "deletedAt" TIMESTAMP(3),
    CONSTRAINT "StockWarehouse_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockWarehouse_number_nonempty_check" CHECK (length(trim("number")) > 0),
    CONSTRAINT "StockWarehouse_number_key" UNIQUE ("number")
);

CREATE INDEX "StockWarehouse_deletedAt_number_idx"
    ON "StockWarehouse"("deletedAt", "number");

CREATE TABLE "StockItem" (
    "id" TEXT NOT NULL,
    "identityKey" TEXT NOT NULL,
    "categoryId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "unit" TEXT NOT NULL,
    "quantity" DECIMAL(14,3) NOT NULL DEFAULT 0,
    "attributes" JSONB NOT NULL DEFAULT '{}',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "StockItem_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockItem_quantity_nonnegative_check" CHECK ("quantity" >= 0),
    CONSTRAINT "StockItem_categoryId_fkey"
        FOREIGN KEY ("categoryId") REFERENCES "StockCategory"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE UNIQUE INDEX "StockItem_identityKey_key" ON "StockItem"("identityKey");
CREATE INDEX "StockItem_categoryId_name_idx" ON "StockItem"("categoryId", "name");

CREATE TABLE "StockBalance" (
    "id" TEXT NOT NULL,
    "itemId" TEXT NOT NULL,
    "warehouseId" TEXT NOT NULL,
    "quantity" DECIMAL(14,3) NOT NULL DEFAULT 0,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "StockBalance_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockBalance_quantity_nonnegative_check" CHECK ("quantity" >= 0),
    CONSTRAINT "StockBalance_itemId_fkey"
        FOREIGN KEY ("itemId") REFERENCES "StockItem"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "StockBalance_warehouseId_fkey"
        FOREIGN KEY ("warehouseId") REFERENCES "StockWarehouse"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE UNIQUE INDEX "StockBalance_itemId_warehouseId_key"
    ON "StockBalance"("itemId", "warehouseId");
CREATE INDEX "StockBalance_warehouseId_idx" ON "StockBalance"("warehouseId");

CREATE TABLE "StockReceipt" (
    "id" TEXT NOT NULL,
    "itemId" TEXT NOT NULL,
    "supplierId" TEXT NOT NULL,
    "warehouseId" TEXT NOT NULL,
    "quantity" DECIMAL(14,3) NOT NULL,
    "contractNumber" TEXT NOT NULL DEFAULT '',
    "deliveryDate" DATE NOT NULL,
    "vehicleNumber" TEXT NOT NULL DEFAULT '',
    "driverName" TEXT NOT NULL DEFAULT '',
    "ttnCmr" TEXT NOT NULL DEFAULT '',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "StockReceipt_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockReceipt_quantity_positive_check" CHECK ("quantity" > 0),
    CONSTRAINT "StockReceipt_itemId_fkey"
        FOREIGN KEY ("itemId") REFERENCES "StockItem"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "StockReceipt_supplierId_fkey"
        FOREIGN KEY ("supplierId") REFERENCES "Supplier"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "StockReceipt_warehouseId_fkey"
        FOREIGN KEY ("warehouseId") REFERENCES "StockWarehouse"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX "StockReceipt_itemId_createdAt_idx"
    ON "StockReceipt"("itemId", "createdAt");
CREATE INDEX "StockReceipt_supplierId_deliveryDate_idx"
    ON "StockReceipt"("supplierId", "deliveryDate");
CREATE INDEX "StockReceipt_warehouseId_deliveryDate_idx"
    ON "StockReceipt"("warehouseId", "deliveryDate");

INSERT INTO "Permission" ("id", "code", "description")
VALUES
    (gen_random_uuid()::text, 'stock:read', 'Просмотр складского учета'),
    (gen_random_uuid()::text, 'stock:write', 'Управление складским учетом')
ON CONFLICT ("code") DO NOTHING;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE
    (permission."code" = 'stock:read' AND role."code" IN (
        'ADMIN', 'SITE_MANAGER', 'PROCUREMENT', 'ACCOUNTANT'
    ))
    OR (permission."code" = 'stock:write' AND role."code" IN (
        'ADMIN', 'SITE_MANAGER', 'PROCUREMENT'
    ))
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
