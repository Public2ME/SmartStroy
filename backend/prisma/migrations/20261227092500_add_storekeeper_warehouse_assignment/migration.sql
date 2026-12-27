ALTER TABLE "StockWarehouse"
ADD COLUMN "storekeeperUserId" TEXT;

CREATE INDEX "StockWarehouse_storekeeperUserId_idx"
ON "StockWarehouse"("storekeeperUserId");

ALTER TABLE "StockWarehouse"
ADD CONSTRAINT "StockWarehouse_storekeeperUserId_fkey"
FOREIGN KEY ("storekeeperUserId") REFERENCES "User"("id")
ON DELETE SET NULL ON UPDATE CASCADE;

WITH matching_storekeepers AS (
    SELECT
        warehouse."id" AS warehouse_id,
        MIN(user_account."id") AS user_id
    FROM "StockWarehouse" AS warehouse
    JOIN "User" AS user_account
        ON user_account."fullName" = warehouse."storekeeperName"
        AND user_account."isActive" = TRUE
        AND user_account."deletedAt" IS NULL
    JOIN "UserRole" AS user_role
        ON user_role."userId" = user_account."id"
    JOIN "Role" AS role
        ON role."id" = user_role."roleId"
        AND role."code" = 'STOREKEEPER'
    GROUP BY warehouse."id"
    HAVING COUNT(DISTINCT user_account."id") = 1
)
UPDATE "StockWarehouse" AS warehouse
SET "storekeeperUserId" = matching_storekeepers.user_id
FROM matching_storekeepers
WHERE warehouse."id" = matching_storekeepers.warehouse_id;
