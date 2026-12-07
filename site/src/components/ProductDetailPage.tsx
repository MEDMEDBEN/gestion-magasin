import React, { useState } from 'react';
import { ArrowLeft } from 'lucide-react';
import { formatDA, Product } from '../data/catalog';
import { useCatalog } from '../data/storefront';

interface ProductDetailPageProps {
  product: Product;
  onSelectProduct: (p: Product) => void;
  onAddToCart: (p: Product, qty: number, finish: string) => void;
  onBackToShop: () => void;
  onHome: () => void;
  onBack: () => void;
}

/// Tout vient de la fiche du logiciel : rien n'est affiché s'il n'est pas rempli.
export const ProductDetailPage: React.FC<ProductDetailPageProps> = ({
  product,
  onSelectProduct,
  onAddToCart,
  onBackToShop,
  onHome,
  onBack,
}) => {
  const [qty, setQty] = useState(1);
  const { products, settings } = useCatalog();
  const variants = product.variants ?? [];
  const [variantIdx, setVariantIdx] = useState(0);
  const variant = variants[variantIdx];
  const gallery = product.images?.length ? product.images : product.image ? [product.image] : [];
  const [shown, setShown] = useState<string | null>(null);
  // Photo : celle choisie, sinon celle de la couleur, sinon la principale.
  const photo = shown ?? variant?.image ?? gallery[0] ?? '';
  const description =
    product.articleExcerpt && product.articleExcerpt !== product.summary
      ? product.articleExcerpt
      : '';
  const contact = settings.whatsapp ?? settings.phone;

  // Les produits associés choisis dans le logiciel ; sinon, trois autres.
  const chosen = (product.related ?? [])
    .map((id) => products.find((p) => p.id === id))
    .filter((p): p is Product => !!p);
  const related = (
    chosen.length ? chosen : products.filter((p) => p.id !== product.id)
  ).slice(0, 3);

  return (
    <div className="pt-20 sm:pt-24 pb-12 sm:pb-20 px-4 sm:px-10 mx-auto max-w-[1260px] w-full overflow-x-clip">
      <div className="mb-5 sm:mb-8 flex items-center gap-3 min-w-0">
        <button
          type="button"
          onClick={onBack}
          className="inline-flex items-center gap-1.5 shrink-0 h-10 pl-3 pr-4 rounded-full bg-[#F7F8F6] border border-[#1B231E]/12 text-[13px] font-display font-semibold text-[#1B231E] hover:border-[#4E6C58]/50 active:scale-95 transition cursor-pointer"
        >
          <ArrowLeft className="w-4 h-4" /> Retour
        </button>
        <nav aria-label="Fil d'Ariane" className="flex items-center gap-2 text-[12.5px] text-[#536058] min-w-0 overflow-hidden">
          <button type="button" onClick={onHome} className="hover:text-[#4E6C58] cursor-pointer shrink-0 py-1">
            Accueil
          </button>
          <span aria-hidden="true">/</span>
          <button type="button" onClick={onBackToShop} className="hover:text-[#4E6C58] cursor-pointer shrink-0 py-1">
            Boutique
          </button>
          <span aria-hidden="true" className="hidden sm:inline">/</span>
          <span className="hidden sm:inline text-[#1B231E] font-medium truncate">{product.name}</span>
        </nav>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 sm:gap-10 lg:gap-12 items-start">
        <div className="lg:col-span-7 lg:sticky lg:top-24 space-y-3 min-w-0">
          <div className="relative aspect-[4/3] rounded-3xl overflow-hidden border border-[#1B231E]/10 bg-[#EAECE9] shadow-[0_14px_36px_-18px_rgba(27,35,30,0.16)]">
            {photo && (
              <img
                src={photo}
                alt={product.name}
                referrerPolicy="no-referrer"
                className="w-full h-full object-cover"
              />
            )}
            {!!product.badges?.length && (
              <div className="absolute top-3 left-3 flex flex-wrap gap-1.5">
                {product.badges.map((b) => (
                  <span key={b} className="rounded-full bg-[#F7F8F6]/95 px-2.5 py-1 text-[11.5px] font-semibold text-[#4E6C58]">
                    {b}
                  </span>
                ))}
              </div>
            )}
          </div>
          {gallery.length > 1 && (
            <div className="flex gap-2 overflow-x-auto pb-1">
              {gallery.map((src) => (
                <button
                  key={src}
                  type="button"
                  onClick={() => setShown(src)}
                  aria-label="Voir cette photo"
                  className={`shrink-0 w-20 h-16 rounded-xl overflow-hidden border-2 cursor-pointer ${
                    photo === src ? 'border-[#4E6C58]' : 'border-transparent opacity-70 hover:opacity-100'
                  }`}
                >
                  <img src={src} alt="" loading="lazy" referrerPolicy="no-referrer" className="w-full h-full object-cover" />
                </button>
              ))}
            </div>
          )}
        </div>

        <div className="lg:col-span-5 space-y-5 sm:space-y-6 min-w-0">
          <div>
            <p className="text-[12px] font-medium text-[#4E6C58]">{product.category}</p>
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
                  {product.promoPercent ? (
                    <span className="ml-2 align-middle rounded-full bg-[#C29B52] px-2 py-0.5 text-[12px] font-semibold text-white">
                      −{product.promoPercent}%
                    </span>
                  ) : null}
                </>
              ) : null}
            </p>
            {product.summary && (
              <p className="mt-3 text-[14px] sm:text-[15px] leading-[1.58] text-[#536058]">
                {product.summary}
              </p>
            )}
          </div>

          {variants.length > 0 && (
            <div className="pt-4 border-t border-[#1B231E]/10">
              <div className="flex items-center justify-between text-[12.5px] mb-2.5">
                <span className="text-[#536058]">Couleur</span>
                <span className="font-display font-semibold text-[#1B231E]">{variant?.name}</span>
              </div>
              <div className="flex flex-wrap gap-2">
                {variants.map((v, i) => (
                  <button
                    key={v.name}
                    type="button"
                    onClick={() => {
                      setVariantIdx(i);
                      setShown(null);
                    }}
                    className={`flex items-center gap-2 px-3 min-h-[44px] rounded-xl border text-[12.5px] font-display font-medium transition-colors cursor-pointer ${
                      i === variantIdx
                        ? 'border-[#4E6C58] bg-[#4E6C58]/10 text-[#1B231E]'
                        : 'border-[#1B231E]/12 bg-[#F7F8F6] text-[#536058] hover:border-[#4E6C58]/50'
                    }`}
                  >
                    <span
                      className="w-3.5 h-3.5 rounded-full shrink-0 border border-black/15"
                      style={{ backgroundColor: v.hex }}
                      aria-hidden="true"
                    />
                    {v.name}
                  </button>
                ))}
              </div>
            </div>
          )}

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
              <span className="num-soft w-7 text-center text-[15px] text-[#1B231E]">{qty}</span>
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
              onClick={() => onAddToCart(product, qty, variant?.name ?? '')}
              className="flex-1 h-12 sm:h-11 btn-sage"
            >
              Ajouter · {formatDA(product.price * qty)}
            </button>
          </div>

          {description && (
            <div className="bg-[#F7F8F6] border border-[#1B231E]/10 rounded-2xl p-5 sm:p-6">
              <p className="text-[12px] font-medium text-[#4E6C58] mb-1.5">Description</p>
              <p className="text-[14.5px] leading-[1.6] text-[#1B231E] whitespace-pre-line">{description}</p>
            </div>
          )}

          {product.metrics.length > 0 && (
            <div className="bg-[#F7F8F6] border border-[#1B231E]/10 rounded-2xl p-5 sm:p-6">
              <p className="pb-3 border-b border-[#1B231E]/10 text-[12px] font-medium text-[#4E6C58]">
                Caractéristiques
              </p>
              <dl className="divide-y divide-[#1B231E]/8 mt-1">
                {product.metrics.map((m) => (
                  <div key={m.label} className="py-2.5 sm:py-3 flex items-baseline justify-between gap-4">
                    <dt className="text-[13px] text-[#536058]">{m.label}</dt>
                    <dd className="num-soft text-[14px] text-[#1B231E] text-right">{m.value}</dd>
                  </div>
                ))}
              </dl>
            </div>
          )}

          {(settings.freeShippingFrom || contact) && (
            <div className="rounded-2xl border border-[#74967F]/30 bg-[#74967F]/10 p-4 text-[12.5px] leading-[1.5] text-[#4E6C58]">
              {[
                settings.freeShippingFrom
                  ? `Livraison offerte dès ${formatDA(settings.freeShippingFrom)}`
                  : null,
                contact ? `Une question ? ${contact}` : null,
              ]
                .filter(Boolean)
                .join(' · ')}
            </div>
          )}
        </div>
      </div>

      {related.length > 0 && (
      <section className="mt-14 sm:mt-20 pt-8 sm:pt-12 border-t border-[#1B231E]/10">
        <h2 className="font-display text-[22px] sm:text-[26px] font-semibold text-[#1B231E] mb-5 sm:mb-7">
          Compléter l’installation
        </h2>
        <div className="grid grid-cols-2 sm:grid-cols-3 gap-3 sm:gap-6">
          {related.map((item) => (
            <button
              key={item.id}
              type="button"
              onClick={() => onSelectProduct(item)}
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
      )}
    </div>
  );
};
