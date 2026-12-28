import React, { useEffect, useRef, useState } from 'react';
import { ArticlePage } from './components/ArticlePage';
import { ConceptPreviewSection } from './components/ConceptPreviewSection';
import { HeroUnmask } from './components/HeroUnmask';
import { PageSectionView } from './components/PageSections';
import { ProductDetailPage } from './components/ProductDetailPage';
import { ServiceStrip } from './components/ServiceStrip';
import { ShopSection } from './components/ShopSection';
import { SiteFooter } from './components/SiteFooter';
import { RouteView, TopBar } from './components/TopBar';
import { TrendingCarousel } from './components/TrendingCarousel';
import { Product } from './data/catalog';
import { categorySlug, PageSection, showCategory, trackVisit, useCatalog } from './data/storefront';

/// Adresses partageables (2026-12-07) : chaque article a son lien
/// `/produit/<slug>`, à poster sur les réseaux ; Nginx renvoie index.html.
const HOME_TITLE = document.title;
/// Mise en page d'origine, tant que rien n'est composé dans le logiciel.
const DEFAULT_LAYOUT = (['hero', 'trending', 'shop', 'concept'] as const).map(
  (type) => ({ id: type, type }) as PageSection,
);
const VIEWS: RouteView[] = ['home', 'boutique', 'journal', 'produit'];
function readUrl(): { view: RouteView; slug: string | null; cat: string | null } {
  const [, first = '', second] = window.location.pathname.split('/');
  if (first === 'produit' && second) {
    return { view: 'produit', slug: decodeURIComponent(second), cat: null };
  }
  // Lien d'une catégorie (pubs, 2026-12-28) : /boutique/<catégorie>.
  if (first === 'boutique' && second) {
    return { view: 'boutique', slug: null, cat: decodeURIComponent(second) };
  }
  const view = VIEWS.includes(first as RouteView) ? (first as RouteView) : 'home';
  return { view: view === 'produit' ? 'home' : view, slug: null, cat: null };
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
  const [pendingCat, setPendingCat] = useState<string | null>(
    () => readUrl().cat,
  );
  // Le catalogue arrive du logiciel : sans choix, le premier produit.
  const activeProduct = chosenProduct ?? products[0] ?? null;
  // Achat direct (2026-12-26) : « Acheter » ouvre la fiche, formulaire déplié.
  const [buyIntent, setBuyIntent] = useState(false);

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
      setBuyIntent(false);
      setActiveProduct(found);
      setView('produit');
      trackVisit(found.id);
    } else {
      setView('boutique');
      window.history.replaceState(null, '', '/boutique');
    }
  }, [pendingSlug, products, status]);

  // Lien d'une catégorie : la boutique s'ouvre filtrée, dès le catalogue reçu.
  useEffect(() => {
    if (!pendingCat || status === 'loading') return;
    setPendingCat(null);
    const name = products
      .map((p) => String(p.category))
      .find((c) => categorySlug(c) === pendingCat);
    if (name) showCategory(name);
  }, [pendingCat, products, status]);

  // Précédent / Suivant du navigateur.
  useEffect(() => {
    const onPop = () => {
      const { view: v, slug, cat } = readUrl();
      if (slug) setPendingSlug(slug);
      else setView(v);
      if (cat) setPendingCat(cat);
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

  const openProduct = (product: Product, buy = false) => {
    setBuyIntent(buy);
    setActiveProduct(product);
    trackVisit(product.id);
    navigate('produit', product.id);
  };

  return (
    <div className="min-h-screen w-full max-w-full overflow-x-clip flex flex-col bg-[color:var(--bg)] text-[color:var(--ink)]">
      {(settings.announcement || settings.closed) && (
        <div
          role="status"
          className={`relative z-40 px-4 py-2 text-center text-[13px] font-medium ${
            settings.closed ? 'bg-[#B4533A] text-white' : 'bg-[color:var(--gold)] text-[color:var(--ink)]'
          }`}
        >
          {settings.closed
            ? settings.closedMessage ?? 'La boutique est fermée pour le moment.'
            : settings.announcement}
        </div>
      )}
      <TopBar activeView={view} onNavigate={navigate} />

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
                    <React.Fragment key={section.id}>
                      <HeroUnmask
                        onExploreShop={() => scrollToSection('boutique', 'boutique')}
                        onExploreConcept={() => scrollToSection('concept', 'journal')}
                      />
                      <ServiceStrip />
                    </React.Fragment>
                  );
                case 'trending':
                  return <TrendingCarousel key={section.id} onOpenProduct={openProduct} />;
                case 'shop':
                  return (
                    <ShopSection
                      key={section.id}
                      onBuy={(p) => openProduct(p, true)}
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
                      onBuy={(p) => openProduct(p, true)}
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
                onBuy={(p) => openProduct(p, true)}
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
                onSelectProduct={(p) => openProduct(p)}
                startBuying={buyIntent}
                onBackToShop={() => navigate('boutique')}
                onHome={() => navigate('home')}
                onBack={() =>
                  navigatedInApp.current ? window.history.back() : navigate('boutique')
                }
              />
            </div>
          )}
      </main>

      <SiteFooter settings={settings} products={products} onNavigate={navigate} onOpenProduct={openProduct} />
    </div>
  );
}

