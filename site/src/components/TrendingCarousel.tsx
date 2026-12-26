import React, { useEffect, useRef } from 'react';
import { Product } from '../data/catalog';
import { useCatalog } from '../data/storefront';

interface TrendingCarouselProps {
  onOpenProduct: (product: Product) => void;
}

const TRENDING_IN_PLACE = [
  {
    id: 'tr-1',
    productId: 'halo-ix',
    alt: 'Suspension chevet en place dans chambre moderne',
    image: '/src/assets/images/carousel_chambre_moderne_1796051421698.jpg',
  },
  {
    id: 'tr-2',
    productId: 'rail-noir',
    alt: 'Rail 48 V et colonne lumineuse dans salon moderne',
    image: '/src/assets/images/carousel_salon_moderne_1796051422868.jpg',
  },
  {
    id: 'tr-3',
    productId: 'tablette',
    alt: 'Applique et variateur mural sur cloison sauge',
    image: '/src/assets/images/carousel_suite_nuit_1796051422660.jpg',
  },
  {
    id: 'tr-4',
    productId: 'equerre',
    alt: 'Éclairage de salon en pierre claire et laiton',
    image: '/src/assets/images/scene_salon_1796001342916.jpg',
  },
  {
    id: 'tr-5',
    productId: 'meridien',
    alt: 'Suspension linéaire installée au-dessus d’une table',
    image: '/src/assets/images/scene_table_1796001343265.jpg',
  },
  {
    id: 'tr-6',
    productId: 'sillage',
    alt: 'Suspension cylindrique sauge et colonne LED installées',
    image: '/src/assets/images/hero_luminaire_sauge_1796038067465.jpg',
  },
  {
    id: 'tr-7',
    productId: 'galet',
    alt: 'Applique murale installée dans un couloir',
    image: '/src/assets/images/scene_couloir_1796001343841.jpg',
  },
  {
    id: 'tr-8',
    productId: 'seuil',
    alt: 'Variateur et prise en laiton encastrés sur mur sauge',
    image: '/src/assets/images/prod_appareillage_sauge_1796038068893.jpg',
  },
];

