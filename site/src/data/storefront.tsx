// CATALOGUE RÉEL : lu depuis le logiciel de gestion (vitrine publique
// /api/storefront), seule source des produits du site depuis le 2026-12-03.
// Le catalogue de démonstration (`catalog.ts`) ne sert plus qu'en local avec
// VITE_DEMO_CATALOG=true — jamais en ligne par défaut.
import { createContext, ReactNode, useContext, useEffect, useState } from 'react';
import { ALL_PRODUCTS as DEMO_PRODUCTS, Product } from './catalog';

const API = (import.meta.env?.VITE_API_BASE_URL ?? '/api').replace(/\/$/, '');
const DEMO = import.meta.env?.VITE_DEMO_CATALOG === 'true';

/// Une fiche publiée, telle que le logiciel la donne (prix en CENTIMES).
interface ApiProduct {
  slug: string;
  title: string;
  tagline: string | null;
  description: string | null;
  category: string | null;
  price: number;
  promoPrice: number | null;
  promoPercent: number | null;
  badges: string[];
  specs: { label: string; value: string }[];
  dimensions: string | null;
  images: string[];
  variants: { name: string; colorHex: string; image: string | null }[];
  related: string[];
}

/// Les adresses de photos du logiciel commencent par « /api » : elles suivent
/// la base configurée (même domaine par défaut).
const media = (path: string) => path.replace(/^\/api/, API);

/// Premier nombre d'une caractéristique dont le libellé correspond.
const numberFrom = (specs: ApiProduct['specs'], pattern: RegExp): number => {
  const spec = specs.find((s) => pattern.test(s.label));
  const n = spec ? Number(spec.value.replace(/\s/g, '').match(/\d+/)?.[0]) : NaN;
  return Number.isFinite(n) ? n : 0;
};

const PALETTE: [string, string, string] = ['#C29B52', '#3F5A4A', '#1B231E'];

/// Fiche du logiciel → produit du site (prix en DINARS, comme le site).
export function toProduct(p: ApiProduct): Product {
  const colors = p.variants.map((v) => v.colorHex);
  const metrics = [
    ...p.specs,
    ...(p.dimensions ? [{ label: 'Dimensions', value: p.dimensions }] : []),
  ];
  return {
    id: p.slug,
    name: p.title,
    category: p.category ?? 'Autres',
    price: Math.round((p.promoPrice ?? p.price) / 100),
    oldPrice: p.promoPrice ? Math.round(p.price / 100) : undefined,
    promoPercent: p.promoPercent ?? undefined,
    badges: p.badges,
    lm: numberFrom(p.specs, /lumen|flux|lm\b/i),
    k: numberFrom(p.specs, /temp|kelvin/i),
    image: p.images[0] ? media(p.images[0]) : '',
    images: p.images.map(media),
    finish: p.variants[0]?.name ?? p.dimensions ?? '',
    palette: [colors[0] ?? PALETTE[0], colors[1] ?? PALETTE[1], colors[2] ?? PALETTE[2]],
    summary: p.tagline ?? p.description ?? '',
    metrics,
    articleExcerpt: p.description ?? p.tagline ?? '',
    variants: p.variants.map((v) => ({
      name: v.name,
      hex: v.colorHex,
      image: v.image ? media(v.image) : null,
    })),
    related: p.related,
  };
}

export async function fetchCatalog(): Promise<Product[]> {
  const res = await fetch(`${API}/storefront/products`, {
    headers: { Accept: 'application/json' },
  });
  if (!res.ok) throw new Error(`Catalogue indisponible (${res.status})`);
  return ((await res.json()) as ApiProduct[]).map(toProduct);
}

/// Réglages publics du site (gérés dans le logiciel).
export interface SiteSettings {
  phone: string | null;
  whatsapp: string | null;
  email: string | null;
  address: string | null;
  hours: string | null;
  facebook: string | null;
  instagram: string | null;
  announcement: string | null;
  closed: boolean;
  closedMessage: string | null;
  globalPromoPercent: number | null;
  /// Livraison offerte dès ce montant, en DINARS (null = pas affichée).
  freeShippingFrom: number | null;
  /// Fiches « Tendances » (slugs), dans l'ordre.
  trending: string[];
  /// Zones de l'accueil composées dans le logiciel ; `null` = mise en page
  /// d'origine (2026-12-24).
  sections: PageSection[] | null;
  /// Boutique groupée par catégorie.
  shopGrouped: boolean;
  /// Couleurs et textes de la photo d'accueil réglés dans le logiciel
  /// (2026-12-26) ; `null` = apparence d'origine.
  appearance: SiteAppearance | null;
}

