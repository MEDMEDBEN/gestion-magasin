import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  Patch,
  Post,
  Res,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Throttle } from '@nestjs/throttler';
import {
  ApiBody,
  ApiConsumes,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';
import type { Response } from 'express';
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
import {
  CreateSitePublicationDto,
  SitePublicationDto,
  SitePublicationFieldsDto,
  StorefrontProductDto,
} from './dto/site.dto';
import { SiteMediaService } from './site-media.service';
import { SiteService } from './site.service';

const actorOf = (user: AuthenticatedUser, ip?: string): ActorContext => ({
  userId: user.id,
  ipAddress: ip,
});

/// Fiches produit du site, gérées dans le logiciel : ADMIN et VENDEUR
/// (`site.publish`, décision MEDMEDBEN du 2026-12-03).
@ApiTags('Boutique en ligne')
@Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
@RequirePermissions(PERMISSIONS.SITE_PUBLISH)
@Controller('site/publications')
export class SiteController {
  constructor(private readonly site: SiteService) {}

  @Get()
  @ApiOperation({ summary: 'Toutes les fiches du site' })
  @ApiOkResponse({ type: [SitePublicationDto] })
  list(): Promise<SitePublicationDto[]> {
    return this.site.list();
  }

  /// Photo d'une fiche (tout état). Déclarée AVANT `:id`.
  @Get('images/:imageId')
  @ApiOperation({ summary: 'Photo d’une fiche (logiciel)' })
  async image(
    @Param('imageId', CanonicalUuidPipe) imageId: string,
    @Res() res: Response,
  ): Promise<void> {
    sendPhoto(await this.site.openImage(imageId), res);
  }

  @Get(':id')
  @ApiOkResponse({ type: SitePublicationDto })
  get(@Param('id', CanonicalUuidPipe) id: string): Promise<SitePublicationDto> {
    return this.site.get(id);
  }

  @Post()
  @ApiOperation({ summary: 'Crée la fiche d’un article du stock' })
  @ApiOkResponse({ type: SitePublicationDto })
  create(
    @Body() dto: CreateSitePublicationDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SitePublicationDto> {
    return this.site.create(dto, actorOf(user, ip));
  }

  @Patch(':id')
  @ApiOkResponse({ type: SitePublicationDto })
  update(
    @Param('id', CanonicalUuidPipe) id: string,
    @Body() dto: SitePublicationFieldsDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SitePublicationDto> {
    return this.site.update(id, dto, actorOf(user, ip));
  }

  @Delete(':id')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({ summary: 'Supprime la fiche (l’article du stock reste)' })
  async remove(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<void> {
    await this.site.remove(id, actorOf(user, ip));
  }

  @Post(':id/images')
  @UseInterceptors(FileInterceptor('image', { limits: IMAGE_UPLOAD_LIMITS }))
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: { image: { type: 'string', format: 'binary' } },
    },
  })
  @ApiOperation({
    summary: 'Ajoute une photo (JPEG, PNG ou WebP, 2 Mo, type vérifié)',
  })
  @ApiOkResponse({ type: SitePublicationDto })
  addImage(
    @Param('id', CanonicalUuidPipe) id: string,
    @UploadedFile() file: Express.Multer.File | undefined,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SitePublicationDto> {
    return this.site.addImage(id, file, actorOf(user, ip));
  }

  @Delete(':id/images/:imageId')
  @ApiOkResponse({ type: SitePublicationDto })
  removeImage(
    @Param('id', CanonicalUuidPipe) id: string,
    @Param('imageId', CanonicalUuidPipe) imageId: string,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SitePublicationDto> {
    return this.site.removeImage(id, imageId, actorOf(user, ip));
  }
}

/// VITRINE PUBLIQUE : ce que le site lit, SANS compte. Seules les fiches
/// PUBLIÉES d'articles actifs sortent, sans stock, coût ni référence
/// interne. Bridée : c'est la seule porte ouverte à Internet.
@ApiTags('Vitrine publique')
@Public()
@Throttle({ default: { ttl: 60_000, limit: 300 } })
@Controller('storefront')
export class StorefrontController {
  constructor(
    private readonly site: SiteService,
    private readonly media: SiteMediaService,
  ) {}

  /// Images des zones de l'accueil (médiathèque, publique par nature).
  @Get('media/:id')
  @Throttle({ default: { ttl: 60_000, limit: 2_000 } })
  async mediaFile(
    @Param('id', CanonicalUuidPipe) id: string,
    @Res() res: Response,
  ): Promise<void> {
    const photo = await this.media.open(id);
    res.setHeader('Cache-Control', 'public, max-age=86400');
    res.setHeader('Content-Type', photo.contentType);
    res.setHeader('X-Content-Type-Options', 'nosniff');
    photo.stream.on('error', () => res.destroy());
    photo.stream.pipe(res);
  }

  @Get('products')
  @ApiOkResponse({ type: [StorefrontProductDto] })
  products(): Promise<StorefrontProductDto[]> {
    return this.site.storefront();
  }

  @Get('products/:slug')
  @ApiOkResponse({ type: StorefrontProductDto })
  product(@Param('slug') slug: string): Promise<StorefrontProductDto> {
    return this.site.storefrontProduct(String(slug).slice(0, 80));
  }

  /// Photos : un catalogue s'ouvre d'un coup, d'où une borne plus large.
  @Get('images/:imageId')
  @Throttle({ default: { ttl: 60_000, limit: 2_000 } })
  async image(
    @Param('imageId', CanonicalUuidPipe) imageId: string,
    @Res() res: Response,
  ): Promise<void> {
    const photo = await this.site.openPublicImage(imageId);
    // Publique et versionnée par son id : cache partagé autorisé.
    res.setHeader('Cache-Control', 'public, max-age=86400');
    res.setHeader('Content-Type', photo.contentType);
    res.setHeader('X-Content-Type-Options', 'nosniff');
    photo.stream.on('error', () => res.destroy());
    photo.stream.pipe(res);
  }
}
