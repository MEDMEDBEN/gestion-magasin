import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/quantity.dart';
import '../../../data/models/page_meta.dart';

part 'sales_models.freezed.dart';
part 'sales_models.g.dart';

/// Montants : centimes `int` partout (règle 4). Quantités : `Decimal` (règle 10).

@freezed
abstract class CashSession with _$CashSession {
  const factory CashSession({
    /// Caissier (liste admin des caisses).
    String? userFullName,
    required String id,
    required String status,
    required int openingFloat,
    required int cashSalesAmount,
    required int cashSalesCount,
    required int currentAmount,
    @Default(0) int cashInAmount,
    @Default(0) int cashOutAmount,

    /// Dont l'argent rendu aux clients (retours, annulations).
    @Default(0) int refundsAmount,
    @Default(0) int refundsCount,
    int? expectedAmount,
    int? countedAmount,
    int? difference,
    required DateTime openedAt,
    DateTime? closedAt,

    /// Rapport Z : entrées, sorties, prélèvements (qui, combien, pourquoi).
    @Default(<CashMovementLine>[]) List<CashMovementLine> movements,
  }) = _CashSession;

  factory CashSession.fromJson(Map<String, dynamic> json) =>
      _$CashSessionFromJson(json);
}

@freezed
abstract class CashMovementLine with _$CashMovementLine {
  const factory CashMovementLine({
    required String type,
    required int amount,
    String? note,
    required String userFullName,
    required DateTime createdAt,
  }) = _CashMovementLine;

  factory CashMovementLine.fromJson(Map<String, dynamic> json) =>
      _$CashMovementLineFromJson(json);
}

@freezed
abstract class SaleLine with _$SaleLine {
  const factory SaleLine({
    required String id,
    required String productId,
    @JsonKey(fromJson: quantityFromJson, toJson: quantityToJson)
    required Quantity quantity,
    required int unitPriceHt,

    /// Prix du tarif au moment de la vente ; différent = prix modifié.
    int? tariffPriceHt,
    required String taxRate,
    required int discountAmount,
    required int lineTotalHt,
    required int lineTaxAmount,
    required int lineTotalTtc,

    /// Coût unitaire HT figé à la vente (`null` : inconnu).
    int? costHt,
  }) = _SaleLine;

  factory SaleLine.fromJson(Map<String, dynamic> json) =>
      _$SaleLineFromJson(json);
}

@freezed
abstract class Sale with _$Sale {
  const factory Sale({
    required String id,
    required String number,
    String? invoiceNumber,
    DateTime? invoicedAt,
    required String type,
    required String status,
    String? customerId,

    /// Noms du client et du vendeur, pour l'historique (lecture seule).
    String? customerName,
    @Default('') String sellerName,
    required int totalHt,
    required int totalTax,
    required int totalTtc,
    required int paidAmount,

    /// Remise sur toute la facture (2026-10-12).
    @Default(0) int discountAmount,

    /// Profit HT (net − coût figé) ; `null` : aucun coût connu.
    int? profitHt,
    required int remainingAmount,
    required List<SaleLine> lines,
    required DateTime soldAt,
    DateTime? cancelledAt,

    /// Échéance d'une vente à crédit.
    DateTime? dueDate,

    /// Dernière modification du bon, et fin du délai pour le modifier (vente
    /// + 3 jours, décision du 2026-12-07) — après, le bon est définitif.
    DateTime? editedAt,
    DateTime? editableUntil,

    /// Montant déjà retourné sur ce bon (avoirs).
    @Default(0) int returnedTtc,

    /// Montant du bon LE JOUR DE LA VENTE, sans les modifications faites
    /// ensuite, qui comptent à leur propre jour (2026-12-30). `null` : serveur
    /// d'avant, prendre `totalTtc`.
    int? originalTotalTtc,

    /// Nombre de modifications du bon (chacune est une ligne à part).
    @Default(0) int editCount,

    /// Vente des articles pris dans un ÉCHANGE (2026-12-30) : montrée avec
    /// son retour, pas comme une vente à part.
    String? exchangeReturnId,
  }) = _Sale;

  factory Sale.fromJson(Map<String, dynamic> json) => _$SaleFromJson(json);
}

extension SaleEditing on Sale {
  /// Encore modifiable : validé, dans les 3 jours, sans retour (le serveur
  /// revérifie et fait foi).
  bool get canEdit =>
      status == 'VALIDEE' &&
      editableUntil != null &&
      DateTime.now().isBefore(editableUntil!);

  /// Payé au total : à la vente + règlements faits ensuite.
  int get paidTotal => totalTtc - remainingAmount;

