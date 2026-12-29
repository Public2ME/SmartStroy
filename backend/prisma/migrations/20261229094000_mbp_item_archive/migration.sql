ALTER TABLE "MbpItem" ADD COLUMN "deletedAt" TIMESTAMP(3);

CREATE INDEX "MbpItem_deletedAt_idx" ON "MbpItem"("deletedAt");
