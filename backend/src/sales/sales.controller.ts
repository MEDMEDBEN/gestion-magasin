import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  Post,
  Put,
  Query,
  StreamableFile,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiOkResponse,
  ApiOperation,
  ApiProduces,
  ApiTags,
  ApiUnprocessableEntityResponse,
} from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import {
  AuthenticatedUser,
  CurrentUser,
  RequireFreshAccess,
  RequirePermissions,
  RoleCode,
  Roles,
} from '../common/auth.decorators';
import { CanonicalUuidPipe } from '../common/canonical-uuid.pipe';
import { ErrorResponseDto } from '../common/dto/error-response.dto';
import { PERMISSIONS } from '../common/permissions';
import {
  CorrectSalePaidDto,
  CreateSaleDto,
  EditSaleDto,
  SalePaymentDto,
  SaleDto,
  SaleExportQueryDto,
  SaleListDto,
  SaleListQueryDto,
} from './dto/sale.dto';
import {
  EXPORT_THROTTLE,
  EXPORT_TYPES,
  exportResponse,
  renderExport,
} from '../common/export/export';
import { SalesService } from './sales.service';
import { SaleReturnsService } from './sale-returns.service';
import {
  CreateSaleReturnDto,
  SaleReturnDto,
  SaleReturnHistoryDto,
  CreateExchangeDto,
  CreateFreeReturnDto,
  ExchangeDto,
  SaleEditHistoryDto,
  SaleReturnHistoryQueryDto,
} from './dto/sale-return.dto';

