import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Check, ChevronDown, Columns2, Eye, Heart, LayoutGrid, Rows3, Search, ShoppingBag, SlidersHorizontal, Tag, X } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import {
  CategoryKey,
  formatDA,
  Product,
} from '../data/catalog';
import { takePendingCategory, useCatalog } from '../data/storefront';
import { useFavorites } from '../data/favorites';
import { FavButton } from './FavButton';
import { QuickView } from './QuickView';

interface ShopSectionProps {
  /// Achat direct (2026-12-26) : ouvre la fiche, formulaire déplié.
  onBuy: (product: Product) => void;
  onOpenProduct: (product: Product) => void;
}

type SortKey = 'curated' | 'asc' | 'desc' | 'lm';

/// Ordre préféré des catégories connues ; les autres (créées dans le
/// logiciel) suivent par ordre alphabétique.
const KNOWN_CATEGORIES: CategoryKey[] = [
  'Suspensions',
  'Appliques',
  'Lampes à poser',
  'Spots',
  'Appareillage',
];

/// Vues de la boutique (2026-12-26, demande MEDMEDBEN) : grille, colonnes
/// (grandes cartes), ligne (liste).
type ViewKey = 'grid' | 'columns' | 'list';
const VIEWS: { key: ViewKey; label: string; icon: typeof LayoutGrid }[] = [
  { key: 'grid', label: 'Grille', icon: LayoutGrid },
  { key: 'columns', label: 'Colonnes', icon: Columns2 },
  { key: 'list', label: 'Ligne', icon: Rows3 },
];
const LAYOUT: Record<ViewKey, string> = {
  grid: 'grid grid-cols-2 lg:grid-cols-3 gap-3 sm:gap-5',
  columns: 'grid grid-cols-1 md:grid-cols-2 gap-4 sm:gap-6',
  list: 'flex flex-col gap-3',
};

const SORT_OPTIONS: { key: SortKey; label: string }[] = [
  { key: 'curated', label: 'Sélection' },
  { key: 'asc', label: 'Prix croissant' },
  { key: 'desc', label: 'Prix décroissant' },
  { key: 'lm', label: 'Puissance (lm)' },
];

