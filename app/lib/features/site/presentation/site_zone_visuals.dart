import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/money.dart';
import '../data/site_api.dart';
import 'site_theme.dart';
import 'site_widgets.dart';

/// VISUELS DE LA MISE EN PAGE (2026-12-24, « comme Shopify ») :
/// - [ZoneMockup] : le schéma d'un composant, dans la boîte à outils ;
/// - [ZonePreview] : l'aperçu RÉEL d'une zone, rempli avec son contenu, ses
///   images, ses couleurs et son cadre, au fil de la saisie.

const _paper = Color(0xFFF7F8F6);
const _page = Color(0xFFEAECE9);
const _ink = Color(0xFF1B231E);
const _inkSoft = Color(0x2E1B231E);
const _night = Color(0xFF212B25);
const _light = Color(0xFFF4F6F4);

/// Couleurs proposées pour le cadre et le panneau d'une zone.
const zoneSwatches = <String, String>{
  '#C29B52': 'Or',
  '#DFC07C': 'Or clair',
  '#4E6C58': 'Sauge',
  '#74967F': 'Sauge clair',
  '#1B231E': 'Noir',
  '#FFFFFF': 'Blanc',
  '#FBF7EE': 'Crème',
  '#F3E9D2': 'Sable',
  '#E7EFE9': 'Menthe',
  '#B4533A': 'Brique',
  '#2F4A6D': 'Bleu nuit',
  '#8C3B5A': 'Prune',
};

final _hex = RegExp(r'^#[0-9a-fA-F]{6}$');

/// « #RRGGBB » → couleur ; `null` si absent ou mal écrit.
Color? hexColor(Object? hex) => hex is String && _hex.hasMatch(hex)
    ? Color(0xFF000000 | int.parse(hex.substring(1), radix: 16))
    : null;

/// Même seuil que le site : texte clair sur un panneau foncé.
bool isDarkColor(Color c) =>
    0.299 * c.r * 255 + 0.587 * c.g * 255 + 0.114 * c.b * 255 < 140;

// ─── Schéma d'un composant ─────────────────────────────────────────────

Widget _line(double f, {double h = 5, Color c = _inkSoft}) =>
    FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: f,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(h),
        ),
      ),
    );

Widget _img({bool dark = false, double r = 5}) => Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(r),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? const [Color(0xFF3A4A3F), Color(0xFF6B5A33)]
          : const [Color(0xFFB8CBBE), Color(0xFFE4D3A8)],
    ),
  ),
  alignment: Alignment.center,
  child: Icon(
    LucideIcons.image,
    size: 12,
    color: Colors.white.withValues(alpha: 0.7),
  ),
);

const _g3 = SizedBox(height: 3, width: 3);
const _g5 = SizedBox(height: 5, width: 5);

Widget _cards(int n, {bool price = true}) => Row(
  children: [
    for (var i = 0; i < n; i++)
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _img()),
              _g3,
              _line(.85, h: 4),
              if (price) ...[_g3, _line(.45, h: 4, c: SiteColors.gold)],
            ],
          ),
        ),
      ),
  ],
);

Widget _heading({bool center = false}) => Column(
  crossAxisAlignment: center
      ? CrossAxisAlignment.center
      : CrossAxisAlignment.start,
  children: [
    _line(.18, h: 3, c: SiteColors.gold),
    _g3,
    _line(.42, h: 7, c: const Color(0x591B231E)),
    _g5,
  ],
);

