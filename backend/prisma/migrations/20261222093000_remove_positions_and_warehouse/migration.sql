DELETE FROM "RolePermission"
WHERE "permissionId" IN (
    SELECT "id"
    FROM "Permission"
    WHERE "code" IN ('position:read', 'position:write')
);

DELETE FROM "Permission"
WHERE "code" IN ('position:read', 'position:write');

DROP TABLE IF EXISTS "PositionShipment";
DROP TABLE IF EXISTS "PositionStockPipe";
DROP TABLE IF EXISTS "PositionPrice";
DROP TABLE IF EXISTS "PositionItem";
DROP TABLE IF EXISTS "PositionCategory";
DROP TABLE IF EXISTS "WarehouseState";

DROP TYPE IF EXISTS "PositionStockStatus";
DROP TYPE IF EXISTS "PositionCurrency";
DROP TYPE IF EXISTS "PositionSourceKind";
