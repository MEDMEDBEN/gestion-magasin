import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Put,
  Query,
  Res,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { Throttle } from '@nestjs/throttler';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { ActorContext } from '../audit/audit-writer';
import {
  AuthenticatedUser,
  CurrentUser,
  Public,
  RequirePermissions,
  RoleCode,
  Roles,
} from '../common/auth.decorators';
import { CanonicalUuidPipe } from '../common/canonical-uuid.pipe';
import { PERMISSIONS } from '../common/permissions';
import { IMAGE_UPLOAD_LIMITS, sendPhoto } from '../common/uploads';
import { SiteOrderStatus } from '../generated/prisma/enums';
import { PrismaService } from '../prisma/prisma.service';
import {
  BlockPhoneDto,
  ORDER_STATUSES,
  PlaceOrderDto,
  ReorderDto,
  SiteSettingsInputDto,
  UpdateSiteOrderDto,
  VisitDto,
} from './dto/site-shop.dto';
import { SiteMediaService } from './site-media.service';
import { SiteShopService } from './site-shop.service';

const actorOf = (user: AuthenticatedUser, ip?: string): ActorContext => ({
  userId: user.id,
  ipAddress: ip,
});

/// Le site, SANS compte : ses réglages, la commande, les visites.
@ApiTags('Vitrine publique')
@Public()
@Controller('storefront')
export class StorefrontShopController {
  constructor(private readonly shop: SiteShopService) {}

  @Get('settings')
  @Throttle({ default: { ttl: 60_000, limit: 300 } })
  settings() {
    return this.shop.publicSettings();
  }

  /// 5 commandes par adresse IP toutes les 10 minutes.
  @Post('orders')
  @Throttle({ default: { ttl: 600_000, limit: 5 } })
  @ApiOperation({ summary: 'Commande du site (paiement à la livraison)' })
  order(@Body() dto: PlaceOrderDto, @Ip() ip: string) {
    return this.shop.placeOrder(dto, ip);
  }

  @Post('visit')
  @HttpCode(HttpStatus.NO_CONTENT)
  @Throttle({ default: { ttl: 60_000, limit: 20 } })
  async visit(@Body() dto: VisitDto): Promise<void> {
    await this.shop.visit(dto.slug);
  }
}

/// Commandes du site : ADMIN et VENDEUR (`site.orders`).
@ApiTags('Boutique en ligne')
@Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
@RequirePermissions(PERMISSIONS.SITE_ORDERS)
@Controller('site/orders')
export class SiteOrdersController {
  constructor(private readonly shop: SiteShopService) {}

  @Get()
  list(@Query('status') status?: string) {
    const known = (ORDER_STATUSES as readonly string[]).includes(status ?? '');
    return this.shop.listOrders(
      known ? (status as SiteOrderStatus) : undefined,
    );
  }

  @Patch(':id')
  update(
    @Param('id', CanonicalUuidPipe) id: string,
    @Body() dto: UpdateSiteOrderDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ) {
    return this.shop.updateOrder(id, dto, actorOf(user, ip));
  }
}

/// Réglages, vitrine, liste noire, indicateurs : ADMIN seul (`site.manage`).
@ApiTags('Boutique en ligne')
@Roles(RoleCode.ADMIN)
@RequirePermissions(PERMISSIONS.SITE_MANAGE)
@Controller('site/admin')
export class SiteAdminController {
  constructor(
    private readonly shop: SiteShopService,
    private readonly prisma: PrismaService,
    private readonly media: SiteMediaService,
  ) {}

  // ─── Médiathèque (images des zones de l'accueil) ───

  @Get('media')
  mediaList() {
    return this.media.list();
  }

  @Post('media')
  @UseInterceptors(FileInterceptor('image', { limits: IMAGE_UPLOAD_LIMITS }))
  mediaAdd(
    @UploadedFile() file: Express.Multer.File | undefined,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ) {
    return this.media.add(file, actorOf(user, ip));
  }

  @Get('media/:id')
  async mediaOpen(
    @Param('id', CanonicalUuidPipe) id: string,
    @Res() res: Response,
  ): Promise<void> {
    sendPhoto(await this.media.open(id), res);
  }

  @Delete('media/:id')
  @HttpCode(HttpStatus.NO_CONTENT)
  async mediaRemove(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<void> {
    await this.media.remove(id, actorOf(user, ip));
  }

  @Get('settings')
  settings() {
    return this.shop.settings();
  }

  @Put('settings')
  updateSettings(
    @Body() dto: SiteSettingsInputDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ) {
    return this.shop.updateSettings(dto, actorOf(user, ip));
  }

  /// Ordre de la boutique : la position suit l'ordre de la liste.
  @Put('order')
  @HttpCode(HttpStatus.NO_CONTENT)
  async reorder(@Body() dto: ReorderDto): Promise<void> {
    await this.prisma.$transaction(
      dto.ids.map((id, position) =>
        this.prisma.sitePublication.updateMany({
          where: { id },
          data: { position },
        }),
      ),
    );
  }

  @Get('blocked-phones')
  blocked() {
    return this.shop.blockedPhones();
  }

  @Post('blocked-phones')
  block(
    @Body() dto: BlockPhoneDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ) {
    return this.shop.blockPhone(dto.phone, dto.reason, actorOf(user, ip));
  }

  @Delete('blocked-phones/:id')
  @HttpCode(HttpStatus.NO_CONTENT)
  async unblock(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<void> {
    await this.shop.unblockPhone(id, actorOf(user, ip));
  }

  @Get('stats')
  stats(@Query('days', new ParseIntPipe({ optional: true })) days?: number) {
    return this.shop.stats(Math.min(Math.max(days ?? 30, 1), 365));
  }
}
