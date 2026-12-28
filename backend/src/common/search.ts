/// RECHERCHE SOUPLE côté serveur (2026-12-28) : la même que celle du
/// logiciel (`app/lib/core/search.dart`) — sans accents ni majuscules,
/// ponctuation ignorée, mots dans n'importe quel ordre, une faute de frappe
/// tolérée dès 4 lettres, meilleurs résultats d'abord.

const FROM = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
const TO = 'aaaaaaceeeeiiiinooooouuuuyyoa';

export function foldForSearch(text: string): string {
  let out = '';
  for (const ch of text.toLowerCase()) {
    const i = FROM.indexOf(ch);
    out += i < 0 ? ch : TO[i];
  }
  return out;
}

export function searchWords(text: string): string[] {
  return foldForSearch(text)
    .split(/[^a-z0-9]+/)
    .filter(Boolean);
}

/// Distance d'édition, bornée à 2.
function distance(a: string, b: string): number {
  if (Math.abs(a.length - b.length) > 1) return 2;
  let prev = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) {
    const cur = [i, ...new Array<number>(b.length).fill(0)];
    for (let j = 1; j <= b.length; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1;
      cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Note d'un texte ; `null` = ne correspond pas. Recherche vide : 0.
export function searchScore(text: string, query: string): number | null {
  const words = searchWords(query);
  if (words.length === 0) return 0;
  const tokens = searchWords(text);
  const compact = tokens.join('');
  let score = 0;
  for (const w of words) {
    if (tokens.some((t) => t.startsWith(w))) score += 3;
    else if (compact.includes(w)) score += 2;
    else if (
      w.length >= 4 &&
      tokens.some(
        (t) =>
          distance(w, t) <= 1 ||
          (t.length > w.length && distance(w, t.slice(0, w.length)) <= 1),
      )
    )
      score += 1;
    else return null;
  }
  if (tokens.length > 0 && tokens[0].startsWith(words[0])) score += 2;
  return score;
}

/// Filtre et classe (meilleurs d'abord, ordre d'origine à égalité).
export function searchFilter<T>(
  items: T[],
  query: string,
  textOf: (item: T) => string,
): T[] {
  if (searchWords(query).length === 0) return items;
  return items
    .map((item, i) => ({ item, i, s: searchScore(textOf(item), query) }))
    .filter((x) => x.s !== null)
    .sort((a, b) => b.s! - a.s! || a.i - b.i)
    .map((x) => x.item);
}

/// Pour les grandes tables (ventes, devis, retours) : chaque mot tapé doit
/// se trouver dans l'un des champs, dans n'importe quel ordre. Le mot est
/// cherché tel quel ET sans accents.
export function wordsWhere<W>(q: string | undefined, fieldsFor: (word: string) => W[]): { AND: { OR: W[] }[] } | undefined {
  const raw = (q ?? '').trim().toLowerCase().split(/\s+/).filter(Boolean).slice(0, 8);
  if (raw.length === 0) return undefined;
  return {
    AND: raw.map((w) => {
      const folded = foldForSearch(w);
      const variants = folded === w ? [w] : [w, folded];
      return { OR: variants.flatMap(fieldsFor) };
    }),
  };
}