/// Le dessin schématique d'un type de zone (boîte à outils, survol).
class ZoneMockup extends StatelessWidget {
  const ZoneMockup({super.key, required this.type});
  final String type;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 10,
    child: Container(
      color: type == 'marquee' ? _page : _paper,
      padding: const EdgeInsets.all(8),
      child: _body(),
    ),
  );

  Widget _body() => switch (type) {
    'hero' => Stack(
      fit: StackFit.expand,
      children: [
        _img(dark: true),
        Align(
          alignment: Alignment.bottomLeft,
          child: FractionallySizedBox(
            widthFactor: .55,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _line(.9, h: 7, c: Colors.white),
                  _g3,
                  _line(.6, c: Colors.white70),
                  _g5,
                  _line(.4, h: 8, c: SiteColors.gold),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
    'trending' => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(LucideIcons.star, size: 10, color: SiteColors.gold),
            _g3,
            Expanded(child: _line(.4, h: 6)),
          ],
        ),
        _g5,
        Expanded(child: _cards(3)),
      ],
    ),
    'shop' => Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                height: 9,
                decoration: BoxDecoration(
                  border: Border.all(color: _inkSoft),
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
            _g3,
            for (var i = 0; i < 2; i++) ...[
              Container(
                width: 16,
                height: 9,
                decoration: BoxDecoration(
                  color: SiteColors.sageSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              _g3,
            ],
          ],
        ),
        _g5,
        Expanded(child: _cards(4)),
        _g5,
        Expanded(child: _cards(4)),
      ],
    ),
    'concept' || 'slideshow' => Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _img(),
              for (final a in [Alignment.centerLeft, Alignment.centerRight])
                Align(
                  alignment: a,
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              if (type == 'slideshow')
                Align(
                  alignment: Alignment.bottomLeft,
                  child: FractionallySizedBox(
                    widthFactor: .5,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _line(.9, h: 6, c: Colors.white),
                          _g3,
                          _line(.6, c: Colors.white70),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        _g5,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 4; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: i == 0 ? 12 : 5,
                height: 5,
                decoration: BoxDecoration(
                  color: i == 0 ? SiteColors.gold : _inkSoft,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
          ],
        ),
      ],
    ),
    'banner' => Stack(
      fit: StackFit.expand,
      children: [
        _img(dark: true),
        Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: .55,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _line(.3, h: 3, c: SiteColors.goldHi),
                  _g3,
                  _line(.95, h: 8, c: Colors.white),
                  _g3,
                  _line(.7, c: Colors.white60),
                  _g5,
                  _line(.38, h: 9, c: SiteColors.gold),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
    'imageText' => Row(
      children: [
        Expanded(child: _img()),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heading(),
              _line(.95, h: 4),
              _g3,
              _line(.85, h: 4),
              _g3,
              _line(.6, h: 4),
              _g5,
              _line(.4, h: 8, c: SiteColors.sageDeep),
            ],
          ),
        ),
      ],
    ),
    'products' => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(),
        Expanded(child: _cards(4)),
      ],
    ),
    'gallery' => Row(
      children: [
        for (final flex in const [
          [3, 2],
          [2, 3],
          [4, 1],
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                children: [
                  Expanded(flex: flex[0], child: _img()),
                  _g3,
                  Expanded(flex: flex[1], child: _img()),
                ],
              ),
            ),
          ),
      ],
    ),
    'text' => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _heading(center: true),
        for (final f in const [.9, .85, .7]) ...[_line(f, h: 4), _g3],
      ],
    ),
    'features' || 'testimonials' => Column(
      children: [
        _heading(center: true),
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (type == 'features')
                          Container(
                            width: 11,
                            height: 11,
                            decoration: const BoxDecoration(
                              color: SiteColors.gold,
                              shape: BoxShape.circle,
                            ),
                          )
                        else
                          const Icon(
                            LucideIcons.quote,
                            size: 11,
                            color: SiteColors.gold,
                          ),
                        _g5,
                        _line(.8, h: 4),
                        _g3,
                        _line(.95, h: 3),
                        _g3,
                        _line(.6, h: 3),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
    'contact' => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _heading(center: true),
        for (final icon in const [
          LucideIcons.phone,
          LucideIcons.messageCircle,
          LucideIcons.mapPin,
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 10, color: SiteColors.sageDeep),
                _g5,
                SizedBox(width: 60, child: _line(1, h: 4)),
              ],
            ),
          ),
      ],
    ),
    'marquee' => Center(
      child: Container(
        height: 22,
        color: _night,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              Expanded(child: _line(1, h: 4, c: Colors.white70)),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 5),
                child: CircleAvatar(
                  radius: 2,
                  backgroundColor: SiteColors.gold,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    'logos' => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _heading(center: true),
        Row(
          children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 18,
                  decoration: BoxDecoration(
                    color: _inkSoft,
                    borderRadius: BorderRadius.circular(i.isEven ? 18 : 4),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
    'categories' || 'categoryCards' => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(),
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: type == 'categories'
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _img()),
                              _g3,
                              _line(.7, h: 4),
                            ],
                          )
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              _img(dark: i.isOdd),
                              Align(
                                alignment: Alignment.bottomLeft,
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _line(.8, h: 4, c: Colors.white),
                                      _g3,
                                      _line(.3, h: 2, c: SiteColors.gold),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
    'countdown' => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _heading(center: true),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final n in const ['06', '23', '59', '41'])
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  n,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
    _ => _img(),
  };
}