export const ShopSection: React.FC<ShopSectionProps> = ({
  onBuy,
  onOpenProduct,
}) => {
  const { products, status, settings } = useCatalog();
  const CATEGORIES = useMemo(() => {
    const present = [...new Set(products.map((p) => p.category))];
    const known = KNOWN_CATEGORIES.filter((c) => present.includes(c));
    const others = present
      .filter((c) => !(KNOWN_CATEGORIES as string[]).includes(c))
      .sort((a, b) => a.localeCompare(b, 'fr'));
    return ['Tout', ...known, ...others];
  }, [products]);
  const counts = useMemo(() => {
    const m = new Map<string, number>([['Tout', products.length]]);
    for (const p of products) m.set(String(p.category), (m.get(String(p.category)) ?? 0) + 1);
    return m;
  }, [products]);
  const promoCount = useMemo(() => products.filter((p) => p.oldPrice).length, [products]);
  // Filtres (2026-12-26) : promo, catégorie, prix (en dinars) ; vue choisie.
  const [promoOnly, setPromoOnly] = useState(false);
  // Favoris (navigateur) et aperçu rapide (2026-12-26).
  const favorites = useFavorites();
  const [favOnly, setFavOnly] = useState(false);
  const [preview, setPreview] = useState<Product | null>(null);
  const [priceMin, setPriceMin] = useState('');
  const [priceMax, setPriceMax] = useState('');
  const [view, setView] = useState<ViewKey>('grid');
  const [filtersOpen, setFiltersOpen] = useState(false);
  const min = Number(priceMin) || 0;
  const max = Number(priceMax) || 0;
  const activeFilters = (promoOnly ? 1 : 0) + (min || max ? 1 : 0) + (favOnly ? 1 : 0);
  const resetFilters = () => {
    setPromoOnly(false);
    setFavOnly(false);
    setPriceMin('');
    setPriceMax('');
  };
  const [selectedCat, setSelectedCat] = useState<string>(
    () => takePendingCategory() ?? 'Tout',
  );
  const sectionRef = useRef<HTMLElement>(null);

  // Zone « Catégories » de l'accueil : ouvre la boutique sur la catégorie.
  useEffect(() => {
    const onCat = (e: Event) => {
      takePendingCategory();
      setSelectedCat((e as CustomEvent<string>).detail);
      sectionRef.current?.scrollIntoView({ behavior: 'smooth' });
    };
    window.addEventListener('lookman:category', onCat);
    return () => window.removeEventListener('lookman:category', onCat);
  }, []);
  const [sortOrder, setSortOrder] = useState<SortKey>('curated');
  const [sortOpen, setSortOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const sortRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const onOutside = (e: MouseEvent | TouchEvent) => {
      if (sortRef.current && !sortRef.current.contains(e.target as Node)) {
        setSortOpen(false);
      }
    };
    const onEsc = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setSortOpen(false);
    };
    document.addEventListener('mousedown', onOutside);
    document.addEventListener('touchstart', onOutside, { passive: true });
    window.addEventListener('keydown', onEsc);
    return () => {
      document.removeEventListener('mousedown', onOutside);
      document.removeEventListener('touchstart', onOutside);
      window.removeEventListener('keydown', onEsc);
    };
  }, []);

  const currentSortLabel =
    SORT_OPTIONS.find((opt) => opt.key === sortOrder)?.label || 'Sélection';

  const filtered = useMemo(() => {
    // Chaque mot cherché, dans n'importe quel ordre, sans accents.
    const fold = (t: string) =>
      t.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
    const words = fold(searchQuery).split(/\s+/).filter(Boolean);
    const base = products.filter((p) => {
      if (selectedCat !== 'Tout' && p.category !== selectedCat) return false;
      if (promoOnly && !p.oldPrice) return false;
      if (favOnly && !favorites.ids.includes(p.id)) return false;
      if (min && p.price < min) return false;
      if (max && p.price > max) return false;
      if (words.length) {
        const hay = fold(`${p.name} ${p.category} ${p.finish} ${p.summary}`);
        if (!words.every((w) => hay.includes(w))) return false;
      }
      return true;
    });
    if (sortOrder === 'asc') return [...base].sort((a, b) => a.price - b.price);
    if (sortOrder === 'desc') return [...base].sort((a, b) => b.price - a.price);
    if (sortOrder === 'lm') return [...base].sort((a, b) => b.lm - a.lm);
    return base;
  }, [products, selectedCat, sortOrder, searchQuery, promoOnly, min, max, favOnly, favorites.ids]);

  // Boutique groupée par catégorie (réglage Vitrine), sur « Tout » sans recherche.
  const groups = useMemo(() => {
    if (!settings.shopGrouped || selectedCat !== 'Tout' || searchQuery.trim() || activeFilters) {
      return null;
    }
    const order = CATEGORIES.filter((c) => c !== 'Tout');
    return order
      .map((c) => [c, filtered.filter((p) => p.category === c)] as const)
      .filter(([, list]) => list.length > 0);
  }, [settings.shopGrouped, selectedCat, searchQuery, filtered, CATEGORIES, activeFilters]);

  /// Carte produit (2026-12-26) : prix TOUJOURS sur une ligne ; sur téléphone
  /// en grille, le bouton passe sous le prix, pleine largeur.
  const price = (product: Product, big = false) => (
    <span className="min-w-0">
      <span className={`num-soft whitespace-nowrap text-[color:var(--ink)] leading-tight ${big ? 'text-[19px] sm:text-[22px]' : 'text-[15px] sm:text-[17px]'}`}>
        {formatDA(product.price)}
      </span>
      {product.oldPrice ? (
        <span className="ml-1.5 whitespace-nowrap text-[11.5px] text-[color:var(--mid)]/70 line-through">{formatDA(product.oldPrice)}</span>
      ) : null}
    </span>
  );
  const buyButton = (product: Product, cls = '') => (
    <button
      type="button"
      onClick={() => onBuy(product)}
      aria-label={`Acheter ${product.name}`}
      className={`btn-coral shrink-0 !px-4 !py-2 !text-[12.5px] min-h-[40px] ${cls}`}
    >
      <ShoppingBag className="w-3.5 h-3.5" /> Acheter
    </button>
  );
  const promoTags = (product: Product) => (
    <span className="absolute top-2.5 left-2.5 flex flex-wrap gap-1.5">
      {product.promoPercent ? <span className="tag-coral">−{product.promoPercent} %</span> : null}
      {product.badges?.slice(0, 1).map((b) => (
        <span key={b} className="hidden sm:inline-flex rounded-full bg-[color:var(--ink)]/80 px-2.5 py-1 text-[11px] font-semibold text-white">{b}</span>
      ))}
    </span>
  );
  /// Cœur et œil (aperçu) posés sur la photo, à droite.
  const photoActions = (product: Product, small = false) => (
    <span className={`absolute ${small ? 'top-1.5 right-1.5' : 'top-2.5 right-2.5'} flex flex-col gap-1.5`}>
      <FavButton id={product.id} name={product.name} />
      <button
        type="button"
        onClick={() => setPreview(product)}
        aria-label={`Aperçu rapide de ${product.name}`}
        title="Aperçu rapide"
        className="w-9 h-9 rounded-full bg-white/95 border border-[color:var(--ink)]/10 shadow-sm flex items-center justify-center cursor-pointer hover:scale-105 transition-transform"
      >
        <Eye className="w-4 h-4 text-[color:var(--ink)]" />
      </button>
    </span>
  );
  const cardMotion = (idx: number) => ({
    layout: true as const,
    initial: { opacity: 0, y: 12 },
    whileInView: { opacity: 1, y: 0 },
    viewport: { once: true, amount: 0.1 },
    transition: { duration: 0.28, delay: Math.min(idx * 0.03, 0.16), ease: [0.16, 1, 0.3, 1] as const },
  });
  const cardBox =
    'group bg-[color:var(--surface)] border border-[color:var(--ink)]/10 rounded-2xl overflow-hidden shadow-[0_10px_28px_-16px_rgba(27,35,30,0.14)] transition-[border-color,box-shadow,translate] duration-200 hover:border-[var(--coral)]/45 hover:shadow-[0_20px_40px_-20px_rgba(27,35,30,0.24)] min-w-0';

  const renderCard = (product: Product, idx: number) => {
    if (view === 'list') {
      return (
        <motion.article key={product.id} {...cardMotion(idx)} className={`${cardBox} flex items-stretch`}>
          <div className="relative w-[112px] sm:w-[180px] min-h-[112px] shrink-0 bg-white">
            <button type="button" onClick={() => onOpenProduct(product)} className="absolute inset-0 cursor-pointer">
              <img loading="lazy" decoding="async" src={product.image} alt={product.name} referrerPolicy="no-referrer" className="product-photo-fit" />
            </button>
            {promoTags(product)}
            {photoActions(product, true)}
          </div>
          <div className="flex-1 min-w-0 p-3 sm:p-4 flex flex-col sm:flex-row sm:items-center gap-2 sm:gap-5">
            <div className="min-w-0 flex-1">
              <p className="truncate text-[11px] uppercase tracking-[0.08em] text-[color:var(--sage-deep)] font-medium">{product.category}</p>
              <button type="button" onClick={() => onOpenProduct(product)} className="mt-0.5 font-heading text-[14.5px] sm:text-[17px] font-semibold text-[color:var(--ink)] hover:text-[color:var(--sage-deep)] text-left cursor-pointer line-clamp-2">
                {product.name}
              </button>
              <p className="hidden sm:block mt-1 text-[13px] text-[color:var(--mid)] line-clamp-1">{product.summary}</p>
            </div>
            <div className="flex items-center justify-between sm:flex-col sm:items-end gap-2 shrink-0">
              {price(product)}
              {buyButton(product)}
            </div>
          </div>
        </motion.article>
      );
    }
    const big = view === 'columns';
    return (
      <motion.article key={product.id} {...cardMotion(idx)} className={`${cardBox} flex flex-col hover:-translate-y-1`}>
        <div className="relative w-full overflow-hidden bg-white">
          <button type="button" onClick={() => onOpenProduct(product)} className="block w-full cursor-pointer text-left">
            <img loading="lazy" decoding="async" src={product.image} alt={product.name} referrerPolicy="no-referrer" className="product-photo" />
          </button>
          {promoTags(product)}
          {photoActions(product)}
        </div>
        <div className={`flex-1 flex flex-col min-w-0 ${big ? 'p-4 sm:p-5' : 'p-3 sm:p-4'}`}>
          <div className="flex items-center justify-between gap-2 text-[11px] min-w-0">
            <span className="truncate uppercase tracking-[0.08em] text-[color:var(--sage-deep)] font-medium">{product.category}</span>
            <span className="hidden sm:inline-flex items-center gap-1 shrink-0">
              {product.palette.map((hex, i) => (
                <span key={i} className="w-2.5 h-2.5 rounded-full border border-[color:var(--ink)]/15" style={{ backgroundColor: hex }} aria-hidden="true" />
              ))}
            </span>
          </div>
          <button
            type="button"
            onClick={() => onOpenProduct(product)}
            className={`mt-1 font-heading leading-snug font-semibold text-[color:var(--ink)] hover:text-[color:var(--sage-deep)] transition-colors text-left cursor-pointer line-clamp-2 ${big ? 'text-[17px] sm:text-[19px]' : 'text-[14px] sm:text-[16px]'}`}
          >
            {product.name}
          </button>
          <p className={`${big ? 'block' : 'hidden sm:block'} mt-1 text-[12.5px] leading-[1.45] text-[color:var(--mid)] line-clamp-2`}>{product.summary}</p>
          <div className={`mt-auto pt-3 flex gap-2 ${big ? 'items-center justify-between' : 'flex-col sm:flex-row sm:items-center sm:justify-between'}`}>
            {price(product, big)}
            {buyButton(product, big ? '' : 'w-full sm:w-auto')}
          </div>
        </div>
      </motion.article>
    );
  };

  /// Un rayon : pilule (téléphone) ou ligne de la colonne (ordinateur).
  const catButton = (cat: string, side: boolean) => {
    const active = selectedCat === cat;
    const n = counts.get(cat) ?? 0;
    return (
      <button
        key={cat}
        type="button"
        // Bascule (2026-12-26) : un 2e clic sur le rayon actif revient à « Tout ».
        onClick={() => setSelectedCat(active && cat !== 'Tout' ? 'Tout' : cat)}
        aria-pressed={active}
        className={
          side
            ? `w-full flex items-center justify-between gap-2 px-3 py-2.5 rounded-xl text-left font-display text-[13.5px] transition-colors cursor-pointer ${
                active ? 'bg-[color:var(--sage-deep)] text-white font-semibold' : 'text-[color:var(--ink)] hover:bg-[color:var(--bg)]'
              }`
            : `relative px-4 min-h-[38px] rounded-full font-display text-[12.5px] font-medium transition-colors duration-150 cursor-pointer whitespace-nowrap shrink-0 ${
                active ? 'bg-[color:var(--sage-deep)] text-[color:var(--surface)]' : 'text-[color:var(--mid)] hover:text-[color:var(--ink)]'
              }`
        }
      >
        <span className="inline-flex items-center gap-2 min-w-0">
          <span className="truncate">{cat}</span>
        </span>
        {side && (
          <span className={`num-soft text-[11.5px] px-2 py-0.5 rounded-full ${active ? 'bg-[var(--coral)] text-white' : 'bg-[color:var(--ink)]/6 text-[color:var(--mid)]'}`}>
            {n}
          </span>
        )}
      </button>
    );
  };
  const allCats = CATEGORIES;

  /// Filtres promo + prix (colonne sur ordinateur, panneau sur téléphone).
  const filterPanel = (
    <div className="space-y-4">
      {promoCount > 0 && (
        <label className="flex items-center justify-between gap-3 cursor-pointer">
          <span className="inline-flex items-center gap-2 font-display text-[13.5px] text-[color:var(--ink)]">
            <Tag className="w-3.5 h-3.5 text-[var(--coral)]" /> En promo seulement
          </span>
          <input
            type="checkbox"
            checked={promoOnly}
            onChange={(e) => setPromoOnly(e.target.checked)}
            className="w-5 h-5 accent-[var(--coral)] cursor-pointer"
          />
        </label>
      )}
      {favorites.ids.length > 0 && (
        <label className="flex items-center justify-between gap-3 cursor-pointer">
          <span className="inline-flex items-center gap-2 font-display text-[13.5px] text-[color:var(--ink)]">
            <Heart className="w-3.5 h-3.5 fill-[var(--coral)] text-[var(--coral)]" /> Mes favoris
          </span>
          <input type="checkbox" checked={favOnly} onChange={(e) => setFavOnly(e.target.checked)} className="w-5 h-5 accent-[var(--coral)] cursor-pointer" />
        </label>
      )}
      <div>
        <p className="font-display text-[13.5px] text-[color:var(--ink)] mb-2">Prix (DA)</p>
        <div className="grid grid-cols-2 gap-2">
          <input className="field !h-10" inputMode="numeric" placeholder="Min" aria-label="Prix minimum" value={priceMin} onChange={(e) => setPriceMin(e.target.value.replace(/\D/g, ''))} />
          <input className="field !h-10" inputMode="numeric" placeholder="Max" aria-label="Prix maximum" value={priceMax} onChange={(e) => setPriceMax(e.target.value.replace(/\D/g, ''))} />
        </div>
      </div>
      {activeFilters > 0 && (
        <button type="button" onClick={resetFilters} className="text-[12.5px] font-medium text-[var(--coral-deep)] hover:underline cursor-pointer">
          Effacer les filtres
        </button>
      )}
    </div>
  );
  const viewSwitch = (
    <div className="inline-flex items-center p-1 rounded-full bg-[color:var(--surface)] border border-[color:var(--ink)]/10" role="group" aria-label="Affichage">
      {VIEWS.map(({ key, label, icon: Icon }) => (
        <button
          key={key}
          type="button"
          onClick={() => setView(key)}
          aria-pressed={view === key}
          aria-label={`Vue ${label}`}
          title={label}
          className={`w-9 h-9 rounded-full flex items-center justify-center transition-colors cursor-pointer ${
            view === key ? 'bg-[color:var(--sage-deep)] text-white' : 'text-[color:var(--mid)] hover:text-[color:var(--ink)]'
          }`}
        >
          <Icon className="w-4 h-4" />
        </button>
      ))}
    </div>
  );

  return (
    <>
    <section
      ref={sectionRef}
      id="boutique"
      className="m-compact scroll-mt-20 relative w-full max-w-[1320px] mx-auto py-12 sm:py-18 px-4 sm:px-10 overflow-x-clip"
    >
      {/* En-tête épuré domaine éclairage & appareillage */}
      <div className="flex flex-col lg:flex-row lg:items-end justify-between gap-4 sm:gap-6 pb-5 sm:pb-6 border-b border-[color:var(--ink)]/10">
        <div className="min-w-0">
          <p className="eyebrow mb-2">Éclairage &amp; appareillage</p>
          <h2 className="font-display font-semibold text-[clamp(24px,3.2vw,38px)] leading-[1.08] tracking-[-0.025em] text-[color:var(--ink)]">
            Boutique Lookman Elec
          </h2>
          <p className="mt-2 flex flex-wrap items-center gap-2 text-[12.5px] text-[color:var(--mid)]">
            {status === 'loading' ? (
              'Chargement du catalogue…'
            ) : status === 'error' ? (
              'Catalogue momentanément indisponible'
            ) : (
              <>
                <span className="rounded-full bg-[color:var(--surface)] border border-[color:var(--ink)]/10 px-2.5 py-1">{products.length} références</span>
                <span className="rounded-full bg-[color:var(--surface)] border border-[color:var(--ink)]/10 px-2.5 py-1">{CATEGORIES.length - 1} rayons</span>
                {promoCount > 0 && (
                  <button
                    type="button"
                    onClick={() => setPromoOnly((v) => !v)}
                    aria-pressed={promoOnly}
                    className={`inline-flex items-center gap-1.5 rounded-full font-semibold px-2.5 py-1 cursor-pointer transition-colors ${
                      promoOnly
                        ? 'bg-[var(--coral)] text-white'
                        : 'bg-[var(--coral-tint)] text-[var(--coral-deep)] hover:bg-[var(--coral)]/20'
                    }`}
                  >
                    {promoCount} en promo
                    {promoOnly && <X className="w-3 h-3" aria-hidden="true" />}
                  </button>
                )}
                {favorites.ids.length > 0 && (
                  <button
                    type="button"
                    onClick={() => setFavOnly((v) => !v)}
                    aria-pressed={favOnly}
                    className={`inline-flex items-center gap-1.5 rounded-full font-semibold px-2.5 py-1 cursor-pointer transition-colors ${
                      favOnly ? 'bg-[color:var(--sage-deep)] text-white' : 'bg-[color:var(--surface)] border border-[color:var(--ink)]/10 text-[color:var(--ink)] hover:border-[color:var(--sage-deep)]'
                    }`}
                  >
                    <Heart className={`w-3 h-3 ${favOnly ? 'fill-white' : 'fill-[var(--coral)] text-[var(--coral)]'}`} aria-hidden="true" />
                    {favorites.ids.length} favori{favorites.ids.length > 1 ? 's' : ''}
                    {favOnly && <X className="w-3 h-3" aria-hidden="true" />}
                  </button>
                )}
              </>
            )}
          </p>
        </div>

        {/* Barre de recherche & Dropdown de tri unifié (16px sur mobile anti-zoom iOS) */}
        <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2.5 w-full lg:w-auto min-w-0">
          <div className="relative flex-1 sm:w-64 min-w-0">
            <Search
              className="w-4 h-4 text-[color:var(--mid)]/70 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none"
              aria-hidden="true"
            />
            <input
              type="search"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Rechercher un luminaire…"
              aria-label="Rechercher dans le catalogue"
              className="w-full h-11 sm:h-10 pl-10 pr-9 rounded-full bg-[color:var(--surface)] border border-[color:var(--ink)]/12 font-body text-[16px] sm:text-[13.5px] text-[color:var(--ink)] placeholder:text-[color:var(--mid)]/65 focus:outline-none focus:border-[var(--coral)]"
            />
            {searchQuery && (
              <button
                type="button"
                onClick={() => setSearchQuery('')}
                aria-label="Effacer la recherche"
                className="w-7 h-7 rounded-full flex items-center justify-center text-[color:var(--mid)] hover:text-[color:var(--ink)] absolute right-2 top-1/2 -translate-y-1/2 cursor-pointer"
              >
                <X className="w-3.5 h-3.5" />
              </button>
            )}
          </div>

          {/* Dropdown personnalisé cohérent iOS / Android / Desktop */}
          <div ref={sortRef} className="relative shrink-0">
            <button
              type="button"
              onClick={() => setSortOpen((v) => !v)}
              aria-haspopup="listbox"
              aria-expanded={sortOpen}
              aria-label="Trier les pièces"
              className="w-full sm:w-[176px] h-11 sm:h-10 px-4 rounded-full bg-[color:var(--surface)] border border-[color:var(--ink)]/12 hover:border-[color:var(--sage-deep)]/50 font-display font-medium text-[13.5px] text-[color:var(--ink)] flex items-center justify-between gap-2 transition-colors cursor-pointer"
            >
              <span className="truncate">{currentSortLabel}</span>
              <ChevronDown
                className={`w-4 h-4 text-[color:var(--sage-deep)] shrink-0 transition-transform duration-200 ${
                  sortOpen ? 'rotate-180' : ''
                }`}
              />
            </button>

            <AnimatePresence>
              {sortOpen && (
                <motion.ul
                  role="listbox"
                  aria-label="Options de tri"
                  initial={{ opacity: 0, y: 6, scale: 0.98 }}
                  animate={{ opacity: 1, y: 0, scale: 1 }}
                  exit={{ opacity: 0, y: 4, scale: 0.98 }}
                  transition={{ duration: 0.16 }}
                  className="absolute left-0 sm:left-auto right-0 mt-2 z-30 w-full sm:w-[200px] p-1.5 rounded-2xl bg-[color:var(--surface)] border border-[color:var(--ink)]/12 shadow-[0_18px_40px_-14px_rgba(27,35,30,0.22)]"
                >
                  {SORT_OPTIONS.map((opt) => {
                    const active = sortOrder === opt.key;
                    return (
                      <li key={opt.key}>
                        <button
                          type="button"
                          role="option"
                          aria-selected={active}
                          onClick={() => {
                            setSortOrder(opt.key);
                            setSortOpen(false);
                          }}
                          className={`w-full px-3 py-2.5 rounded-xl text-left text-[13px] font-display flex items-center justify-between gap-2 transition-colors cursor-pointer ${
                            active
                              ? 'bg-[color:var(--sage-deep)] text-[color:var(--surface)] font-semibold'
                              : 'text-[color:var(--ink)] hover:bg-[color:var(--bg)]'
                          }`}
                        >
                          <span>{opt.label}</span>
                          {active && <Check className="w-3.5 h-3.5 shrink-0" />}
                        </button>
                      </li>
                    );
                  })}
                </motion.ul>
              )}
            </AnimatePresence>
          </div>
        </div>
      </div>

      {/* Rayons en pilules (téléphone, tablette) */}
      <div className="lg:hidden mt-4 sm:mt-6 min-w-0">
        <div className="flex sm:inline-flex items-center gap-1.5 p-1 rounded-full bg-[color:var(--surface)]/85 border border-[color:var(--ink)]/10 overflow-x-auto no-scrollbar max-w-full min-w-0">
          {allCats.map((cat) => catButton(cat, false))}
        </div>
        <div className="mt-3 flex items-center justify-between gap-3">
          <button
            type="button"
            onClick={() => setFiltersOpen((v) => !v)}
            aria-expanded={filtersOpen}
            className="inline-flex items-center gap-2 h-11 px-4 rounded-full bg-[color:var(--surface)] border border-[color:var(--ink)]/12 font-display text-[13px] font-semibold text-[color:var(--ink)] cursor-pointer"
          >
            <SlidersHorizontal className="w-4 h-4 text-[var(--coral)]" /> Filtres
            {activeFilters > 0 && <span className="tag-coral !py-0.5">{activeFilters}</span>}
          </button>
          {viewSwitch}
        </div>
        {filtersOpen && (
          <div className="mt-3 rounded-2xl border border-[color:var(--ink)]/10 bg-[color:var(--surface)] p-4">{filterPanel}</div>
        )}
      </div>

      {/* Ordinateur (2026-12-26) : colonne des rayons avec leurs nombres + grille */}
      <div className="mt-5 sm:mt-7 lg:grid lg:grid-cols-[232px_minmax(0,1fr)] lg:gap-8 items-start">
        <aside className="hidden lg:block sticky top-24 rounded-2xl border border-[color:var(--ink)]/10 bg-[color:var(--surface)] p-2.5">
          <p className="px-3 pt-1.5 pb-2 eyebrow">Rayons</p>
          <div className="space-y-0.5">{allCats.map((cat) => catButton(cat, true))}</div>
          <div className="mt-2 px-3 pt-3 pb-2 border-t border-[color:var(--ink)]/8">
            <p className="eyebrow mb-3">Filtres</p>
            {filterPanel}
          </div>
        </aside>

        <div className="min-w-0">
          <div className="hidden lg:flex items-center justify-between gap-3 mb-4">
            <span className="text-[13px] text-[color:var(--mid)]">
              {filtered.length} pièce{filtered.length > 1 ? 's' : ''} affichée{filtered.length > 1 ? 's' : ''}
            </span>
            {viewSwitch}
          </div>
          {filtered.length === 0 ? (
            <div className="panel-glass p-8 sm:p-10 text-center space-y-3">
              <p className="font-display font-semibold text-[17px] text-[color:var(--ink)]">Aucun luminaire trouvé</p>
              <button
                type="button"
                onClick={() => {
                  setSelectedCat('Tout');
                  setSearchQuery('');
                  resetFilters();
                }}
                className="btn-sage min-h-[44px]"
              >
                Tout afficher
              </button>
            </div>
          ) : groups ? (
            <div className="space-y-10 sm:space-y-12">
              {groups.map(([cat, list]) => (
                <div key={cat}>
                  <div className="flex items-baseline justify-between gap-3 border-b border-[color:var(--ink)]/10 pb-2.5">
                    <h3 className="border-l-[3px] border-[var(--coral)] pl-3 font-display font-semibold text-[19px] sm:text-[22px] tracking-[-0.015em] text-[color:var(--ink)] truncate">
                      {cat}
                    </h3>
                    <button
                      type="button"
                      onClick={() => setSelectedCat(cat)}
                      className="shrink-0 text-[13px] font-medium text-[color:var(--sage-deep)] hover:text-[var(--coral-deep)] cursor-pointer"
                    >
                      Tout voir ({list.length}) →
                    </button>
                  </div>
                  <div className={`mt-4 sm:mt-5 ${LAYOUT[view]}`}>{list.map(renderCard)}</div>
                </div>
              ))}
            </div>
          ) : (
            <div className={LAYOUT[view]}>{filtered.map(renderCard)}</div>
          )}
        </div>
      </div>
    </section>
      <QuickView
        product={preview}
        onClose={() => setPreview(null)}
        onBuy={(p) => {
          setPreview(null);
          onBuy(p);
        }}
        onOpen={(p) => {
          setPreview(null);
          onOpenProduct(p);
        }}
      />
    </>
  );
};
