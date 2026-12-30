import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/file_export.dart';
import '../../../core/providers.dart';
import '../../payments/data/payment_models.dart';
import 'confrere.dart';
import 'sales_models.dart';

/// Accès réseau Caisse / Ventes / Clients. Aucune règle ici : le serveur fixe
/// les prix, contrôle le stock, la caisse et le plafond de crédit.
class SalesApi {
  SalesApi(this._dio);

  final Dio _dio;

  // ── Caisse ──────────────────────────────────────────────────────────────
  Future<CashSession?> currentCashSession() {
    return guardApi(() async {
      final response = await _dio.get<Object?>('/cash-sessions/current');
      final data = response.data;
      // Pas de caisse ouverte : corps vide.
      return data is Map<String, dynamic> && data.isNotEmpty
          ? CashSession.fromJson(data)
          : null;
    });
  }

  Future<CashSession> openCashSession(Map<String, dynamic> body) =>
      _post('/cash-sessions', body, CashSession.fromJson);

  Future<CashSession> closeCashSession(String id, Map<String, dynamic> body) =>
      _post('/cash-sessions/$id/close', body, CashSession.fromJson);

  /// Rapport Z d'une session, avec le détail des mouvements.
  Future<CashSession> cashReport(String id) => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/cash-sessions/$id/report',
    );
    return CashSession.fromJson(response.data!);
  });

  /// Entrée, sortie ou prélèvement d'espèces (caisse ouverte, en ligne).
  Future<CashSession> cashMovement(String id, Map<String, dynamic> body) =>
      _post('/cash-sessions/$id/movements', body, CashSession.fromJson);

  // ── Ventes ──────────────────────────────────────────────────────────────
  /// Corps d'une vente — le MÊME pour `POST /sales` et pour la file hors-ligne
  /// (payload `SALE`). Le client n'envoie JAMAIS de prix : produit + quantité ;
  /// `expectedTotalTtc` est le total encaissé, que le serveur recompare.
  static Map<String, dynamic> saleBody({
    required String clientMutationId,
    required String id,
    String? customerId,
    String? cashSessionId,
    required List<
      ({
        String productId,
        String quantity,
        int? unitPriceHt,
        bool priceEdited,
        int discountAmount,
      })
    >
    lines,
    required int paidAmount,
    required int expectedTotalTtc,
    String? dueDate,
    int discountAmount = 0,
    int? receivedAmount,
  }) => {
    'clientMutationId': clientMutationId,
    'id': id,
    'customerId': ?customerId,
    'cashSessionId': ?cashSessionId,
    'lines': [
      for (final line in lines)
        {
          'productId': line.productId,
          'quantity': line.quantity,
          'unitPriceHt': ?line.unitPriceHt,
          if (line.priceEdited) 'priceEdited': true,
          if (line.discountAmount > 0) 'discountAmount': line.discountAmount,
        },
    ],
    'paidAmount': paidAmount,
    // Espèces remises (ticket : montant reçu, monnaie rendue).
    if (receivedAmount != null && receivedAmount > paidAmount)
      'receivedAmount': receivedAmount,
    if (discountAmount > 0) 'discountAmount': discountAmount,
    'expectedTotalTtc': expectedTotalTtc,
    'dueDate': ?dueDate,
  };

  Future<Sale> createSale(Map<String, dynamic> body) =>
      _post('/sales', body, Sale.fromJson);

  /// Ventes, les plus récentes d'abord. Le serveur limite le vendeur aux
  /// siennes. `q` : numéro de ticket, de facture ou nom du client ; `from` et
  /// `to` : jours locaux (`AAAA-MM-JJ`), inclus.
  Future<SalePage> sales({
    int limit = 50,
    int page = 1,
    String? customerId,
    String? q,
    String? from,
    String? to,
  }) {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/sales',
        queryParameters: {
          'limit': limit,
          'page': page,
          'customerId': ?customerId,
          'q': ?q,
          'from': ?from,
          'to': ?to,
        },
      );
      return SalePage.fromJson(response.data!);
    });
  }

  /// Une vente, relue (reste dû à jour après un retour ou un règlement).
  Future<Sale> sale(String id) => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>('/sales/$id');
    return Sale.fromJson(response.data!);
  });

  /// Retours déjà enregistrés sur une vente.
  Future<List<SaleReturn>> saleReturns(String saleId) => guardApi(() async {
    final response = await _dio.get<List<dynamic>>('/sales/$saleId/returns');
    return [
      for (final row in response.data!)
        SaleReturn.fromJson(row as Map<String, dynamic>),
    ];
  });

  /// Retour client (ADMIN) : lignes, mode de remboursement, motif.
  Future<SaleReturn> createReturn(String saleId, Map<String, dynamic> body) =>
      _post('/sales/$saleId/returns', body, SaleReturn.fromJson);

  /// Retour LIBRE, sans bon (ADMIN) : produits, prix rendu, date d'achat.
  Future<SaleReturn> createFreeReturn(Map<String, dynamic> body) =>
      _post('/sales/returns', body, SaleReturn.fromJson);

  /// Échange (2026-12-30) : articles rendus + articles pris, une transaction.
  Future<ExchangeResult> createExchange(Map<String, dynamic> body) =>
      _post('/sales/exchanges', body, ExchangeResult.fromJson);

  /// Suppression d'un bon (ADMIN) : renvoie l'argent rendu, en centimes.
  Future<int> deleteSale(String saleId) => guardApi(() async {
    final response = await _dio.delete<Map<String, dynamic>>('/sales/$saleId');
    return response.data!['refunded'] as int;
  });

  /// Facture d'avoir (vente facturée) ou bon de retour.
  Future<Uint8List> returnDocument(String returnId) => guardApi(() async {
    final response = await _dio.get<List<int>>(
      '/sales/returns/$returnId/pdf',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  });

  /// Annulation d'une vente (ADMIN) : retours en stock, sortie de caisse.
  /// Modification d'un bon (3 jours après la vente) : l'état final voulu.
  Future<Sale> editSale(String saleId, Map<String, Object?> body) =>
      guardApi(() async {
        final response = await _dio.put<Map<String, dynamic>>(
          '/sales/$saleId',
          data: body,
        );
        return Sale.fromJson(response.data!);
      });

  /// Règlements faits sur un bon après la vente (historique du bon).
  Future<List<Map<String, dynamic>>> salePayments(String saleId) => guardApi(
    () async {
      final response = await _dio.get<List<dynamic>>('/sales/$saleId/payments');
      return [for (final p in response.data!) p as Map<String, dynamic>];
    },
  );

  Future<Sale> cancelSale(String saleId) =>
      _post('/sales/$saleId/cancel', null, Sale.fromJson);

  /// Corrige l'argent versé à la vente (ADMIN, 2026-12-19) : 0 = rien versé.
  Future<Sale> correctPaid(String saleId, int paidAmount) => guardApi(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/sales/$saleId/paid',
      data: {'paidAmount': paidAmount},
    );
    return Sale.fromJson(response.data!);
  });

  /// Annule un retour (ADMIN, 2026-12-19) : stock ressorti, argent remis.
  Future<SaleReturn> cancelReturn(String returnId) =>
      _post('/sales/returns/$returnId/cancel', null, SaleReturn.fromJson);

  Future<Sale> issueInvoice(String saleId) =>
      _post('/sales/$saleId/invoice', null, Sale.fromJson);

  /// PDF généré serveur : facture A4 si facturée, sinon ticket 80 mm.
  Future<Uint8List> saleDocument(String saleId) {
    return guardApi(() async {
      final response = await _dio.get<List<int>>(
        '/sales/$saleId/pdf',
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data!);
    });
  }

  // ── Clients ─────────────────────────────────────────────────────────────
  Future<CustomerPage> customers({String? query, int limit = 50}) {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/customers',
        queryParameters: {'limit': limit, 'q': ?query},
      );
      return CustomerPage.fromJson(response.data!);
    });
  }

  /// Fiche client complète : création (`id` nul) ou modification. Tarif et
  /// plafond ne sont envoyés que par qui a `price.manage` (le serveur refuse
  /// sinon).
  Future<Customer> saveCustomer(String? id, Map<String, Object?> fields) {
    return guardApi(() async {
      final response = id == null
          ? await _dio.post<Map<String, dynamic>>('/customers', data: fields)
          : await _dio.patch<Map<String, dynamic>>(
              '/customers/$id',
              data: fields,
            );
      return Customer.fromJson(response.data!);
    });
  }

  /// Corps : le MÊME en ligne et dans la file (`CUSTOMER_PAYMENT`).
  Future<void> payCustomer(Map<String, dynamic> body) {
    return guardApi(() async {
      await _dio.post<Object?>('/payments/customer', data: body);
    });
  }

  // ── Caisses (ADMIN) ─────────────────────────────────────────────────────
  Future<CashSessionPage> cashSessions({int limit = 100}) {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/cash-sessions',
        queryParameters: {'limit': limit},
      );
      return CashSessionPage.fromJson(response.data!);
    });
  }

  // ── Historique et contre-passation des règlements ──────────────────────
  Future<PaymentHistoryPage> customerPayments(String customerId) {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/customers/$customerId/payments',
        queryParameters: {'limit': 200},
      );
      return PaymentHistoryPage.fromJson(response.data!);
    });
  }

  Future<void> reverseCustomerPayment(
    String paymentId, {
    required String clientMutationId,
    required String reason,
  }) {
    return guardApi(() async {
      await _dio.post<Object?>(
        '/payments/customer/$paymentId/reverse',
        data: {'clientMutationId': clientMutationId, 'reason': reason},
      );
    });
  }

  // ── Confrères (admin + vendeur, en ligne) ───────────────────────────────
  Future<List<Confrere>> confreres() => guardApi(() async {
    final response = await _dio.get<List<dynamic>>('/confreres');
    return [
      for (final row in response.data!)
        Confrere.fromJson(row as Map<String, dynamic>),
    ];
  });

  Future<Confrere> createConfrere(Map<String, Object?> body) =>
      _post('/confreres', body, Confrere.fromJson);

  /// Achat (`receive`) ou échange (`receive` + `give`) : rend le n° du bon,
  /// celui de la vente éventuelle et les nouveaux soldes.
  Future<Map<String, dynamic>> confrereDeal(
    String id,
    Map<String, Object?> body,
  ) => _post('/confreres/$id/deals', body, (json) => json);

  /// Fournisseurs proposés comme acheteurs (nom et téléphone seulement).
  Future<List<({String id, String name, String? phone})>> saleSuppliers() =>
      guardApi(() async {
        final response = await _dio.get<List<dynamic>>('/confreres/suppliers');
        return [
          for (final row in response.data!.cast<Map<String, dynamic>>())
            (
              id: row['id'] as String,
              name: row['name'] as String,
              phone: row['phone'] as String?,
            ),
        ];
      });

  /// Fiche client liée à un fournisseur (créée à la première vente).
  Future<String> customerForSupplier(String supplierId) => _post(
    '/confreres/suppliers/$supplierId/customer',
    null,
    (json) => json['customerId'] as String,
  );

  Future<Customer> customer(String id) => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>('/customers/$id');
    return Customer.fromJson(response.data!);
  });

  Future<T> _post<T>(
    String path,
    Map<String, Object?>? data,
    T Function(Map<String, dynamic>) decode,
  ) {
    return guardApi(() async {
      final response = await _dio.post<Map<String, dynamic>>(path, data: data);
      return decode(response.data!);
    });
  }

  /// Ventes des 90 derniers jours — le serveur n'en rend au vendeur que les
  /// siennes, comme la liste. Au-delà, le plafond de 10 000 serait atteint
  /// par un magasin actif.
  Future<ExportedFile> exportSales(ExportFormat format) {
    final window = recentWindow(90);
    return fetchExport(
      _dio,
      '/sales/export',
      format,
      query: {'from': window.from, 'to': window.to},
    );
  }

  /// Relevé de compte d'un client (P1 bis n°21n, ADMIN).
  Future<ExportedFile> customerStatement(String id, ExportFormat format) =>
      fetchExport(_dio, '/customers/$id/statement', format);

  /// Clients, ou seulement ceux qui ont une dette (`debtOnly`).
  Future<ExportedFile> exportCustomers(
    ExportFormat format, {
    bool debtOnly = false,
  }) => fetchExport(
    _dio,
    '/customers/export',
    format,
    query: {if (debtOnly) 'debtOnly': true},
  );
}

final salesApiProvider = Provider<SalesApi>(
  (ref) => SalesApi(ref.watch(dioClientProvider).dio),
);
