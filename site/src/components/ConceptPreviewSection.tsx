import React, { useEffect, useMemo, useRef, useState } from 'react';
import { ArrowLeft, ArrowRight, ArrowUpRight } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import { Product, ROOM_CAROUSEL } from '../data/catalog';
import { useCatalog } from '../data/storefront';

interface ConceptPreviewSectionProps {
  onOpenProduct: (product: Product) => void;
  onExploreShop: () => void;
}

type RoomFilter = 'Tout' | 'Chambre' | 'Salon';

export const ConceptPreviewSection: React.FC<ConceptPreviewSectionProps> = ({
  onOpenProduct,
}) => {
  const { products } = useCatalog();
  const [roomFilter, setRoomFilter] = useState<RoomFilter>('Tout');
  const [activeIdx, setActiveIdx] = useState(0);
  const [direction, setDirection] = useState(1);
  const [isHoverPaused, setIsHoverPaused] = useState(false);

  const touchStartX = useRef(0);
  const touchStartY = useRef(0);

  const slides = useMemo(() => {
    if (roomFilter === 'Tout') return [...ROOM_CAROUSEL];
    return ROOM_CAROUSEL.filter((s) => s.room === roomFilter);
  }, [roomFilter]);

  const safeIdx = Math.min(activeIdx, Math.max(0, slides.length - 1));
  const current = slides[safeIdx] || ROOM_CAROUSEL[0];

  useEffect(() => {
    if (slides.length <= 1 || isHoverPaused) return;
    const timer = window.setInterval(() => {
      setDirection(1);
      setActiveIdx((prev) => (prev + 1) % slides.length);
    }, 4500);
    return () => window.clearInterval(timer);
  }, [slides.length, isHoverPaused, roomFilter]);

  const handleFilterChange = (next: RoomFilter) => {
    setRoomFilter(next);
    setDirection(1);
    setActiveIdx(0);
  };

  const goTo = (nextIdx: number) => {
    const len = slides.length;
    if (len <= 1) return;
    const wrapped = (nextIdx + len) % len;
    setDirection(nextIdx >= safeIdx ? 1 : -1);
    setActiveIdx(wrapped);
  };

  const handleTouchStart = (e: React.TouchEvent<HTMLDivElement>) => {
    if (e.touches.length !== 1) return;
    touchStartX.current = e.touches[0].clientX;
    touchStartY.current = e.touches[0].clientY;
  };

  const handleTouchEnd = (e: React.TouchEvent<HTMLDivElement>) => {
    if (e.changedTouches.length !== 1) return;
    const dx = e.changedTouches[0].clientX - touchStartX.current;
    const dy = e.changedTouches[0].clientY - touchStartY.current;
    if (Math.abs(dx) > 40 && Math.abs(dx) > Math.abs(dy)) {
      if (dx < 0) goTo(safeIdx + 1);
      else goTo(safeIdx - 1);
    }
  };

  const openById = (id: string) => {
    const found = products.find((p) => p.id === id) ?? products[0];
    if (found) onOpenProduct(found);
  };

  return (
    <section
      id="concept"
      className="m-compact scroll-mt-20 relative w-full max-w-[1200px] mx-auto py-12 sm:py-18 px-4 sm:px-10 border-t border-[color:var(--ink)]/10 overflow-x-clip"
    >
      {/* En-tête minimaliste : titre + pilules simples */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3.5 pb-5">
        <h2 className="font-display font-semibold text-[clamp(22px,2.8vw,34px)] leading-[1.1] tracking-[-0.025em] text-[color:var(--ink)]">
          Le système en place
        </h2>

        <div className="inline-flex items-center gap-1 p-1 bg-[color:var(--surface)] border border-[color:var(--ink)]/10 rounded-full self-start sm:self-auto">
          {(['Tout', 'Chambre', 'Salon'] as RoomFilter[]).map((tab) => {
            const active = roomFilter === tab;
            return (
              <button
                key={tab}
                type="button"
                onClick={() => handleFilterChange(tab)}
                className={`px-4 min-h-[34px] font-display text-[12.5px] font-medium rounded-full transition-colors cursor-pointer whitespace-nowrap ${
                  active
                    ? 'bg-[color:var(--sage-deep)] text-[color:var(--surface)]'
                    : 'text-[color:var(--mid)] hover:text-[color:var(--ink)]'
                }`}
              >
                {tab === 'Tout' ? 'Tout' : `${tab}s`}
              </button>
            );
          })}
        </div>
      </div>

      {/* Carrousel auto-défilant épuré sans bordure blanche */}
      <div
        onPointerEnter={(e) => {
          if (e.pointerType === 'mouse') setIsHoverPaused(true);
        }}
        onPointerLeave={(e) => {
          if (e.pointerType === 'mouse') setIsHoverPaused(false);
        }}
      >
        <div
          onTouchStart={handleTouchStart}
          onTouchEnd={handleTouchEnd}
          className="relative aspect-[16/10] sm:aspect-[16/9] rounded-3xl overflow-hidden bg-white shadow-[0_18px_44px_-20px_rgba(27,35,30,0.2)] touch-pan-y"
        >
          <AnimatePresence initial={false} custom={direction} mode="wait">
            <motion.div
              key={current.id}
              custom={direction}
              initial={{ opacity: 0, x: direction * 24 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: -direction * 24 }}
              transition={{ duration: 0.32, ease: [0.16, 1, 0.3, 1] }}
              className="absolute inset-0"
            >
              <img loading="lazy" decoding="async"
                src={current.image}
                alt={current.title}
                referrerPolicy="no-referrer"
                className="product-photo-fit select-none pointer-events-none"
              />
            </motion.div>
          </AnimatePresence>

          {/* Flèches simples arrondies */}
          <div className="absolute bottom-3.5 right-3.5 z-10 flex items-center gap-2">
            <button
              type="button"
              onClick={() => goTo(safeIdx - 1)}
              aria-label="Photo précédente"
              className="w-10 h-10 sm:w-11 sm:h-11 rounded-full bg-[color:var(--surface)]/92 backdrop-blur-md border border-white/75 text-[color:var(--ink)] hover:bg-[color:var(--sage-deep)] hover:text-[color:var(--surface)] flex items-center justify-center shadow-sm transition-colors cursor-pointer"
            >
              <ArrowLeft className="w-4 h-4 sm:w-5 sm:h-5" />
            </button>
            <button
              type="button"
              onClick={() => goTo(safeIdx + 1)}
              aria-label="Photo suivante"
              className="w-10 h-10 sm:w-11 sm:h-11 rounded-full bg-[color:var(--surface)]/92 backdrop-blur-md border border-white/75 text-[color:var(--ink)] hover:bg-[color:var(--sage-deep)] hover:text-[color:var(--surface)] flex items-center justify-center shadow-sm transition-colors cursor-pointer"
            >
              <ArrowRight className="w-4 h-4 sm:w-5 sm:h-5" />
            </button>
          </div>
        </div>

        {/* Barre simple sous la photo : modèle + points + bouton discret */}
        <div className="mt-4 px-1 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          <div className="min-w-0">
            <span className="text-[12px] font-medium text-[color:var(--sage-deep)]">
              {current.room} · {current.metric}
            </span>
            <h3 className="font-display font-semibold text-[16px] sm:text-[18px] text-[color:var(--ink)] truncate">
              {current.title}
            </h3>
          </div>

          <div className="flex items-center justify-between sm:justify-end gap-4 shrink-0">
            <div className="flex items-center gap-1.5" role="tablist" aria-label="Diapositives">
              {slides.map((item, idx) => {
                const active = idx === safeIdx;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => goTo(idx)}
                    aria-label={`Scène ${idx + 1}`}
                    aria-selected={active}
                    className={`h-2 rounded-full transition-all cursor-pointer ${
                      active
                        ? 'w-6 bg-[color:var(--sage-deep)]'
                        : 'w-2 bg-[color:var(--ink)]/20 hover:bg-[color:var(--ink)]/40'
                    }`}
                  />
                );
              })}
            </div>

            <button
              type="button"
              onClick={() => openById(current.productId)}
              className="btn-outline-calm !py-2 !px-4 !text-[12.5px]"
            >
              <span>Voir le modèle</span>
              <ArrowUpRight className="w-3.5 h-3.5" />
            </button>
          </div>
        </div>
      </div>
    </section>
  );
};
