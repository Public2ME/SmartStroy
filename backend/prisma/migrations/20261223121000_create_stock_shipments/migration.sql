CREATE TYPE "StockShipmentCounterpartyType" AS ENUM (
    'LEGAL_ENTITY',
    'SOLE_PROPRIETOR',
    'INDIVIDUAL'
);

CREATE TYPE "StockShipmentDocumentType" AS ENUM (
    'INVOICE',
    'WAYBILL',
    'CMR',
    'ACT',
    'OTHER'
);

CREATE TABLE "StockShipment" (
    "id" TEXT NOT NULL,
    "shipmentDate" DATE NOT NULL,
    "counterpartyType" "StockShipmentCounterpartyType" NOT NULL,
    "counterpartyName" VARCHAR(200) NOT NULL,
    "counterpartyUnp" VARCHAR(32) NOT NULL DEFAULT '',
    "counterpartyAddress" VARCHAR(500) NOT NULL DEFAULT '',
    "counterpartyPhone" VARCHAR(50) NOT NULL DEFAULT '',
    "warehouseId" TEXT NOT NULL,
    "warehouseNumber" VARCHAR(100) NOT NULL,
    "storekeeperName" VARCHAR(200) NOT NULL,
    "vehicleNumber" VARCHAR(50) NOT NULL DEFAULT '',
    "driverName" VARCHAR(200) NOT NULL DEFAULT '',
    "currency" VARCHAR(3) NOT NULL DEFAULT 'BYN',
    "totalAmount" DECIMAL(14,2) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "StockShipment_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockShipment_totalAmount_check" CHECK ("totalAmount" >= 0),
    CONSTRAINT "StockShipment_warehouseId_fkey"
        FOREIGN KEY ("warehouseId") REFERENCES "StockWarehouse"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE "StockShipmentLine" (
    "id" TEXT NOT NULL,
    "shipmentId" TEXT NOT NULL,
    "itemId" TEXT NOT NULL,
    "itemName" VARCHAR(200) NOT NULL,
    "unit" VARCHAR(20) NOT NULL,
    "attributes" JSONB NOT NULL DEFAULT '{}',
    "attributeUnits" JSONB NOT NULL DEFAULT '{}',
    "quantity" DECIMAL(14,3) NOT NULL,
    "unitPrice" DECIMAL(14,4) NOT NULL,
    "lineTotal" DECIMAL(14,2) NOT NULL,
    CONSTRAINT "StockShipmentLine_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockShipmentLine_quantity_check" CHECK ("quantity" > 0),
    CONSTRAINT "StockShipmentLine_unitPrice_check" CHECK ("unitPrice" >= 0),
    CONSTRAINT "StockShipmentLine_lineTotal_check" CHECK ("lineTotal" >= 0),
    CONSTRAINT "StockShipmentLine_shipmentId_fkey"
        FOREIGN KEY ("shipmentId") REFERENCES "StockShipment"("id")
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "StockShipmentLine_itemId_fkey"
        FOREIGN KEY ("itemId") REFERENCES "StockItem"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE "StockShipmentDocument" (
    "id" TEXT NOT NULL,
    "shipmentId" TEXT NOT NULL,
    "type" "StockShipmentDocumentType" NOT NULL,
    "number" VARCHAR(100) NOT NULL,
    "documentDate" DATE,
    CONSTRAINT "StockShipmentDocument_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockShipmentDocument_shipmentId_fkey"
        FOREIGN KEY ("shipmentId") REFERENCES "StockShipment"("id")
        ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX "StockShipment_shipmentDate_idx"
    ON "StockShipment"("shipmentDate");
CREATE INDEX "StockShipment_warehouseId_shipmentDate_idx"
    ON "StockShipment"("warehouseId", "shipmentDate");
CREATE INDEX "StockShipment_counterpartyName_shipmentDate_idx"
    ON "StockShipment"("counterpartyName", "shipmentDate");
CREATE INDEX "StockShipmentLine_shipmentId_idx"
    ON "StockShipmentLine"("shipmentId");
CREATE INDEX "StockShipmentLine_itemId_idx"
    ON "StockShipmentLine"("itemId");
CREATE INDEX "StockShipmentDocument_shipmentId_idx"
    ON "StockShipmentDocument"("shipmentId");
