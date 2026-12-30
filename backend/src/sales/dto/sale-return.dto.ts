import {
  ApiProperty,
  ApiPropertyOptional,
  IntersectionType,
} from '@nestjs/swagger';
import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayNotEmpty,
  IsArray,
  IsIn,
  IsInt,
  Matches,
  Max,
  Min,
  IsString,
  MaxLength,
  ValidateNested,
  IsOptional,
} from 'class-validator';
import { DayPeriodQueryDto } from '../../common/dto/day-period.dto';
import { ClientMutationId } from '../../common/idempotency';
import { ClientGeneratedId, IsCanonicalUuid } from '../../common/validation';
import { CreateSaleLineDto, MAX_MONEY, SaleDto } from './sale.dto';

/// Texte saisi : espaces retirés, vide → absent.
const trimOrUndefined = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() || undefined : value;

/// Retour client (P1 bis n°21l) : des lignes d'UNE vente reviennent.
/// `ESPECES` : l'argent sort de la caisse ouverte de celui qui enregistre ;
/// `DETTE` : le reste dû de la vente (vente à crédit) baisse du TTC rendu.
export const REFUND_METHODS = ['ESPECES', 'DETTE'] as const;

export class SaleReturnLineInputDto {
  @ApiProperty() @IsCanonicalUuid() saleLineId!: string;

  @ApiProperty({ example: '2.500', description: 'Quantité rendue, décimale.' })
  @IsString()
  @MaxLength(20)
  quantity!: string;
}

export class CreateSaleReturnDto {
  @ApiProperty({ description: 'UUID généré par le client.' })
  @ClientGeneratedId()
  id!: string;

  @ClientMutationId()
  clientMutationId!: string;

  @ApiProperty({ type: [SaleReturnLineInputDto] })
  @IsArray()
  @ArrayNotEmpty()
  @ArrayMaxSize(200)
  @ValidateNested({ each: true })
  @Type(() => SaleReturnLineInputDto)
  lines!: SaleReturnLineInputDto[];

  @ApiProperty({ enum: REFUND_METHODS })
  @IsIn(REFUND_METHODS)
  refundMethod!: (typeof REFUND_METHODS)[number];

  @ApiProperty({ example: 'Disjoncteur défectueux' })
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  // Motif FACULTATIF partout (demande MEDMEDBEN du 2026-11-15).
  @MaxLength(300)
  @IsOptional()
  reason?: string;
}

/// Ligne d'un RETOUR LIBRE : produit, quantité, prix unitaire rendu.
export class FreeReturnLineInputDto {
  @ApiProperty() @IsCanonicalUuid() productId!: string;

  @ApiProperty({ example: '2.500' })
  @IsString()
  @MaxLength(20)
  quantity!: string;

  @ApiProperty({ description: 'Prix unitaire rendu, en centimes.' })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  unitPrice!: number;
}

/// RETOUR LIBRE, sans bon (2026-12-08) : remboursé en espèces, compté dans le
/// CA au jour d'achat déclaré.
export class CreateFreeReturnDto {
  @ApiProperty({ description: 'UUID généré par le client.' })
  @ClientGeneratedId()
  id!: string;

  @ClientMutationId()
  clientMutationId!: string;

  @ApiPropertyOptional({
    example: '2026-12-01',
    description:
      'Jour d’achat déclaré (AAAA-MM-JJ), pour information : le retour compte au jour du retour.',
  })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  purchasedAt?: string;

  @ApiProperty({ type: [FreeReturnLineInputDto] })
  @IsArray()
  @ArrayNotEmpty()
  @ArrayMaxSize(200)
  @ValidateNested({ each: true })
  @Type(() => FreeReturnLineInputDto)
  lines!: FreeReturnLineInputDto[];

  @ApiPropertyOptional()
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @MaxLength(300)
  @IsOptional()
  reason?: string;

  /// Client du retour (décision MEDMEDBEN du 2026-12-26) : choisi dans la
  /// liste, OU saisi (nom, téléphone). Pour le bon seulement.
  @ApiPropertyOptional({ description: 'Client choisi dans la liste.' })
  @IsOptional()
  @IsCanonicalUuid()
  customerId?: string;

