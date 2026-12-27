INSERT INTO "Permission" ("id", "code", "description")
VALUES (
    gen_random_uuid()::text,
    'warehouse:manage',
    'Управление справочником складов'
)
ON CONFLICT ("code") DO NOTHING;

INSERT INTO "RolePermission" ("roleId", "permissionId")
SELECT role."id", permission."id"
FROM "Role" AS role
CROSS JOIN "Permission" AS permission
WHERE role."code" IN ('ADMIN', 'ACCOUNTANT', 'APPROVER')
    AND permission."code" = 'warehouse:manage'
ON CONFLICT ("roleId", "permissionId") DO NOTHING;
