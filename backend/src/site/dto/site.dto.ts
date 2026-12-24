import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsDateString,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';
import { IsCanonicalUuid } from '../../common/validation';

export const SITE_STATUSES = ['BROUILLON', 'PUBLIE', 'MASQUE'] as const;
export type SiteStatus = (typeof SITE_STATUSES)[number];

/// Badges proposés sur la fiche du site.
export const SITE_BADGES = ['NOUVEAU', 'BEST_SELLER', 'PROMO'] as const;

export class SiteSpecDto {
  @ApiProperty({ example: 'Puissance' })
  @IsString()
  @MinLength(1)
  @MaxLength(60)
  label!: string;

  @ApiProperty({ example: '12 W' })
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  value!: string;
}

export class SiteVariantInputDto {
  @ApiProperty({ example: 'Sauge minérale' })
  @IsString()
  @MinLength(1)
  @MaxLength(60)
  name!: string;

  @ApiProperty({ example: '#74967F' })
  @Matches(/^#[0-9A-Fa-f]{6}$/, { message: 'Couleur au format #RRGGBB' })
  colorHex!: string;

  @ApiPropertyOptional({ description: 'Article du stock de cette couleur.' })
  @IsOptional()
  @IsCanonicalUuid()
  productId?: string | null;

  @ApiPropertyOptional({
    description: 'Photo de la fiche montrant cette couleur.',
  })
  @IsOptional()
  @IsCanonicalUuid()
  imageId?: string | null;
}

/// Champs modifiables d'une fiche (création et modification).
export class SitePublicationFieldsDto {
  @ApiPropertyOptional({ example: 'Halo IX' })
  @IsOptional()
  @IsString()
  @MinLength(2)
  @MaxLength(120)
  title?: string;

  @ApiPropertyOptional({
    example: 'halo-ix',
    description: 'Adresse /produit/<slug> : minuscules, chiffres, tirets.',
  })
  @IsOptional()
  @Matches(/^[a-z0-9]+(?:-[a-z0-9]+)*$/, {
    message: 'Adresse : minuscules, chiffres et tirets',
  })
  @MaxLength(80)
  slug?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  tagline?: string | null;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(5000)
  description?: string | null;

  @ApiPropertyOptional({ example: 'Suspensions' })
  @IsOptional()
  @IsString()
  @MaxLength(60)
  category?: string | null;

  @ApiPropertyOptional({ enum: SITE_STATUSES })
  @IsOptional()
  @IsIn(SITE_STATUSES)
  status?: SiteStatus;

  @ApiPropertyOptional({ minimum: 1, maximum: 90, nullable: true })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(90)
  promoPercent?: number | null;

  @ApiPropertyOptional({
    nullable: true,
    description: 'Prix du site, centimes ; null = tarif par défaut.',
  })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(100_000_000)
  sitePrice?: number | null;

  @ApiPropertyOptional({
    nullable: true,
    description: 'Promo en NOUVEAU PRIX (centimes), prioritaire sur le %.',
  })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(100_000_000)
  promoFixedPrice?: number | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @IsDateString()
  promoStartsAt?: string | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @IsDateString()
  promoEndsAt?: string | null;

  @ApiPropertyOptional({ enum: SITE_BADGES, isArray: true })
  @IsOptional()
  @IsArray()
  @IsIn(SITE_BADGES, { each: true })
  badges?: string[];

