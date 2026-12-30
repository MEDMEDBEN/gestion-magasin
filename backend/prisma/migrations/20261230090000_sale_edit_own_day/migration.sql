-- Chaque action comptée à son propre jour (décision MEDMEDBEN du 2026-12-30).

-- Modifications de bon : une action à part, datée du jour où elle est faite.
CREATE TABLE "SaleEdit" (
    "id" UUID NOT NULL,
    "saleId" UUID NOT NULL,
    "userId" UUID NOT NULL,
    "totalHtDelta" INTEGER NOT NULL,
    "totalTaxDelta" INTEGER NOT NULL,
    "totalTtcDelta" INTEGER NOT NULL,
    "cashDelta" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SaleEdit_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "SaleEditLine" (
    "id" UUID NOT NULL,
    "saleEditId" UUID NOT NULL,
    "productId" UUID NOT NULL,
    "quantityDelta" DECIMAL(14,3) NOT NULL,
    "amountHtDelta" INTEGER NOT NULL,
    "amountTtcDelta" INTEGER NOT NULL,
    CONSTRAINT "SaleEditLine_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "SaleEdit_saleId_idx" ON "SaleEdit"("saleId");
CREATE INDEX "SaleEdit_createdAt_idx" ON "SaleEdit"("createdAt");
CREATE INDEX "SaleEditLine_saleEditId_idx" ON "SaleEditLine"("saleEditId");
CREATE INDEX "SaleEditLine_productId_idx" ON "SaleEditLine"("productId");
ALTER TABLE "SaleEdit" ADD CONSTRAINT "SaleEdit_saleId_fkey" FOREIGN KEY ("saleId") REFERENCES "Sale"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SaleEdit" ADD CONSTRAINT "SaleEdit_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SaleEditLine" ADD CONSTRAINT "SaleEditLine_saleEditId_fkey" FOREIGN KEY ("saleEditId") REFERENCES "SaleEdit"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SaleEditLine" ADD CONSTRAINT "SaleEditLine_productId_fkey" FOREIGN KEY ("productId") REFERENCES "Product"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- Retour libre : la date d'achat déclarée devient une simple information ;
-- le retour compte au jour où il est fait (anciens retours libres compris).
ALTER TABLE "SaleReturn" ADD COLUMN "purchasedAt" TIMESTAMP(3);
UPDATE "SaleReturn" SET "purchasedAt" = "revenueAt", "revenueAt" = "createdAt" WHERE "saleId" IS NULL;
