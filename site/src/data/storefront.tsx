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

const PALETTE: [string, string, string] = ['#C29B52', '#74967F', '#1B231E'];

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

type CatalogState = {
  products: Product[];
  status: 'loading' | 'ready' | 'error';
};

const CatalogContext = createContext<CatalogState>({
  products: [],
  status: 'loading',
});

export function CatalogProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<CatalogState>(
    DEMO ? { products: DEMO_PRODUCTS, status: 'ready' } : { products: [], status: 'loading' },
  );
  useEffect(() => {
    if (DEMO) return;
    let alive = true;
    fetchCatalog()
      .then((products) => alive && setState({ products, status: 'ready' }))
      .catch(() => alive && setState({ products: [], status: 'error' }));
    return () => {
      alive = false;
    };
  }, []);
  return <CatalogContext.Provider value={state}>{children}</CatalogContext.Provider>;
}

export const useCatalog = () => useContext(CatalogContext);
