CREATE TABLE "StockIssue" (
    "id" TEXT NOT NULL,
    "itemId" TEXT NOT NULL,
    "warehouseId" TEXT NOT NULL,
    "quantity" DECIMAL(14,3) NOT NULL,
    "reason" TEXT NOT NULL DEFAULT '',
    "documentNumber" TEXT NOT NULL DEFAULT '',
    "issuedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "StockIssue_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "StockIssue_quantity_positive_check" CHECK ("quantity" > 0),
    CONSTRAINT "StockIssue_itemId_fkey"
        FOREIGN KEY ("itemId") REFERENCES "StockItem"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "StockIssue_warehouseId_fkey"
        FOREIGN KEY ("warehouseId") REFERENCES "StockWarehouse"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX "StockIssue_itemId_issuedAt_idx"
    ON "StockIssue"("itemId", "issuedAt");
CREATE INDEX "StockIssue_warehouseId_issuedAt_idx"
    ON "StockIssue"("warehouseId", "issuedAt");
