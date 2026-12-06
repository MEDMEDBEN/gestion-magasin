-- Boutique en ligne : commandes, réglages, liste noire, visites (2026-12-06). Ajout pur.
-- CreateEnum
CREATE TYPE "SiteOrderStatus" AS ENUM ('NOUVELLE', 'INJOIGNABLE', 'CONFIRMEE', 'PREPAREE', 'EXPEDIEE', 'LIVREE', 'ANNULEE');

-- CreateTable
CREATE TABLE "SiteOrder" (
    "id" UUID NOT NULL,
    "number" TEXT NOT NULL,
    "customerName" TEXT NOT NULL,
    "phone" TEXT NOT NULL,
    "wilaya" TEXT NOT NULL,
    "commune" TEXT,
    "address" TEXT,
    "note" TEXT,
    "status" "SiteOrderStatus" NOT NULL DEFAULT 'NOUVELLE',
    "total" INTEGER NOT NULL,
    "callAttempts" INTEGER NOT NULL DEFAULT 0,
    "internalNote" TEXT,
    "cancelReason" TEXT,
    "ipAddress" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SiteOrder_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SiteOrderLine" (
    "id" UUID NOT NULL,
    "orderId" UUID NOT NULL,
    "publicationId" UUID,
    "productId" UUID,
    "title" TEXT NOT NULL,
    "variantName" TEXT,
    "quantity" INTEGER NOT NULL,
    "unitPrice" INTEGER NOT NULL,
    "lineTotal" INTEGER NOT NULL,

    CONSTRAINT "SiteOrderLine_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SiteOrderEvent" (
    "id" UUID NOT NULL,
    "orderId" UUID NOT NULL,
    "status" "SiteOrderStatus" NOT NULL,
    "userId" UUID,
    "note" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "SiteOrderEvent_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SiteSettings" (
    "id" INTEGER NOT NULL DEFAULT 1,
    "phone" TEXT,
    "whatsapp" TEXT,
    "email" TEXT,
    "address" TEXT,
    "hours" TEXT,
    "facebook" TEXT,
    "instagram" TEXT,
    "announcement" TEXT,
    "announcementActive" BOOLEAN NOT NULL DEFAULT false,
    "closed" BOOLEAN NOT NULL DEFAULT false,
    "closedMessage" TEXT,
    "globalPromoPercent" INTEGER,
    "globalPromoStartsAt" TIMESTAMP(3),
    "globalPromoEndsAt" TIMESTAMP(3),
    "freeShippingFrom" INTEGER,
    "trendingIds" UUID[],
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SiteSettings_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SiteBlockedPhone" (
    "id" UUID NOT NULL,
    "phone" TEXT NOT NULL,
    "reason" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "SiteBlockedPhone_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SiteVisitDay" (
    "day" DATE NOT NULL,
    "visits" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "SiteVisitDay_pkey" PRIMARY KEY ("day")
);

-- CreateTable
CREATE TABLE "SiteProductView" (
    "publicationId" UUID NOT NULL,
    "day" DATE NOT NULL,
    "views" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "SiteProductView_pkey" PRIMARY KEY ("publicationId","day")
);

-- CreateIndex
CREATE UNIQUE INDEX "SiteOrder_number_key" ON "SiteOrder"("number");

-- CreateIndex
CREATE INDEX "SiteOrder_status_createdAt_idx" ON "SiteOrder"("status", "createdAt");

-- CreateIndex
CREATE INDEX "SiteOrder_phone_idx" ON "SiteOrder"("phone");

-- CreateIndex
CREATE INDEX "SiteOrderLine_orderId_idx" ON "SiteOrderLine"("orderId");

-- CreateIndex
CREATE INDEX "SiteOrderEvent_orderId_createdAt_idx" ON "SiteOrderEvent"("orderId", "createdAt");

-- CreateIndex
CREATE UNIQUE INDEX "SiteBlockedPhone_phone_key" ON "SiteBlockedPhone"("phone");

-- AddForeignKey
ALTER TABLE "SiteOrderLine" ADD CONSTRAINT "SiteOrderLine_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "SiteOrder"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SiteOrderEvent" ADD CONSTRAINT "SiteOrderEvent_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "SiteOrder"("id") ON DELETE CASCADE ON UPDATE CASCADE;

