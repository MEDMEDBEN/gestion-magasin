-- Site (2026-12-26) : promo en nouveau prix, ordre de la boutique, groupement.
ALTER TABLE "SitePublication" ADD COLUMN "promoFixedPrice" INTEGER;
ALTER TABLE "SiteSettings" ADD COLUMN "shopOrder" TEXT NOT NULL DEFAULT 'manual';
ALTER TABLE "SiteSettings" ADD COLUMN "shopGrouped" BOOLEAN NOT NULL DEFAULT false;
