CREATE TYPE "StockShipmentPaymentMethod" AS ENUM ('CASHLESS', 'CASH', 'ERIP');

ALTER TABLE "StockShipment"
    ADD COLUMN "paymentMethod" "StockShipmentPaymentMethod" NOT NULL DEFAULT 'CASHLESS';