export interface SiteAppearance {
  colors: Partial<Record<ColorKey, string>>;
  hero: {
    title?: string;
    lead?: string;
    primaryButton?: string;
    secondaryButton?: string;
    benefits?: string[];
    /// Photo d'accueil envoyée depuis le logiciel (adresse prête à l'emploi).
    image?: string;
  };
}

type ColorKey = 'background' | 'surface' | 'primary' | 'accent' | 'secondary' | 'text' | 'muted' | 'dark';
/// Couleur réglée → variable CSS du site (voir `index.css`).
const COLOR_VARS: Record<ColorKey, string> = {
  background: '--bg',
  surface: '--surface',
  primary: '--sage-deep',
  accent: '--coral',
  secondary: '--gold',
  text: '--ink',
  muted: '--mid',
  dark: '--panel',
};

/// Pose les couleurs réglées sur la page ; une couleur absente ou mal écrite
/// garde celle d'origine (feuille de style).
const APPEARANCE_KEY = 'lookman:apparence';

export function applyAppearance(a: SiteAppearance | null, remember = true): void {
  const root = document.documentElement;
  // Gardée pour la visite suivante : les couleurs réglées s'affichent dès
  // l'ouverture, sans flash des couleurs d'origine.
  if (remember) {
    try {
      if (a?.colors && Object.keys(a.colors).length) {
        localStorage.setItem(APPEARANCE_KEY, JSON.stringify({ colors: a.colors }));
      } else localStorage.removeItem(APPEARANCE_KEY);
    } catch { /* navigation privée */ }
  }
  for (const [key, cssVar] of Object.entries(COLOR_VARS)) {
    const v = a?.colors?.[key as ColorKey];
    if (v && /^#[0-9a-fA-F]{6}$/.test(v)) root.style.setProperty(cssVar, v);
    else root.style.removeProperty(cssVar);
  }
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta && a?.colors?.background) meta.setAttribute('content', a.colors.background);
}

export type SectionType =
  | 'hero' | 'trending' | 'shop' | 'concept' | 'banner' | 'imageText'
  | 'products' | 'gallery' | 'text' | 'features' | 'contact'
  | 'logos' | 'marquee' | 'slideshow' | 'categories' | 'countdown'
  | 'testimonials'
  | 'categoryCards';

/// Une zone de l'accueil (déjà filtrée et résolue par le serveur).
export interface PageSection {
  id: string;
  type: SectionType;
  title: string | null;
  subtitle: string | null;
  body: string | null;
  buttonLabel: string | null;
  /// « boutique », « journal », « contact » ou « produit/<slug> ».
  buttonLink: string | null;
  images: string[];
  products: string[];
  align: 'left' | 'center' | 'right';
  tone: 'light' | 'white' | 'sage' | 'dark' | 'gold';
  columns: number;
  speed: 'slow' | 'normal' | 'fast';
  /// Fin du compte à rebours (ISO).
  endsAt: string | null;
  /// Style du panneau (2026-12-24) : cadre, couleurs, coins, espacement, ombre.
  frame: 'none' | 'thin' | 'thick' | 'double' | 'dashed';
  frameColor: string | null;
  panelColor: string | null;
  corners: 'square' | 'soft' | 'round';
  spacing: 'compact' | 'normal' | 'large';
  shadow: boolean;
  /// `image` : carte de la zone « Cartes catégories ».
  items: { title: string; text: string | null; image?: string | null }[];
}

/// Adresse d'une catégorie (`/boutique/<slug>`, 2026-12-28) : même règle que
/// le logiciel (`siteCategorySlug`) — sans accents, minuscules, tirets.
const FOLD_FROM = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
const FOLD_TO = 'aaaaaaceeeeiiiinooooouuuuyyoa';
export function categorySlug(name: string): string {
  let out = '';
  for (const ch of name.toLowerCase()) {
    const i = FOLD_FROM.indexOf(ch);
    out += i < 0 ? ch : FOLD_TO[i];
  }
  return out.replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
}

/// Zone « Catégories » → boutique filtrée (même montée plus tard).
let pendingCategory: string | null = null;
export function showCategory(category: string): void {
  pendingCategory = category;
  window.dispatchEvent(new CustomEvent('lookman:category', { detail: category }));
}
export const takePendingCategory = (): string | null => {
  const c = pendingCategory;
  pendingCategory = null;
  return c;
};

