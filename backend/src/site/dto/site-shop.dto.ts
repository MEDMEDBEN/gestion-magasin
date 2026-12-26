import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayNotEmpty,
  IsArray,
  IsBoolean,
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

export const ORDER_STATUSES = [
  'NOUVELLE',
  'INJOIGNABLE',
  'CONFIRMEE',
  'PREPAREE',
  'EXPEDIEE',
  'LIVREE',
  'ANNULEE',
] as const;

export class OrderLineInputDto {
  @ApiProperty() @IsString() @MaxLength(80) slug!: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(60)
  variant?: string;
  @ApiProperty({ minimum: 1, maximum: 20 })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(20)
  quantity!: number;
}

/// Commande du site (public). Les prix ne sont PAS reçus : le serveur les
/// recalcule depuis les fiches.
export class PlaceOrderDto {
  @ApiProperty()
  @IsString()
  @MinLength(2)
  @MaxLength(80)
  customerName!: string;
  @ApiProperty({ example: '0550123456' })
  @IsString()
  @MaxLength(20)
  phone!: string;
  @ApiProperty() @IsString() @MinLength(2) @MaxLength(40) wilaya!: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(60)
  commune?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  address?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
  @ApiProperty({ type: [OrderLineInputDto] })
  @IsArray()
  @ArrayNotEmpty()
  @ArrayMaxSize(30)
  @ValidateNested({ each: true })
  @Type(() => OrderLineInputDto)
  lines!: OrderLineInputDto[];
}

export class VisitDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(80)
  slug?: string;
}

export class UpdateSiteOrderDto {
  @ApiPropertyOptional({ enum: ORDER_STATUSES })
  @IsOptional()
  @IsIn(ORDER_STATUSES)
  status?: (typeof ORDER_STATUSES)[number];
  @ApiPropertyOptional({ description: 'Un appel sans réponse de plus.' })
  @IsOptional()
  @IsBoolean()
  callFailed?: boolean;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  internalNote?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(300)
  cancelReason?: string;
}

/// Types de zones de l'accueil (2026-12-24). Les quatre premiers sont les
/// blocs d'origine du site ; les autres se remplissent depuis le logiciel.
export const SECTION_TYPES = [
  'hero',
  'trending',
  'shop',
  'concept',
  'banner',
  'imageText',
  'products',
  'gallery',
  'text',
  'features',
  'contact',
  'logos',
  'marquee',
  'slideshow',
  'categories',
  'countdown',
  'testimonials',
  'categoryCards',
] as const;
export const SECTION_SPEEDS = ['slow', 'normal', 'fast'] as const;
/// Ordre de la boutique sur le site.
export const SHOP_ORDERS = ['manual', 'random', 'newest'] as const;
export const SECTION_TONES = [
  'light',
  'white',
  'sage',
  'dark',
  'gold',
] as const;
export const SECTION_ALIGNS = ['left', 'center', 'right'] as const;
/// Style du panneau d'une zone (2026-12-24) : cadre, coins, espacement.
export const SECTION_FRAMES = [
  'none',
  'thin',
  'thick',
  'double',
  'dashed',
] as const;
export const SECTION_CORNERS = ['square', 'soft', 'round'] as const;
export const SECTION_SPACINGS = ['compact', 'normal', 'large'] as const;
/// Couleur libre, mais uniquement « #RRGGBB » (posée dans un style CSS).
const HEX_COLOR = /^#[0-9a-fA-F]{6}$/;
/// Où mène le bouton d'une zone.
export const SECTION_LINKS = [
  '',
  'boutique',
  'journal',
  'contact',
  'produit',
] as const;

export class SiteSectionItemDto {
  @ApiProperty() @IsString() @MaxLength(80) title!: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(300)
  text?: string;
  /// Image de la carte (zone « Cartes catégories »), de la médiathèque.
  @ApiPropertyOptional()
  @IsOptional()
  @IsCanonicalUuid()
  mediaId?: string;
}