  @ApiPropertyOptional({ description: 'Nom saisi (client hors liste).' })
  @Transform(trimOrUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(120)
  customerName?: string;

  @ApiPropertyOptional({ description: 'Téléphone saisi (client hors liste).' })
  @Transform(trimOrUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(30)
  customerPhone?: string;
}

export class SaleReturnLineDto {
  @ApiProperty({ nullable: true }) saleLineId!: string | null;
  @ApiProperty() productId!: string;
  @ApiProperty({ example: '1.000' }) quantity!: string;
  @ApiProperty() lineTotalHt!: number;
  @ApiProperty() lineTaxAmount!: number;
  @ApiProperty() lineTotalTtc!: number;
}

export class SaleReturnDto {
  @ApiProperty() id!: string;
  @ApiProperty({ example: 'RC-2026-00001' }) number!: string;
  @ApiProperty({
    nullable: true,
    example: 'AV-2026-000001',
    description: 'Facture d’avoir : seulement si la vente est facturée.',
  })
  creditNoteNumber!: string | null;
  @ApiProperty({ nullable: true, description: 'Null : retour libre.' })
  saleId!: string | null;
  @ApiProperty({ enum: REFUND_METHODS }) refundMethod!: string;
  @ApiProperty() totalHt!: number;
  @ApiProperty() totalTax!: number;
  @ApiProperty() totalTtc!: number;
  @ApiProperty() reason!: string;
  @ApiProperty() createdAt!: Date;
  @ApiProperty({ description: 'Jour où il baisse le CA.' }) revenueAt!: Date;
  @ApiProperty({
    nullable: true,
    description: 'Retour annulé par l’admin : il ne compte plus nulle part.',
  })
  cancelledAt!: Date | null;
  @ApiProperty({ nullable: true, description: 'Client d’un retour libre.' })
  customerId!: string | null;
  @ApiProperty({ nullable: true }) customerName!: string | null;
  @ApiProperty({ nullable: true }) customerPhone!: string | null;
  @ApiProperty({
    nullable: true,
    description: 'Échange : la vente des articles pris (2026-12-30).',
  })
  exchangeSaleId!: string | null;
  @ApiProperty({ type: [SaleReturnLineDto] }) lines!: SaleReturnLineDto[];
}

/// Historique des retours : période (jours d'Alger) et recherche (n° du retour,
/// de l'avoir, de la vente, ou nom du client).
export class SaleReturnHistoryQueryDto extends IntersectionType(
  DayPeriodQueryDto,
) {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(80)
  q?: string;
}

export class SaleReturnHistoryLineDto extends SaleReturnLineDto {
  @ApiProperty() productName!: string;
  @ApiProperty() unit!: string;
}

/// Une ligne d'une modification de bon : écart signé du produit.
export class SaleEditHistoryLineDto {
  @ApiProperty() productId!: string;
  @ApiProperty() productName!: string;
  @ApiProperty() unit!: string;
  @ApiProperty({ example: '-1.000', description: 'Écart de quantité (signé).' })
  quantityDelta!: string;
  @ApiProperty({ description: 'Écart de montant TTC (centimes, signé).' })
  amountTtcDelta!: number;
}

/// Un retour de l'historique : le retour, sa vente, son client, son auteur.
export class SaleReturnHistoryDto {
  @ApiProperty() id!: string;
  @ApiProperty() number!: string;
  @ApiProperty({ nullable: true }) creditNoteNumber!: string | null;
  @ApiProperty({ nullable: true }) saleId!: string | null;
  @ApiProperty({ nullable: true }) saleNumber!: string | null;
  @ApiProperty({ nullable: true }) saleInvoiceNumber!: string | null;
  @ApiProperty({
    nullable: true,
    description: 'Jour de la vente d’origine (simple renvoi).',
  })
  saleSoldAt!: Date | null;
  @ApiProperty({ nullable: true }) customerName!: string | null;
  @ApiProperty({ nullable: true }) customerPhone!: string | null;
  @ApiProperty() userName!: string;
  @ApiProperty({ enum: REFUND_METHODS }) refundMethod!: string;
  @ApiProperty() totalTtc!: number;
  @ApiProperty() reason!: string;
  @ApiProperty() createdAt!: Date;
  @ApiProperty() revenueAt!: Date;
  @ApiProperty({ nullable: true }) cancelledAt!: Date | null;
  @ApiProperty({ type: [SaleReturnHistoryLineDto] })
  lines!: SaleReturnHistoryLineDto[];
  @ApiProperty({
    nullable: true,
    description: 'Échange : la vente des articles pris (2026-12-30).',
  })
  exchangeSaleId!: string | null;
  @ApiProperty({ nullable: true }) exchangeSaleNumber!: string | null;
  @ApiProperty({ description: 'Échange : total TTC des articles pris.' })
  exchangeTotalTtc!: number;
  @ApiProperty({ type: [SaleEditHistoryLineDto] })
  exchangeLines!: SaleEditHistoryLineDto[];
}

/// MODIFICATION d'un bon dans l'historique (décision MEDMEDBEN du 2026-12-30) :
/// une action à part, à son propre jour, avec un renvoi vers le bon d'origine.
export class SaleEditHistoryDto {
  @ApiProperty() id!: string;
  @ApiProperty() saleId!: string;
  @ApiProperty() saleNumber!: string;
  @ApiProperty({ nullable: true }) saleInvoiceNumber!: string | null;
  @ApiProperty({ description: 'Jour de la vente d’origine (renvoi).' })
  saleSoldAt!: Date;
  @ApiProperty({ nullable: true }) customerName!: string | null;
  @ApiProperty() userName!: string;
  @ApiProperty({ enum: ['AJOUT', 'ECHANGE', 'RETRAIT', 'PRIX'] })
  kind!: 'AJOUT' | 'ECHANGE' | 'RETRAIT' | 'PRIX';
  @ApiProperty({ description: 'Écart du total TTC (centimes, signé).' })
  totalTtcDelta!: number;
  @ApiProperty({ description: 'Espèces reçues (+) ou rendues (−).' })
  cashDelta!: number;
  @ApiProperty() createdAt!: Date;
  @ApiProperty({ type: [SaleEditHistoryLineDto] })
  lines!: SaleEditHistoryLineDto[];
}

/// ÉCHANGE (décision MEDMEDBEN du 2026-12-30), une seule transaction : des
/// articles reviennent (lignes d'un bon, ou articles seuls) et d'autres partent
/// (une vente). Le client paie ou reçoit la DIFFÉRENCE.
export class CreateExchangeDto {
  @ApiProperty({ description: 'UUID du retour, généré par le client.' })
  @ClientGeneratedId()
  id!: string;

  @ClientMutationId()
  clientMutationId!: string;

  @ApiPropertyOptional({ description: 'Bon d’origine ; absent : sans bon.' })
  @IsOptional()
  @IsCanonicalUuid()
  saleId?: string;

  @ApiPropertyOptional({
    type: [SaleReturnLineInputDto],
    description: 'Lignes rendues du bon (avec `saleId`).',
  })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(200)
  @ValidateNested({ each: true })
  @Type(() => SaleReturnLineInputDto)
  saleLines?: SaleReturnLineInputDto[];

  @ApiPropertyOptional({
    type: [FreeReturnLineInputDto],
    description: 'Articles rendus sans bon (sans `saleId`).',
  })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(200)
  @ValidateNested({ each: true })
  @Type(() => FreeReturnLineInputDto)
  freeLines?: FreeReturnLineInputDto[];

  @ApiProperty({
    type: [CreateSaleLineDto],
    description: 'Articles pris à la place.',
  })
  @IsArray()
  @ArrayNotEmpty()
  @ArrayMaxSize(200)
  @ValidateNested({ each: true })
  @Type(() => CreateSaleLineDto)
  takenLines!: CreateSaleLineDto[];

  @ApiPropertyOptional({
    enum: REFUND_METHODS,
    description:
      'ESPECES (défaut) : la différence passe par la caisse ; DETTE : le rendu ' +
      'baisse le reste dû du bon et les articles pris restent à payer.',
  })
  @IsOptional()
  @IsIn(REFUND_METHODS)
  refundMethod?: (typeof REFUND_METHODS)[number];

  @ApiPropertyOptional()
  @Transform(trimOrUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(300)
  reason?: string;

  @ApiPropertyOptional({ description: 'Client choisi dans la liste (sans bon).' })
  @IsOptional()
  @IsCanonicalUuid()
  customerId?: string;

  @ApiPropertyOptional({ description: 'Nom saisi (sans bon, hors liste).' })
  @Transform(trimOrUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(120)
  customerName?: string;

  @ApiPropertyOptional({ description: 'Téléphone saisi (sans bon, hors liste).' })
  @Transform(trimOrUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(30)
  customerPhone?: string;
}

/// Résultat d'un échange : le retour, la vente, et la différence (positive :
/// le client paie ; négative : on lui rend).
export class ExchangeDto {
  @ApiProperty({ type: SaleReturnDto }) return!: SaleReturnDto;
  @ApiProperty({ type: SaleDto }) sale!: SaleDto;
  @ApiProperty({ description: 'Pris − rendu, centimes TTC.' })
  differenceTtc!: number;
}
