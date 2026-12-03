import { Module } from '@nestjs/common';
import { SiteController, StorefrontController } from './site.controller';
import { SiteService } from './site.service';

/// Boutique en ligne (2026-12-03) : fiches produit du site + vitrine publique.
@Module({
  controllers: [SiteController, StorefrontController],
  providers: [SiteService],
})
export class SiteModule {}
