-- Règlement du bon d’un client de passage (2026-12-07) : client facultatif.
ALTER TABLE "CustomerPayment" ALTER COLUMN "customerId" DROP NOT NULL;
