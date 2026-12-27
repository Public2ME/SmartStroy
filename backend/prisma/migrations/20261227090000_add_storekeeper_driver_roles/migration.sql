INSERT INTO "Role" ("id", "code", "name", "isSystem")
VALUES
    (gen_random_uuid()::text, 'STOREKEEPER', 'Кладовщик', TRUE),
    (gen_random_uuid()::text, 'DRIVER', 'Водитель', TRUE)
ON CONFLICT ("code") DO UPDATE
SET "name" = EXCLUDED."name",
    "isSystem" = TRUE;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE
    (
        role."code" = 'STOREKEEPER'
        AND permission."code" IN ('stock:read', 'stock:write')
    )
    OR (
        role."code" = 'DRIVER'
        AND permission."code" = 'stock:read'
    )
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