export const TrendingCarousel: React.FC<TrendingCarouselProps> = ({
  onOpenProduct,
}) => {
  const { products, settings } = useCatalog();
  // « Tendances » choisies dans le logiciel ; sinon les premiers produits ;
  // les scènes de démonstration seulement sans catalogue.
  const picked = settings.trending
    .map((slug) => products.find((p) => p.id === slug))
    .filter((p): p is Product => !!p && !!p.image);
  const source = picked.length ? picked : products.filter((p) => p.image).slice(0, 8);
  const items = source.length
    ? source.map((p) => ({ id: p.id, productId: p.id, alt: p.name, image: p.image }))
    : TRENDING_IN_PLACE;
  const trackRef = useRef<HTMLDivElement>(null);
  const pausedMouseRef = useRef(false);
  const draggingRef = useRef(false);
  const movedRef = useRef(false);
  const touchStartXRef = useRef(0);
  const touchStartYRef = useRef(0);
  const offsetRef = useRef(0);
  const halfWidthRef = useRef(0);

  useEffect(() => {
    const track = trackRef.current;
    if (!track) return;

    const measure = () => {
      if (track.scrollWidth > 0) {
        halfWidthRef.current = track.scrollWidth / 2;
      }
    };
    measure();

    const ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(measure) : null;
    ro?.observe(track);
    window.addEventListener('resize', measure);

    let rafId = 0;
    let lastTs = performance.now();
    const speedPxPerSec = 36;

    const step = (now: number) => {
      const dt = Math.min(0.064, (now - lastTs) / 1000);
      lastTs = now;

      if (!pausedMouseRef.current && !draggingRef.current) {
        if (halfWidthRef.current <= 0) measure();
        const half = halfWidthRef.current;
        if (half > 0) {
          offsetRef.current += speedPxPerSec * dt;
          if (offsetRef.current >= half) {
            offsetRef.current -= half;
          } else if (offsetRef.current < 0) {
            offsetRef.current += half;
          }
          track.style.transform = `translate3d(${-offsetRef.current}px, 0, 0)`;
        }
      }

      rafId = requestAnimationFrame(step);
    };

    rafId = requestAnimationFrame(step);

    return () => {
      cancelAnimationFrame(rafId);
      ro?.disconnect();
      window.removeEventListener('resize', measure);
    };
  }, []);

  const handleTouchStart = (e: React.TouchEvent<HTMLDivElement>) => {
    if (e.touches.length !== 1) return;
    draggingRef.current = true;
    movedRef.current = false;
    touchStartXRef.current = e.touches[0].clientX;
    touchStartYRef.current = e.touches[0].clientY;
  };

  const handleTouchMove = (e: React.TouchEvent<HTMLDivElement>) => {
    if (!draggingRef.current || e.touches.length !== 1) return;
    const dx = e.touches[0].clientX - touchStartXRef.current;
    const dy = e.touches[0].clientY - touchStartYRef.current;
    if (Math.abs(dx) > 6 && Math.abs(dx) > Math.abs(dy)) {
      movedRef.current = true;
      touchStartXRef.current = e.touches[0].clientX;
      touchStartYRef.current = e.touches[0].clientY;
      const half = halfWidthRef.current;
      if (half > 0 && trackRef.current) {
        offsetRef.current = (offsetRef.current - dx + half) % half;
        trackRef.current.style.transform = `translate3d(${-offsetRef.current}px, 0, 0)`;
      }
    }
  };

  const handleTouchEnd = () => {
    draggingRef.current = false;
  };

  const openById = (id: string) => {
    if (movedRef.current) {
      movedRef.current = false;
      return;
    }
    const found = products.find((p) => p.id === id) ?? products[0];
    if (found) onOpenProduct(found);
  };

  return (
    <section
      aria-label="Tendances en place"
      className="m-compact w-full max-w-full pt-8 sm:pt-10 pb-2 overflow-hidden"
    >
      <div className="mx-auto max-w-[1320px] px-4 sm:px-10 mb-4 sm:mb-5 flex items-end justify-between gap-4">
        <div className="border-l-[3px] border-[var(--coral)] pl-3.5">
          <p className="eyebrow">Tendances</p>
          <h2 className="mt-1 font-display font-semibold text-[22px] sm:text-[28px] leading-[1.1] text-[color:var(--ink)]">
            Les plus demandés en ce moment
          </h2>
        </div>
        <span className="hidden sm:inline text-[12.5px] text-[color:var(--mid)] shrink-0">Touchez une photo pour la fiche</span>
      </div>

      <div
        className="relative w-full overflow-hidden touch-pan-y"
        onPointerEnter={(e) => {
          if (e.pointerType === 'mouse') pausedMouseRef.current = true;
        }}
        onPointerLeave={(e) => {
          if (e.pointerType === 'mouse') pausedMouseRef.current = false;
        }}
        onTouchStart={handleTouchStart}
        onTouchMove={handleTouchMove}
        onTouchEnd={handleTouchEnd}
        onTouchCancel={handleTouchEnd}
      >
        <div
          ref={trackRef}
          className="flex w-max will-change-transform"
        >
          {[...items, ...items].map((item, idx) => (
            <div key={`${item.id}-${idx}`} className="pr-3 sm:pr-5 shrink-0">
              <button
                type="button"
                onClick={() => openById(item.productId)}
                aria-label={item.alt}
                className="group relative block w-[235px] sm:w-[320px] md:w-[360px] rounded-2xl overflow-hidden border border-[color:var(--ink)]/10 shadow-[0_10px_24px_-14px_rgba(27,35,30,0.14)] hover:border-[var(--coral)]/50 transition-colors cursor-pointer focus-visible:outline-2 focus-visible:outline-[color:var(--sage-deep)]"
              >
                <img loading="lazy" decoding="async"
                  src={item.image}
                  alt={item.alt}
                  referrerPolicy="no-referrer"
                  className="product-photo pointer-events-none select-none"
                />
              </button>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
};
