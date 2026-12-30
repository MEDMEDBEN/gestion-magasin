-- Échange (décision MEDMEDBEN du 2026-12-30) : un retour et la vente des
-- articles pris à la place, faits ensemble.
ALTER TABLE "SaleReturn" ADD COLUMN "exchangeSaleId" UUID;
CREATE UNIQUE INDEX "SaleReturn_exchangeSaleId_key" ON "SaleReturn"("exchangeSaleId");
ALTER TABLE "SaleReturn" ADD CONSTRAINT "SaleReturn_exchangeSaleId_fkey" FOREIGN KEY ("exchangeSaleId") REFERENCES "Sale"("id") ON DELETE SET NULL ON UPDATE CASCADE;