// ─── Aperçu réel d'une zone ────────────────────────────────────────────

const _toneBg = {
  'light': _page,
  'white': _paper,
  'sage': SiteColors.sageDeep,
  'dark': _night,
  'gold': SiteColors.gold,
};
const _spacing = {'compact': 28.0, 'normal': 56.0, 'large': 88.0};
const _corners = {'square': 0.0, 'soft': 16.0, 'round': 32.0};
const _frameWidth = {'thin': 1.0, 'thick': 3.0, 'double': 5.0, 'dashed': 2.0};

/// La zone telle que le site l'affichera (ordinateur, réduite à la largeur
/// du panneau). Se remplit au fil de la saisie.
class ZonePreview extends StatelessWidget {
  const ZonePreview({
    super.key,
    required this.zone,
    required this.publications,
    required this.media,
  });

  final Map<String, dynamic> zone;
  final List<SitePublication> publications;

  /// Image de la médiathèque (id) au cadrage voulu.
  final Widget Function(String id, BoxFit fit) media;

  String? _s(String key) {
    final v = zone[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  List<String> get _media =>
      (zone['mediaIds'] as List?)?.cast<String>() ?? const [];
  List<Map<String, dynamic>> get _items => [
    for (final i in (zone['items'] as List?) ?? const [])
      Map<String, dynamic>.from(i as Map),
  ];
  int get _cols => (zone['columns'] as int?) ?? 3;
  String get _type => zone['type'] as String;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: SiteColors.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Fenêtre de navigateur
          Container(
            color: const Color(0xFFE2E5E1),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                for (final c in const [
                  Color(0xFFE0715B),
                  Color(0xFFE5B94E),
                  Color(0xFF79B76A),
                ]) ...[
                  CircleAvatar(radius: 4.5, backgroundColor: c),
                  const SizedBox(width: 6),
                ],
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 22,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      siteBaseUrl.replaceFirst('https://', ''),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: SiteColors.mid,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 520),
            child: SingleChildScrollView(
              child: FittedBox(
                fit: BoxFit.fitWidth,
                alignment: Alignment.topCenter,
                child: SizedBox(width: 1000, child: _section()),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _section() {
    if (const ['hero', 'trending', 'shop', 'concept'].contains(_type)) {
      return ZoneMockup(type: _type);
    }
    final tone = _s('tone') ?? 'light';
    final bg = _toneBg[tone] ?? _page;
    final panel = hexColor(zone['panelColor']);
    final dark = panel != null
        ? isDarkColor(panel)
        : (tone == 'sage' || tone == 'dark');
    final fg = dark ? _light : _ink;
    final frame = _s('frame') ?? 'none';
    final framed = frame != 'none' || panel != null || zone['shadow'] == true;
    final v = _spacing[_s('spacing')] ?? 56;

    if (_type == 'marquee') {
      final texts = [?_s('title'), for (final i in _items) ?i['title']];
      return Container(
        color: bg,
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          (texts.isEmpty ? ['Votre message'] : texts)
              .join('   •   ')
              .toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.clip,
          softWrap: false,
          style: TextStyle(
            color: dark ? _light : _ink,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            fontSize: 15,
          ),
        ),
      );
    }

    Widget content = DefaultTextStyle.merge(
      style: TextStyle(color: fg),
      child: _content(dark),
    );
    if (framed) {
      final color = hexColor(zone['frameColor']) ?? SiteColors.gold;
      final width = _frameWidth[frame];
      final radius = _corners[_s('corners')] ?? 16;
      content = Container(
        padding: const EdgeInsets.all(36),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(radius),
          border: width == null ? null : Border.all(color: color, width: width),
          boxShadow: zone['shadow'] == true
              ? const [
                  BoxShadow(
                    color: Color(0x401B231E),
                    blurRadius: 40,
                    offset: Offset(0, 22),
                    spreadRadius: -18,
                  ),
                ]
              : null,
        ),
        child: frame == 'double'
            ? DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: color, width: 1),
                  borderRadius: BorderRadius.circular(
                    (radius - 6).clamp(0, 40).toDouble(),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: content,
                ),
              )
            : content,
      );
    }
    return Container(
      color: bg,
      padding: EdgeInsets.symmetric(horizontal: 40, vertical: v),
      child: content,
    );
  }

