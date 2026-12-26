// ZONES DE L'ACCUEIL (2026-12-24) : composées dans le logiciel (Gestion du
// site → Mise en page), affichées ici dans l'ordre. Les photos gardent
// TOUJOURS leur format d'origine (jamais rognées).
import { useEffect, useMemo, useState, type ReactNode } from 'react';
import {
  ChevronLeft,
  ChevronRight,
  Clock,
  MapPin,
  MessageCircle,
  Phone,
  Quote,
  ShoppingBag,
} from 'lucide-react';
import { FavButton } from './FavButton';
import { formatDA, Product } from '../data/catalog';
import { PageSection, showCategory, useCatalog } from '../data/storefront';

/// Durée d'un tour de défilement (bandeaux, logos), selon la vitesse choisie.
const LOOP_SECONDS = { slow: 60, normal: 36, fast: 18 };
/// Temps d'affichage d'une diapositive.
const SLIDE_MS = { slow: 7000, normal: 5000, fast: 3000 };

/// Défilement continu : le contenu est doublé, la piste glisse de −50 %.
function Marquee({ seconds, children }: { seconds: number; children: ReactNode }) {
  return (
    <div className="marquee overflow-hidden" style={{ ['--marquee-duration' as string]: `${seconds}s` }}>
      <div className="marquee-track">
        <div className="marquee-group">{children}</div>
        <div className="marquee-group" aria-hidden="true">{children}</div>
      </div>
    </div>
  );
}

function Slideshow({ s }: { s: PageSection }) {
  const [i, setI] = useState(0);
  const [paused, setPaused] = useState(false);
  const n = s.images.length;
  useEffect(() => {
    if (n < 2 || paused) return;
    const t = window.setTimeout(() => setI((x) => (x + 1) % n), SLIDE_MS[s.speed] ?? 5000);
    return () => window.clearTimeout(t);
  }, [i, n, paused, s.speed]);
  if (n === 0) return null;
  const caption = s.items[i];
  return (
    <div
      className="relative aspect-[16/10] sm:aspect-[16/7] rounded-3xl overflow-hidden bg-[#0D110F]"
      onMouseEnter={() => setPaused(true)}
      onMouseLeave={() => setPaused(false)}
    >
      {s.images.map((src, k) => (
        <div
          key={src + k}
          className={`absolute inset-0 transition-opacity duration-700 ${k === i ? 'opacity-100' : 'opacity-0'}`}
          aria-hidden={k !== i}
        >
          {/* Fond flouté + photo ENTIÈRE par-dessus : jamais rognée. */}
          <img src={src} alt="" className="absolute inset-0 w-full h-full object-cover blur-2xl scale-110 opacity-50" />
          <img src={src} alt={s.items[k]?.title ?? ''} loading={k === 0 ? 'eager' : 'lazy'} className="relative w-full h-full object-contain" />
        </div>
      ))}
      {(caption?.title || caption?.text) && (
        <div className="absolute inset-x-0 bottom-0 p-5 sm:p-8 bg-gradient-to-t from-[#0D110F]/80 to-transparent text-[#F4F6F4]">
          {caption.title && <p className="font-display font-semibold text-[clamp(18px,2.4vw,30px)] leading-tight break-words">{caption.title}</p>}
          {caption.text && <p className="mt-1 text-[14px] sm:text-[15px] opacity-90 break-words max-w-2xl">{caption.text}</p>}
        </div>
      )}
      {n > 1 && (
        <>
          <button type="button" aria-label="Précédente" onClick={() => setI((i - 1 + n) % n)} className="absolute left-3 top-1/2 -translate-y-1/2 w-10 h-10 rounded-full bg-[color:var(--surface)]/85 text-[color:var(--ink)] flex items-center justify-center cursor-pointer hover:bg-white">
            <ChevronLeft className="w-5 h-5" />
          </button>
          <button type="button" aria-label="Suivante" onClick={() => setI((i + 1) % n)} className="absolute right-3 top-1/2 -translate-y-1/2 w-10 h-10 rounded-full bg-[color:var(--surface)]/85 text-[color:var(--ink)] flex items-center justify-center cursor-pointer hover:bg-white">
            <ChevronRight className="w-5 h-5" />
          </button>
          <div className="absolute top-3 right-4 flex gap-1.5">
            {s.images.map((_, k) => (
              <button key={k} type="button" aria-label={`Diapositive ${k + 1}`} onClick={() => setI(k)} className={`h-1.5 rounded-full transition-all cursor-pointer ${k === i ? 'w-6 bg-[color:var(--gold-bright)]' : 'w-1.5 bg-white/60'}`} />
            ))}
          </div>
        </>
      )}
    </div>
  );
}