  @ApiPropertyOptional({ type: [SiteSpecDto] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(30)
  @ValidateNested({ each: true })
  @Type(() => SiteSpecDto)
  specs?: SiteSpecDto[];

  @ApiPropertyOptional({ example: 'Ø 120 × H 340 mm' })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  dimensions?: string | null;

  @ApiPropertyOptional({ type: [String], description: 'Fiches associées.' })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(8)
  @IsCanonicalUuid({ each: true })
  relatedIds?: string[];

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(70)
  seoTitle?: string | null;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(160)
  seoDescription?: string | null;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(100000)
  position?: number;

  @ApiPropertyOptional({
    type: [SiteVariantInputDto],
    description: 'Couleurs : la liste REMPLACE l’ancienne.',
  })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(12)
  @ValidateNested({ each: true })
  @Type(() => SiteVariantInputDto)
  variants?: SiteVariantInputDto[];

  @ApiPropertyOptional({
    type: [String],
    description: 'Ordre des photos (ids) ; la première est la principale.',
  })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(20)
  @IsCanonicalUuid({ each: true })
  imageOrder?: string[];
}

export class CreateSitePublicationDto extends SitePublicationFieldsDto {
  @ApiProperty({ description: 'Article du stock à publier.' })
  @IsCanonicalUuid()
  productId!: string;
}

export class SiteImageDto {
  @ApiProperty() id!: string;
  @ApiProperty({ nullable: true }) alt!: string | null;
  @ApiProperty() position!: number;
}

export class SiteVariantDto {
  @ApiProperty() id!: string;
  @ApiProperty() name!: string;
  @ApiProperty() colorHex!: string;
  @ApiProperty({ nullable: true }) productId!: string | null;
  @ApiProperty({ nullable: true }) imageId!: string | null;
}

export class SitePublicationProductDto {
  @ApiProperty() id!: string;
  @ApiProperty() name!: string;
  @ApiProperty() sku!: string;
  @ApiProperty() isActive!: boolean;
  @ApiProperty({ nullable: true, description: 'Tarif par défaut, centimes.' })
  priceHt!: number | null;
}

/// Une fiche, vue du logiciel (vendeur, admin).
export class SitePublicationDto {
  @ApiProperty() id!: string;
  @ApiProperty() slug!: string;
  @ApiProperty() title!: string;
  @ApiProperty({ nullable: true }) tagline!: string | null;
  @ApiProperty({ nullable: true }) description!: string | null;
  @ApiProperty({ nullable: true }) category!: string | null;
  @ApiProperty({ enum: SITE_STATUSES }) status!: SiteStatus;
  @ApiProperty({ nullable: true }) promoPercent!: number | null;
  @ApiProperty({ nullable: true, description: 'Prix du site, centimes.' })
  sitePrice!: number | null;
  @ApiProperty({ nullable: true, description: 'Promo nouveau prix.' })
  promoFixedPrice!: number | null;
  @ApiProperty({ nullable: true }) promoStartsAt!: Date | null;
  @ApiProperty({ nullable: true }) promoEndsAt!: Date | null;
  @ApiProperty({ type: [String] }) badges!: string[];
  @ApiProperty({ type: [SiteSpecDto] }) specs!: SiteSpecDto[];
  @ApiProperty({ nullable: true }) dimensions!: string | null;
  @ApiProperty({ type: [String] }) relatedIds!: string[];
  @ApiProperty({ nullable: true }) seoTitle!: string | null;
  @ApiProperty({ nullable: true }) seoDescription!: string | null;
  @ApiProperty() position!: number;
  @ApiProperty({ type: SitePublicationProductDto })
  product!: SitePublicationProductDto;
  @ApiProperty({ type: [SiteImageDto] }) images!: SiteImageDto[];
  @ApiProperty({ type: [SiteVariantDto] }) variants!: SiteVariantDto[];
  @ApiProperty() updatedAt!: Date;
}

// ─── Vitrine publique ──────────────────────────────────────────────────────

export class StorefrontVariantDto {
  @ApiProperty() name!: string;
  @ApiProperty() colorHex!: string;
  @ApiProperty({ nullable: true }) image!: string | null;
}

/// Une fiche PUBLIÉE, telle que le site la reçoit : jamais le stock, le
/// coût, l'article interne ni la référence.
export class StorefrontProductDto {
  @ApiProperty() slug!: string;
  @ApiProperty() title!: string;
  @ApiProperty({ nullable: true }) tagline!: string | null;
  @ApiProperty({ nullable: true }) description!: string | null;
  @ApiProperty({ nullable: true }) category!: string | null;
  @ApiProperty({
    description: 'Prix en centimes : prix du site, sinon tarif par défaut.',
  })
  price!: number;
  @ApiProperty({ nullable: true, description: 'Prix promo, centimes.' })
  promoPrice!: number | null;
  @ApiProperty({ nullable: true }) promoPercent!: number | null;
  @ApiProperty({ type: [String] }) badges!: string[];
  @ApiProperty({ type: [SiteSpecDto] }) specs!: SiteSpecDto[];
  @ApiProperty({ nullable: true }) dimensions!: string | null;
  @ApiProperty({ type: [String], description: 'Adresses des photos.' })
  images!: string[];
  @ApiProperty({ type: [StorefrontVariantDto] })
  variants!: StorefrontVariantDto[];
  @ApiProperty({ type: [String], description: 'Fiches associées (slugs).' })
  related!: string[];
  @ApiProperty({ nullable: true }) seoTitle!: string | null;
  @ApiProperty({ nullable: true }) seoDescription!: string | null;
}
