import React, { useState } from 'react';
import { formatDA, Product } from '../data/catalog';
import { useCatalog } from '../data/storefront';

interface ProductDetailPageProps {
  product: Product;
  onSelectProduct: (p: Product) => void;
  onAddToCart: (p: Product, qty: number, finish: string) => void;
  onBackToShop: () => void;
}

const FINISH_OPTIONS = [
  { id: 'Sauge minérale', hex: '#74967F' },
  { id: 'Laiton brossé', hex: '#C29B52' },
  { id: 'Obsidienne mate', hex: '#242F28' },
];

export const ProductDetailPage: React.FC<ProductDetailPageProps> = ({
  product,
  onSelectProduct,
  onAddToCart,
  onBackToShop,
}) => {
  const [qty, setQty] = useState(1);
  const { products } = useCatalog();
  // Les couleurs de la fiche (logiciel) ; sinon, les finitions par défaut.
  const finishes = product.variants?.length
    ? product.variants.map((v) => ({ id: v.name, hex: v.hex }))
    : FINISH_OPTIONS;
  const [selectedFinish, setSelectedFinish] = useState(finishes[0].id);

  // Les produits associés choisis dans le logiciel ; sinon, trois autres.
  const chosen = (product.related ?? [])
    .map((id) => products.find((p) => p.id === id))
    .filter((p): p is Product => !!p);
  const related = (
    chosen.length ? chosen : products.filter((p) => p.id !== product.id)
  ).slice(0, 3);

  return (
    <div className="pt-20 sm:pt-24 pb-12 sm:pb-20 px-4 sm:px-10 mx-auto max-w-[1260px] w-full overflow-x-clip">
      <div className="mb-5 sm:mb-8 flex items-center gap-2 text-[12.5px] text-[#536058] overflow-hidden">
        <button
          type="button"
          onClick={onBackToShop}
          className="hover:text-[#4E6C58] underline underline-offset-4 decoration-[#C29B52] cursor-pointer shrink-0 py-1 font-medium"
        >
          Boutique
        </button>
        <span aria-hidden="true">/</span>
        <span className="truncate">{product.category}</span>
        <span aria-hidden="true">/</span>
        <span className="text-[#1B231E] font-medium truncate">{product.name}</span>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 sm:gap-10 lg:gap-12 items-start">
        <div className="lg:col-span-7 lg:sticky lg:top-24 space-y-4 min-w-0">
          <div className="relative aspect-[4/3] rounded-3xl overflow-hidden border border-[#1B231E]/10 bg-[#EAECE9] shadow-[0_14px_36px_-18px_rgba(27,35,30,0.16)]">
            <img
              src={product.image}
              alt={product.name}
              referrerPolicy="no-referrer"
              className="w-full h-full object-cover"
            />
          </div>

          <div className="hidden lg:block bg-[#F7F8F6] border border-[#1B231E]/10 rounded-2xl p-6">
            <p className="text-[12px] font-medium text-[#4E6C58] mb-1.5">
              Architecture lumineuse
            </p>
            <p className="text-[14.5px] leading-[1.6] text-[#1B231E]">
              {product.articleExcerpt}
            </p>
          </div>
        </div>

        <div className="lg:col-span-5 space-y-5 sm:space-y-6 min-w-0">
          <div>
            <p className="text-[12px] font-medium text-[#4E6C58]">
              {product.category} · {product.finish}
            </p>
            <h1 className="mt-1.5 font-display font-semibold text-[clamp(26px,3vw,36px)] leading-[1.08] tracking-[-0.025em] text-[#1B231E]">
              {product.name}
            </h1>
            <p className="mt-2 num-soft text-[24px] sm:text-[28px] leading-none text-[#4E6C58]">
              {formatDA(product.price)}
              {product.oldPrice ? (
                <>
                  <span className="ml-3 text-[16px] text-[#536058]/70 line-through">
                    {formatDA(product.oldPrice)}
                  </span>
                  <span className="ml-2 align-middle rounded-full bg-[#C29B52] px-2 py-0.5 text-[12px] font-semibold text-white">
                    −{product.promoPercent}%
                  </span>
                </>
              ) : null}
            </p>
            <p className="mt-3 text-[14px] sm:text-[15px] leading-[1.58] text-[#536058]">
              {product.summary}
            </p>
          </div>

          <div className="pt-4 border-t border-[#1B231E]/10">
            <div className="flex items-center justify-between text-[12.5px] mb-2.5">
              <span className="text-[#536058]">Finition</span>
              <span className="font-display font-semibold text-[#1B231E]">
                {selectedFinish}
              </span>
            </div>
            <div className="grid grid-cols-3 gap-2">
              {finishes.map((f) => {
                const active = selectedFinish === f.id;
                return (
                  <button
                    key={f.id}
                    type="button"
                    onClick={() => setSelectedFinish(f.id)}
                    className={`flex items-center gap-2 px-3 min-h-[44px] rounded-xl border text-left text-[12px] font-display font-medium transition-all cursor-pointer min-w-0 ${
                      active
                        ? 'border-[#4E6C58] bg-[#4E6C58]/10 text-[#1B231E]'
                        : 'border-[#1B231E]/12 bg-[#F7F8F6] text-[#536058] hover:border-[#4E6C58]/50'
                    }`}
                  >
                    <span
                      className="w-3 h-3 rounded-full shrink-0 border border-black/15"
                      style={{ backgroundColor: f.hex }}
                      aria-hidden="true"
                    />
                    <span className="truncate">{f.id.split(' ')[0]}</span>
                  </button>
                );
              })}
            </div>
          </div>

          <div className="flex items-center gap-2.5 sm:gap-3">
            <div className="inline-flex items-center h-12 sm:h-11 rounded-full border border-[#1B231E]/14 bg-[#F7F8F6]">
              <button
                type="button"
                aria-label="Diminuer la quantité"
                onClick={() => setQty((q) => Math.max(1, q - 1))}
                className="w-11 sm:w-10 h-full text-[18px] text-[#536058] hover:text-[#1B231E] cursor-pointer"
              >
                −
              </button>
              <span className="num-soft w-7 text-center text-[15px] text-[#1B231E]">
                {qty}
              </span>
              <button
                type="button"
                aria-label="Augmenter la quantité"
                onClick={() => setQty((q) => Math.min(9, q + 1))}
                className="w-11 sm:w-10 h-full text-[18px] text-[#536058] hover:text-[#1B231E] cursor-pointer"
              >
                +
              </button>
            </div>

            <button
              type="button"
              onClick={() => onAddToCart(product, qty, selectedFinish)}
              className="flex-1 h-12 sm:h-11 btn-sage"
            >
              Ajouter · {formatDA(product.price * qty)}
            </button>
          </div>

          <div className="bg-[#F7F8F6] border border-[#1B231E]/10 rounded-2xl p-5 sm:p-6">
            <div className="flex items-center justify-between pb-3 border-b border-[#1B231E]/10">
              <span className="text-[12px] font-medium text-[#4E6C58]">
                Caractéristiques techniques
              </span>
              <span className="mono-soft text-[11.5px] text-[#967231]">
                NF C 15-100
              </span>
            </div>
            <dl className="divide-y divide-[#1B231E]/8 mt-1">
              {product.metrics.map((m) => (
                <div
                  key={m.label}
                  className="py-2.5 sm:py-3 flex items-baseline justify-between gap-4"
                >
                  <dt className="text-[13px] text-[#536058]">{m.label}</dt>
                  <dd className="num-soft text-[14px] text-[#1B231E]">
                    {m.value}
                  </dd>
                </div>
              ))}
            </dl>
          </div>

          <div className="rounded-2xl border border-[#74967F]/30 bg-[#74967F]/10 p-4 text-[12.5px] leading-[1.5] text-[#4E6C58]">
            Expédition 5 jours · Livraison offerte dès 180 000 DA · Oran &amp; Wilayas.
          </div>
        </div>
      </div>

      <section className="mt-14 sm:mt-20 pt-8 sm:pt-12 border-t border-[#1B231E]/10">
        <h2 className="font-display text-[22px] sm:text-[26px] font-semibold text-[#1B231E] mb-5 sm:mb-7">
          Compléter l’installation
        </h2>
        <div className="grid grid-cols-2 sm:grid-cols-3 gap-3 sm:gap-6">
          {related.map((item) => (
            <button
              key={item.id}
              type="button"
              onClick={() => {
                onSelectProduct(item);
                window.scrollTo({ top: 0, behavior: 'smooth' });
              }}
              className="group text-left bg-[#F7F8F6] border border-[#1B231E]/10 rounded-2xl overflow-hidden hover:border-[#74967F]/50 hover:shadow-[0_14px_30px_-16px_rgba(27,35,30,0.18)] transition-all cursor-pointer min-w-0"
            >
              <div className="aspect-[4/3] overflow-hidden bg-[#EAECE9]">
                <img loading="lazy" decoding="async"
                  src={item.image}
                  alt={item.name}
                  referrerPolicy="no-referrer"
                  className="w-full h-full object-cover group-hover:scale-[1.04] transition-transform duration-300"
                />
              </div>
              <div className="p-3 sm:p-4 flex flex-col sm:flex-row sm:items-baseline justify-between gap-0.5 sm:gap-3 min-w-0">
                <span className="font-display font-semibold text-[14px] sm:text-[15.5px] text-[#1B231E] truncate">
                  {item.name}
                </span>
                <span className="num-soft text-[13.5px] sm:text-[14.5px] text-[#4E6C58] shrink-0">
                  {formatDA(item.price)}
                </span>
              </div>
            </button>
          ))}
        </div>
      </section>
    </div>
  );
};
