ALTER TABLE "StockShipment"
    ADD COLUMN "buyerId" TEXT;

ALTER TABLE "StockShipment"
    ADD CONSTRAINT "StockShipment_buyerId_fkey"
    FOREIGN KEY ("buyerId") REFERENCES "Buyer"("id")
    ON DELETE SET NULL ON UPDATE CASCADE;

CREATE INDEX "StockShipment_buyerId_idx"
    ON "StockShipment"("buyerId");