function useCountdown(endsAt: string | null) {
  const end = endsAt ? new Date(endsAt).getTime() : NaN;
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    if (!Number.isFinite(end)) return;
    const t = window.setInterval(() => setNow(Date.now()), 1000);
    return () => window.clearInterval(t);
  }, [end]);
  if (!Number.isFinite(end) || end <= now) return null;
  const left = Math.floor((end - now) / 1000);
  return {
    jours: Math.floor(left / 86400),
    heures: Math.floor((left % 86400) / 3600),
    min: Math.floor((left % 3600) / 60),
    sec: left % 60,
  };
}

interface Props {
  section: PageSection;
  onOpenProduct: (p: Product) => void;
  /// Achat direct (2026-12-26) : ouvre la fiche, formulaire déplié.
  onBuy: (p: Product) => void;
  onLink: (link: string) => void;
}

const TONES: Record<PageSection['tone'], { box: string; dark: boolean }> = {
  light: { box: 'bg-[color:var(--bg)] text-[color:var(--ink)]', dark: false },
  white: { box: 'bg-[color:var(--surface)] text-[color:var(--ink)]', dark: false },
  sage: { box: 'bg-[color:var(--sage-deep)] text-[#F4F6F4]', dark: true },
  dark: { box: 'bg-[color:var(--panel)] text-[#F4F6F4]', dark: true },
  gold: { box: 'bg-[color:var(--gold)] text-[color:var(--ink)]', dark: false },
};

const FRAME: Record<string, string> = { thin: '1px solid', thick: '3px solid', double: '5px double', dashed: '2px dashed' };
const CORNERS: Record<string, string> = { square: 'rounded-none', soft: 'rounded-2xl', round: 'rounded-[2rem]' };
const SPACING: Record<string, string> = { compact: 'py-6 sm:py-8', normal: 'py-12 sm:py-16', large: 'py-16 sm:py-24' };

/// Couleur foncée ? (texte clair dessus)
function isDark(hex: string): boolean {
  const n = parseInt(hex.slice(1), 16);
  return 0.299 * (n >> 16) + 0.587 * ((n >> 8) & 255) + 0.114 * (n & 255) < 140;
}

const ALIGN = { left: 'text-left items-start', center: 'text-center items-center', right: 'text-right items-end' };
const COLS: Record<number, string> = {
  2: 'md:grid-cols-2',
  3: 'md:grid-cols-3',
  4: 'md:grid-cols-2 lg:grid-cols-4',
};
const MASONRY: Record<number, string> = { 2: 'md:columns-2', 3: 'md:columns-3', 4: 'md:columns-4' };

function Button({ s, onLink, dark }: { s: PageSection; onLink: Props['onLink']; dark: boolean }) {
  if (!s.buttonLabel || !s.buttonLink) return null;
  return (
    <button
      type="button"
      onClick={() => onLink(s.buttonLink!)}
      className={`mt-6 inline-flex items-center justify-center h-11 px-6 rounded-full font-display font-semibold text-[14px] transition-colors cursor-pointer ${
        dark
          ? 'bg-[color:var(--gold-bright)] text-[color:var(--ink)] hover:bg-[#F0D59B]'
          : 'bg-[color:var(--ink)] text-[#F4F6F4] hover:bg-[color:var(--sage-deep)]'
      }`}
    >
      {s.buttonLabel}
    </button>
  );
}