const EMPTY_SETTINGS: SiteSettings = {
  phone: null, whatsapp: null, email: null, address: null, hours: null,
  facebook: null, instagram: null, announcement: null, closed: false,
  closedMessage: null, globalPromoPercent: null, freeShippingFrom: null, appearance: null,
  trending: [], sections: null, shopGrouped: false,
};

async function fetchSettings(): Promise<SiteSettings> {
  // Toujours la dernière version : une couleur changée dans le logiciel
  // doit se voir au prochain chargement.
  const res = await fetch(`${API}/storefront/settings`, { cache: 'no-store' });
  if (!res.ok) return EMPTY_SETTINGS;
  const s = (await res.json()) as SiteSettings;
  return {
    ...s,
    sections: Array.isArray(s.sections)
      ? s.sections.map((x) => ({ ...x, images: x.images.map(media) }))
      : null,
    freeShippingFrom:
      s.freeShippingFrom == null ? null : Math.round(s.freeShippingFrom / 100),
    appearance: s.appearance
      ? {
          ...s.appearance,
          hero: {
            ...s.appearance.hero,
            image: s.appearance.hero?.image ? media(s.appearance.hero.image) : undefined,
          },
        }
      : null,
  };
}

/// Envoie la commande ; le serveur recalcule les prix. Rend la référence.
export async function placeOrder(order: {
  customerName: string;
  phone: string;
  wilaya: string;
  address?: string;
  note?: string;
  lines: { slug: string; variant?: string; quantity: number }[];
}): Promise<{ number: string; total: number }> {
  const res = await fetch(`${API}/storefront/orders`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify(order),
  });
  const body = (await res.json().catch(() => ({}))) as {
    number?: string;
    total?: number;
    message?: string | string[];
  };
  if (!res.ok) {
    const msg = Array.isArray(body.message) ? body.message[0] : body.message;
    throw new Error(
      res.status === 429
        ? 'Trop de commandes en peu de temps : réessayez dans quelques minutes.'
        : msg ?? 'Commande impossible pour le moment : appelez-nous.',
    );
  }
  return { number: body.number!, total: Math.round((body.total ?? 0) / 100) };
}

/// Compte une visite (page d'accueil) ou la vue d'une fiche — sans cookie.
export function trackVisit(slug?: string): void {
  if (DEMO) return;
  void fetch(`${API}/storefront/visit`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(slug ? { slug } : {}),
    keepalive: true,
  }).catch(() => undefined);
}

type CatalogState = {
  products: Product[];
  status: 'loading' | 'ready' | 'error';
  settings: SiteSettings;
};

const CatalogContext = createContext<CatalogState>({
  products: [],
  status: 'loading',
  settings: EMPTY_SETTINGS,
});

/// Couleurs de la visite précédente, posées avant le premier affichage.
function applyRememberedAppearance(): void {
  try {
    const raw = localStorage.getItem(APPEARANCE_KEY);
    if (raw) applyAppearance(JSON.parse(raw) as SiteAppearance, false);
  } catch { /* ignorée */ }
}
if (typeof window !== 'undefined' && !DEMO) applyRememberedAppearance();

export function CatalogProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<CatalogState>(
    DEMO
      ? { products: DEMO_PRODUCTS, status: 'ready', settings: EMPTY_SETTINGS }
      : { products: [], status: 'loading', settings: EMPTY_SETTINGS },
  );
  useEffect(() => {
    if (DEMO) return;
    let alive = true;
    trackVisit();
    const settingsReq = fetchSettings();
    // Couleurs posées dès l'arrivée des réglages, même si le catalogue tarde
    // ou échoue.
    settingsReq.then((st) => alive && applyAppearance(st.appearance)).catch(() => undefined);
    Promise.all([fetchCatalog(), settingsReq])
      .then(
        ([products, settings]) => {
          if (!alive) return;
          setState({ products, status: 'ready', settings });
        },
      )
      .catch(
        () =>
          alive &&
          setState({ products: [], status: 'error', settings: EMPTY_SETTINGS }),
      );
    return () => {
      alive = false;
    };
  }, []);
  return <CatalogContext.Provider value={state}>{children}</CatalogContext.Provider>;
}

export const useCatalog = () => useContext(CatalogContext);
