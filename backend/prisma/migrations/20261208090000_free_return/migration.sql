-- Retour libre (sans bon) et jour de comptage du retour dans le CA.
ALTER TABLE "SaleReturn" ALTER COLUMN "saleId" DROP NOT NULL;
ALTER TABLE "SaleReturn" ADD COLUMN "revenueAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;
UPDATE "SaleReturn" SET "revenueAt" = "createdAt";
CREATE INDEX "SaleReturn_revenueAt_idx" ON "SaleReturn"("revenueAt");
ALTER TABLE "SaleReturnLine" ALTER COLUMN "saleLineId" DROP NOT NULL;
