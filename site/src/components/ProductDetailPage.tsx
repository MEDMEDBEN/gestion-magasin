import React, { useEffect, useMemo, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import {
  ArrowLeft,
  Banknote,
  Check,
  ChevronLeft,
  ChevronRight,
  ChevronDown,
  House,
  MapPin,
  MessageCircle,
  Phone,
  PhoneCall,
  Share2,
  ShoppingBag,
  Store,
  Truck,
  X,
  ZoomIn,
} from 'lucide-react';
import { formatDA, Product } from '../data/catalog';
import { showCategory, useCatalog } from '../data/storefront';
import { OrderForm } from './OrderForm';

interface ProductDetailPageProps {
  product: Product;
  onSelectProduct: (p: Product) => void;
  /// Arrivé par un bouton « Acheter » : le formulaire s'ouvre tout de suite.
  startBuying?: boolean;
  onBackToShop: () => void;
  onHome: () => void;
  onBack: () => void;
}

/// FICHE PRODUIT = LANDING PAGE (2026-12-26, demande MEDMEDBEN) : chaque
/// article a sa page complète et partageable (/produit/<slug>) où l'on peut
/// acheter directement, sans panier. Plus compacte : achat, points clés et
/// fiche technique tiennent en haut ; puis confiance, étapes, suggestions.
/// Tout vient de la fiche du logiciel : rien n'est affiché s'il n'est pas rempli.
export const ProductDetailPage: React.FC<ProductDetailPageProps> = ({
  product,
  onSelectProduct,
  startBuying = false,
  onBackToShop,
  onHome,
  onBack,
}) => {
  const [qty, setQty] = useState(1);
  const [copied, setCopied] = useState(false);
  const [zoom, setZoom] = useState(false);
  const [buying, setBuying] = useState(startBuying);
  const buyRef = useRef<HTMLDivElement>(null);
  const { products, settings } = useCatalog();
  const variants = product.variants ?? [];
  const [variantIdx, setVariantIdx] = useState(0);
  const variant = variants[variantIdx];
  const gallery = product.images?.length ? product.images : product.image ? [product.image] : [];
  const [shown, setShown] = useState<string | null>(null);
  // Photo : celle choisie, sinon celle de la couleur, sinon la principale.
  const photo = shown ?? variant?.image ?? gallery[0] ?? '';
  const photoIdx = Math.max(0, gallery.indexOf(photo));
  const step = (d: number) => gallery.length > 1 && setShown(gallery[(photoIdx + d + gallery.length) % gallery.length]);
  const description =
    product.articleExcerpt && product.articleExcerpt !== product.summary ? product.articleExcerpt : '';
  const wa = settings.whatsapp?.replace(/[^\d]/g, '').replace(/^0/, '213');
  const phone = settings.phone ?? settings.whatsapp;
  const saving = product.oldPrice ? product.oldPrice - product.price : 0;
  const highlights = product.metrics.slice(0, 4);

  // Suggestions : associés choisis dans le logiciel, puis même catégorie, puis le reste.
  const suggestions = useMemo(() => {
    const byId = new Map(products.map((p) => [p.id, p]));
    const list = [
      ...(product.related ?? []).map((id) => byId.get(id)),
      ...products.filter((p) => p.category === product.category),
      ...products,
    ].filter((p): p is Product => !!p && p.id !== product.id);
    return [...new Map(list.map((p) => [p.id, p])).values()].slice(0, 12);
  }, [products, product]);

  // Fiche technique : les caractéristiques saisies, plus catégorie et couleurs.
  const specs = [
    { label: 'Catégorie', value: String(product.category) },
    ...(variants.length ? [{ label: 'Couleurs disponibles', value: variants.map((v) => v.name).join(', ') }] : []),
    ...product.metrics,
  ];

  useEffect(() => {
    if (startBuying) buyRef.current?.scrollIntoView({ block: 'center' });
  }, [startBuying]);

  /// « Acheter » de n'importe où sur la page : ouvre le formulaire et y amène.
  const openBuy = () => {
    setBuying(true);
    requestAnimationFrame(() => buyRef.current?.scrollIntoView({ behavior: 'smooth', block: 'center' }));
  };

  const share = async () => {
    const url = window.location.href;
    try {
      if (navigator.share) await navigator.share({ title: product.name, url });
      else {
        await navigator.clipboard.writeText(url);
        setCopied(true);
        setTimeout(() => setCopied(false), 1800);
      }
    } catch {
      // Partage annulé : rien à faire.
    }
  };
  const waOrder = wa
    ? `https://wa.me/${wa}?text=${encodeURIComponent(
        `Bonjour, je souhaite commander : ${product.name}${variant ? ` (${variant.name})` : ''} × ${qty} — ${window.location.href}`,
      )}`
    : null;

  return (
    <div className="pt-20 sm:pt-24 pb-28 lg:pb-20 w-full overflow-x-clip">
      <div className="px-4 sm:px-10 mx-auto max-w-[1320px] w-full">
        {/* Navigation : retour, fil d'Ariane, Accueil et Boutique à portée de main */}
        <div className="mb-4 sm:mb-6 flex flex-wrap items-center justify-between gap-3 min-w-0">
          <div className="flex items-center gap-3 min-w-0">
            <button
              type="button"
              onClick={onBack}
              className="inline-flex items-center gap-1.5 shrink-0 h-10 pl-3 pr-4 rounded-full bg-[#F7F8F6] border border-[#1B231E]/12 text-[13px] font-display font-semibold text-[#1B231E] hover:border-[var(--coral)] active:scale-95 transition cursor-pointer"
            >
              <ArrowLeft className="w-4 h-4" /> Retour
            </button>
            <nav aria-label="Fil d'Ariane" className="hidden sm:flex items-center gap-2 text-[12.5px] text-[#536058] min-w-0 overflow-hidden">
              <button type="button" onClick={onHome} className="hover:text-[#4E6C58] cursor-pointer shrink-0 py-1">Accueil</button>
              <ChevronRight className="w-3.5 h-3.5 shrink-0 text-[#C29B52]" />
              <button type="button" onClick={onBackToShop} className="hover:text-[#4E6C58] cursor-pointer shrink-0 py-1">Boutique</button>
              <ChevronRight className="w-3.5 h-3.5 shrink-0 text-[#C29B52]" />
              <button
                type="button"
                onClick={() => {
                  showCategory(String(product.category));
                  onBackToShop();
                }}
                className="hover:text-[#4E6C58] cursor-pointer shrink-0 py-1"
              >
                {product.category}
              </button>
              <ChevronRight className="w-3.5 h-3.5 shrink-0 text-[#C29B52]" />
              <span className="text-[#1B231E] font-medium truncate">{product.name}</span>
            </nav>
          </div>
          <div className="hidden md:flex items-center gap-2 shrink-0">
            <NavPill icon={House} label="Accueil" onClick={onHome} />
            <NavPill icon={Store} label="Boutique" onClick={onBackToShop} />
          </div>
        </div>

        {/* 1 · Haut de page : galerie + achat */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 sm:gap-8 lg:gap-12 items-start">
          <div className="lg:col-span-7 min-w-0">
            <div className="flex flex-col-reverse md:flex-row gap-3">
              {gallery.length > 1 && (
                <div className="flex md:flex-col gap-2 overflow-x-auto md:overflow-y-auto md:max-h-[540px] pb-1 md:pb-0 md:w-[76px] shrink-0">
                  {gallery.map((src) => (
                    <button
                      key={src}
                      type="button"
                      onClick={() => setShown(src)}
                      aria-label="Voir cette photo"
                      className={`shrink-0 w-[72px] h-[72px] rounded-xl overflow-hidden border-2 bg-white cursor-pointer transition ${
                        photo === src ? 'border-[var(--coral)]' : 'border-[#1B231E]/8 opacity-70 hover:opacity-100'
                      }`}
                    >
                      <img src={src} alt="" loading="lazy" referrerPolicy="no-referrer" className="product-photo-fit" />
                    </button>
                  ))}
                </div>
              )}
              <div className="group relative flex-1 min-w-0 rounded-3xl overflow-hidden border border-[#1B231E]/10 bg-white shadow-[0_18px_44px_-22px_rgba(27,35,30,0.22)]">
                {photo && (
                  <button type="button" onClick={() => setZoom(true)} className="block w-full cursor-zoom-in" aria-label="Agrandir la photo">
                    <img src={photo} alt={product.name} referrerPolicy="no-referrer" className="product-photo" />
                  </button>
                )}
                <div className="absolute top-3 left-3 flex flex-wrap gap-1.5 pointer-events-none">
                  {product.promoPercent ? <span className="tag-coral">−{product.promoPercent} %</span> : null}
                  {product.badges?.map((b) => (
                    <span key={b} className="rounded-full bg-[#F7F8F6]/95 px-2.5 py-1 text-[11.5px] font-semibold text-[#4E6C58]">{b}</span>
                  ))}
                </div>
                {photo && (
                  <span className="absolute bottom-3 right-3 inline-flex items-center gap-1.5 rounded-full bg-[#1B231E]/70 px-3 py-1.5 text-[11.5px] text-white pointer-events-none">
                    <ZoomIn className="w-3.5 h-3.5" />
                    {gallery.length > 1 ? `${photoIdx + 1} / ${gallery.length}` : 'Agrandir'}
                  </span>
                )}
                {gallery.length > 1 && (
                  <>
                    <ArrowButton side="left" onClick={() => step(-1)} />
                    <ArrowButton side="right" onClick={() => step(1)} />
                  </>
                )}
              </div>
            </div>
          </div>

          {/* Bloc d'achat */}
          <div className="lg:col-span-5 lg:sticky lg:top-24 min-w-0">
            <p className="eyebrow">{product.category}</p>
            <h1 className="mt-2 font-display font-semibold text-[clamp(25px,2.8vw,36px)] leading-[1.08] tracking-[-0.025em] text-[#1B231E] break-words">
              {product.name}
            </h1>
            {product.summary && (
              <p className="mt-2.5 text-[14.5px] leading-[1.6] text-[#3E4A43]">{product.summary}</p>
            )}

            <div className="mt-4 flex flex-wrap items-center gap-x-3 gap-y-1.5">
              <span className="num-soft text-[30px] sm:text-[34px] leading-none text-[#1B231E]">{formatDA(product.price)}</span>
              {product.oldPrice ? (
                <span className="text-[16px] text-[#536058]/70 line-through">{formatDA(product.oldPrice)}</span>
              ) : null}
              {saving > 0 && (
                <span className="rounded-full bg-[var(--coral-tint)] px-2.5 py-1 text-[12px] font-semibold text-[var(--coral-deep)]">
                  − {formatDA(saving)}
                </span>
              )}
            </div>

            {/* Points clés : les premières caractéristiques, en tuiles compactes */}
            {highlights.length > 0 && (
              <dl className="mt-4 grid grid-cols-2 gap-2">
                {highlights.map((m, i) => (
                  <div key={`${m.label}-${i}`} className="rounded-xl border border-[#1B231E]/8 bg-white px-3 py-2.5 min-w-0">
                    <dt className="text-[11px] text-[#536058] truncate">{m.label}</dt>
                    <dd className="mt-0.5 font-display text-[14px] font-semibold text-[#1B231E] truncate">{m.value}</dd>
                  </div>
                ))}
              </dl>
            )}

            {variants.length > 0 && !buying && (
              <p className="mt-3 flex items-center gap-2 text-[12.5px] text-[#536058]">
                <span className="inline-flex -space-x-1">
                  {variants.slice(0, 5).map((v) => (
                    <span key={v.name} className="w-4 h-4 rounded-full border-2 border-[#EAECE9]" style={{ backgroundColor: v.hex }} aria-hidden="true" />
                  ))}
                </span>
                {variants.length} couleur{variants.length > 1 ? 's' : ''} au choix
              </p>
            )}

            <div ref={buyRef} className="mt-5 scroll-mt-28">
              <button
                type="button"
                onClick={() => (buying ? setBuying(false) : openBuy())}
                aria-expanded={buying}
                className="btn-coral w-full min-h-[52px] text-[15px]"
              >
                <ShoppingBag className="w-4 h-4" />
                Acheter maintenant
                <ChevronDown className={`w-4 h-4 transition-transform ${buying ? 'rotate-180' : ''}`} />
              </button>
              <AnimatePresence initial={false}>
                {buying && (
                  <motion.div
                    initial={{ height: 0, opacity: 0 }}
                    animate={{ height: 'auto', opacity: 1 }}
                    exit={{ height: 0, opacity: 0 }}
                    transition={{ duration: 0.28, ease: [0.16, 1, 0.3, 1] }}
                    className="overflow-hidden"
                  >
                    <div className="pt-3">
                      <OrderForm
                        product={product}
                        variantIdx={variantIdx}
                        onVariant={(i) => {
                          setVariantIdx(i);
                          setShown(null);
                        }}
                        qty={qty}
                        onQty={setQty}
                      />
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>
            </div>

            <div className="mt-2.5 grid grid-cols-2 gap-2">
              {waOrder ? (
                <a href={waOrder} target="_blank" rel="noopener noreferrer" className="inline-flex items-center justify-center gap-2 h-10 rounded-full bg-[#1F8A4C] text-white text-[12.5px] font-display font-semibold hover:bg-[#19733F] transition">
                  <MessageCircle className="w-4 h-4" /> WhatsApp
                </a>
              ) : (
                <button type="button" onClick={onBackToShop} className="inline-flex items-center justify-center gap-2 h-10 rounded-full border border-[#1B231E]/14 bg-white text-[12.5px] font-display font-semibold text-[#1B231E] hover:border-[#4E6C58] transition cursor-pointer">
                  <Store className="w-4 h-4" /> Voir la boutique
                </button>
              )}
              <button type="button" onClick={share} className="inline-flex items-center justify-center gap-2 h-10 rounded-full border border-[#1B231E]/14 bg-white text-[12.5px] font-display font-semibold text-[#1B231E] hover:border-[#4E6C58] transition cursor-pointer">
                {copied ? <Check className="w-4 h-4 text-[#4E6C58]" /> : <Share2 className="w-4 h-4" />}
                {copied ? 'Lien copié' : 'Partager'}
              </button>
            </div>

            {/* Engagements en une ligne */}
            <ul className="mt-4 grid grid-cols-3 gap-2 text-center">
              <Pledge icon={Banknote} text="Paiement à la livraison" />
              <Pledge
                icon={Truck}
                text={settings.freeShippingFrom ? `Livraison offerte dès ${formatDA(settings.freeShippingFrom)}` : 'Livraison à domicile'}
              />
              <Pledge icon={PhoneCall} text="Appel de confirmation" />
            </ul>
          </div>
        </div>

        {/* 2 · Présentation + fiche technique, dans une seule carte */}
        <section className="mt-12 sm:mt-16 rounded-3xl border border-[#1B231E]/10 bg-white overflow-hidden grid grid-cols-1 lg:grid-cols-2">
          {(description || product.summary) && (
            <div className="p-5 sm:p-8 border-b lg:border-b-0 lg:border-r border-[#1B231E]/8">
              <p className="eyebrow">Présentation</p>
              <h2 className="mt-2 font-display text-[21px] sm:text-[24px] font-semibold text-[#1B231E]">Pourquoi le choisir</h2>
              <p className="mt-3 text-[14.5px] leading-[1.7] text-[#3E4A43] whitespace-pre-line break-words">
                {description || product.summary}
              </p>
            </div>
          )}
          <div className={`p-5 sm:p-8 ${description || product.summary ? '' : 'lg:col-span-2'}`}>
            <p className="eyebrow">Caractéristiques</p>
            <h2 className="mt-2 font-display text-[21px] sm:text-[24px] font-semibold text-[#1B231E]">Fiche technique</h2>
            <dl className="mt-3 divide-y divide-[#1B231E]/8">
              {specs.map((m, i) => (
                <div key={`${m.label}-${i}`} className="grid grid-cols-[minmax(0,2fr)_minmax(0,3fr)] gap-4 py-2.5">
                  <dt className="text-[13.5px] text-[#536058]">{m.label}</dt>
                  <dd className="text-[14px] font-medium text-[#1B231E] break-words">{m.value}</dd>
                </div>
              ))}
            </dl>
          </div>
        </section>

        {/* 3 · Comment commander : trois étapes, puis rappel d'achat */}
        <section className="mt-6 sm:mt-8 rounded-3xl bg-[#1B231E] text-[#F4F6F4] p-5 sm:p-8 grid grid-cols-1 lg:grid-cols-12 gap-6 lg:gap-10 items-center">
          <div className="lg:col-span-7">
            <p className="eyebrow !text-[#DFC07C]">Commande simple</p>
            <ol className="mt-4 grid grid-cols-1 sm:grid-cols-3 gap-3">
              {[
                ['Choisissez', 'Couleur et quantité'],
                ['Vos coordonnées', 'Nom, téléphone, wilaya'],
                ['On vous appelle', 'Pour confirmer, puis livraison'],
              ].map(([t, d], i) => (
                <li key={t} className="rounded-2xl bg-white/5 border border-white/10 p-3.5">
                  <span className="num-soft text-[13px] text-[var(--coral)]">0{i + 1}</span>
                  <p className="mt-1 font-display font-semibold text-[15px]">{t}</p>
                  <p className="text-[12.5px] text-[#CBD7CE]">{d}</p>
                </li>
              ))}
            </ol>
          </div>
          <div className="lg:col-span-5 flex flex-col gap-3">
            <div className="flex items-baseline justify-between gap-3">
              <span className="font-display font-semibold text-[16px] truncate">{product.name}</span>
              <span className="num-soft text-[22px] shrink-0">{formatDA(product.price)}</span>
            </div>
            <button type="button" onClick={openBuy} className="btn-coral w-full min-h-[50px] text-[15px]">
              <ShoppingBag className="w-4 h-4" /> Commander maintenant
            </button>
            {(phone || settings.address) && (
              <div className="flex flex-wrap gap-x-5 gap-y-1.5 text-[13px] text-[#CBD7CE]">
                {phone && (
                  <a href={`tel:${phone.replace(/\s/g, '')}`} className="inline-flex items-center gap-1.5 hover:text-white">
                    <Phone className="w-3.5 h-3.5 text-[#DFC07C]" /> {phone}
                  </a>
                )}
                {settings.address && (
                  <span className="inline-flex items-center gap-1.5">
                    <MapPin className="w-3.5 h-3.5 text-[#DFC07C]" /> {settings.address}
                  </span>
                )}
              </div>
            )}
          </div>
        </section>
      </div>

      {/* 4 · Suggestions (2026-12-26) : dans la suite de la page, avec juste un
          titre marqué (filet corail) pour leur donner de l'importance. */}
      {suggestions.length > 0 && (
        <section className="mt-12 sm:mt-16 px-4 sm:px-10 mx-auto max-w-[1320px] w-full">
          <div className="mb-5 sm:mb-6 flex items-end justify-between gap-4">
            <div className="border-l-[3px] border-[var(--coral)] pl-3.5">
              <p className="eyebrow">À associer</p>
              <h2 className="mt-1 font-display text-[22px] sm:text-[28px] leading-[1.1] font-semibold text-[#1B231E]">
                Complétez votre installation
              </h2>
            </div>
            <button type="button" onClick={onBackToShop} className="shrink-0 text-[13px] font-display font-semibold text-[#4E6C58] hover:text-[var(--coral-deep)] cursor-pointer">
              Toute la boutique →
            </button>
          </div>
          <AutoCarousel items={suggestions} onOpen={onSelectProduct} />
        </section>
      )}

      {/* Barre d'achat fixe sur téléphone */}
      <div className="lg:hidden fixed inset-x-0 bottom-0 z-30 border-t border-[#1B231E]/10 bg-[#F7F8F6]/95 backdrop-blur-md px-4 py-3 pb-[max(0.75rem,env(safe-area-inset-bottom))] flex items-center gap-3">
        <div className="min-w-0">
          <p className="text-[11.5px] text-[#536058] truncate">{product.name}</p>
          <p className="num-soft text-[18px] leading-tight text-[#1B231E]">{formatDA(product.price * qty)}</p>
        </div>
        <button type="button" onClick={openBuy} className="ml-auto h-11 btn-coral">
          <ShoppingBag className="w-4 h-4" /> Acheter
        </button>
      </div>

      {zoom && photo && (
        <Lightbox
          src={photo}
          alt={product.name}
          onClose={() => setZoom(false)}
          onStep={gallery.length > 1 ? step : undefined}
          label={gallery.length > 1 ? `${photoIdx + 1} / ${gallery.length}` : ''}
        />
      )}
    </div>
  );
};

function Pledge({ icon: Icon, text }: { icon: typeof House; text: string }) {
  return (
    <li className="flex flex-col items-center gap-1.5 rounded-xl border border-[#1B231E]/8 bg-white px-2 py-2.5">
      <Icon className="w-4 h-4 text-[var(--coral)]" />
      <span className="text-[11.5px] leading-[1.3] font-medium text-[#1B231E]">{text}</span>
    </li>
  );
}

function NavPill({ icon: Icon, label, onClick }: { icon: typeof House; label: string; onClick: () => void }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="inline-flex items-center gap-1.5 h-10 px-4 rounded-full border border-[#1B231E]/12 bg-white text-[13px] font-display font-semibold text-[#1B231E] hover:border-[var(--coral)] hover:text-[#4E6C58] active:scale-95 transition cursor-pointer"
    >
      <Icon className="w-4 h-4" /> {label}
    </button>
  );
}

function ArrowButton({ side, onClick }: { side: 'left' | 'right'; onClick: () => void }) {
  const Icon = side === 'left' ? ChevronLeft : ChevronRight;
  return (
    <button
      type="button"
      onClick={onClick}
      aria-label={side === 'left' ? 'Photo précédente' : 'Photo suivante'}
      className={`absolute top-1/2 -translate-y-1/2 ${side === 'left' ? 'left-3' : 'right-3'} w-10 h-10 rounded-full bg-white/90 border border-[#1B231E]/10 shadow flex items-center justify-center text-[#1B231E] hover:bg-white cursor-pointer opacity-100 md:opacity-0 md:group-hover:opacity-100 transition`}
    >
      <Icon className="w-5 h-5" />
    </button>
  );
}

/// Carrousel qui défile seul, sans fin (liste doublée) ; s'arrête au survol ou
/// au toucher, flèches pour avancer à la main. Mouvement réduit : pas d'auto.
function AutoCarousel({ items, onOpen }: { items: Product[]; onOpen: (p: Product) => void }) {
  const ref = useRef<HTMLDivElement>(null);
  const paused = useRef(false);
  const loop = items.length > 2;
  useEffect(() => {
    const el = ref.current;
    if (!el || !loop || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    let frame = 0;
    let last = performance.now();
    const tick = (now: number) => {
      const dt = now - last;
      last = now;
      if (!paused.current) {
        el.scrollLeft += dt * 0.04;
        const half = el.scrollWidth / 2;
        if (el.scrollLeft >= half) el.scrollLeft -= half;
      }
      frame = requestAnimationFrame(tick);
    };
    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, [loop, items]);
  const resume = useRef<ReturnType<typeof setTimeout>>(undefined);
  const hold = () => {
    clearTimeout(resume.current);
    paused.current = true;
  };
  const release = () => {
    clearTimeout(resume.current);
    resume.current = setTimeout(() => (paused.current = false), 2500);
  };
  useEffect(() => () => clearTimeout(resume.current), []);
  const by = (d: number) => {
    hold();
    ref.current?.scrollBy({ left: d * (ref.current.clientWidth * 0.8), behavior: 'smooth' });
    release();
  };
  const list = loop ? [...items, ...items] : items;
  return (
    <div className="relative">
      <div
        ref={ref}
        onPointerEnter={hold}
        onPointerLeave={release}
        onTouchStart={hold}
        onTouchEnd={release}
        className="no-scrollbar flex gap-4 sm:gap-5 overflow-x-auto items-start"
      >
        {list.map((p, i) => (
          <button
            key={`${p.id}-${i}`}
            type="button"
            onClick={() => onOpen(p)}
            aria-hidden={i >= items.length || undefined}
            tabIndex={i >= items.length ? -1 : undefined}
            className="group shrink-0 w-[200px] sm:w-[250px] text-left rounded-2xl overflow-hidden bg-white border border-[#1B231E]/8 hover:border-[var(--coral)]/60 hover:-translate-y-1 hover:shadow-[0_16px_34px_-18px_rgba(27,35,30,0.25)] transition cursor-pointer"
          >
            <div className="relative overflow-hidden">
              {p.image && <img src={p.image} alt={p.name} loading="lazy" referrerPolicy="no-referrer" className="product-photo transition-transform duration-500 group-hover:scale-[1.03]" />}
              {p.promoPercent ? (
                <span className="absolute top-2.5 left-2.5 tag-coral">−{p.promoPercent} %</span>
              ) : null}
            </div>
            <div className="p-3.5 sm:p-4">
              <p className="text-[11px] uppercase tracking-[0.1em] text-[#4E6C58] truncate">{p.category}</p>
              <p className="mt-1 font-display font-semibold text-[14.5px] text-[#1B231E] line-clamp-2">{p.name}</p>
              <p className="mt-2 flex items-baseline gap-2">
                <span className="num-soft text-[15px] text-[#4E6C58]">{formatDA(p.price)}</span>
                {p.oldPrice ? <span className="text-[12px] text-[#536058]/70 line-through">{formatDA(p.oldPrice)}</span> : null}
              </p>
              <span className="mt-3 inline-flex items-center gap-1 text-[12.5px] font-display font-semibold text-[var(--coral-deep)]">
                Voir et acheter <ChevronRight className="w-3.5 h-3.5 transition-transform group-hover:translate-x-0.5" />
              </span>
            </div>
          </button>
        ))}
      </div>
      {loop && (
        <>
          <button type="button" aria-label="Précédents" onClick={() => by(-1)} className="hidden sm:flex absolute -left-4 top-[38%] w-11 h-11 rounded-full bg-white border border-[#1B231E]/10 shadow-md items-center justify-center hover:border-[var(--coral)] cursor-pointer">
            <ChevronLeft className="w-5 h-5" />
          </button>
          <button type="button" aria-label="Suivants" onClick={() => by(1)} className="hidden sm:flex absolute -right-4 top-[38%] w-11 h-11 rounded-full bg-white border border-[#1B231E]/10 shadow-md items-center justify-center hover:border-[var(--coral)] cursor-pointer">
            <ChevronRight className="w-5 h-5" />
          </button>
        </>
      )}
    </div>
  );
}

/// Photo en plein écran : Échap pour fermer, flèches pour passer.
function Lightbox({ src, alt, label, onClose, onStep }: { src: string; alt: string; label: string; onClose: () => void; onStep?: (d: number) => void }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
      if (e.key === 'ArrowLeft') onStep?.(-1);
      if (e.key === 'ArrowRight') onStep?.(1);
    };
    window.addEventListener('keydown', onKey);
    const overflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      window.removeEventListener('keydown', onKey);
      document.body.style.overflow = overflow;
    };
  }, [onClose, onStep]);
  return (
    <div role="dialog" aria-modal="true" aria-label={alt} onClick={onClose} className="fixed inset-0 z-[60] bg-[#0D110F]/92 flex items-center justify-center p-4 sm:p-10">
      <img src={src} alt={alt} referrerPolicy="no-referrer" onClick={(e) => e.stopPropagation()} className="max-w-full max-h-full object-contain rounded-xl" />
      <button type="button" onClick={onClose} aria-label="Fermer" className="absolute top-4 right-4 w-11 h-11 rounded-full bg-white/10 text-white flex items-center justify-center hover:bg-white/20 cursor-pointer">
        <X className="w-5 h-5" />
      </button>
      {onStep && (
        <>
          <button type="button" aria-label="Photo précédente" onClick={(e) => { e.stopPropagation(); onStep(-1); }} className="absolute left-3 sm:left-6 top-1/2 -translate-y-1/2 w-12 h-12 rounded-full bg-white/10 text-white flex items-center justify-center hover:bg-white/20 cursor-pointer">
            <ChevronLeft className="w-6 h-6" />
          </button>
          <button type="button" aria-label="Photo suivante" onClick={(e) => { e.stopPropagation(); onStep(1); }} className="absolute right-3 sm:right-6 top-1/2 -translate-y-1/2 w-12 h-12 rounded-full bg-white/10 text-white flex items-center justify-center hover:bg-white/20 cursor-pointer">
            <ChevronRight className="w-6 h-6" />
          </button>
          <span className="absolute bottom-5 left-1/2 -translate-x-1/2 text-[13px] text-white/80">{label}</span>
        </>
      )}
    </div>
  );
}
