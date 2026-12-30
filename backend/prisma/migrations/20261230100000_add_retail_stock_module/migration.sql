CREATE TYPE "RetailStockStatus" AS ENUM ('WHOLE', 'PIECE', 'REMNANT', 'SCRAP', 'SHIPPED');
CREATE TYPE "RetailPriceBasis" AS ENUM ('METER', 'TON');
CREATE TYPE "RetailConsumableMovementType" AS ENUM ('RECEIPT', 'ISSUE');

CREATE TABLE "RetailReceipt" (
    "id" TEXT NOT NULL,
    "receivedAt" DATE NOT NULL,
    "supplierName" VARCHAR(200) NOT NULL DEFAULT '',
    "documentNumber" VARCHAR(100) NOT NULL DEFAULT '',
    "note" VARCHAR(500) NOT NULL DEFAULT '',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "RetailReceipt_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "RetailReceipt_receivedAt_idx" ON "RetailReceipt"("receivedAt");

CREATE SEQUENCE "RetailStockUnit_registryNumber_seq";
CREATE TABLE "RetailStockUnit" (
    "id" TEXT NOT NULL,
    "registryNumber" INTEGER NOT NULL DEFAULT nextval('"RetailStockUnit_registryNumber_seq"'),
    "warehouseId" TEXT NOT NULL,
    "receiptId" TEXT,
    "categoryName" VARCHAR(100) NOT NULL,
    "itemName" VARCHAR(200) NOT NULL,
    "attributes" JSONB NOT NULL DEFAULT '{}',
    "diameterMm" DECIMAL(10,3),
    "wallMm" DECIMAL(10,3),
    "originalLengthM" DECIMAL(12,3) NOT NULL,
    "remainingLengthM" DECIMAL(12,3) NOT NULL,
    "status" "RetailStockStatus" NOT NULL DEFAULT 'WHOLE',
    "note" VARCHAR(500) NOT NULL DEFAULT '',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "RetailStockUnit_pkey" PRIMARY KEY ("id")
);
ALTER SEQUENCE "RetailStockUnit_registryNumber_seq" OWNED BY "RetailStockUnit"."registryNumber";
CREATE UNIQUE INDEX "RetailStockUnit_registryNumber_key" ON "RetailStockUnit"("registryNumber");
CREATE INDEX "RetailStockUnit_warehouseId_status_idx" ON "RetailStockUnit"("warehouseId", "status");
CREATE INDEX "RetailStockUnit_categoryName_itemName_idx" ON "RetailStockUnit"("categoryName", "itemName");
CREATE INDEX "RetailStockUnit_createdAt_idx" ON "RetailStockUnit"("createdAt");
ALTER TABLE "RetailStockUnit" ADD CONSTRAINT "RetailStockUnit_warehouseId_fkey"
  FOREIGN KEY ("warehouseId") REFERENCES "StockWarehouse"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "RetailStockUnit" ADD CONSTRAINT "RetailStockUnit_receiptId_fkey"
  FOREIGN KEY ("receiptId") REFERENCES "RetailReceipt"("id") ON DELETE SET NULL ON UPDATE CASCADE;

CREATE TABLE "RetailShipment" (
    "id" TEXT NOT NULL,
    "unitId" TEXT NOT NULL,
    "shipmentDate" DATE NOT NULL,
    "shippedLengthM" DECIMAL(12,3) NOT NULL,
    "remnantStatus" "RetailStockStatus",
    "customerName" VARCHAR(200) NOT NULL DEFAULT '',
    "customerType" VARCHAR(50) NOT NULL DEFAULT '',
    "ttnNumber" VARCHAR(100) NOT NULL DEFAULT '',
    "eripNumber" VARCHAR(100) NOT NULL DEFAULT '',
    "contractNumber" VARCHAR(100) NOT NULL DEFAULT '',
    "powerOfAttorney" VARCHAR(100) NOT NULL DEFAULT '',
    "carrierName" VARCHAR(200) NOT NULL DEFAULT '',
    "transportType" VARCHAR(100) NOT NULL DEFAULT '',
    "driverName" VARCHAR(200) NOT NULL DEFAULT '',
    "vehicleNumber" VARCHAR(50) NOT NULL DEFAULT '',
    "priceBasis" "RetailPriceBasis" NOT NULL DEFAULT 'TON',
    "pricePerUnit" DECIMAL(14,4) NOT NULL DEFAULT 0,
    "pipeCost" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "deliveryCost" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "cutCount" INTEGER NOT NULL DEFAULT 0,
    "cutCost" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "oxygenQuantity" DECIMAL(12,3) NOT NULL DEFAULT 0,
    "oxygenUnitPrice" DECIMAL(14,4) NOT NULL DEFAULT 0,
    "oxygenCost" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "propaneQuantity" DECIMAL(12,3) NOT NULL DEFAULT 0,
    "propaneUnitPrice" DECIMAL(14,4) NOT NULL DEFAULT 0,
    "propaneCost" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "baseCalculation" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "note" VARCHAR(1000) NOT NULL DEFAULT '',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "RetailShipment_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "RetailShipment_shipmentDate_idx" ON "RetailShipment"("shipmentDate");
CREATE INDEX "RetailShipment_unitId_shipmentDate_idx" ON "RetailShipment"("unitId", "shipmentDate");
ALTER TABLE "RetailShipment" ADD CONSTRAINT "RetailShipment_unitId_fkey"
  FOREIGN KEY ("unitId") REFERENCES "RetailStockUnit"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TABLE "RetailConsumable" (
    "id" TEXT NOT NULL,
    "code" VARCHAR(50) NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "unit" VARCHAR(20) NOT NULL,
    "balance" DECIMAL(14,3) NOT NULL DEFAULT 0,
    "minimumBalance" DECIMAL(14,3) NOT NULL DEFAULT 2,
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "RetailConsumable_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "RetailConsumable_code_key" ON "RetailConsumable"("code");
INSERT INTO "RetailConsumable" ("id", "code", "name", "unit") VALUES
  ('retail-oxygen', 'oxygen', 'Кислород', 'баллон'),
  ('retail-propane', 'propane', 'Пропан', 'баллон'),
  ('retail-inert-gas', 'inert-gas', 'Инертный газ', 'баллон'),
  ('retail-discs', 'discs', 'Отрезные круги', 'шт.'),
  ('retail-electrodes', 'electrodes', 'Электроды', 'кг');

CREATE TABLE "RetailConsumableMovement" (
    "id" TEXT NOT NULL,
    "consumableId" TEXT NOT NULL,
    "shipmentId" TEXT,
    "movementType" "RetailConsumableMovementType" NOT NULL,
    "quantity" DECIMAL(14,3) NOT NULL,
    "movedAt" DATE NOT NULL,
    "note" VARCHAR(500) NOT NULL DEFAULT '',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "RetailConsumableMovement_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "RetailConsumableMovement_consumableId_movedAt_idx"
  ON "RetailConsumableMovement"("consumableId", "movedAt");
CREATE INDEX "RetailConsumableMovement_shipmentId_idx" ON "RetailConsumableMovement"("shipmentId");
ALTER TABLE "RetailConsumableMovement" ADD CONSTRAINT "RetailConsumableMovement_consumableId_fkey"
  FOREIGN KEY ("consumableId") REFERENCES "RetailConsumable"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "RetailConsumableMovement" ADD CONSTRAINT "RetailConsumableMovement_shipmentId_fkey"
  FOREIGN KEY ("shipmentId") REFERENCES "RetailShipment"("id") ON DELETE SET NULL ON UPDATE CASCADE;

CREATE TABLE "RetailPayrollBase" (
    "month" VARCHAR(7) NOT NULL,
    "shipmentBase" DECIMAL(14,2),
    "cuttingBase" DECIMAL(14,2),
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "RetailPayrollBase_pkey" PRIMARY KEY ("month")
);
CREATE TABLE "RetailPayrollRecord" (
    "id" TEXT NOT NULL,
    "month" VARCHAR(7) NOT NULL,
    "employeeUserId" TEXT NOT NULL,
    "base" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "cuttingRate" DECIMAL(8,3) NOT NULL DEFAULT 0,
    "shipmentRate" DECIMAL(8,3) NOT NULL DEFAULT 0,
    "bonus" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "extra" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "deduction" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "advance" DECIMAL(14,2) NOT NULL DEFAULT 0,
    "paid" BOOLEAN NOT NULL DEFAULT false,
    "note" VARCHAR(1000) NOT NULL DEFAULT '',
    CONSTRAINT "RetailPayrollRecord_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "RetailPayrollRecord_month_employeeUserId_key"
  ON "RetailPayrollRecord"("month", "employeeUserId");
CREATE INDEX "RetailPayrollRecord_month_idx" ON "RetailPayrollRecord"("month");
ALTER TABLE "RetailPayrollRecord" ADD CONSTRAINT "RetailPayrollRecord_employeeUserId_fkey"
  FOREIGN KEY ("employeeUserId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

INSERT INTO "Permission" ("id", "code", "description")
VALUES (
    gen_random_uuid()::text,
    'stock:retail:payroll',
    'Просмотр и редактирование расчёта зарплат розничного склада'
)
ON CONFLICT ("code") DO NOTHING;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE role."code" IN ('ADMIN', 'ACCOUNTANT')
  AND permission."code" = 'stock:retail:payroll'
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