@ApiTags('Ventes')
@ApiBearerAuth()
@Controller('sales')
export class SalesController {
  constructor(
    private readonly sales: SalesService,
    private readonly returns: SaleReturnsService,
  ) {}

  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  // Remise et crédit se décident sur les droits : relus en base, pas dans le token.
  @Post()
  @ApiOperation({
    summary: 'Valide une vente au comptoir du magasin',
    description:
      'UNE transaction : vente + lignes (prix du tarif figé, TVA figée) + mouvements VENTE + ' +
      'projection + encaissement espèces (caisse ouverte) + crédit éventuel (plafond client). ' +
      'Stock insuffisant → `STOCK_NEGATIVE` ; espèces sans caisse → `CASH_SESSION_REQUIRED` ; ' +
      'prix absent → `PRICE_NOT_DEFINED` ; remise sans droit → `DISCOUNT_NOT_ALLOWED` ; ' +
      'crédit hors plafond → `CREDIT_LIMIT_EXCEEDED`.',
  })
  @ApiCreatedResponse({ type: SaleDto })
  @ApiUnprocessableEntityResponse({ type: ErrorResponseDto })
  create(
    @Body() dto: CreateSaleDto,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<SaleDto> {
    return this.sales
      .create(dto, user)
      .then((sale) => SalesService.forViewer(sale, user));
  }

  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Get()
  @ApiOperation({
    summary: 'Ventes (le vendeur : les siennes ; l’admin : toutes)',
  })
  @ApiOkResponse({ type: SaleListDto })
  findAll(
    @Query() query: SaleListQueryDto,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<SaleListDto> {
    return this.sales.findAll(query, user);
  }

  /// Export de la liste : MÊMES gardes que `GET /sales`, et les lignes passent
  /// par le même `findAll` — un vendeur n'exporte que SES ventes. Déclarée
  /// AVANT `:id`, sinon « export » serait lu comme un identifiant.
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  // Droits relus EN BASE : plus strict que la liste — un admin rétrogradé
  // n'extrait pas toute la base pendant les 15 min de son jeton.
  @RequireFreshAccess()
  @Throttle(EXPORT_THROTTLE)
  @Get('export')
  @ApiOperation({
    summary: 'Ventes en Excel, CSV ou PDF (mêmes filtres que la liste)',
  })
  @ApiProduces(...EXPORT_TYPES)
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  async export(
    @Query() query: SaleExportQueryDto,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<StreamableFile> {
    return exportResponse(
      await renderExport(
        await this.sales.exportDocument(query, user),
        query.format,
      ),
    );
  }

  /// Historique de TOUS les retours (le vendeur : ceux de ses ventes).
  /// Déclarée AVANT `:id`, sinon « returns » serait lu comme un identifiant.
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Get('returns')
  @ApiOperation({ summary: 'Historique des retours clients' })
  @ApiOkResponse({ type: [SaleReturnHistoryDto] })
  returnHistory(
    @Query() query: SaleReturnHistoryQueryDto,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<SaleReturnHistoryDto[]> {
    return this.returns.history(query, user);
  }

  /// Historique des MODIFICATIONS de bons (2026-12-30), chacune à son jour.
  /// Déclarée AVANT `:id`.
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Get('edits')
  @ApiOperation({ summary: 'Historique des modifications de bons' })
  @ApiOkResponse({ type: [SaleEditHistoryDto] })
  editHistory(
    @Query() query: SaleReturnHistoryQueryDto,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<SaleEditHistoryDto[]> {
    return this.sales.editHistory(query, user);
  }

  /// RETOUR LIBRE, sans bon (ADMIN, comme tout retour) : stock, remboursement
  /// en espèces, CA baissé au jour du retour (2026-12-30).
  // Vendeur compris, sur SES ventes (décision MEDMEDBEN du 2026-12-19).
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Post('returns')
  @ApiOperation({ summary: 'Retour libre (sans bon)' })
  @ApiCreatedResponse({ type: SaleReturnDto })
  createFreeReturn(
    @Body() dto: CreateFreeReturnDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SaleReturnDto> {
    return this.returns.createFree(dto, user, {
      userId: user.id,
      ipAddress: ip,
    });
  }

  /// ÉCHANGE (décision MEDMEDBEN du 2026-12-30) : articles rendus (d'un bon ou
  /// sans bon) + articles pris, une transaction ; mêmes droits qu'un retour.
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Post('exchanges')
  @ApiOperation({ summary: 'Échange (retour + vente des articles pris)' })
  @ApiCreatedResponse({ type: ExchangeDto })
  createExchange(
    @Body() dto: CreateExchangeDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<ExchangeDto> {
    return this.returns.exchange(dto, user, {
      userId: user.id,
      ipAddress: ip,
    });
  }

  /// ANNULER UN RETOUR (ADMIN, décision MEDMEDBEN du 2026-12-19) : stock
  /// ressorti, argent remis (caisse ouverte ou dette), plus compté nulle part.
  /// Déclarée AVANT `:id`.
  // Vendeur compris, sur SES ventes (décision MEDMEDBEN du 2026-12-19).
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Post('returns/:returnId/cancel')
  @ApiOperation({ summary: 'Annule un retour client (opérations inverses)' })
  @ApiOkResponse({ type: SaleReturnDto })
  @ApiConflictResponse({ type: ErrorResponseDto })
  cancelReturn(
    @Param('returnId', CanonicalUuidPipe) returnId: string,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SaleReturnDto> {
    return this.returns.cancel(returnId, user, {
      userId: user.id,
      ipAddress: ip,
    });
  }

  /// CORRIGER L'ENCAISSÉ d'un bon (ADMIN, décision MEDMEDBEN du 2026-12-19) :
  /// toute date, même avec des retours ; jusqu'à zéro.
  // Vendeur compris, sur SES ventes (décision MEDMEDBEN du 2026-12-19).
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Put(':id/paid')
  @ApiOperation({
    summary: 'Corrige l’argent versé à la vente (0 = rien versé)',
    description:
      'L’écart passe par la caisse ouverte ; le reste dû devient une dette. ' +
      'Ancienne et nouvelle valeur au journal d’audit.',
  })
  @ApiOkResponse({ type: SaleDto })
  @ApiConflictResponse({ type: ErrorResponseDto })
  correctPaid(
    @Param('id', CanonicalUuidPipe) id: string,
    @Body() dto: CorrectSalePaidDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SaleDto> {
    return this.sales.correctPaid(id, dto.paidAmount, user, {
      userId: user.id,
      ipAddress: ip,
    });
  }

  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Get(':id')
  @ApiOperation({ summary: 'Détail d’une vente' })
  @ApiOkResponse({ type: SaleDto })
  findOne(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<SaleDto> {
    return this.sales
      .findOne(id, user)
      .then((sale) => SalesService.forViewer(sale, user));
  }

  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  // Rendu synchrone : bridé à part pour qu'une boucle ne ralentisse pas l'API.
  @Throttle({ default: { ttl: 60_000, limit: 30 } })
  @Get(':id/pdf')
  @ApiOperation({
    summary: 'PDF de la vente : facture A4 si facturée, sinon ticket 80 mm',
    description:
      'Généré serveur à la demande (rendu identique pour tous). Mêmes droits que le détail.',
  })
  @ApiProduces('application/pdf')
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  async document(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<StreamableFile> {
    const { filename, pdf } = await this.sales.renderDocument(id, user);
    return new StreamableFile(pdf, {
      type: 'application/pdf',
      disposition: `inline; filename="${filename}"`,
    });
  }

  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.INVOICE_ISSUE)
  @Post(':id/invoice')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Convertit un ticket en facture (numéro légal FA-AAAA-NNNNNN)',
    description:
      'Numéro séquentiel SANS TROU attribué serveur, en transaction. Idempotent : ' +
      'une vente déjà facturée garde son numéro.',
  })
  @ApiOkResponse({ type: SaleDto })
  issueInvoice(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SaleDto> {
    return this.sales
      .issueInvoice(id, user, { userId: user.id, ipAddress: ip })
      .then((sale) => SalesService.forViewer(sale, user));
  }

  /// Modification d'un bon, 3 jours après la vente (décision MEDMEDBEN du
  /// 2026-12-07). Vendeur : ses propres bons ; admin : tous. En ligne seulement.
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Put(':id')
  @ApiOperation({
    summary: 'Modifie un bon (3 jours après la vente)',
    description:
      'État final voulu : seuls les écarts bougent (stock, espèces de la caisse ' +
      'ouverte, dette). Refus après 3 jours, si annulé ou si des retours existent.',
  })
  @ApiOkResponse({ type: SaleDto })
  @ApiConflictResponse({ type: ErrorResponseDto })
  edit(
    @Param('id', CanonicalUuidPipe) id: string,
    @Body() dto: EditSaleDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SaleDto> {
    return this.sales
      .edit(id, dto, user, { userId: user.id, ipAddress: ip })
      .then((sale) => SalesService.forViewer(sale, user));
  }

  @Roles(RoleCode.ADMIN)
  @RequirePermissions(PERMISSIONS.SALE_CANCEL)
  @Post(':id/cancel')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Annule une vente validée (admin uniquement)',
    description:
      'Pas de suppression (règle 7) : retours en stock, sortie de caisse, statut ANNULEE. ' +
      'Refus si facturée, réglée ultérieurement, ou caisse déjà clôturée.',
  })
  @ApiOkResponse({ type: SaleDto })
  @ApiConflictResponse({ type: ErrorResponseDto })
  cancel(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SaleDto> {
    return this.sales.cancel(id, user, { userId: user.id, ipAddress: ip });
  }

  /// Suppression d'un bon (ADMIN, toute date) : tout est contre-passé, le bon
  /// disparaît de l'historique et des chiffres (voir `SalesService.remove`).
  @Roles(RoleCode.ADMIN)
  @RequirePermissions(PERMISSIONS.SALE_CANCEL)
  @Delete(':id')
  @ApiOperation({
    summary: 'Supprime un bon (admin) : stock, argent et dette contre-passés',
  })
  @ApiConflictResponse({ type: ErrorResponseDto })
  remove(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<{ refunded: number }> {
    return this.sales.remove(id, user, { userId: user.id, ipAddress: ip });
  }

  // ── Retours client et avoirs (P1 bis n°21l) ────────────────────────────────

  /// Retour d'articles d'une vente : ADMIN (`sale.cancel`) — de l'argent sort
  /// ou une dette baisse. Idempotent (`clientMutationId`).
  // Vendeur compris, sur SES ventes (décision MEDMEDBEN du 2026-12-19).
  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Post(':id/returns')
  @ApiOperation({
    summary: 'Retour client (partiel) : stock, remboursement, avoir',
    description:
      'Espèces : sortie de la caisse ouverte (au plus ce que le client a payé) ; ' +
      'dette : le reste dû baisse. Vente facturée : facture d’avoir AV numérotée.',
  })
  @ApiCreatedResponse({ type: SaleReturnDto })
  createReturn(
    @Param('id', CanonicalUuidPipe) id: string,
    @Body() dto: CreateSaleReturnDto,
    @CurrentUser() user: AuthenticatedUser,
    @Ip() ip: string,
  ): Promise<SaleReturnDto> {
    return this.returns.create(id, dto, user, {
      userId: user.id,
      ipAddress: ip,
    });
  }

  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Get(':id/payments')
  @ApiOperation({ summary: 'Règlements d’un bon (le vendeur : ses ventes)' })
  @ApiOkResponse({ type: [SalePaymentDto] })
  listPayments(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<SalePaymentDto[]> {
    return this.sales.payments(id, user);
  }

  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Get(':id/returns')
  @ApiOperation({ summary: 'Retours d’une vente (le vendeur : ses ventes)' })
  @ApiOkResponse({ type: [SaleReturnDto] })
  listReturns(
    @Param('id', CanonicalUuidPipe) id: string,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<SaleReturnDto[]> {
    return this.returns.forSale(id, user);
  }

  @Roles(RoleCode.ADMIN, RoleCode.VENDEUR)
  @RequirePermissions(PERMISSIONS.SALE_CREATE)
  @Throttle({ default: { ttl: 60_000, limit: 30 } })
  @Get('returns/:returnId/pdf')
  @ApiOperation({
    summary: 'Facture d’avoir (vente facturée) ou bon de retour',
  })
  @ApiProduces('application/pdf')
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  async returnDocument(
    @Param('returnId', CanonicalUuidPipe) returnId: string,
    @CurrentUser() user: AuthenticatedUser,
  ): Promise<StreamableFile> {
    const { filename, pdf } = await this.returns.renderDocument(returnId, user);
    return new StreamableFile(pdf, {
      type: 'application/pdf',
      disposition: `inline; filename="${filename}"`,
    });
  }
}
