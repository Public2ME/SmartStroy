ALTER TABLE "PositionPrice"
ADD COLUMN "amountWithVat" DECIMAL(14,2);

ALTER TABLE "PositionPrice"
ADD CONSTRAINT "PositionPrice_amountWithVat_nonnegative_check"
CHECK ("amountWithVat" IS NULL OR "amountWithVat" >= 0);
