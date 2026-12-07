import { useEffect, useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import { ArticlePage } from './components/ArticlePage';
import { CartDrawer, CartItem } from './components/CartDrawer';
import { ConceptPreviewSection } from './components/ConceptPreviewSection';
import { HeroUnmask } from './components/HeroUnmask';
import { ProductDetailPage } from './components/ProductDetailPage';
import { ShopSection } from './components/ShopSection';
import { RouteView, TopBar } from './components/TopBar';
import { TrendingCarousel } from './components/TrendingCarousel';
import { Product } from './data/catalog';
import { trackVisit, useCatalog } from './data/storefront';

/// Adresses partageables (2026-12-07) : chaque article a son lien
/// `/produit/<slug>`, à poster sur les réseaux ; Nginx renvoie index.html.
const HOME_TITLE = document.title;
const VIEWS: RouteView[] = ['home', 'boutique', 'journal', 'produit'];
function readUrl(): { view: RouteView; slug: string | null } {
  const [, first = '', second] = window.location.pathname.split('/');
  if (first === 'produit' && second) {
    return { view: 'produit', slug: decodeURIComponent(second) };
  }
  const view = VIEWS.includes(first as RouteView) ? (first as RouteView) : 'home';
  return { view: view === 'produit' ? 'home' : view, slug: null };
}
const urlFor = (view: RouteView, slug?: string) =>
  view === 'home'
    ? '/'
    : view === 'produit' && slug
      ? `/produit/${encodeURIComponent(slug)}`
      : `/${view}`;

export default function App() {
  const [view, setView] = useState<RouteView>(() => readUrl().view);
  const { products, settings, status } = useCatalog();
  const [chosenProduct, setActiveProduct] = useState<Product | null>(null);
  const [pendingSlug, setPendingSlug] = useState<string | null>(
    () => readUrl().slug,
  );
  // Le catalogue arrive du logiciel : sans choix, le premier produit.
  const activeProduct = chosenProduct ?? products[0] ?? null;
  const [cartOpen, setCartOpen] = useState(false);
  const [cart, setCart] = useState<CartItem[]>([]);

  const totalItems = cart.reduce((acc, it) => acc + it.qty, 0);

  const navigate = (next: RouteView, slug?: string) => {
    setView(next);
    const url = urlFor(next, slug);
    if (window.location.pathname !== url) window.history.pushState(null, '', url);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  // Lien d'un article ouvert directement : on l'affiche dès le catalogue reçu.
  useEffect(() => {
    if (!pendingSlug || status === 'loading') return;
    const found = products.find((p) => p.id === pendingSlug);
    setPendingSlug(null);
    if (found) {
      setActiveProduct(found);
      setView('produit');
      trackVisit(found.id);
    } else {
      setView('boutique');
      window.history.replaceState(null, '', '/boutique');
    }
  }, [pendingSlug, products, status]);

  // Précédent / Suivant du navigateur.
  useEffect(() => {
    const onPop = () => {
      const { view: v, slug } = readUrl();
      if (slug) setPendingSlug(slug);
      else setView(v);
    };
    window.addEventListener('popstate', onPop);
    return () => window.removeEventListener('popstate', onPop);
  }, []);

  // Titre de l'onglet : le nom de l'article ouvert.
  useEffect(() => {
    document.title =
      view === 'produit' && activeProduct
        ? `${activeProduct.name} · LOOKMAN ELEC`
        : HOME_TITLE;
  }, [view, activeProduct]);

  const scrollToSection = (id: string, fallbackRoute: RouteView) => {
    const el = document.getElementById(id);
    if (el) {
      el.scrollIntoView({ behavior: 'smooth' });
    } else {
      navigate(fallbackRoute);
    }
  };

  const addToCart = (product: Product, qty = 1, finish = 'Laiton brossé') => {
    setCart((prev) => {
      const idx = prev.findIndex(
        (it) => it.product.id === product.id && it.finish === finish
      );
      if (idx >= 0) {
        const next = [...prev];
        next[idx] = { ...next[idx], qty: Math.min(9, next[idx].qty + qty) };
        return next;
      }
      return [...prev, { product, finish, qty }];
    });
    setCartOpen(true);
  };

  const updateCartQty = (productId: string, finish: string, delta: number) => {
    setCart((prev) =>
      prev
        .map((it) =>
          it.product.id === productId && it.finish === finish
            ? { ...it, qty: it.qty + delta }
            : it
        )
        .filter((it) => it.qty > 0)
    );
  };

  const openProduct = (product: Product) => {
    setActiveProduct(product);
    trackVisit(product.id);
    navigate('produit', product.id);
  };

  return (
    <div className="min-h-screen w-full max-w-full overflow-x-clip flex flex-col bg-[#EAECE9] text-[#1B231E]">
      {(settings.announcement || settings.closed) && (
        <div
          role="status"
          className={`relative z-40 px-4 py-2 text-center text-[13px] font-medium ${
            settings.closed ? 'bg-[#B4533A] text-white' : 'bg-[#C29B52] text-[#1B231E]'
          }`}
        >
          {settings.closed
            ? settings.closedMessage ?? 'La boutique est fermée pour le moment.'
            : settings.announcement}
        </div>
      )}
      <TopBar
        activeView={view}
        onNavigate={navigate}
        cartCount={totalItems}
        onOpenCart={() => setCartOpen(true)}
      />

      <main className="flex-1 w-full max-w-full overflow-x-clip">
        {/* Accueil TOUJOURS monté (caché ailleurs) : l'animation du haut reste
            prête, l'image n'est pas rechargée à chaque retour. */}
        <div
          className={`w-full max-w-full overflow-x-clip ${view === 'home' ? 'anim-fade-in' : 'hidden'}`}
        >
            <HeroUnmask
              onExploreShop={() => scrollToSection('boutique', 'boutique')}
              onExploreConcept={() => scrollToSection('concept', 'journal')}
            />
            <TrendingCarousel onOpenProduct={openProduct} />
            <ShopSection
              onAddToCart={(p) => addToCart(p, 1, 'Laiton brossé')}
              onOpenProduct={openProduct}
            />
            <ConceptPreviewSection
              onOpenProduct={openProduct}
              onExploreShop={() => scrollToSection('boutique', 'boutique')}
            />
        </div>
        <AnimatePresence mode="wait">
          {view === 'boutique' && (
            <motion.div
              key="boutique"
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -8 }}
              transition={{ duration: 0.25, ease: [0.16, 1, 0.3, 1] }}
              className="pt-16 w-full max-w-full overflow-x-clip"
            >
              <ShopSection
                onAddToCart={(p) => addToCart(p, 1, 'Laiton brossé')}
                onOpenProduct={openProduct}
              />
            </motion.div>
          )}

          {view === 'journal' && (
            <motion.div
              key="journal"
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -8 }}
              transition={{ duration: 0.25, ease: [0.16, 1, 0.3, 1] }}
              className="pt-16 w-full max-w-full overflow-x-clip"
            >
              <ConceptPreviewSection
                onOpenProduct={openProduct}
                onExploreShop={() => navigate('boutique')}
              />
              <ArticlePage onGoShop={() => navigate('boutique')} />
            </motion.div>
          )}

          {view === 'produit' && activeProduct && (
            <motion.div
              key={`produit-${activeProduct.id}`}
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -8 }}
              transition={{ duration: 0.25, ease: [0.16, 1, 0.3, 1] }}
              className="w-full max-w-full overflow-x-clip"
            >
              <ProductDetailPage
                product={activeProduct}
                onSelectProduct={setActiveProduct}
                onAddToCart={addToCart}
                onBackToShop={() => navigate('boutique')}
              />
            </motion.div>
          )}
        </AnimatePresence>
      </main>

      <footer className="border-t border-[#1B231E]/10 bg-[#212B25] text-[#F4F6F4] px-5 sm:px-10 py-10 sm:py-12">
        <div className="mx-auto max-w-[1320px] flex flex-col sm:flex-row items-start sm:items-center justify-between gap-6">
          <div>
            <div className="flex items-center gap-2">
              <span className="inline-flex items-center gap-1" aria-hidden="true">
                <span className="w-2 h-2 rounded-full bg-[#74967F]" />
                <span className="w-2 h-2 rounded-full bg-[#DFC07C]" />
              </span>
              <p className="font-display font-semibold text-[15px] tracking-[0.06em] text-[#EEF1ED]">
                LOOKMAN ELEC
              </p>
            </div>
            <p className="mt-1.5 text-[12.5px] text-[#9BB4A3]">
              {[settings.address, settings.hours, settings.phone]
                .filter(Boolean)
                .join(' · ') || '12 rue des Fondeurs, Oran · Mar — Sam · 10 h — 19 h'}
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-5 text-[13px] font-display font-medium text-[#CBD7CE]">
            <button
              type="button"
              onClick={() => navigate('home')}
              className="hover:text-[#DFC07C] transition-colors cursor-pointer"
            >
              Accueil
            </button>
            <button
              type="button"
              onClick={() => navigate('boutique')}
              className="hover:text-[#DFC07C] transition-colors cursor-pointer"
            >
              Boutique
            </button>
            <button
              type="button"
              onClick={() => navigate('journal')}
              className="hover:text-[#DFC07C] transition-colors cursor-pointer"
            >
              En place
            </button>
            <button
              type="button"
              onClick={() => navigate('produit')}
              className="hover:text-[#DFC07C] transition-colors cursor-pointer"
            >
              Fiches
            </button>
          </div>
        </div>
      </footer>

      <CartDrawer
        open={cartOpen}
        items={cart}
        onClose={() => setCartOpen(false)}
        onUpdateQty={updateCartQty}
        onClearCart={() => setCart([])}
      />
    </div>
  );
}

