ALTER TABLE "Supplier"
    ADD COLUMN "registrationCountry" TEXT NOT NULL DEFAULT 'RB',
    ADD COLUMN "address" TEXT,
    ADD COLUMN "contactPerson" TEXT,
    ADD COLUMN "email" TEXT,
    ADD COLUMN "phone" TEXT,
    ADD COLUMN "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ADD COLUMN "deletedAt" TIMESTAMP(3);

CREATE INDEX "Supplier_name_idx" ON "Supplier"("name");
CREATE INDEX "Supplier_deletedAt_idx" ON "Supplier"("deletedAt");
