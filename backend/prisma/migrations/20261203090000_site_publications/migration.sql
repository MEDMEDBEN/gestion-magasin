-- Boutique en ligne (2026-12-03) : fiches produit du site (textes, photos,
-- couleurs, caractéristiques, promo). Ajout pur : aucune table existante modifiée.

-- CreateEnum
CREATE TYPE "SitePublicationStatus" AS ENUM ('BROUILLON', 'PUBLIE', 'MASQUE');

-- CreateTable
CREATE TABLE "SitePublication" (
    "id" UUID NOT NULL,
    "productId" UUID NOT NULL,
    "slug" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "tagline" TEXT,
    "description" TEXT,
    "category" TEXT,
    "status" "SitePublicationStatus" NOT NULL DEFAULT 'BROUILLON',
    "promoPercent" INTEGER,
    "promoStartsAt" TIMESTAMP(3),
    "promoEndsAt" TIMESTAMP(3),
    "badges" TEXT[],
    "specs" JSONB NOT NULL DEFAULT '[]',
    "dimensions" TEXT,
    "relatedIds" UUID[],
    "seoTitle" TEXT,
    "seoDescription" TEXT,
    "position" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SitePublication_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SitePublicationImage" (
    "id" UUID NOT NULL,
    "publicationId" UUID NOT NULL,
    "storageKey" TEXT NOT NULL,
    "alt" TEXT,
    "position" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "SitePublicationImage_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SitePublicationVariant" (
    "id" UUID NOT NULL,
    "publicationId" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "colorHex" TEXT NOT NULL,
    "productId" UUID,
    "imageId" UUID,
    "position" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "SitePublicationVariant_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "SitePublication_productId_key" ON "SitePublication"("productId");

-- CreateIndex
CREATE UNIQUE INDEX "SitePublication_slug_key" ON "SitePublication"("slug");

-- CreateIndex
CREATE INDEX "SitePublication_status_position_idx" ON "SitePublication"("status", "position");

-- CreateIndex
CREATE INDEX "SitePublicationImage_publicationId_position_idx" ON "SitePublicationImage"("publicationId", "position");

-- CreateIndex
CREATE INDEX "SitePublicationVariant_publicationId_position_idx" ON "SitePublicationVariant"("publicationId", "position");

-- AddForeignKey
ALTER TABLE "SitePublication" ADD CONSTRAINT "SitePublication_productId_fkey" FOREIGN KEY ("productId") REFERENCES "Product"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SitePublicationImage" ADD CONSTRAINT "SitePublicationImage_publicationId_fkey" FOREIGN KEY ("publicationId") REFERENCES "SitePublication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SitePublicationVariant" ADD CONSTRAINT "SitePublicationVariant_publicationId_fkey" FOREIGN KEY ("publicationId") REFERENCES "SitePublication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SitePublicationVariant" ADD CONSTRAINT "SitePublicationVariant_productId_fkey" FOREIGN KEY ("productId") REFERENCES "Product"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SitePublicationVariant" ADD CONSTRAINT "SitePublicationVariant_imageId_fkey" FOREIGN KEY ("imageId") REFERENCES "SitePublicationImage"("id") ON DELETE SET NULL ON UPDATE CASCADE;

