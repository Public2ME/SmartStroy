CREATE TYPE "PositionSourceKind" AS ENUM ('MANUAL', 'PRICE_LIST', 'SITE_REFERENCE');
CREATE TYPE "PositionCurrency" AS ENUM ('BYN', 'RUB');

CREATE TABLE "PositionItem" (
    "id" TEXT NOT NULL,
    "categoryId" TEXT NOT NULL,
    "sourceKey" TEXT,
    "sourceKind" "PositionSourceKind" NOT NULL DEFAULT 'MANUAL',
    "sourceFile" TEXT,
    "name" TEXT NOT NULL,
    "unit" TEXT,
    "attributes" JSONB NOT NULL DEFAULT '{}',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "deletedAt" TIMESTAMP(3),
    CONSTRAINT "PositionItem_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "PositionItem_name_nonempty_check" CHECK (length(trim("name")) > 0),
    CONSTRAINT "PositionItem_categoryId_fkey"
        FOREIGN KEY ("categoryId") REFERENCES "PositionCategory"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE UNIQUE INDEX "PositionItem_sourceKey_key" ON "PositionItem"("sourceKey");
CREATE INDEX "PositionItem_categoryId_deletedAt_name_idx"
    ON "PositionItem"("categoryId", "deletedAt", "name");
CREATE INDEX "PositionItem_name_idx" ON "PositionItem"("name");

CREATE TABLE "PositionPrice" (
    "id" TEXT NOT NULL,
    "itemId" TEXT NOT NULL,
    "sourceKey" TEXT,
    "unit" TEXT NOT NULL,
    "currency" "PositionCurrency" NOT NULL DEFAULT 'BYN',
    "amount" DECIMAL(14,2) NOT NULL,
    "amountWithoutVat" DECIMAL(14,2),
    "minAmount" DECIMAL(14,2),
    "maxAmount" DECIMAL(14,2),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "PositionPrice_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "PositionPrice_amount_nonnegative_check" CHECK ("amount" >= 0),
    CONSTRAINT "PositionPrice_amountWithoutVat_nonnegative_check"
        CHECK ("amountWithoutVat" IS NULL OR "amountWithoutVat" >= 0),
    CONSTRAINT "PositionPrice_range_check"
        CHECK (
            ("minAmount" IS NULL OR "minAmount" >= 0)
            AND ("maxAmount" IS NULL OR "maxAmount" >= 0)
            AND ("minAmount" IS NULL OR "maxAmount" IS NULL OR "minAmount" <= "maxAmount")
        ),
    CONSTRAINT "PositionPrice_itemId_fkey"
        FOREIGN KEY ("itemId") REFERENCES "PositionItem"("id")
        ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE UNIQUE INDEX "PositionPrice_sourceKey_key" ON "PositionPrice"("sourceKey");
CREATE INDEX "PositionPrice_itemId_currency_unit_idx"
    ON "PositionPrice"("itemId", "currency", "unit");
