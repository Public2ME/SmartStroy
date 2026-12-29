CREATE TABLE "MbpItem" (
    "id" TEXT NOT NULL,
    "identityKey" TEXT NOT NULL,
    "name" VARCHAR(200) NOT NULL,
    "unit" VARCHAR(50) NOT NULL,
    "quantity" DECIMAL(14,3) NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "MbpItem_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "MbpItem_quantity_nonnegative_check" CHECK ("quantity" >= 0)
);

CREATE UNIQUE INDEX "MbpItem_identityKey_key" ON "MbpItem"("identityKey");
CREATE INDEX "MbpItem_name_idx" ON "MbpItem"("name");

CREATE TABLE "MbpReceipt" (
    "id" TEXT NOT NULL,
    "itemId" TEXT NOT NULL,
    "quantity" DECIMAL(14,3) NOT NULL,
    "documentNumber" VARCHAR(100) NOT NULL DEFAULT '',
    "receivedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "createdById" TEXT NOT NULL,
    CONSTRAINT "MbpReceipt_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "MbpReceipt_quantity_positive_check" CHECK ("quantity" > 0),
    CONSTRAINT "MbpReceipt_itemId_fkey" FOREIGN KEY ("itemId") REFERENCES "MbpItem"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "MbpReceipt_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX "MbpReceipt_itemId_receivedAt_idx" ON "MbpReceipt"("itemId", "receivedAt");

CREATE TABLE "MbpIssue" (
    "id" TEXT NOT NULL,
    "itemId" TEXT NOT NULL,
    "employeeUserId" TEXT NOT NULL,
    "quantity" DECIMAL(14,3) NOT NULL,
    "reason" VARCHAR(200) NOT NULL DEFAULT '',
    "issuedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "issuedById" TEXT NOT NULL,
    CONSTRAINT "MbpIssue_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "MbpIssue_quantity_positive_check" CHECK ("quantity" > 0),
    CONSTRAINT "MbpIssue_itemId_fkey" FOREIGN KEY ("itemId") REFERENCES "MbpItem"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "MbpIssue_employeeUserId_fkey" FOREIGN KEY ("employeeUserId") REFERENCES "User"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "MbpIssue_issuedById_fkey" FOREIGN KEY ("issuedById") REFERENCES "User"("id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX "MbpIssue_itemId_issuedAt_idx" ON "MbpIssue"("itemId", "issuedAt");
CREATE INDEX "MbpIssue_employeeUserId_issuedAt_idx" ON "MbpIssue"("employeeUserId", "issuedAt");

INSERT INTO "Permission" ("id", "code", "description")
VALUES (gen_random_uuid()::text, 'stock:mbp:manage', 'Учет МБП: поступление и выдача')
ON CONFLICT ("code") DO NOTHING;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE role."code" IN ('ADMIN', 'PROCUREMENT')
  AND permission."code" = 'stock:mbp:manage'
ON CONFLICT ("roleId", "permissionId") DO NOTHING;

INSERT INTO "Role" ("id", "code", "name", "isSystem")
VALUES (gen_random_uuid()::text, 'WORKER', 'Рабочий', true)
ON CONFLICT ("code") DO UPDATE SET "name" = EXCLUDED."name";
