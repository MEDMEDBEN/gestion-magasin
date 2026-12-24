import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/providers.dart';

/// État d'une fiche sur le site.
enum SiteStatus {
  draft('BROUILLON', 'Brouillon'),
  published('PUBLIE', 'Publié'),
  hidden('MASQUE', 'Masqué');

  const SiteStatus(this.code, this.label);
  final String code;
  final String label;

  static SiteStatus of(String code) =>
      values.firstWhere((s) => s.code == code, orElse: () => draft);
}

/// Badges proposés (miroir du serveur).
const siteBadges = {
  'NOUVEAU': 'Nouveau',
  'BEST_SELLER': 'Best-seller',
  'PROMO': 'Promo',
};

class SiteSpec {
  const SiteSpec(this.label, this.value);
  final String label;
  final String value;

  Map<String, Object?> toJson() => {'label': label, 'value': value};
}

class SiteVariant {
  const SiteVariant({
    required this.name,
    required this.colorHex,
    this.productId,
    this.imageId,
  });

  final String name;
  final String colorHex;
  final String? productId;
  final String? imageId;

  Map<String, Object?> toJson() => {
    'name': name,
    'colorHex': colorHex,
    'productId': productId,
    'imageId': imageId,
  };
}

/// Promo du site (miroir de `saleOf` côté serveur), centimes entiers.
({int price, int percent})? siteSale(
  int? price, {
  int? promoPercent,
  int? promoFixedPrice,
  DateTime? startsAt,
  DateTime? endsAt,
  DateTime? now,
}) {
  if (price == null || price <= 0) return null;
  final at = now ?? DateTime.now();
  if (startsAt != null && startsAt.isAfter(at)) return null;
  if (endsAt != null && endsAt.isBefore(at)) return null;
  if (promoFixedPrice != null &&
      promoFixedPrice < price &&
      promoFixedPrice * 10 >= price) {
    final pct = ((price - promoFixedPrice) * 100 / price).round();
    return (price: promoFixedPrice, percent: pct < 1 ? 1 : pct);
  }
  if (promoPercent != null && promoPercent >= 1 && promoPercent <= 90) {
    return (
      price: ((price * (100 - promoPercent)) / 100).round(),
      percent: promoPercent,
    );
  }
  return null;
}

/// Une fiche du site, vue du logiciel. Prix en CENTIMES.
class SitePublication {
  const SitePublication({
    required this.id,
    required this.slug,
    required this.title,
    required this.status,
    required this.productId,
    required this.productName,
    required this.productSku,
    required this.productActive,
    required this.updatedAt,
    this.tagline,
    this.description,
    this.category,
    this.promoPercent,
    this.promoFixedPrice,
    this.promoStartsAt,
    this.promoEndsAt,
    this.badges = const [],
    this.specs = const [],
    this.dimensions,
    this.relatedIds = const [],
    this.seoTitle,
    this.seoDescription,
    this.position = 0,
    this.priceHt,
    this.sitePrice,
    this.imageIds = const [],
    this.variants = const [],
  });

  final String id;
  final String slug;
  final String title;
  final SiteStatus status;
  final String? tagline;
  final String? description;
  final String? category;
  final int? promoPercent;

  /// Promo en NOUVEAU PRIX (centimes), prioritaire sur le % (2026-12-26).
  final int? promoFixedPrice;
  final DateTime? promoStartsAt;
  final DateTime? promoEndsAt;
  final List<String> badges;
  final List<SiteSpec> specs;
  final String? dimensions;
  final List<String> relatedIds;
  final String? seoTitle;
  final String? seoDescription;
  final int position;
  final String productId;
  final String productName;
  final String productSku;
  final bool productActive;

  /// Tarif par défaut du logiciel (centimes).
  final int? priceHt;

  /// Prix propre au site (centimes) ; `null` = le tarif (2026-12-24).
  final int? sitePrice;

  /// Prix affiché sur le site.
  int? get price => sitePrice ?? priceHt;

  /// Photos, dans l'ordre (la première est la principale).
  final List<String> imageIds;
  final List<SiteVariant> variants;
  final DateTime updatedAt;

  /// Promo de la fiche maintenant (même règle que le serveur, `saleOf`) :
  /// nouveau prix fixe s'il est sous le prix, sinon le pourcentage.
  ({int price, int percent})? get sale => siteSale(
    price,
    promoPercent: promoPercent,
    promoFixedPrice: promoFixedPrice,
    startsAt: promoStartsAt,
    endsAt: promoEndsAt,
  );

  /// % de la promo active (badge).
  int? get activePromo => sale?.percent;

