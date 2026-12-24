import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/providers.dart';

/// États d'une commande du site, dans l'ordre du traitement.
enum OrderStatus {
  nouvelle('NOUVELLE', 'À appeler'),
  injoignable('INJOIGNABLE', 'Injoignable'),
  confirmee('CONFIRMEE', 'Confirmée'),
  preparee('PREPAREE', 'Préparée'),
  expediee('EXPEDIEE', 'Expédiée'),
  livree('LIVREE', 'Livrée'),
  annulee('ANNULEE', 'Annulée');

  const OrderStatus(this.code, this.label);
  final String code;
  final String label;

  static OrderStatus of(String code) =>
      values.firstWhere((s) => s.code == code, orElse: () => nouvelle);

  /// L'étape suivante proposée en un geste.
  OrderStatus? get next => switch (this) {
    nouvelle || injoignable => confirmee,
    confirmee => preparee,
    preparee => expediee,
    expediee => livree,
    _ => null,
  };
}

class OrderLine {
  const OrderLine({
    required this.title,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.variantName,
    this.productId,
  });
  final String title;
  final String? variantName;
  final String? productId;
  final int quantity;
  final int unitPrice;
  final int lineTotal;
}

class OrderEvent {
  const OrderEvent(this.status, this.at, this.note);
  final OrderStatus status;
  final DateTime at;
  final String? note;
}

/// Une commande du site. Montants en CENTIMES.
class SiteOrder {
  const SiteOrder({
    required this.id,
    required this.number,
    required this.customerName,
    required this.phone,
    required this.wilaya,
    required this.status,
    required this.total,
    required this.createdAt,
    required this.lines,
    required this.events,
    this.commune,
    this.address,
    this.note,
    this.internalNote,
    this.cancelReason,
    this.callAttempts = 0,
  });

  final String id;
  final String number;
  final String customerName;
  final String phone;
  final String wilaya;
  final String? commune;
  final String? address;
  final String? note;
  final OrderStatus status;
  final int total;
  final int callAttempts;
  final String? internalNote;
  final String? cancelReason;
  final DateTime createdAt;
  final List<OrderLine> lines;
  final List<OrderEvent> events;

  factory SiteOrder.fromJson(Map<String, dynamic> j) => SiteOrder(
    id: j['id'] as String,
    number: j['number'] as String,
    customerName: j['customerName'] as String,
    phone: j['phone'] as String,
    wilaya: j['wilaya'] as String,
    commune: j['commune'] as String?,
    address: j['address'] as String?,
    note: j['note'] as String?,
    status: OrderStatus.of(j['status'] as String),
    total: j['total'] as int,
    callAttempts: j['callAttempts'] as int? ?? 0,
    internalNote: j['internalNote'] as String?,
    cancelReason: j['cancelReason'] as String?,
    createdAt: DateTime.parse(j['createdAt'] as String),
    lines: [
      for (final l in j['lines'] as List? ?? const [])
        OrderLine(
          title: (l as Map)['title'] as String,
          variantName: l['variantName'] as String?,
          productId: l['productId'] as String?,
          quantity: l['quantity'] as int,
          unitPrice: l['unitPrice'] as int,
          lineTotal: l['lineTotal'] as int,
        ),
    ],
    events: [
      for (final e in j['events'] as List? ?? const [])
        OrderEvent(
          OrderStatus.of((e as Map)['status'] as String),
          DateTime.parse(e['createdAt'] as String),
          e['note'] as String?,
        ),
    ],
  );
}

/// Commandes (vendeur, admin) ; réglages, vitrine, liste noire, indicateurs
/// (admin). Le serveur contrôle les droits.
class SiteShopApi {
  SiteShopApi(this._dio);
  final Dio _dio;

  Future<List<SiteOrder>> orders() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/site/orders');
    return [
      for (final o in res.data!) SiteOrder.fromJson(o as Map<String, dynamic>),
    ];
  });

  Future<SiteOrder> updateOrder(String id, Map<String, Object?> body) =>
      guardApi(() async {
        final res = await _dio.patch<Map<String, dynamic>>(
          '/site/orders/$id',
          data: body,
        );
        return SiteOrder.fromJson(res.data!);
      });

  Future<Map<String, dynamic>> settings() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/site/admin/settings');
    return res.data!;
  });

  Future<Map<String, dynamic>> saveSettings(Map<String, Object?> body) =>
      guardApi(() async {
        final res = await _dio.put<Map<String, dynamic>>(
          '/site/admin/settings',
          data: body,
        );
        return res.data!;
      });

  Future<void> reorder(List<String> ids) =>
      guardApi(() => _dio.put<void>('/site/admin/order', data: {'ids': ids}));

  Future<List<Map<String, dynamic>>> blockedPhones() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/site/admin/blocked-phones');
    return [for (final r in res.data!) r as Map<String, dynamic>];
  });

  Future<void> blockPhone(String phone, String? reason) => guardApi(
    () => _dio.post<void>(
      '/site/admin/blocked-phones',
      data: {'phone': phone, 'reason': ?reason},
    ),
  );

  Future<void> unblockPhone(String id) =>
      guardApi(() => _dio.delete<void>('/site/admin/blocked-phones/$id'));

  // ─── Médiathèque (images des zones de l'accueil) ───

  Future<List<String>> media() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/site/admin/media');
    return [for (final m in res.data!) (m as Map)['id'] as String];
  });

  Future<String> addMedia(Uint8List photo) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/site/admin/media',
      data: FormData.fromMap({
        'image': MultipartFile.fromBytes(photo, filename: 'image'),
      }),
    );
    return res.data!['id'] as String;
  });

  Future<void> removeMedia(String id) =>
      guardApi(() => _dio.delete<void>('/site/admin/media/$id'));

  Future<Uint8List> mediaBytes(String id) => guardApi(() async {
    final res = await _dio.get<List<int>>(
      '/site/admin/media/$id',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(res.data!);
  });

  Future<Map<String, dynamic>> stats(int days) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/site/admin/stats',
      queryParameters: {'days': days},
    );
    return res.data!;
  });
}

final siteShopApiProvider = Provider<SiteShopApi>(
  (ref) => SiteShopApi(ref.watch(dioClientProvider).dio),
);

final siteOrdersProvider = FutureProvider.autoDispose<List<SiteOrder>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(siteShopApiProvider).orders();
});

final siteSettingsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(siteShopApiProvider).settings(),
);

final siteBlockedProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>(
      (ref) => ref.watch(siteShopApiProvider).blockedPhones(),
    );

/// Période des indicateurs, en jours.
class StatsDays extends Notifier<int> {
  @override
  int build() => 30;
  void set(int days) => state = days;
}

final siteStatsDaysProvider = NotifierProvider<StatsDays, int>(StatsDays.new);

final siteStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) {
  final days = ref.watch(siteStatsDaysProvider);
  return ref.watch(siteShopApiProvider).stats(days);
});

final siteMediaProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(siteShopApiProvider).media(),
);

/// Image de la médiathèque, gardée pour la session.
final siteMediaImageProvider = FutureProvider.autoDispose
    .family<Uint8List, String>((ref, id) async {
      final bytes = await ref.watch(siteShopApiProvider).mediaBytes(id);
      ref.keepAlive();
      return bytes;
    });
