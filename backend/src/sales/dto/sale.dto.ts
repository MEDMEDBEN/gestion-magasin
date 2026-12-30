import { ClientMutationId } from '../../common/idempotency';
import {
  ApiProperty,
  ApiPropertyOptional,
  IntersectionType,
  PickType,
} from '@nestjs/swagger';
import { DayPeriodQueryDto } from '../../common/dto/day-period.dto';
import { ExportFormatQueryDto } from '../../common/export/export';
import { Transform, Type } from 'class-transformer';
import {
  PaginationMetaDto,
  PaginationQueryDto,
} from '../../common/dto/pagination.dto';
import {
  ArrayMaxSize,
  ArrayNotEmpty,
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { ClientGeneratedId, IsCanonicalUuid } from '../../common/validation';

/// Borne des montants en centimes : colonnes `Int` PostgreSQL (≈ 21 M DA).
export const MAX_MONEY = 2_000_000_000;

export enum SaleTypeDto {
  TICKET = 'TICKET',
  FACTURE = 'FACTURE',
}

export enum PaymentMethodDto {
  ESPECES = 'ESPECES',
  VIREMENT = 'VIREMENT',
  CARTE = 'CARTE',
  AUTRE = 'AUTRE',
}

export class CreateSaleLineDto {
  @ApiProperty() @IsCanonicalUuid() productId!: string;

  @ApiProperty({
    example: '12.500',
    description: 'Quantité décimale positive, en chaîne.',
  })
  @IsString()
  @MaxLength(20)
  quantity!: string;

  @ApiPropertyOptional({
    example: 14500,
    description:
      'Prix unitaire HT APPLIQUÉ (centimes), saisi par le vendeur. Absent → prix du ' +
      'tarif. Jamais sous le dernier prix d’achat (`PRICE_BELOW_COST`). Le prix du ' +
      'tarif reste tracé sur la ligne (`tariffPriceHt`).',
  })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  @IsOptional()
  unitPriceHt?: number;

  @ApiPropertyOptional({
    description:
      'Vrai si le vendeur a MODIFIÉ ce prix (sinon c’est le tarif affiché). En ' +
      'ligne, un prix non modifié qui n’est plus le tarif courant → 409 ' +
      '`SALE_TOTAL_CHANGED`. Seuls les prix modifiés sont tracés pour l’admin.',
  })
  @IsBoolean()
  @IsOptional()
  priceEdited?: boolean;

  @ApiPropertyOptional({
    description:
      'Remise en centimes sur la ligne. Réservée à l’ADMIN (`sale.discount`) — ' +
      'le vendeur n’applique aucune remise libre.',
  })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  @IsOptional()
  discountAmount?: number;
}

/// Vente au comptoir du MAGASIN. Le PRIX n'est jamais envoyé par le client : le
/// serveur applique le tarif du client (ou le tarif par défaut) et le fige sur
/// la ligne (règle 13). Paiement : ESPÈCES uniquement (décision 2026-09-15),
/// le reste éventuel part en crédit client dans son plafond.
export class CreateSaleDto {
  @ClientMutationId()
  clientMutationId!: string;

  /// IGNORÉ depuis le 2026-11-18 : toute vente est facturée (facture
  /// directe). Encore accepté pour les applications pas encore mises à jour.
  @ApiPropertyOptional({ deprecated: true })
  @IsBoolean()
  @IsOptional()
  issueInvoice?: boolean;

  @ApiPropertyOptional({
    description:
      'UUID généré par le client : un renvoi ne crée pas une seconde vente.',
  })
  @ClientGeneratedId()
  id?: string;

  @ApiPropertyOptional({
    description: 'Client — absent pour une vente comptoir.',
  })
  @IsCanonicalUuid()
  @IsOptional()
  customerId?: string;

  @ApiPropertyOptional({
    description:
      'Caisse dans laquelle les espèces sont entrées, telle que l’appareil la ' +
      'connaissait. Si présente, elle doit être la caisse OUVERTE du vendeur ' +
      '(sinon `CASH_SESSION_CLOSED`). Obligatoire hors-ligne dès qu’il y a des espèces.',
  })
  @IsCanonicalUuid()
  @IsOptional()
  cashSessionId?: string;

  @ApiProperty({ type: [CreateSaleLineDto] })
  @IsArray()
  @ArrayNotEmpty()
  @ArrayMaxSize(200)
  @ValidateNested({ each: true })
  @Type(() => CreateSaleLineDto)
  lines!: CreateSaleLineDto[];

  @ApiProperty({
    example: 250000,
    description:
      'Espèces ENCAISSÉES pour cette vente, en centimes (≤ total TTC ; la monnaie ' +
      'rendue ne compte pas). Le reste est du crédit client.',
  })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  paidAmount!: number;

  @ApiPropertyOptional({
    example: 300000,
    description:
      'Espèces REMISES par le client, monnaie comprise (centimes) : imprimé sur ' +
      'le ticket avec la monnaie rendue. Ignoré s’il est inférieur à `paidAmount`.',
  })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  @IsOptional()
  receivedAmount?: number;

  @ApiPropertyOptional({
    example: 50000,
    description:
      'Remise sur TOUTE la facture (centimes HT), admin ou vendeur (décision ' +
      'MEDMEDBEN du 2026-10-12). Répartie sur les lignes, jamais sous le coût ' +
      'd’achat (`PRICE_BELOW_COST`).',
  })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  @IsOptional()
  discountAmount?: number;

  @ApiPropertyOptional({
    description:
      'Total TTC annoncé au client par l’app (centimes). S’il diffère du total serveur ' +
      '(catalogue local en retard sur un prix), la vente est refusée en 409 : rien ne ' +
      'part en crédit ni ne se rend en monnaie sur un montant faux.',
  })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  @IsOptional()
  expectedTotalTtc?: number;

  @ApiPropertyOptional({
    example: '2026-10-15',
    description:
      'Échéance du crédit (AAAA-MM-JJ, aujourd’hui ou plus tard). OBLIGATOIRE dès ' +
      'qu’une partie reste à crédit ; refusée sur une vente soldée.',
  })
  @IsString()
  @MaxLength(10)
  @IsOptional()
  dueDate?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(500)
  @IsOptional()
  note?: string;
}

export class SaleLineDto {
  @ApiProperty() id!: string;
  @ApiProperty() productId!: string;
  @ApiProperty({ example: '12.500' }) quantity!: string;
  @ApiProperty({
    example: 14500,
    description: 'Prix HT APPLIQUÉ, figé au moment de la vente.',
  })
  unitPriceHt!: number;
  @ApiProperty({
    nullable: true,
    description:
      'Prix du tarif au moment de la vente. Différent de `unitPriceHt` = prix modifié.',
  })
  tariffPriceHt!: number | null;
  @ApiProperty({ nullable: true }) priceTierId!: string | null;
  @ApiProperty({ example: '19.00' }) taxRate!: string;
  @ApiProperty() discountAmount!: number;
  @ApiProperty() lineTotalHt!: number;
  @ApiProperty() lineTaxAmount!: number;
  @ApiProperty() lineTotalTtc!: number;
  @ApiProperty({
    nullable: true,
    description: 'Coût unitaire HT figé à la vente ; `null` : inconnu.',
  })
  costHt!: number | null;
}

export class SaleDto {
  @ApiProperty() id!: string;
  @ApiProperty({ description: 'Numéro de ticket TK-AAAA-NNNNNN' })
  number!: string;
  @ApiProperty({
    nullable: true,
    description: 'Numéro légal FA-AAAA-NNNNNN — serveur, en ligne uniquement.',
  })
  invoiceNumber!: string | null;
  @ApiProperty({
    nullable: true,
    description: 'Date de facturation (date imprimée sur la facture).',
  })
  invoicedAt!: Date | null;
  @ApiProperty({ enum: SaleTypeDto }) type!: SaleTypeDto;
  @ApiProperty({ example: 'VALIDEE' }) status!: string;
  @ApiProperty({ nullable: true }) customerId!: string | null;
  @ApiProperty({ nullable: true, description: 'Nom du client (lecture).' })
  customerName!: string | null;
  @ApiProperty() userId!: string;
  @ApiProperty({ description: 'Nom du vendeur (lecture).' })
  sellerName!: string;
  @ApiProperty({ nullable: true }) cashSessionId!: string | null;
  @ApiProperty() totalHt!: number;
  @ApiProperty() totalTax!: number;
  @ApiProperty() totalTtc!: number;
  @ApiProperty() paidAmount!: number;
  @ApiProperty({
    nullable: true,
    description: 'Espèces remises par le client (centimes), si saisies.',
  })
  receivedAmount!: number | null;
  @ApiProperty({ description: 'Remise sur toute la facture (centimes HT).' })
  discountAmount!: number;
  @ApiProperty({
    nullable: true,
    description:
      'Profit HT = Σ (net HT − coût figé × quantité) des lignes au coût connu ; ' +
      '`null` si aucune ligne n’a de coût.',
  })
  profitHt!: number | null;
  @ApiProperty({
    description:
      'totalTtc − encaissé − paiements ultérieurs. TOUJOURS recalculé.',
  })
  remainingAmount!: number;
  @ApiProperty({ type: [SaleLineDto] }) lines!: SaleLineDto[];
  @ApiProperty() soldAt!: Date;
  @ApiProperty({
    nullable: true,
    description: 'Échéance du crédit (vente à crédit uniquement).',
  })
  dueDate!: Date | null;
  @ApiProperty({ nullable: true }) cancelledAt!: Date | null;
  @ApiProperty({ description: 'Montant déjà RETOURNÉ sur ce bon (centimes).' })
  returnedTtc!: number;
  @ApiProperty({
    description:
      'Montant du bon le jour de la vente (centimes), sans les modifications faites ensuite.',
  })
  originalTotalTtc!: number;
  @ApiProperty({ description: 'Nombre de modifications du bon.' })
  editCount!: number;
  @ApiProperty({
    nullable: true,
    description:
      'Vente des articles pris dans un ÉCHANGE : le retour qui l’accompagne.',
  })
  exchangeReturnId!: string | null;
  @ApiProperty({ nullable: true, description: 'Dernière modification du bon.' })
  editedAt!: Date | null;
  @ApiProperty({
    description: 'Fin du délai de modification (vente + 3 jours).',
  })
  editableUntil!: Date;
}

export class SaleListQueryDto extends IntersectionType(
  PaginationQueryDto,
  DayPeriodQueryDto,
) {
  @ApiPropertyOptional() @IsCanonicalUuid() @IsOptional() customerId?: string;
}

/// Export de la liste : ses filtres, plus le format du fichier.
export class SaleExportQueryDto extends IntersectionType(
  SaleListQueryDto,
  ExportFormatQueryDto,
) {}

/// Chiffres de l'historique sur TOUT le filtre (pas seulement la page),
/// calculés par le MÊME cœur que le rapport des ventes.
export class SaleListSummaryDto {
  @ApiProperty({ description: 'Ventes validées.' }) count!: number;
  @ApiProperty({ description: 'Ventes annulées.' }) cancelledCount!: number;
  @ApiProperty({ description: 'CA TTC NET des retours (centimes).' })
  revenueTtc!: number;
  @ApiProperty({ description: 'Retours de la période (centimes).' })
  returnsTtc!: number;
  @ApiProperty({ description: 'Reste à encaisser (centimes).' })
  remainingAmount!: number;
  @ApiProperty({
    nullable: true,
    description: 'Marge HT, comme le rapport (dernier prix d’achat).',
  })
  marginHt!: number | null;
}

export class SaleListDto {
  @ApiProperty({ type: [SaleDto] }) data!: SaleDto[];
  @ApiProperty({ type: PaginationMetaDto }) meta!: PaginationMetaDto;
  @ApiProperty({ type: SaleListSummaryDto }) summary!: SaleListSummaryDto;
}

export class OpenCashSessionDto {
  @ClientMutationId()
  clientMutationId!: string;

  @ApiPropertyOptional({
    description:
      'UUID de la caisse, généré par l’appareil : une caisse ouverte HORS LIGNE ' +
      'est désignée par ses ventes avant même d’exister au serveur.',
  })
  @ClientGeneratedId()
  id?: string;

  @ApiProperty({ description: 'Le MAGASIN' })
  @IsCanonicalUuid()
  locationId!: string;
  @ApiProperty({ example: 500000, description: 'Fond de caisse en centimes.' })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  openingFloat!: number;
}

export class CloseCashSessionDto {
  @ClientMutationId()
  clientMutationId!: string;

  @ApiProperty({
    example: 1250000,
    description: 'Espèces réellement comptées, en centimes.',
  })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  countedAmount!: number;
  @ApiPropertyOptional()
  @IsString()
  @MaxLength(500)
  @IsOptional()
  note?: string;
}

/// Mouvements MANUELS d'une caisse ouverte (P1 bis n°21k) : entrée
/// (monnaie apportée), sortie (dépense payée en espèces), prélèvement (retrait
/// vers le coffre / la banque). Toujours avec un motif.
export const MANUAL_CASH_MOVEMENTS = [
  'ENTREE',
  'SORTIE',
  'PRELEVEMENT',
] as const;

export class CreateCashMovementDto {
  @ClientMutationId()
  clientMutationId!: string;

  @ApiProperty({ enum: MANUAL_CASH_MOVEMENTS })
  @IsIn(MANUAL_CASH_MOVEMENTS)
  type!: (typeof MANUAL_CASH_MOVEMENTS)[number];

  @ApiProperty({ example: 500000, description: 'Montant en centimes (> 0).' })
  @IsInt()
  @Min(1)
  @Max(MAX_MONEY)
  amount!: number;

  @ApiProperty({ example: 'Monnaie pour le fond', description: 'Motif.' })
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  // Motif FACULTATIF partout (demande MEDMEDBEN du 2026-11-15).
  @MaxLength(200)
  @IsOptional()
  note?: string;
}

/// Mouvement hors vente d'une caisse (entrée, sortie, prélèvement), montré
/// au rapport Z : qui, combien, pourquoi (audit 21k).
export class CashMovementLineDto {
  @ApiProperty({ enum: ['ENTREE', 'SORTIE', 'PRELEVEMENT'] }) type!: string;
  @ApiProperty() amount!: number;
  @ApiProperty({ nullable: true }) note!: string | null;
  @ApiProperty() userFullName!: string;
  @ApiProperty() createdAt!: Date;
}

export class CashSessionDto {
  @ApiProperty() id!: string;
  @ApiProperty() userId!: string;
  @ApiProperty() locationId!: string;
  @ApiProperty({ example: 'OUVERTE' }) status!: string;
  @ApiProperty() openingFloat!: number;
  @ApiProperty({
    description: 'Total des ventes encaissées en espèces (centimes).',
  })
  cashSalesAmount!: number;
  @ApiProperty() cashSalesCount!: number;
  @ApiProperty({
    description: 'Espèces censées être dans le tiroir, en ce moment.',
  })
  currentAmount!: number;
  @ApiProperty({
    description: 'Ventes espèces + entrées (règlements clients), centimes.',
  })
  cashInAmount!: number;
  @ApiProperty({
    description: 'Toutes les sorties (remboursements compris), centimes.',
  })
  cashOutAmount!: number;
  @ApiProperty({
    description: 'Dont rendu aux clients (retours, annulations), centimes.',
  })
  refundsAmount!: number;
  @ApiProperty() refundsCount!: number;
  @ApiProperty({ nullable: true, description: 'Attendu calculé à la clôture.' })
  expectedAmount!: number | null;
  @ApiProperty({ nullable: true }) countedAmount!: number | null;
  @ApiProperty({
    nullable: true,
    description: 'countedAmount − expectedAmount (écart).',
  })
  difference!: number | null;
  @ApiProperty() openedAt!: Date;
  @ApiProperty({ nullable: true }) closedAt!: Date | null;
  @ApiPropertyOptional({ description: 'Caissier (liste admin).' })
  userFullName?: string;
  @ApiPropertyOptional({
    type: [CashMovementLineDto],
    description:
      'Rapport Z (clôture, consultation) : chaque entrée, sortie, prélèvement.',
  })
  movements?: CashMovementLineDto[];
}

export class CashSessionListQueryDto extends PaginationQueryDto {
  @ApiPropertyOptional({ enum: ['OUVERTE', 'CLOTUREE'] })
  @IsIn(['OUVERTE', 'CLOTUREE'])
  @IsOptional()
  status?: 'OUVERTE' | 'CLOTUREE';

  @ApiPropertyOptional({ description: 'Caissier' })
  @IsCanonicalUuid()
  @IsOptional()
  userId?: string;

  @ApiPropertyOptional({
    description: 'Ouverte à partir de (AAAA-MM-JJ ou ISO 8601)',
  })
  @IsString()
  @MaxLength(40)
  @IsOptional()
  from?: string;

  @ApiPropertyOptional({ description: 'Ouverte avant (exclu)' })
  @IsString()
  @MaxLength(40)
  @IsOptional()
  to?: string;
}

export class CashSessionListDto {
  @ApiProperty({ type: [CashSessionDto] }) data!: CashSessionDto[];
  @ApiProperty({ type: PaginationMetaDto }) meta!: PaginationMetaDto;
}

/// Modification d'un bon (3 jours après la vente) : l'ÉTAT FINAL voulu —
/// lignes, client, espèces encaissées au total. Rejouer la même requête ne
/// change rien (les écarts sont alors nuls).
export class EditSaleDto extends PickType(CreateSaleDto, [
  'customerId',
  'lines',
  'paidAmount',
  'discountAmount',
  'dueDate',
  'note',
] as const) {}

/// Un règlement fait APRÈS la vente sur un bon (historique du bon).
export class SalePaymentDto {
  @ApiProperty() id!: string;
  @ApiProperty({ description: 'Centimes ; négatif = contre-passation.' })
  amount!: number;
  @ApiProperty() paidAt!: Date;
  @ApiProperty({ nullable: true }) note!: string | null;
  @ApiProperty({ description: 'Avoir d’un retour (pas des espèces).' })
  fromReturn!: boolean;
  @ApiProperty() userName!: string;
}

/// Correction de l'ENCAISSÉ d'un bon par l'admin (décision MEDMEDBEN du
/// 2026-12-19) : à toute date, même avec des retours. L'écart passe par la
/// caisse ouverte ; le reste devient (ou cesse d'être) une dette du client.
export class CorrectSalePaidDto {
  @ApiProperty({
    description:
      'Nouveau montant encaissé à la vente, en centimes (0 = rien versé). ' +
      'Au plus le total moins les règlements faits ensuite ; au moins ce qui a ' +
      'déjà été remboursé en espèces sur des retours.',
  })
  @IsInt()
  @Min(0)
  @Max(MAX_MONEY)
  paidAmount!: number;
}