function Heading({ s, dark, center }: { s: PageSection; dark: boolean; center?: boolean }) {
  if (!s.title && !s.subtitle) return null;
  return (
    <div className={`flex flex-col ${center ? 'items-center text-center' : ALIGN[s.align]} mb-6 sm:mb-8`}>
      {s.subtitle && (
        <p className={`text-[12.5px] font-medium tracking-[0.08em] uppercase ${dark ? 'text-[color:var(--gold-bright)]' : 'text-[color:var(--sage-deep)]'}`}>
          {s.subtitle}
        </p>
      )}
      {s.title && (
        <h2 className="mt-1.5 font-display font-semibold text-[clamp(24px,3vw,36px)] leading-[1.1] tracking-[-0.02em] break-words max-w-3xl">
          {s.title}
        </h2>
      )}
    </div>
  );
}

function ProductCard({ p, onOpen, onAdd }: { p: Product; onOpen: () => void; onAdd: () => void }) {
  return (
    <div className="group flex flex-col bg-[color:var(--surface)] border border-[color:var(--ink)]/10 rounded-2xl overflow-hidden min-w-0 text-[color:var(--ink)]">
      <div className="relative w-full overflow-hidden">
        <button type="button" onClick={onOpen} className="block w-full cursor-pointer">
          {p.image && <img loading="lazy" decoding="async" src={p.image} alt={p.name} className="product-photo" />}
        </button>
        {p.promoPercent && (
          <span className="absolute top-2.5 left-2.5 tag-coral">−{p.promoPercent} %</span>
        )}
        <FavButton id={p.id} name={p.name} className="absolute top-2.5 right-2.5" />
      </div>
      <div className="p-3 sm:p-4 flex flex-col gap-2 flex-1">
        <button type="button" onClick={onOpen} className="text-left font-heading font-semibold text-[14px] sm:text-[15px] leading-snug line-clamp-2 cursor-pointer hover:text-[color:var(--sage-deep)]">
          {p.name}
        </button>
        {/* Prix sur une ligne ; bouton sous le prix sur téléphone (2026-12-26). */}
        <div className="mt-auto flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
          <div className="min-w-0">
            <span className="font-semibold whitespace-nowrap text-[14px] sm:text-[15px]">{formatDA(p.price)}</span>
            {p.oldPrice && (
              <span className="ml-1.5 whitespace-nowrap text-[12px] text-[color:var(--mid)] line-through">{formatDA(p.oldPrice)}</span>
            )}
          </div>
          <button
            type="button"
            onClick={onAdd}
            aria-label={`Acheter ${p.name}`}
            className="btn-coral w-full sm:w-auto shrink-0 !px-3.5 !py-2 !text-[12px] min-h-[38px]"
          >
            <ShoppingBag className="w-3.5 h-3.5" /> Acheter
          </button>
        </div>
      </div>
    </div>
  );
}

