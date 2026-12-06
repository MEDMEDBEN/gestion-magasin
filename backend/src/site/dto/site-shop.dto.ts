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