/// Une zone de l'accueil. Tout est borné : c'est affiché sur Internet.
export class SiteSectionDto {
  @ApiProperty() @IsString() @MinLength(1) @MaxLength(40) id!: string;
  @ApiProperty({ enum: SECTION_TYPES }) @IsIn(SECTION_TYPES) type!: string;
  @ApiProperty() @IsBoolean() visible!: boolean;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(120)
  title?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  subtitle?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(3000)
  body?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(40)
  buttonLabel?: string;
  @ApiPropertyOptional({ enum: SECTION_LINKS })
  @IsOptional()
  @IsIn(SECTION_LINKS)
  buttonLink?: string;
  /// Fiche visée quand `buttonLink` = « produit ».
  @ApiPropertyOptional()
  @IsOptional()
  @IsCanonicalUuid()
  buttonPublicationId?: string;
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(24)
  @IsCanonicalUuid({ each: true })
  mediaIds?: string[];
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(24)
  @IsCanonicalUuid({ each: true })
  publicationIds?: string[];
  @ApiPropertyOptional({ enum: SECTION_ALIGNS })
  @IsOptional()
  @IsIn(SECTION_ALIGNS)
  align?: string;
  @ApiPropertyOptional({ enum: SECTION_TONES })
  @IsOptional()
  @IsIn(SECTION_TONES)
  tone?: string;
  @ApiPropertyOptional({ minimum: 2, maximum: 4 })
  @IsOptional()
  @IsInt()
  @Min(2)
  @Max(4)
  columns?: number;
  @ApiPropertyOptional({ enum: SECTION_SPEEDS })
  @IsOptional()
  @IsIn(SECTION_SPEEDS)
  speed?: string;
  /// Fin du compte à rebours.
  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  endsAt?: string;
  @ApiPropertyOptional({ enum: SECTION_FRAMES })
  @IsOptional()
  @IsIn(SECTION_FRAMES)
  frame?: string;
  @ApiPropertyOptional({ example: '#C29B52' })
  @IsOptional()
  @Matches(HEX_COLOR)
  frameColor?: string;
  @ApiPropertyOptional({ example: '#FBF7EE' })
  @IsOptional()
  @Matches(HEX_COLOR)
  panelColor?: string;
  @ApiPropertyOptional({ enum: SECTION_CORNERS })
  @IsOptional()
  @IsIn(SECTION_CORNERS)
  corners?: string;
  @ApiPropertyOptional({ enum: SECTION_SPACINGS })
  @IsOptional()
  @IsIn(SECTION_SPACINGS)
  spacing?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  shadow?: boolean;
  @ApiPropertyOptional({ type: [SiteSectionItemDto] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(12)
  @ValidateNested({ each: true })
  @Type(() => SiteSectionItemDto)
  items?: SiteSectionItemDto[];
}

/// Couleur « #RRGGBB » (rien d'autre : la valeur finit dans le CSS du site).
const HEX = /^#[0-9a-fA-F]{6}$/;
const HexColor = () => Matches(HEX, { message: 'Couleur attendue au format #RRGGBB' });

/// Palette du site (2026-12-26) : chaque couleur est facultative ; une
/// couleur absente garde celle d'origine.
export class SiteColorsDto {
  @ApiPropertyOptional({ description: 'Fond des pages.' })
  @IsOptional() @HexColor() background?: string;
  @ApiPropertyOptional({ description: 'Cartes et panneaux clairs.' })
  @IsOptional() @HexColor() surface?: string;
  @ApiPropertyOptional({ description: 'Couleur principale (boutons, sélection).' })
  @IsOptional() @HexColor() primary?: string;
  @ApiPropertyOptional({ description: 'Accent (Acheter, promos).' })
  @IsOptional() @HexColor() accent?: string;
  @ApiPropertyOptional({ description: 'Secondaire (filets, détails dorés).' })
  @IsOptional() @HexColor() secondary?: string;
  @ApiPropertyOptional({ description: 'Texte principal.' })
  @IsOptional() @HexColor() text?: string;
  @ApiPropertyOptional({ description: 'Texte secondaire.' })
  @IsOptional() @HexColor() muted?: string;
  @ApiPropertyOptional({ description: 'Pied de page et panneaux sombres.' })
  @IsOptional() @HexColor() dark?: string;
}

/// Textes de la photo d'accueil ; un texte vide garde celui d'origine.
export class SiteHeroTextDto {
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(120) title?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(300) lead?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(40) primaryButton?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(40) secondaryButton?: string;
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(6)
  @IsString({ each: true })
  @MaxLength(40, { each: true })
  benefits?: string[];
  @ApiPropertyOptional({ description: 'Photo d’accueil : image de la médiathèque du site.' })
  @IsOptional()
  @IsCanonicalUuid()
  imageId?: string;
}

export class SiteAppearanceDto {
  @ApiPropertyOptional({ type: SiteColorsDto })
  @IsOptional()
  @ValidateNested()
  @Type(() => SiteColorsDto)
  colors?: SiteColorsDto;
  @ApiPropertyOptional({ type: SiteHeroTextDto })
  @IsOptional()
  @ValidateNested()
  @Type(() => SiteHeroTextDto)
  hero?: SiteHeroTextDto;
}

export class SiteSettingsInputDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(30)
  phone?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(30)
  whatsapp?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(120)
  email?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  address?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(120)
  hours?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  facebook?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  instagram?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  announcement?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  announcementActive?: boolean;
  @ApiPropertyOptional() @IsOptional() @IsBoolean() closed?: boolean;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(300)
  closedMessage?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(90)
  globalPromoPercent?: number | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  globalPromoStartsAt?: string | null;
  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  globalPromoEndsAt?: string | null;
  @ApiPropertyOptional({ description: 'Centimes.' })
  @IsOptional()
  @IsInt()
  @Min(0)
  freeShippingFrom?: number | null;
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(24)
  @IsCanonicalUuid({ each: true })
  trendingIds?: string[];
  @ApiPropertyOptional({ type: [SiteSectionDto], nullable: true })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(30)
  @ValidateNested({ each: true })
  @Type(() => SiteSectionDto)
  sections?: SiteSectionDto[] | null;
  @ApiPropertyOptional({ enum: SHOP_ORDERS })
  @IsOptional()
  @IsIn(SHOP_ORDERS)
  shopOrder?: string;
  @ApiPropertyOptional({ description: 'Boutique groupée par catégorie.' })
  @IsOptional()
  @IsBoolean()
  shopGrouped?: boolean;
  @ApiPropertyOptional({ type: SiteAppearanceDto, nullable: true })
  @IsOptional()
  @ValidateNested()
  @Type(() => SiteAppearanceDto)
  appearance?: SiteAppearanceDto | null;
}

export class BlockPhoneDto {
  @ApiProperty() @IsString() @MaxLength(20) phone!: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  reason?: string;
}

/// Ordre de la boutique : les fiches dans l'ordre voulu.
export class ReorderDto {
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMaxSize(500)
  @IsCanonicalUuid({ each: true })
  ids!: string[];
}
