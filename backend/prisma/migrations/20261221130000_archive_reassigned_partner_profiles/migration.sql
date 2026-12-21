UPDATE "Supplier" AS supplier
SET "deletedAt" = CURRENT_TIMESTAMP,
    "taxId" = NULL
WHERE supplier."deletedAt" IS NULL
  AND supplier."userId" IS NOT NULL
  AND EXISTS (
      SELECT 1
      FROM "UserRole" AS user_role
      JOIN "Role" AS role ON role."id" = user_role."roleId"
      WHERE user_role."userId" = supplier."userId"
        AND role."code" = 'BUYER'
  )
  AND NOT EXISTS (
      SELECT 1
      FROM "UserRole" AS user_role
      JOIN "Role" AS role ON role."id" = user_role."roleId"
      WHERE user_role."userId" = supplier."userId"
        AND role."code" = 'SUPPLIER'
  );

UPDATE "Buyer" AS buyer
SET "deletedAt" = CURRENT_TIMESTAMP,
    "taxId" = NULL
WHERE buyer."deletedAt" IS NULL
  AND buyer."userId" IS NOT NULL
  AND EXISTS (
      SELECT 1
      FROM "UserRole" AS user_role
      JOIN "Role" AS role ON role."id" = user_role."roleId"
      WHERE user_role."userId" = buyer."userId"
        AND role."code" = 'SUPPLIER'
  )
  AND NOT EXISTS (
      SELECT 1
      FROM "UserRole" AS user_role
      JOIN "Role" AS role ON role."id" = user_role."roleId"
      WHERE user_role."userId" = buyer."userId"
        AND role."code" = 'BUYER'
  );
