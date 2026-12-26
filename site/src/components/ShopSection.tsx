import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Check, ChevronDown, Search, ShoppingBag, Tag, X } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import {
  CategoryKey,
  formatDA,
  Product,
} from '../data/catalog';
import { takePendingCategory, useCatalog } from '../data/storefront';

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

/// Filtre spécial « En promo » (2026-12-26) : les articles à prix barré.
const PROMOS = 'En promo';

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
    m.set(PROMOS, products.filter((p) => p.oldPrice).length);
    return m;
  }, [products]);
  const promoCount = counts.get(PROMOS) ?? 0;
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
      if (selectedCat === PROMOS) {
        if (!p.oldPrice) return false;
      } else if (selectedCat !== 'Tout' && p.category !== selectedCat) return false;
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
  }, [products, selectedCat, sortOrder, searchQuery]);

  // Boutique groupée par catégorie (réglage Vitrine), sur « Tout » sans recherche.
  const groups = useMemo(() => {
    if (!settings.shopGrouped || selectedCat !== 'Tout' || searchQuery.trim()) {
      return null;
    }
    const order = CATEGORIES.filter((c) => c !== 'Tout');
    return order
      .map((c) => [c, filtered.filter((p) => p.category === c)] as const)
      .filter(([, list]) => list.length > 0);
  }, [settings.shopGrouped, selectedCat, searchQuery, filtered, CATEGORIES]);

  const renderCard = (product: Product, idx: number) => (
    <motion.article
      key={product.id}
      layout
      initial={{ opacity: 0, y: 12 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, amount: 0.1 }}
      transition={{ duration: 0.28, delay: Math.min(idx * 0.03, 0.16), ease: [0.16, 1, 0.3, 1] }}
      className="group flex flex-col bg-[#F7F8F6] border border-[#1B231E]/10 rounded-2xl overflow-hidden shadow-[0_10px_28px_-16px_rgba(27,35,30,0.14)] transition-all duration-200 hover:-translate-y-1 hover:border-[var(--coral)]/45 hover:shadow-[0_20px_40px_-20px_rgba(27,35,30,0.24)] min-w-0"
    >
      <button
        type="button"
        onClick={() => onOpenProduct(product)}
        className="relative w-full overflow-hidden cursor-pointer text-left bg-white"
      >
        <img loading="lazy" decoding="async" src={product.image} alt={product.name} referrerPolicy="no-referrer" className="product-photo" />
        <span className="absolute top-2.5 left-2.5 flex flex-wrap gap-1.5">
          {product.promoPercent ? <span className="tag-coral">−{product.promoPercent} %</span> : null}
          {product.badges?.slice(0, 1).map((b) => (
            <span key={b} className="hidden sm:inline-flex rounded-full bg-[#1B231E]/80 px-2.5 py-1 text-[11px] font-semibold text-white">{b}</span>
          ))}
        </span>
      </button>

      <div className="flex-1 flex flex-col p-3 sm:p-4 min-w-0">
        <div className="flex items-center justify-between gap-2 text-[11px] text-[#536058] min-w-0">
          <span className="truncate uppercase tracking-[0.08em] text-[#4E6C58] font-medium">{product.category}</span>
          <span className="hidden sm:inline-flex items-center gap-1 shrink-0">
            {product.palette.map((hex, i) => (
              <span key={i} className="w-2.5 h-2.5 rounded-full border border-[#1B231E]/15" style={{ backgroundColor: hex }} aria-hidden="true" />
            ))}
          </span>
        </div>
        <button
          type="button"
          onClick={() => onOpenProduct(product)}
          className="mt-1 font-display text-[14px] sm:text-[16px] leading-snug font-semibold text-[#1B231E] hover:text-[#4E6C58] transition-colors text-left cursor-pointer line-clamp-2"
        >
          {product.name}
        </button>
        <p className="hidden sm:block mt-1 text-[12.5px] leading-[1.45] text-[#536058] line-clamp-2">{product.summary}</p>

        <div className="mt-auto pt-3 flex items-end justify-between gap-2">
          <span className="num-soft text-[15px] sm:text-[17px] text-[#1B231E] leading-tight">
            {formatDA(product.price)}
            {product.oldPrice ? (
              <span className="block text-[11.5px] font-normal text-[#536058]/70 line-through">{formatDA(product.oldPrice)}</span>
            ) : null}
          </span>
          <button
            type="button"
            onClick={() => onBuy(product)}
            aria-label={`Acheter ${product.name}`}
            className="btn-coral shrink-0 !px-3 sm:!px-4 !py-2 !text-[12px]"
          >
            <ShoppingBag className="w-3.5 h-3.5" /> Acheter
          </button>
        </div>
      </div>
    </motion.article>
  );

  /// Un rayon : pilule (téléphone) ou ligne de la colonne (ordinateur).
  const catButton = (cat: string, side: boolean) => {
    const active = selectedCat === cat;
    const n = counts.get(cat) ?? 0;
    return (
      <button
        key={cat}
        type="button"
        onClick={() => setSelectedCat(cat)}
        aria-pressed={active}
        className={
          side
            ? `w-full flex items-center justify-between gap-2 px-3 py-2.5 rounded-xl text-left font-display text-[13.5px] transition-colors cursor-pointer ${
                active ? 'bg-[#1B231E] text-white font-semibold' : 'text-[#1B231E] hover:bg-[#EAECE9]'
              }`
            : `relative px-4 min-h-[38px] rounded-full font-display text-[12.5px] font-medium transition-colors duration-150 cursor-pointer whitespace-nowrap shrink-0 ${
                active ? 'bg-[#1B231E] text-[#F7F8F6]' : 'text-[#536058] hover:text-[#1B231E]'
              }`
        }
      >
        <span className="inline-flex items-center gap-2 min-w-0">
          {cat === PROMOS && <Tag className={`w-3.5 h-3.5 shrink-0 ${active ? 'text-white' : 'text-[var(--coral)]'}`} />}
          <span className="truncate">{cat}</span>
        </span>
        {side && (
          <span className={`num-soft text-[11.5px] px-2 py-0.5 rounded-full ${active ? 'bg-[var(--coral)] text-white' : 'bg-[#1B231E]/6 text-[#536058]'}`}>
            {n}
          </span>
        )}
      </button>
    );
  };
  const allCats = promoCount ? [...CATEGORIES, PROMOS] : CATEGORIES;

  return (
    <section
      ref={sectionRef}
      id="boutique"
      className="scroll-mt-20 relative w-full max-w-[1320px] mx-auto py-12 sm:py-18 px-4 sm:px-10 overflow-x-clip"
    >
      {/* En-tête épuré domaine éclairage & appareillage */}
      <div className="flex flex-col lg:flex-row lg:items-end justify-between gap-4 sm:gap-6 pb-5 sm:pb-6 border-b border-[#1B231E]/10">
        <div className="min-w-0">
          <p className="eyebrow mb-2">Éclairage &amp; appareillage</p>
          <h2 className="font-display font-semibold text-[clamp(24px,3.2vw,38px)] leading-[1.08] tracking-[-0.025em] text-[#1B231E]">
            Boutique Lookman Elec
          </h2>
          <p className="mt-2 flex flex-wrap items-center gap-2 text-[12.5px] text-[#536058]">
            {status === 'loading' ? (
              'Chargement du catalogue…'
            ) : status === 'error' ? (
              'Catalogue momentanément indisponible'
            ) : (
              <>
                <span className="rounded-full bg-[#F7F8F6] border border-[#1B231E]/10 px-2.5 py-1">{products.length} références</span>
                <span className="rounded-full bg-[#F7F8F6] border border-[#1B231E]/10 px-2.5 py-1">{CATEGORIES.length - 1} rayons</span>
                {promoCount > 0 && (
                  <button type="button" onClick={() => setSelectedCat(PROMOS)} className="rounded-full bg-[var(--coral-tint)] text-[var(--coral-deep)] font-semibold px-2.5 py-1 cursor-pointer">
                    {promoCount} en promo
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
              className="w-4 h-4 text-[#536058]/70 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none"
              aria-hidden="true"
            />
            <input
              type="search"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Rechercher un luminaire…"
              aria-label="Rechercher dans le catalogue"
              className="w-full h-11 sm:h-10 pl-10 pr-9 rounded-full bg-[#F7F8F6] border border-[#1B231E]/12 font-body text-[16px] sm:text-[13.5px] text-[#1B231E] placeholder:text-[#536058]/65 focus:outline-none focus:border-[var(--coral)]"
            />
            {searchQuery && (
              <button
                type="button"
                onClick={() => setSearchQuery('')}
                aria-label="Effacer la recherche"
                className="w-7 h-7 rounded-full flex items-center justify-center text-[#536058] hover:text-[#1B231E] absolute right-2 top-1/2 -translate-y-1/2 cursor-pointer"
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
              className="w-full sm:w-[176px] h-11 sm:h-10 px-4 rounded-full bg-[#F7F8F6] border border-[#1B231E]/12 hover:border-[#4E6C58]/50 font-display font-medium text-[13.5px] text-[#1B231E] flex items-center justify-between gap-2 transition-colors cursor-pointer"
            >
              <span className="truncate">{currentSortLabel}</span>
              <ChevronDown
                className={`w-4 h-4 text-[#4E6C58] shrink-0 transition-transform duration-200 ${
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
                  className="absolute left-0 sm:left-auto right-0 mt-2 z-30 w-full sm:w-[200px] p-1.5 rounded-2xl bg-[#F7F8F6] border border-[#1B231E]/12 shadow-[0_18px_40px_-14px_rgba(27,35,30,0.22)]"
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
                              ? 'bg-[#1B231E] text-[#F7F8F6] font-semibold'
                              : 'text-[#1B231E] hover:bg-[#EAECE9]'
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
      <div className="lg:hidden mt-4 sm:mt-6 flex items-center justify-between gap-4 min-w-0">
        <div className="flex sm:inline-flex items-center gap-1.5 p-1 rounded-full bg-[#F7F8F6]/85 border border-[#1B231E]/10 overflow-x-auto no-scrollbar max-w-full min-w-0">
          {allCats.map((cat) => catButton(cat, false))}
        </div>
        <span className="hidden sm:inline num-soft text-[13px] text-[#536058] shrink-0">
          {filtered.length} pièce{filtered.length > 1 ? 's' : ''}
        </span>
      </div>

      {/* Ordinateur (2026-12-26) : colonne des rayons avec leurs nombres + grille */}
      <div className="mt-5 sm:mt-7 lg:grid lg:grid-cols-[232px_minmax(0,1fr)] lg:gap-8 items-start">
        <aside className="hidden lg:block sticky top-24 rounded-2xl border border-[#1B231E]/10 bg-[#F7F8F6] p-2.5">
          <p className="px-3 pt-1.5 pb-2 eyebrow">Rayons</p>
          <div className="space-y-0.5">{allCats.map((cat) => catButton(cat, true))}</div>
          <p className="mt-2 px-3 py-2 border-t border-[#1B231E]/8 text-[12px] text-[#536058]">
            {filtered.length} pièce{filtered.length > 1 ? 's' : ''} affichée{filtered.length > 1 ? 's' : ''}
          </p>
        </aside>

        <div className="min-w-0">
          {filtered.length === 0 ? (
            <div className="panel-glass p-8 sm:p-10 text-center space-y-3">
              <p className="font-display font-semibold text-[17px] text-[#1B231E]">Aucun luminaire trouvé</p>
              <button
                type="button"
                onClick={() => {
                  setSelectedCat('Tout');
                  setSearchQuery('');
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
                  <div className="flex items-baseline justify-between gap-3 border-b border-[#1B231E]/10 pb-2.5">
                    <h3 className="border-l-[3px] border-[var(--coral)] pl-3 font-display font-semibold text-[19px] sm:text-[22px] tracking-[-0.015em] text-[#1B231E] truncate">
                      {cat}
                    </h3>
                    <button
                      type="button"
                      onClick={() => setSelectedCat(cat)}
                      className="shrink-0 text-[13px] font-medium text-[#4E6C58] hover:text-[var(--coral-deep)] cursor-pointer"
                    >
                      Tout voir ({list.length}) →
                    </button>
                  </div>
                  <div className="mt-4 sm:mt-5 grid grid-cols-2 lg:grid-cols-3 gap-3 sm:gap-5">{list.map(renderCard)}</div>
                </div>
              ))}
            </div>
          ) : (
            <div className="grid grid-cols-2 lg:grid-cols-3 gap-3 sm:gap-5">{filtered.map(renderCard)}</div>
          )}
        </div>
      </div>
    </section>
  );
};
