-- Annulation d'un retour client par l'admin (2026-12-19) : colonne ajoutée, rien de supprimé.
ALTER TABLE "SaleReturn" ADD COLUMN "cancelledAt" TIMESTAMP(3);
