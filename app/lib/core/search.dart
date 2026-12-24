/// RECHERCHE SOUPLE (2026-12-24), commune à tout le logiciel : caisse,
/// catalogue, stock, achats, sélecteurs…
/// - sans accents ni majuscules ; ponctuation ignorée (« 3g2.5 » = « 3G2,5 ») ;
/// - les mots dans n'importe quel ordre (« led lampe » trouve « Lampe LED ») ;
/// - une lettre suffit ; une faute de frappe est tolérée dès 4 lettres ;
/// - résultats classés : début de mot d'abord, puis contenu, puis approché.
library;

const _from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
const _to = 'aaaaaaceeeeiiiinooooouuuuyyoa';

/// Minuscules, sans accents.
String foldForSearch(String text) {
  final lower = text.toLowerCase();
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    final index = _from.indexOf(char);
    buffer.write(index < 0 ? char : _to[index]);
  }
  return buffer.toString();
}

final _separators = RegExp(r'[^a-z0-9]+');

List<String> _words(String text) =>
    foldForSearch(text).split(_separators).where((w) => w.isNotEmpty).toList();

/// Distance d'édition (insertion, suppression, remplacement), bornée à 2.
int _distance(String a, String b) {
  if ((a.length - b.length).abs() > 1) return 2;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = [i, ...List<int>.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Note d'un texte pour une recherche ; `null` = ne correspond pas.
/// Recherche vide : tout correspond (note 0).
int? searchScore(String text, String query) {
  final words = _words(query);
  if (words.isEmpty) return 0;
  final tokens = _words(text);
  final compact = tokens.join();
  var score = 0;
  for (final w in words) {
    if (tokens.any((t) => t.startsWith(w))) {
      score += 3;
    } else if (compact.contains(w)) {
      score += 2;
    } else if (w.length >= 4 &&
        tokens.any(
          (t) =>
              // Mot entier mal tapé, ou début de mot mal tapé.
              _distance(w, t) <= 1 ||
              (t.length > w.length &&
                  _distance(w, t.substring(0, w.length)) <= 1),
        )) {
      score += 1;
    } else {
      return null;
    }
  }
  // Le texte commence par la recherche : en tête.
  if (tokens.isNotEmpty && tokens.first.startsWith(words.first)) score += 2;
  return score;
}

bool matchesSearch(String text, String query) =>
    searchScore(text, query) != null;

/// Filtre et classe (meilleurs d'abord, ordre d'origine à égalité).
List<T> searchFilter<T>(
  Iterable<T> items,
  String query,
  String Function(T item) textOf,
) {
  if (_words(query).isEmpty) return items.toList();
  final scored = <(T, int, int)>[];
  var i = 0;
  for (final item in items) {
    final s = searchScore(textOf(item), query);
    if (s != null) scored.add((item, s, i));
    i++;
  }
  scored.sort((a, b) => b.$2 != a.$2 ? b.$2 - a.$2 : a.$3 - b.$3);
  return [for (final s in scored) s.$1];
}
