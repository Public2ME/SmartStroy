ALTER TABLE "StockShipment"
    ADD COLUMN "shipmentNumber" SERIAL NOT NULL,
    ADD COLUMN "counterpartyContactPerson" VARCHAR(200) NOT NULL DEFAULT '';

UPDATE "StockShipment" AS shipment
SET "counterpartyContactPerson" = COALESCE(buyer."contactPerson", '')
FROM "Buyer" AS buyer
WHERE shipment."buyerId" = buyer."id";

CREATE UNIQUE INDEX "StockShipment_shipmentNumber_key"
    ON "StockShipment"("shipmentNumber");
