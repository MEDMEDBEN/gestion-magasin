-- Retours (2026-12-26) : client d'un retour libre, choisi dans la liste ou saisi.
ALTER TABLE "SaleReturn" ADD COLUMN "customerId" UUID;
ALTER TABLE "SaleReturn" ADD COLUMN "customerName" TEXT;
ALTER TABLE "SaleReturn" ADD COLUMN "customerPhone" TEXT;

CREATE INDEX "SaleReturn_customerId_idx" ON "SaleReturn"("customerId");

ALTER TABLE "SaleReturn" ADD CONSTRAINT "SaleReturn_customerId_fkey" FOREIGN KEY ("customerId") REFERENCES "Customer"("id") ON DELETE SET NULL ON UPDATE CASCADE;
