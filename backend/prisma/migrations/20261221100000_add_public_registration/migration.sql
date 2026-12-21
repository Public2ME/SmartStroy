CREATE TYPE "RegistrationType" AS ENUM ('INDIVIDUAL', 'LEGAL_ENTITY');

ALTER TABLE "User"
    ADD COLUMN "accountType" "RegistrationType" NOT NULL DEFAULT 'INDIVIDUAL',
    ADD COLUMN "companyName" TEXT,
    ADD COLUMN "taxId" TEXT,
    ADD COLUMN "registrationCountry" TEXT NOT NULL DEFAULT 'RB',
    ADD COLUMN "phone" TEXT;
