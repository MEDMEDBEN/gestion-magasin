import { useEffect, useRef, useState } from 'react';
import { ArticlePage } from './components/ArticlePage';
import { CartDrawer, CartItem } from './components/CartDrawer';
import { ConceptPreviewSection } from './components/ConceptPreviewSection';
import { HeroUnmask } from './components/HeroUnmask';
import { PageSectionView } from './components/PageSections';
import { ProductDetailPage } from './components/ProductDetailPage';
import { ShopSection } from './components/ShopSection';
import { RouteView, TopBar } from './components/TopBar';
import { TrendingCarousel } from './components/TrendingCarousel';
import { Product } from './data/catalog';
import { PageSection, trackVisit, useCatalog } from './data/storefront';

/// Adresses partageables (2026-12-07) : chaque article a son lien
/// `/produit/<slug>`, à poster sur les réseaux ; Nginx renvoie index.html.
const HOME_TITLE = document.title;
/// Mise en page d'origine, tant que rien n'est composé dans le logiciel.
const DEFAULT_LAYOUT = (['hero', 'trending', 'shop', 'concept'] as const).map(
  (type) => ({ id: type, type }) as PageSection,
);
/// Ajout au panier (2026-12-24) : la photo de l'article s'envole du point
/// touché jusqu'au bouton Panier, puis `done` (bulle « Terminez votre achat »).
function flyToCart(image: string, from: { x: number; y: number } | null, done: () => void) {
  const target = document.querySelector('[data-cart-target]')?.getBoundingClientRect();
  if (!from || !target || window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    done();
    return;
  }
  const size = 64;
  const img = document.createElement('img');
  img.src = image;
  img.alt = '';
  Object.assign(img.style, {
    position: 'fixed', left: '0', top: '0', width: `${size}px`, height: `${size}px`,
    objectFit: 'cover', borderRadius: '9999px', border: '2px solid #C29B52',
    boxShadow: '0 12px 28px -8px rgba(13,17,15,0.5)', background: '#fff',
    zIndex: '60', pointerEvents: 'none',
  });
  document.body.appendChild(img);
  const x0 = from.x - size / 2;
  const y0 = from.y - size / 2;
  const x1 = target.left + target.width / 2 - size / 2;
  const y1 = target.top + target.height / 2 - size / 2;
  const midY = Math.min(y0, y1) - 90;
  const anim = img.animate(
    [
      { transform: `translate(${x0}px, ${y0}px) scale(0.6)`, opacity: 0.9 },
      { transform: `translate(${(x0 + x1) / 2}px, ${midY}px) scale(1.1)`, opacity: 1, offset: 0.45 },
      { transform: `translate(${x1}px, ${y1}px) scale(0.25)`, opacity: 0.4 },
    ],
    { duration: 800, easing: 'cubic-bezier(0.45, 0, 0.25, 1)' },
  );
  anim.onfinish = () => {
    img.remove();
    done();
  };
}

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
  const [cartNudge, setCartNudge] = useState(0);
  // Dernier point touché : départ de l'envol vers le panier.
  const lastPoint = useRef<{ x: number; y: number } | null>(null);
  useEffect(() => {
    const onDown = (e: PointerEvent) => {
      lastPoint.current = { x: e.clientX, y: e.clientY };
    };
    window.addEventListener('pointerdown', onDown, true);
    return () => window.removeEventListener('pointerdown', onDown, true);
  }, []);

  const totalItems = cart.reduce((acc, it) => acc + it.qty, 0);

  // Vrai dès qu'on a navigué dans le site : « Retour » remonte l'historique.
  const navigatedInApp = useRef(false);
  const navigate = (next: RouteView, slug?: string) => {
    navigatedInApp.current = true;
    setView(next);
    const url = urlFor(next, slug);
    if (window.location.pathname !== url) window.history.pushState(null, '', url);
    window.scrollTo({ top: 0 });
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

  /// Bouton d'une zone : « boutique », « journal », « contact », « produit/<slug> ».
  const followLink = (link: string) => {
    if (link.startsWith('produit/')) {
      const found = products.find((p) => p.id === link.slice(8));
      if (found) openProduct(found);
    } else if (link === 'boutique') scrollToSection('boutique', 'boutique');
    else if (link === 'journal') navigate('journal');
    else if (link === 'contact') {
      (document.getElementById('contact') ?? document.querySelector('footer'))
        ?.scrollIntoView({ behavior: 'smooth' });
    }
  };

  const addToCart = (
    product: Product,
    qty = 1,
    finish = product.variants?.[0]?.name ?? '',
  ) => {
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
    flyToCart(product.image, lastPoint.current, () => setCartNudge(Date.now()));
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
        cartNudge={cartNudge}
        onOpenCart={() => setCartOpen(true)}
      />

      <main className="flex-1 w-full max-w-full overflow-x-clip">
        {/* Accueil TOUJOURS monté (caché ailleurs) : l'animation du haut reste
            prête, l'image n'est pas rechargée à chaque retour. */}
        <div
          className={`home-flow w-full max-w-full overflow-x-clip ${view === 'home' ? 'anim-fade-in' : 'hidden'}`}
        >
            {(settings.sections ?? DEFAULT_LAYOUT).map((section) => {
              switch (section.type) {
                case 'hero':
                  return (
                    <HeroUnmask
                      key={section.id}
                      onExploreShop={() => scrollToSection('boutique', 'boutique')}
                      onExploreConcept={() => scrollToSection('concept', 'journal')}
                    />
                  );
                case 'trending':
                  return <TrendingCarousel key={section.id} onOpenProduct={openProduct} />;
                case 'shop':
                  return (
                    <ShopSection
                      key={section.id}
                      onAddToCart={(p) => addToCart(p)}
                      onOpenProduct={openProduct}
                    />
                  );
                case 'concept':
                  return (
                    <ConceptPreviewSection
                      key={section.id}
                      onOpenProduct={openProduct}
                      onExploreShop={() => scrollToSection('boutique', 'boutique')}
                    />
                  );
                default:
                  return (
                    <PageSectionView
                      key={section.id}
                      section={section}
                      onOpenProduct={openProduct}
                      onAddToCart={(p) => addToCart(p)}
                      onLink={followLink}
                    />
                  );
              }
            })}
        </div>
          {view === 'boutique' && (
            <div
              className="anim-fade-in pt-16 w-full max-w-full overflow-x-clip"
            >
              <ShopSection
                onAddToCart={(p) => addToCart(p)}
                onOpenProduct={openProduct}
              />
            </div>
          )}

          {view === 'journal' && (
            <div
              className="anim-fade-in pt-16 w-full max-w-full overflow-x-clip"
            >
              <ConceptPreviewSection
                onOpenProduct={openProduct}
                onExploreShop={() => navigate('boutique')}
              />
              <ArticlePage onGoShop={() => navigate('boutique')} />
            </div>
          )}

          {view === 'produit' && activeProduct && (
            <div
              className="anim-fade-in w-full max-w-full overflow-x-clip"
            >
              <ProductDetailPage
                key={activeProduct.id}
                product={activeProduct}
                onSelectProduct={openProduct}
                onAddToCart={addToCart}
                onBackToShop={() => navigate('boutique')}
                onHome={() => navigate('home')}
                onBack={() =>
                  navigatedInApp.current ? window.history.back() : navigate('boutique')
                }
              />
            </div>
          )}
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