  /// Prix promo, centimes entiers.
  int? get promoPrice => sale?.price;

  factory SitePublication.fromJson(Map<String, dynamic> j) {
    final product = j['product'] as Map<String, dynamic>;
    DateTime? date(Object? v) => v == null ? null : DateTime.parse('$v');
    return SitePublication(
      id: j['id'] as String,
      slug: j['slug'] as String,
      title: j['title'] as String,
      status: SiteStatus.of(j['status'] as String),
      tagline: j['tagline'] as String?,
      description: j['description'] as String?,
      category: j['category'] as String?,
      promoPercent: j['promoPercent'] as int?,
      promoFixedPrice: j['promoFixedPrice'] as int?,
      promoStartsAt: date(j['promoStartsAt']),
      promoEndsAt: date(j['promoEndsAt']),
      badges: [for (final b in j['badges'] as List? ?? const []) '$b'],
      specs: [
        for (final s in j['specs'] as List? ?? const [])
          SiteSpec('${(s as Map)['label']}', '${s['value']}'),
      ],
      dimensions: j['dimensions'] as String?,
      relatedIds: [for (final r in j['relatedIds'] as List? ?? const []) '$r'],
      seoTitle: j['seoTitle'] as String?,
      seoDescription: j['seoDescription'] as String?,
      position: j['position'] as int? ?? 0,
      productId: product['id'] as String,
      productName: product['name'] as String,
      productSku: product['sku'] as String,
      productActive: product['isActive'] as bool? ?? true,
      priceHt: product['priceHt'] as int?,
      sitePrice: j['sitePrice'] as int?,
      imageIds: [
        for (final i in j['images'] as List? ?? const [])
          (i as Map)['id'] as String,
      ],
      variants: [
        for (final v in j['variants'] as List? ?? const [])
          SiteVariant(
            name: (v as Map)['name'] as String,
            colorHex: v['colorHex'] as String,
            productId: v['productId'] as String?,
            imageId: v['imageId'] as String?,
          ),
      ],
      updatedAt: DateTime.parse(j['updatedAt'] as String),
    );
  }
}

/// Accès réseau de la Boutique en ligne. Le serveur contrôle les droits
/// (`site.publish`) et tout ce qui est publié.
class SiteApi {
  SiteApi(this._dio);

  final Dio _dio;

  Future<List<SitePublication>> list() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/site/publications');
    return [
      for (final row in res.data!)
        SitePublication.fromJson(row as Map<String, dynamic>),
    ];
  });

  Future<SitePublication> create(Map<String, Object?> fields) =>
      _send('POST', '/site/publications', fields);

  Future<SitePublication> update(String id, Map<String, Object?> fields) =>
      _send('PATCH', '/site/publications/$id', fields);

  Future<void> remove(String id) =>
      guardApi(() => _dio.delete<void>('/site/publications/$id'));

  /// JPEG, ou PNG s'il garde un fond transparent (le serveur lit le format).
  Future<SitePublication> addImage(String id, Uint8List photo) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/site/publications/$id/images',
          data: FormData.fromMap({
            'image': MultipartFile.fromBytes(photo, filename: 'photo'),
          }),
        );
        return SitePublication.fromJson(res.data!);
      });

  Future<SitePublication> removeImage(String id, String imageId) =>
      guardApi(() async {
        final res = await _dio.delete<Map<String, dynamic>>(
          '/site/publications/$id/images/$imageId',
        );
        return SitePublication.fromJson(res.data!);
      });

  Future<Uint8List> imageBytes(String imageId) => guardApi(() async {
    final res = await _dio.get<List<int>>(
      '/site/publications/images/$imageId',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(res.data!);
  });

  Future<SitePublication> _send(
    String method,
    String path,
    Map<String, Object?> body,
  ) => guardApi(() async {
    final res = await _dio.request<Map<String, dynamic>>(
      path,
      data: body,
      options: Options(method: method),
    );
    return SitePublication.fromJson(res.data!);
  });
}

final siteApiProvider = Provider<SiteApi>(
  (ref) => SiteApi(ref.watch(dioClientProvider).dio),
);

/// Toutes les fiches (lues en ligne).
final sitePublicationsProvider =
    FutureProvider.autoDispose<List<SitePublication>>((ref) {
      ref.watch(currentUserIdProvider);
      return ref.watch(siteApiProvider).list();
    });

/// Photo d'une fiche, gardée pour la session.
final siteImageProvider = FutureProvider.autoDispose.family<Uint8List, String>((
  ref,
  imageId,
) async {
  final bytes = await ref.watch(siteApiProvider).imageBytes(imageId);
  ref.keepAlive();
  return bytes;
});
