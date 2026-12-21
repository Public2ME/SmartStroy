CREATE TABLE "Buyer" (
    "id" TEXT NOT NULL,
    "userId" TEXT,
    "name" TEXT NOT NULL,
    "taxId" TEXT,
    "registrationCountry" TEXT NOT NULL DEFAULT 'RB',
    "address" TEXT,
    "contactPerson" TEXT,
    "email" TEXT,
    "phone" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "deletedAt" TIMESTAMP(3),

    CONSTRAINT "Buyer_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "Supplier" ADD COLUMN "userId" TEXT;

CREATE UNIQUE INDEX "Supplier_userId_key" ON "Supplier"("userId");
CREATE UNIQUE INDEX "Buyer_userId_key" ON "Buyer"("userId");
CREATE UNIQUE INDEX "Buyer_taxId_key" ON "Buyer"("taxId");
CREATE INDEX "Buyer_name_idx" ON "Buyer"("name");
CREATE INDEX "Buyer_deletedAt_idx" ON "Buyer"("deletedAt");

ALTER TABLE "Supplier"
    ADD CONSTRAINT "Supplier_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id")
    ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE "Buyer"
    ADD CONSTRAINT "Buyer_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id")
    ON DELETE SET NULL ON UPDATE CASCADE;
