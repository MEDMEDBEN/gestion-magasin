-- PURGE DES VENTES d'avant une date (demande MEDMEDBEN du 2026-12-07).
-- Décisions : stock GARDÉ (les mouvements de stock restent : quantités
-- inchangées) ; dettes clients d'avant EFFACÉES ; sessions de caisse
-- clôturées d'avant SUPPRIMÉES. Les numéros de facture continuent (FA-…).
-- Tout ou rien : une seule transaction. Le bilan s'affiche avant le COMMIT.
-- Date limite : 5 décembre 2026, 00:00 heure d'Alger.
BEGIN;

CREATE TEMP TABLE cut AS SELECT TIMESTAMPTZ '2026-12-05 00:00:00+01' AS at;

CREATE TEMP TABLE old_sales AS
  SELECT id FROM "Sale" WHERE "soldAt" < (SELECT at FROM cut);
CREATE TEMP TABLE old_returns AS
  SELECT id FROM "SaleReturn" WHERE "saleId" IN (SELECT id FROM old_sales);
CREATE TEMP TABLE old_sessions AS
  SELECT id FROM "CashSession"
  WHERE status = 'CLOTUREE' AND "openedAt" < (SELECT at FROM cut);

-- Règlements clients : ceux d'avant la date, ceux des ventes supprimées,
-- les avoirs de leurs retours, et les contre-passations de tout cela.
CREATE TEMP TABLE old_payments AS
  SELECT id FROM "CustomerPayment"
  WHERE "paidAt" < (SELECT at FROM cut)
     OR "saleId" IN (SELECT id FROM old_sales)
     OR "saleReturnId" IN (SELECT id FROM old_returns);
INSERT INTO old_payments
  SELECT id FROM "CustomerPayment"
  WHERE "reversesPaymentId" IN (SELECT id FROM old_payments)
    AND id NOT IN (SELECT id FROM old_payments);

SELECT
  (SELECT count(*) FROM old_sales)    AS ventes,
  (SELECT count(*) FROM old_returns)  AS retours,
  (SELECT count(*) FROM old_payments) AS reglements,
  (SELECT count(*) FROM old_sessions) AS sessions_caisse;

DELETE FROM "CustomerPayment"
  WHERE id IN (SELECT id FROM old_payments) AND "reversesPaymentId" IS NOT NULL;
DELETE FROM "CustomerPayment" WHERE id IN (SELECT id FROM old_payments);
DELETE FROM "CashMovement" WHERE "saleId" IN (SELECT id FROM old_sales);
DELETE FROM "SaleReturnLine" WHERE "saleReturnId" IN (SELECT id FROM old_returns);
DELETE FROM "SaleReturn" WHERE id IN (SELECT id FROM old_returns);
DELETE FROM "SaleLine" WHERE "saleId" IN (SELECT id FROM old_sales);
DELETE FROM "Sale" WHERE id IN (SELECT id FROM old_sales);

-- Caisse : ce qui reste et pointait ces sessions est détaché (les
-- paiements fournisseurs restent), puis les sessions partent avec leurs
-- mouvements (suppression en cascade).
UPDATE "Sale" SET "cashSessionId" = NULL
  WHERE "cashSessionId" IN (SELECT id FROM old_sessions);
UPDATE "SaleReturn" SET "cashSessionId" = NULL
  WHERE "cashSessionId" IN (SELECT id FROM old_sessions);
UPDATE "SupplierPayment" SET "cashSessionId" = NULL
  WHERE "cashSessionId" IN (SELECT id FROM old_sessions);
DELETE FROM "CashSession" WHERE id IN (SELECT id FROM old_sessions);

-- Contrôle : plus aucune vente d'avant la date.
SELECT count(*) AS ventes_restantes_avant_date
  FROM "Sale" WHERE "soldAt" < (SELECT at FROM cut);

COMMIT;
