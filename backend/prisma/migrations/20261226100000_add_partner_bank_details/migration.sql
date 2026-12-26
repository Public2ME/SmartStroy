ALTER TABLE "Supplier"
    ADD COLUMN "bankName" TEXT,
    ADD COLUMN "bankAccount" TEXT,
    ADD COLUMN "bankBic" TEXT;

ALTER TABLE "Buyer"
    ADD COLUMN "bankName" TEXT,
    ADD COLUMN "bankAccount" TEXT,
    ADD COLUMN "bankBic" TEXT;
