import { Module } from '@nestjs/common';
import {
  SiteAdminController,
  SiteOrdersController,
  StorefrontShopController,
} from './site-shop.controller';
import { SiteMediaService } from './site-media.service';
import { SiteShopService } from './site-shop.service';
import { SiteController, StorefrontController } from './site.controller';
import { SiteService } from './site.service';

/// Boutique en ligne (2026-12-03) : fiches produit du site + vitrine publique.
@Module({
  controllers: [
    SiteController,
    StorefrontController,
    StorefrontShopController,
    SiteOrdersController,
    SiteAdminController,
  ],
  providers: [SiteService, SiteShopService, SiteMediaService],
})
export class SiteModule {}
