DELETE FROM "StockItem" AS item
WHERE item."name" LIKE 'Демо:%'
  AND item."quantity" = 0
  AND NOT EXISTS (
    SELECT 1
    FROM "StockBalance" AS balance
    WHERE balance."itemId" = item."id"
  )
  AND NOT EXISTS (
    SELECT 1
    FROM "StockReceipt" AS receipt
    WHERE receipt."itemId" = item."id"
  )
  AND NOT EXISTS (
    SELECT 1
    FROM "StockIssue" AS issue
    WHERE issue."itemId" = item."id"
  )
  AND NOT EXISTS (
    SELECT 1
    FROM "StockShipmentLine" AS shipment_line
    WHERE shipment_line."itemId" = item."id"
  );