  /// Remise totale du bon (lignes, remise sur facture comprise).
  int get discountTotal => lines.fold(0, (s, l) => s + l.discountAmount);
}

@freezed
abstract class CashSessionPage with _$CashSessionPage {
  const factory CashSessionPage({
    required List<CashSession> data,
    required PageMeta meta,
  }) = _CashSessionPage;

  factory CashSessionPage.fromJson(Map<String, dynamic> json) =>
      _$CashSessionPageFromJson(json);
}

/// Chiffres de l'historique = ceux du rapport (même calcul serveur) : CA net
/// des retours, bons modifiés à leur montant actuel, annulés exclus.
@freezed
abstract class SaleListSummary with _$SaleListSummary {
  const factory SaleListSummary({
    required int count,
    @Default(0) int cancelledCount,
    required int revenueTtc,
    @Default(0) int returnsTtc,
    @Default(0) int remainingAmount,
    int? marginHt,
  }) = _SaleListSummary;

  factory SaleListSummary.fromJson(Map<String, dynamic> json) =>
      _$SaleListSummaryFromJson(json);
}

@freezed
abstract class SalePage with _$SalePage {
  const factory SalePage({
    required List<Sale> data,
    required PageMeta meta,

    /// Chiffres sur TOUT le filtre, calculés comme le rapport des ventes.
    SaleListSummary? summary,
  }) = _SalePage;

  factory SalePage.fromJson(Map<String, dynamic> json) =>
      _$SalePageFromJson(json);
}

@freezed
abstract class Customer with _$Customer {
  const factory Customer({
    required String id,
    required String name,
    String? phone,
    String? email,
    String? address,
    String? priceTierId,
    String? notes,
    required int creditLimit,
    required int balanceDue,

    /// Total acheté (ventes validées, TTC) et total payé (fiche client, §10) :
    /// un chiffre d'affaires, rendu à l'ADMIN seul (`null` sinon).
    int? totalPurchased,
    int? totalPaid,

    /// Part de la dette dont l'échéance est dépassée.
    @Default(0) int overdueAmount,
    required bool isActive,

    /// Confrère : dette sans plafond, échéance facultative (2026-10-08).
    @Default(false) bool isConfrere,
  }) = _Customer;

  factory Customer.fromJson(Map<String, dynamic> json) =>
      _$CustomerFromJson(json);
}

@freezed
abstract class CustomerPage with _$CustomerPage {
  const factory CustomerPage({
    required List<Customer> data,
    required PageMeta meta,
  }) = _CustomerPage;

  factory CustomerPage.fromJson(Map<String, dynamic> json) =>
      _$CustomerPageFromJson(json);
}

/// Retour client (P1 bis n°21l) : un bon RC, et une facture d'avoir AV si la
/// vente était facturée.
@freezed
abstract class SaleReturn with _$SaleReturn {
  const factory SaleReturn({
    required String id,
    required String number,
    String? creditNoteNumber,
    // Null : retour libre, sans bon (2026-12-08).
    String? saleId,
    required String refundMethod,
    required int totalHt,
    required int totalTtc,
    required String reason,
    required DateTime createdAt,
    // Retour annulé par l'admin (2026-12-19) : il ne compte plus.
    DateTime? cancelledAt,
    required List<SaleReturnLine> lines,

    /// Échange (2026-12-30) : la vente des articles pris.
    String? exchangeSaleId,
  }) = _SaleReturn;

  factory SaleReturn.fromJson(Map<String, dynamic> json) =>
      _$SaleReturnFromJson(json);
}

@freezed
abstract class SaleReturnLine with _$SaleReturnLine {
  const factory SaleReturnLine({
    String? saleLineId,
    required String productId,
    @JsonKey(fromJson: quantityFromJson, toJson: quantityToJson)
    required Quantity quantity,
    required int lineTotalTtc,
  }) = _SaleReturnLine;

  factory SaleReturnLine.fromJson(Map<String, dynamic> json) =>
      _$SaleReturnLineFromJson(json);
}

/// Résultat d'un ÉCHANGE (`POST /sales/exchanges`, 2026-12-30) : le retour, la
/// vente des articles pris et la différence (positive : le client paie).
class ExchangeResult {
  ExchangeResult.fromJson(Map<String, dynamic> j)
    : saleReturn = SaleReturn.fromJson(j['return'] as Map<String, dynamic>),
      sale = Sale.fromJson(j['sale'] as Map<String, dynamic>),
      differenceTtc = j['differenceTtc'] as int;

  final SaleReturn saleReturn;
  final Sale sale;
  final int differenceTtc;
}
