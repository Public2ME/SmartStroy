INSERT INTO "Permission" ("id", "code", "description")
VALUES (
    gen_random_uuid()::text,
    'stock:operate',
    'Выполнение складских операций'
)
ON CONFLICT ("code") DO NOTHING;

DELETE FROM "RolePermission" AS role_permission
USING "Role" AS role, "Permission" AS permission
WHERE role_permission."roleId" = role."id"
    AND role_permission."permissionId" = permission."id"
    AND role."code" = 'STOREKEEPER'
    AND permission."code" = 'stock:write';

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE role."code" IN ('ADMIN', 'SITE_MANAGER', 'PROCUREMENT', 'STOREKEEPER')
    AND permission."code" = 'stock:operate'
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
