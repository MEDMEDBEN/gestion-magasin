import React, { useEffect, useState } from 'react';
import { ChevronLeft, ChevronRight, ShoppingBag, X } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import { formatDA, Product } from '../data/catalog';
import { FavButton } from './FavButton';

interface Props {
  product: Product | null;
  onClose: () => void;
  onBuy: (p: Product) => void;
  onOpen: (p: Product) => void;
}

/// Aperçu rapide (2026-12-26, demande MEDMEDBEN) : mini panneau par-dessus la
/// boutique — photos à faire défiler, l'essentiel, Acheter — sans quitter la page.
export function QuickView({ product, onClose, onBuy, onOpen }: Props) {
  const [idx, setIdx] = useState(0);
  const photos = product ? (product.images?.length ? product.images : product.image ? [product.image] : []) : [];
  useEffect(() => setIdx(0), [product]);
  useEffect(() => {
    if (!product) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
      if (e.key === 'ArrowLeft') setIdx((i) => (i - 1 + photos.length) % Math.max(1, photos.length));
      if (e.key === 'ArrowRight') setIdx((i) => (i + 1) % Math.max(1, photos.length));
    };
    window.addEventListener('keydown', onKey);
    const prev = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      window.removeEventListener('keydown', onKey);
      document.body.style.overflow = prev;
    };
  }, [product, photos.length, onClose]);
  const step = (d: number) => setIdx((i) => (i + d + photos.length) % photos.length);

  return (
    <AnimatePresence>
      {product && (
        <div className="fixed inset-0 z-50 flex items-end sm:items-center justify-center p-0 sm:p-6" role="dialog" aria-modal="true" aria-label={`Aperçu : ${product.name}`}>
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.18 }}
            onClick={onClose}
            className="absolute inset-0 bg-[color:var(--ink)]/45 backdrop-blur-[2px]"
          />
          <motion.div
            initial={{ opacity: 0, y: 24, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: 16, scale: 0.98 }}
            transition={{ duration: 0.22, ease: [0.16, 1, 0.3, 1] }}
            className="relative z-10 w-full sm:max-w-[760px] max-h-[90svh] overflow-y-auto rounded-t-3xl sm:rounded-3xl bg-[color:var(--surface)] shadow-2xl grid grid-cols-1 sm:grid-cols-2"
          >
            <div className="relative bg-white">
              {photos.length > 0 && (
                <div className="aspect-square">
                  <img src={photos[idx]} alt={product.name} referrerPolicy="no-referrer" className="product-photo-fit" />
                </div>
              )}
              {photos.length > 1 && (
                <>
                  <button type="button" aria-label="Photo précédente" onClick={() => step(-1)} className="absolute left-2.5 top-1/2 -translate-y-1/2 w-9 h-9 rounded-full bg-white/95 border border-[color:var(--ink)]/10 shadow flex items-center justify-center cursor-pointer">
                    <ChevronLeft className="w-4 h-4" />
                  </button>
                  <button type="button" aria-label="Photo suivante" onClick={() => step(1)} className="absolute right-2.5 top-1/2 -translate-y-1/2 w-9 h-9 rounded-full bg-white/95 border border-[color:var(--ink)]/10 shadow flex items-center justify-center cursor-pointer">
                    <ChevronRight className="w-4 h-4" />
                  </button>
                  <div className="absolute bottom-3 inset-x-0 flex justify-center gap-1.5">
                    {photos.map((src, i) => (
                      <button
                        key={src}
                        type="button"
                        aria-label={`Photo ${i + 1}`}
                        onClick={() => setIdx(i)}
                        className={`h-1.5 rounded-full transition-all cursor-pointer ${i === idx ? 'w-5 bg-[color:var(--sage-deep)]' : 'w-1.5 bg-[color:var(--ink)]/25'}`}
                      />
                    ))}
                  </div>
                </>
              )}
              {product.promoPercent ? <span className="absolute top-3 left-3 tag-coral">−{product.promoPercent} %</span> : null}
            </div>

            <div className="p-5 sm:p-6 flex flex-col min-w-0">
              <div className="flex items-start justify-between gap-3">
                <p className="eyebrow">{product.category}</p>
                <div className="flex items-center gap-2 shrink-0">
                  <FavButton id={product.id} name={product.name} />
                  <button type="button" onClick={onClose} aria-label="Fermer l'aperçu" className="w-9 h-9 rounded-full bg-[color:var(--bg)] flex items-center justify-center cursor-pointer hover:bg-[color:var(--surface-soft)]">
                    <X className="w-4 h-4" />
                  </button>
                </div>
              </div>
              <h2 className="mt-2 text-[22px] leading-[1.15] text-[color:var(--ink)]">{product.name}</h2>
              <p className="mt-3">
                <span className="num-soft whitespace-nowrap text-[24px] text-[color:var(--ink)]">{formatDA(product.price)}</span>
                {product.oldPrice ? <span className="ml-2 whitespace-nowrap text-[14px] text-[color:var(--mid)]/70 line-through">{formatDA(product.oldPrice)}</span> : null}
              </p>
              {product.summary && <p className="mt-3 text-[14px] leading-[1.6] text-[color:var(--ink)] line-clamp-4">{product.summary}</p>}
              {product.variants && product.variants.length > 0 && (
                <p className="mt-3 flex items-center gap-2 text-[12.5px] text-[color:var(--mid)]">
                  <span className="inline-flex -space-x-1">
                    {product.variants.slice(0, 5).map((v) => (
                      <span key={v.name} className="w-4 h-4 rounded-full border-2 border-[color:var(--surface)]" style={{ backgroundColor: v.hex }} aria-hidden="true" />
                    ))}
                  </span>
                  {product.variants.length} couleur{product.variants.length > 1 ? 's' : ''}
                </p>
              )}
              <div className="mt-auto pt-5 space-y-2.5">
                <button type="button" onClick={() => onBuy(product)} className="btn-coral w-full min-h-[48px] text-[14.5px]">
                  <ShoppingBag className="w-4 h-4" /> Acheter
                </button>
                <button type="button" onClick={() => onOpen(product)} className="btn-outline-calm w-full min-h-[44px]">
                  Voir la fiche complète
                </button>
              </div>
            </div>
          </motion.div>
        </div>
      )}
    </AnimatePresence>
  );
}