  CrossAxisAlignment get _cross => switch (_s('align')) {
    'center' => CrossAxisAlignment.center,
    'right' => CrossAxisAlignment.end,
    _ => CrossAxisAlignment.start,
  };
  TextAlign get _textAlign => switch (_s('align')) {
    'center' => TextAlign.center,
    'right' => TextAlign.right,
    _ => TextAlign.left,
  };

  Widget _heading(bool dark, {bool forceCenter = false}) {
    final sub = _s('subtitle');
    final title = _s('title');
    final align = forceCenter ? TextAlign.center : _textAlign;
    return Column(
      crossAxisAlignment: forceCenter ? CrossAxisAlignment.center : _cross,
      children: [
        if (sub != null)
          Text(
            sub.toUpperCase(),
            textAlign: align,
            style: TextStyle(
              fontSize: 13,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
              color: dark ? SiteColors.goldHi : const Color(0xFF9A7A3C),
            ),
          ),
        const SizedBox(height: 6),
        Text(
          title ?? 'Titre de la zone',
          textAlign: align,
          style: siteDisplay.copyWith(
            fontSize: 34,
            height: 1.1,
            color: (dark ? _light : _ink).withValues(
              alpha: title == null ? .3 : 1,
            ),
          ),
        ),
        const SizedBox(height: 22),
      ],
    );
  }

