-- Site (2026-12-24) : prix propre au site, mise en page en zones, médiathèque.
ALTER TABLE "SitePublication" ADD COLUMN "sitePrice" INTEGER;
ALTER TABLE "SiteSettings" ADD COLUMN "sections" JSONB;

CREATE TABLE "SiteMedia" (
    "id" UUID NOT NULL,
    "storageKey" TEXT NOT NULL,
    "contentType" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SiteMedia_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "SiteMedia_storageKey_key" ON "SiteMedia"("storageKey");
