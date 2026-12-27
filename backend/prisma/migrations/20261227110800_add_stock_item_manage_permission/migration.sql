INSERT INTO "Permission" ("id", "code", "description")
VALUES (
    gen_random_uuid()::text,
    'stock:item:manage',
    'Управление товарными позициями'
)
ON CONFLICT ("code") DO NOTHING;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE role."code" IN (
    'ADMIN',
    'ACCOUNTANT',
    'APPROVER',
    'STOREKEEPER'
)
    AND permission."code" = 'stock:item:manage'
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