  Widget? _body(bool dark) {
    final body = _s('body');
    return body == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Text(
              body,
              textAlign: _textAlign,
              style: TextStyle(
                fontSize: 17,
                height: 1.55,
                color: dark ? const Color(0xFFCBD7CE) : const Color(0xFF3E4A43),
              ),
            ),
          );
  }

  Widget? _button(bool dark) {
    if ((_s('buttonLink') ?? '').isEmpty) return null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
      decoration: BoxDecoration(
        color: dark ? SiteColors.gold : SiteColors.sageDeep,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Text(
        _s('buttonLabel') ?? 'Découvrir',
        style: TextStyle(
          color: dark ? _ink : Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    );
  }

  Widget _photo(
    String? id, {
    BoxFit fit = BoxFit.contain,
    double ratio = 4 / 3,
  }) => AspectRatio(
    aspectRatio: ratio,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: id == null ? _img(r: 18) : media(id, fit),
    ),
  );

  Widget _grid(List<Widget> children, {int? cols}) => LayoutBuilder(
    builder: (context, c) {
      final n = (cols ?? _cols).clamp(1, 4);
      const gap = 20.0;
      final w = (c.maxWidth - gap * (n - 1)) / n;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: w, child: child),
        ],
      );
    },
  );

  Widget _content(bool dark) {
    final body = _body(dark);
    final button = _button(dark);
    final texts = Column(
      crossAxisAlignment: _cross,
      children: [_heading(dark), ?body, ?button],
    );
    final items = _items;
    final empty = Text(
      'Ajoutez du contenu dans les réglages ci-dessous.',
      style: TextStyle(
        fontSize: 16,
        color: (dark ? _light : _ink).withValues(alpha: .45),
      ),
    );

    return switch (_type) {
      'banner' => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: _media.isEmpty
                  ? const ColoredBox(color: _night)
                  : media(_media.first, BoxFit.cover),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF0D110F).withValues(alpha: .78),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 70),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: _light),
                child: SizedBox(
                  width: 560,
                  child: Column(
                    crossAxisAlignment: _cross,
                    children: [_heading(true), ?_body(true), ?_button(true)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      'imageText' => Row(
        textDirection: _s('align') == 'right'
            ? TextDirection.rtl
            : TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: _photo(_media.firstOrNull)),
          const SizedBox(width: 48),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: texts,
            ),
          ),
        ],
      ),
      'products' => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(dark),
          _grid([
            for (final p
                in _chosen.isEmpty
                    ? <SitePublication?>[null, null, null, null]
                    : _chosen)
              _productCard(p),
          ]),
          if (button != null) ...[
            const SizedBox(height: 24),
            Align(alignment: Alignment.center, child: button),
          ],
        ],
      ),
      'gallery' => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(dark),
          _media.isEmpty ? empty : _grid([for (final id in _media) _photo(id)]),
        ],
      ),
      'logos' => Column(
        children: [
          _heading(dark, forceCenter: true),
          Wrap(
            spacing: 40,
            runSpacing: 20,
            alignment: WrapAlignment.center,
            children: [
              for (final id in _media.take(8))
                SizedBox(
                  width: 140,
                  height: 60,
                  child: media(id, BoxFit.contain),
                ),
              if (_media.isEmpty) empty,
            ],
          ),
        ],
      ),
      'slideshow' => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(dark),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AspectRatio(
              aspectRatio: 16 / 8,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _media.isEmpty
                      ? _img(r: 0)
                      : media(_media.first, BoxFit.cover),
                  if (items.firstOrNull case final cap?)
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: Container(
                        margin: const EdgeInsets.all(28),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: const Color(0xCC0D110F),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${cap['title'] ?? ''}',
                              style: siteDisplay.copyWith(
                                color: _light,
                                fontSize: 24,
                              ),
                            ),
                            if ('${cap['text'] ?? ''}'.isNotEmpty)
                              Text(
                                '${cap['text']}',
                                style: const TextStyle(
                                  color: Color(0xFFCBD7CE),
                                  fontSize: 15,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _media.length.clamp(1, 8); i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == 0 ? 26 : 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: i == 0 ? SiteColors.gold : _inkSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
            ],
          ),
        ],
      ),
      'features' || 'testimonials' => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(dark),
          items.isEmpty
              ? empty
              : _grid([
                  for (final it in items)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: dark
                            ? Colors.white.withValues(alpha: .08)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: dark ? Colors.white24 : SiteColors.line,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _type == 'features'
                                ? LucideIcons.badgeCheck
                                : LucideIcons.quote,
                            color: SiteColors.gold,
                            size: 28,
                          ),
                          const SizedBox(height: 12),
                          if (_type == 'testimonials')
                            Text(
                              '« ${it['text'] ?? ''} »',
                              style: const TextStyle(fontSize: 16, height: 1.5),
                            ),
                          Text(
                            '${it['title'] ?? ''}',
                            style: siteDisplay.copyWith(
                              fontSize: _type == 'features' ? 19 : 15,
                              color: dark ? _light : _ink,
                            ),
                          ),
                          if (_type == 'features' &&
                              '${it['text'] ?? ''}'.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                '${it['text']}',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: dark
                                      ? const Color(0xFFCBD7CE)
                                      : SiteColors.mid,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ]),
        ],
      ),
      'contact' => Column(
        crossAxisAlignment: _cross,
        children: [
          _heading(dark),
          ?body,
          for (final (icon, label) in const [
            (LucideIcons.phone, 'Téléphone'),
            (LucideIcons.messageCircle, 'WhatsApp'),
            (LucideIcons.mapPin, 'Adresse et horaires'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: SiteColors.gold, size: 22),
                  const SizedBox(width: 12),
                  Text(
                    '$label (onglet Réglages)',
                    style: const TextStyle(fontSize: 17),
                  ),
                ],
              ),
            ),
        ],
      ),
      'categories' => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(dark),
          _grid([
            for (final c
                in _categories.isEmpty ? const ['Catégorie'] : _categories)
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: SiteColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _photo(_firstImageOf(c)),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        c,
                        style: siteDisplay.copyWith(fontSize: 17, color: _ink),
                      ),
                    ),
                  ],
                ),
              ),
          ]),
        ],
      ),
      'categoryCards' => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(dark),
          items.isEmpty
              ? empty
              : _grid([
                  for (final it in items)
                    AspectRatio(
                      aspectRatio: 4 / 5,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (it['mediaId'] case final String id)
                              media(id, BoxFit.cover)
                            else
                              _img(dark: true, r: 0),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.center,
                                  colors: [
                                    Color(0xB3000000),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.bottomLeft,
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${it['title'] ?? ''}',
                                      style: siteDisplay.copyWith(
                                        color: Colors.white,
                                        fontSize: 24,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      width: 34,
                                      height: 2,
                                      color: SiteColors.gold,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ]),
        ],
      ),
      'countdown' => Column(
        children: [
          _heading(dark, forceCenter: true),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (value, label) in _countdown())
                Container(
                  width: 96,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: dark ? Colors.white.withValues(alpha: .08) : _paper,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: dark ? Colors.white24 : SiteColors.line,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        value.toString().padLeft(2, '0'),
                        style: siteDisplay.copyWith(
                          fontSize: 38,
                          color: dark ? _light : _ink,
                        ),
                      ),
                      Text(label, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          ?body,
          ?button,
        ],
      ),
      _ => texts, // 'text'
    };
  }

  List<SitePublication> get _chosen {
    final ids = (zone['publicationIds'] as List?)?.cast<String>() ?? const [];
    return [
      for (final id in ids)
        ?publications.where((p) => p.id == id).firstOrNull,
    ];
  }

  List<String> get _categories => {
    for (final p in publications)
      if (p.category?.trim() case final c? when c.isNotEmpty) c,
  }.toList()..sort();

  String? _firstImageOf(String category) => publications
      .where((p) => p.category?.trim() == category)
      .expand((p) => p.imageIds)
      .firstOrNull;

  Widget _productCard(SitePublication? p) => Container(
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: SiteColors.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: p == null
              ? _img(r: 0)
              : SitePhoto(imageId: p.imageIds.firstOrNull),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p?.title ?? 'Fiche produit',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: siteDisplay.copyWith(fontSize: 16, color: _ink),
              ),
              const SizedBox(height: 6),
              Text(
                p?.price == null ? '— DA' : formatDA(p!.promoPrice ?? p.price!),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: SiteColors.sageDeep,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  List<(int, String)> _countdown() {
    final end = DateTime.tryParse('${zone['endsAt'] ?? ''}');
    final left = end == null ? Duration.zero : end.difference(DateTime.now());
    final d = left.isNegative ? Duration.zero : left;
    return [
      (d.inDays, 'jours'),
      (d.inHours % 24, 'heures'),
      (d.inMinutes % 60, 'min'),
      (d.inSeconds % 60, 's'),
    ];
  }
}