export function PageSectionView({ section: s, onOpenProduct, onBuy, onLink }: Props) {
  const { products, settings } = useCatalog();
  const countdown = useCountdown(s.type === 'countdown' ? s.endsAt : null);
  const categories = useMemo(() => {
    const map = new Map<string, Product[]>();
    for (const p of products) map.set(p.category, [...(map.get(p.category) ?? []), p]);
    return [...map.entries()].sort((a, b) => a[0].localeCompare(b[0], 'fr'));
  }, [products]);
  const base = TONES[s.tone] ?? TONES.light;
  // Panneau coloré : le texte suit sa couleur (clair sur foncé).
  const tone = s.panelColor ? { ...base, dark: isDark(s.panelColor) } : base;
  const framed = (s.frame && s.frame !== 'none') || !!s.panelColor || s.shadow;
  const wrap = (children: ReactNode, id?: string) => (
    <section id={id} className={`m-compact w-full ${base.box}`}>
      <div className={`mx-auto max-w-[1320px] px-4 sm:px-10 ${SPACING[s.spacing] ?? SPACING.normal} min-w-0`}>
        {framed ? (
          <div
            className={`${CORNERS[s.corners] ?? CORNERS.soft} p-5 sm:p-8 lg:p-10 min-w-0 ${s.shadow ? 'shadow-[0_24px_60px_-28px_rgba(27,35,30,0.35)]' : ''}`}
            style={{
              background: s.panelColor ?? undefined,
              color: s.panelColor ? (tone.dark ? '#F4F6F4' : '#1B231E') : undefined,
              border: FRAME[s.frame] ? `${FRAME[s.frame]} ${s.frameColor ?? '#C29B52'}` : undefined,
            }}
          >
            {children}
          </div>
        ) : (
          children
        )}
      </div>
    </section>
  );
  const body = s.body && (
    <p className={`mt-3 text-[15px] sm:text-[16px] leading-relaxed whitespace-pre-line break-words max-w-2xl ${tone.dark ? 'text-[#CBD7CE]' : 'text-[color:var(--ink)]'}`}>
      {s.body}
    </p>
  );

  switch (s.type) {
    case 'banner': {
      const img = s.images[0];
      const text = (
        <div className={`flex flex-col ${ALIGN[s.align]}`}>
          {s.subtitle && <p className="text-[12.5px] font-medium tracking-[0.08em] uppercase text-[color:var(--gold-bright)]">{s.subtitle}</p>}
          {s.title && (
            <h2 className="mt-1.5 font-display font-semibold text-[clamp(26px,4vw,48px)] leading-[1.05] tracking-[-0.025em] break-words max-w-2xl">
              {s.title}
            </h2>
          )}
          {s.body && <p className="mt-3 text-[15px] sm:text-[17px] leading-relaxed whitespace-pre-line max-w-xl opacity-90">{s.body}</p>}
          <Button s={s} onLink={onLink} dark />
        </div>
      );
      if (!img) return wrap(<div className="rounded-3xl bg-[color:var(--panel)] text-[#F4F6F4] p-8 sm:p-14">{text}</div>);
      return wrap(
        <div className="rounded-3xl overflow-hidden bg-[color:var(--panel)] text-[#F4F6F4]">
          <div className="relative">
            {/* Image entière : la bannière prend la hauteur de la photo. */}
            <img loading="lazy" decoding="async" src={img} alt={s.title ?? ''} className="block w-full h-auto" />
            <div className="hidden md:flex absolute inset-0 bg-gradient-to-r from-[#0D110F]/75 via-[#0D110F]/35 to-transparent p-10 lg:p-14 items-center">
              <div className={`w-full flex flex-col ${ALIGN[s.align]}`}>{text}</div>
            </div>
          </div>
          <div className="md:hidden p-6">{text}</div>
        </div>,
      );
    }

    case 'imageText': {
      const img = s.images[0];
      return wrap(
        <div className="grid grid-cols-1 md:grid-cols-2 gap-8 lg:gap-14 items-center">
          <div className={`min-w-0 ${s.align === 'right' ? 'md:order-2' : ''}`}>
            {img ? (
              <img loading="lazy" decoding="async" src={img} alt={s.title ?? ''} className="block w-full h-auto rounded-3xl border border-[color:var(--ink)]/10" />
            ) : (
              <div className="aspect-[4/3] rounded-3xl bg-[#DCE0DB]" />
            )}
          </div>
          <div className="min-w-0 flex flex-col items-start">
            {s.subtitle && (
              <p className={`text-[12.5px] font-medium tracking-[0.08em] uppercase ${tone.dark ? 'text-[color:var(--gold-bright)]' : 'text-[color:var(--sage-deep)]'}`}>{s.subtitle}</p>
            )}
            {s.title && (
              <h2 className="mt-1.5 font-display font-semibold text-[clamp(24px,3vw,36px)] leading-[1.1] tracking-[-0.02em] break-words">{s.title}</h2>
            )}
            {body}
            <Button s={s} onLink={onLink} dark={tone.dark} />
          </div>
        </div>,
      );
    }

    case 'products': {
      const list = s.products
        .map((slug) => products.find((p) => p.id === slug))
        .filter((p): p is Product => !!p);
      if (list.length === 0) return null;
      return wrap(
        <>
          <Heading s={s} dark={tone.dark} />
          <div className={`grid grid-cols-2 ${COLS[s.columns] ?? COLS[3]} gap-3 sm:gap-5`}>
            {list.map((p) => (
              <ProductCard key={p.id} p={p} onOpen={() => onOpenProduct(p)} onAdd={() => onBuy(p)} />
            ))}
          </div>
          <div className={`flex ${s.align === 'center' ? 'justify-center' : s.align === 'right' ? 'justify-end' : ''}`}>
            <Button s={s} onLink={onLink} dark={tone.dark} />
          </div>
        </>,
      );
    }

    case 'gallery':
      if (s.images.length === 0) return null;
      return wrap(
        <>
          <Heading s={s} dark={tone.dark} />
          {/* Mosaïque : chaque photo à son format, sans rognage. */}
          <div className={`columns-2 ${MASONRY[s.columns] ?? MASONRY[3]} gap-3 sm:gap-4`}>
            {s.images.map((src) => (
              <img key={src} loading="lazy" decoding="async" src={src} alt="" className="block w-full h-auto mb-3 sm:mb-4 rounded-2xl break-inside-avoid border border-[color:var(--ink)]/10" />
            ))}
          </div>
        </>,
      );

    case 'text':
      return wrap(
        <div className={`flex flex-col ${ALIGN[s.align]} max-w-3xl ${s.align === 'center' ? 'mx-auto' : s.align === 'right' ? 'ml-auto' : ''}`}>
          {s.subtitle && (
            <p className={`text-[12.5px] font-medium tracking-[0.08em] uppercase ${tone.dark ? 'text-[color:var(--gold-bright)]' : 'text-[color:var(--sage-deep)]'}`}>{s.subtitle}</p>
          )}
          {s.title && (
            <h2 className="mt-1.5 font-display font-semibold text-[clamp(24px,3vw,36px)] leading-[1.1] tracking-[-0.02em] break-words">{s.title}</h2>
          )}
          {body}
          <Button s={s} onLink={onLink} dark={tone.dark} />
        </div>,
      );

    case 'features':
      if (s.items.length === 0) return null;
      return wrap(
        <>
          <Heading s={s} dark={tone.dark} />
          <div className={`grid grid-cols-1 sm:grid-cols-2 ${COLS[s.columns] ?? COLS[3]} gap-4 sm:gap-5`}>
            {s.items.map((it, i) => (
              <div
                key={i}
                className={`rounded-2xl p-5 sm:p-6 min-w-0 border ${tone.dark ? 'border-white/12 bg-white/5' : 'border-[color:var(--ink)]/10 bg-[color:var(--surface)]/70'}`}
              >
                <span className="block w-2.5 h-2.5 rounded-full bg-[color:var(--gold)]" />
                <h3 className="mt-3 font-display font-semibold text-[16px] break-words">{it.title}</h3>
                {it.text && (
                  <p className={`mt-1.5 text-[14px] leading-relaxed break-words ${tone.dark ? 'text-[#CBD7CE]' : 'text-[color:var(--mid)]'}`}>{it.text}</p>
                )}
              </div>
            ))}
          </div>
        </>,
      );

    case 'contact': {
      const wa = settings.whatsapp?.replace(/[^\d]/g, '').replace(/^0/, '213');
      const rows = [
        settings.phone && { icon: Phone, text: settings.phone, href: `tel:${settings.phone.replace(/\s/g, '')}` },
        wa && { icon: MessageCircle, text: 'WhatsApp', href: `https://wa.me/${wa}` },
        settings.address && { icon: MapPin, text: settings.address },
        settings.hours && { icon: Clock, text: settings.hours },
      ].filter(Boolean) as { icon: typeof Phone; text: string; href?: string }[];
      return wrap(
        <div className={`flex flex-col ${ALIGN[s.align]}`}>
          <Heading s={{ ...s, title: s.title ?? 'Nous contacter' }} dark={tone.dark} center={s.align === 'center'} />
          {body}
          <div className={`mt-5 flex flex-wrap gap-3 ${s.align === 'center' ? 'justify-center' : s.align === 'right' ? 'justify-end' : ''}`}>
            {rows.map(({ icon: Icon, text, href }) => {
              const cls = `inline-flex items-center gap-2 rounded-full px-4 h-11 text-[14px] font-medium border ${
                tone.dark ? 'border-white/20 bg-white/5' : 'border-[color:var(--ink)]/12 bg-[color:var(--surface)]'
              }`;
              return href ? (
                <a key={text} href={href} target={href.startsWith('http') ? '_blank' : undefined} rel="noreferrer" className={`${cls} hover:border-[color:var(--gold)]`}>
                  <Icon className="w-4 h-4" /> {text}
                </a>
              ) : (
                <span key={text} className={cls}>
                  <Icon className="w-4 h-4 shrink-0" /> <span className="break-words">{text}</span>
                </span>
              );
            })}
          </div>
        </div>,
        'contact',
      );
    }

    case 'marquee': {
      const texts = [s.title, ...s.items.map((i) => i.title)].filter(Boolean) as string[];
      if (texts.length === 0) return null;
      return (
        <section className={`m-compact w-full py-3 sm:py-3.5 ${tone.box}`} aria-label={texts.join(' · ')}>
          <Marquee seconds={LOOP_SECONDS[s.speed] ?? 36}>
            {texts.map((t, k) => (
              <span key={k} className="inline-flex items-center gap-6 pr-6 font-display font-semibold text-[14px] sm:text-[15px] tracking-[0.04em] uppercase whitespace-nowrap">
                {t}
                <span aria-hidden="true" className="w-1.5 h-1.5 rounded-full bg-current opacity-60" />
              </span>
            ))}
          </Marquee>
        </section>
      );
    }

    case 'logos':
      if (s.images.length === 0) return null;
      return (
        <section className={`m-compact w-full ${tone.box}`}>
          <div className="py-10 sm:py-12">
            <div className="mx-auto max-w-[1320px] px-4 sm:px-10">
              <Heading s={s} dark={tone.dark} center />
            </div>
            <Marquee seconds={LOOP_SECONDS[s.speed] ?? 36}>
              {s.images.map((src, k) => (
                <span key={k} className="inline-flex items-center justify-center h-14 sm:h-16 px-6 sm:px-10 shrink-0">
                  <img src={src} alt="" loading="lazy" className="h-full w-auto max-w-[180px] object-contain" />
                </span>
              ))}
            </Marquee>
          </div>
        </section>
      );

    case 'slideshow':
      if (s.images.length === 0) return null;
      return wrap(
        <>
          <Heading s={s} dark={tone.dark} />
          <Slideshow s={s} />
        </>,
      );

    case 'categories':
      if (categories.length === 0) return null;
      return wrap(
        <>
          <Heading s={s} dark={tone.dark} />
          <div className={`grid grid-cols-2 ${COLS[s.columns] ?? COLS[3]} gap-3 sm:gap-5`}>
            {categories.map(([cat, list]) => (
              <button
                key={cat}
                type="button"
                onClick={() => {
                  showCategory(cat);
                  onLink('boutique');
                }}
                className="group text-left bg-[color:var(--surface)] border border-[color:var(--ink)]/10 rounded-2xl overflow-hidden hover:border-[color:var(--sage)]/60 transition-colors cursor-pointer min-w-0 text-[color:var(--ink)]"
              >
                <div className="overflow-hidden">
                  {list[0]?.image && <img src={list[0].image} alt="" loading="lazy" className="product-photo" />}
                </div>
                <div className="p-3 sm:p-4 flex items-center justify-between gap-2">
                  <span className="font-display font-semibold text-[14px] sm:text-[16px] truncate">{cat}</span>
                  <span className="shrink-0 text-[12px] text-[color:var(--mid)]">{list.length}</span>
                </div>
              </button>
            ))}
          </div>
        </>,
      );

    // Cartes catégories (2026-12-24) : image + nom choisis dans le logiciel ;
    // la carte ouvre la boutique filtrée sur ce nom.
    case 'categoryCards':
      if (s.items.length === 0) return null;
      return wrap(
        <>
          <Heading s={s} dark={tone.dark} />
          <div className={`grid grid-cols-2 ${COLS[s.columns] ?? COLS[3]} gap-3 sm:gap-5`}>
            {s.items.map((item, i) => (
              <button
                key={`${item.title}-${i}`}
                type="button"
                onClick={() => {
                  showCategory(item.title);
                  onLink('boutique');
                }}
                className="group relative aspect-[4/5] rounded-2xl overflow-hidden border border-[color:var(--gold)]/35 hover:border-[color:var(--gold)] bg-gradient-to-br from-[#2A332D] to-[color:var(--ink)] transition-colors cursor-pointer min-w-0"
              >
                {item.image && (
                  <img src={item.image} alt="" loading="lazy" className="absolute inset-0 w-full h-full object-cover transition-transform duration-500 group-hover:scale-[1.04]" />
                )}
                <span className="absolute inset-x-0 bottom-0 h-1/2 bg-gradient-to-t from-black/70 to-transparent" />
                <span className="absolute inset-x-0 bottom-0 p-3 sm:p-5 text-left">
                  <span className="block font-display font-semibold text-white text-[16px] sm:text-[22px] leading-tight break-words">{item.title}</span>
                  <span className="mt-2 block h-[2px] w-8 bg-[color:var(--gold)] transition-all duration-300 group-hover:w-14" />
                </span>
              </button>
            ))}
          </div>
        </>,
      );

    case 'countdown':
      if (!countdown) return null;
      return wrap(
        <div className="flex flex-col items-center text-center">
          <Heading s={s} dark={tone.dark} center />
          <div className="flex gap-2.5 sm:gap-4">
            {Object.entries(countdown).map(([label, value]) => (
              <div key={label} className={`w-[68px] sm:w-[92px] rounded-2xl py-3 sm:py-4 ${tone.dark ? 'bg-white/8 border border-white/15' : 'bg-[color:var(--surface)] border border-[color:var(--ink)]/10'}`}>
                <p className="font-display font-semibold text-[26px] sm:text-[38px] leading-none tabular-nums">{String(value).padStart(2, '0')}</p>
                <p className="mt-1.5 text-[11px] sm:text-[12px] uppercase tracking-[0.08em] opacity-75">{label}</p>
              </div>
            ))}
          </div>
          {body}
          <Button s={s} onLink={onLink} dark={tone.dark} />
        </div>,
      );

    case 'testimonials':
      if (s.items.length === 0) return null;
      return wrap(
        <>
          <Heading s={s} dark={tone.dark} />
          <div className={`grid grid-cols-1 sm:grid-cols-2 ${COLS[s.columns] ?? COLS[3]} gap-4 sm:gap-5`}>
            {s.items.map((it, k) => (
              <figure key={k} className={`rounded-2xl p-5 sm:p-6 min-w-0 border ${tone.dark ? 'border-white/12 bg-white/5' : 'border-[color:var(--ink)]/10 bg-[color:var(--surface)]/80'}`}>
                <Quote className="w-6 h-6 text-[color:var(--gold)]" />
                {it.text && <blockquote className="mt-3 text-[15px] leading-relaxed break-words">« {it.text} »</blockquote>}
                <figcaption className={`mt-4 font-display font-semibold text-[14px] ${tone.dark ? 'text-[color:var(--gold-bright)]' : 'text-[color:var(--sage-deep)]'}`}>{it.title}</figcaption>
              </figure>
            ))}
          </div>
        </>,
      );

    default:
      return null;
  }
}
