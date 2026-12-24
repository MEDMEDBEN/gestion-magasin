import React, { useEffect, useState } from 'react';
import { X } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import { formatDA, Product } from '../data/catalog';
import { placeOrder, useCatalog } from '../data/storefront';

export interface CartItem {
  product: Product;
  finish: string;
  qty: number;
}

interface CartDrawerProps {
  open: boolean;
  items: CartItem[];
  onClose: () => void;
  onUpdateQty: (productId: string, finish: string, delta: number) => void;
  onClearCart: () => void;
}

export const CartDrawer: React.FC<CartDrawerProps> = ({
  open,
  items,
  onClose,
  onUpdateQty,
  onClearCart,
}) => {
  const [submittedOrder, setSubmittedOrder] = useState<string | null>(null);
  const [customerName, setCustomerName] = useState('');
  const [customerPhone, setCustomerPhone] = useState('');
  const [customerWilaya, setCustomerWilaya] = useState('');
  const [sending, setSending] = useState(false);
  const [orderError, setOrderError] = useState<string | null>(null);
  const { settings } = useCatalog();
  // Livraison offerte : seuil réglé dans le logiciel (sinon, pas de barre).
  const FREE_SHIP_DA = settings.freeShippingFrom ?? 0;

  useEffect(() => {
    if (!open) return;
    const prev = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      document.body.style.overflow = prev;
    };
  }, [open]);

  const subtotal = items.reduce((acc, it) => acc + it.product.price * it.qty, 0);
  const progress = FREE_SHIP_DA > 0 ? Math.min(100, (subtotal / FREE_SHIP_DA) * 100) : 0;
  const remaining = Math.max(0, FREE_SHIP_DA - subtotal);

  // Vraie commande : enregistrée par le logiciel, prix recalculés par lui.
  const handleConfirm = async (e: React.FormEvent) => {
    e.preventDefault();
    setSending(true);
    setOrderError(null);
    try {
      const { number } = await placeOrder({
        customerName,
        phone: customerPhone,
        wilaya: customerWilaya,
        lines: items.map((it) => ({
          slug: it.product.id,
          variant: it.product.variants?.length ? it.finish : undefined,
          quantity: it.qty,
        })),
      });
      setSubmittedOrder(number);
      onClearCart();
    } catch (err) {
      setOrderError(err instanceof Error ? err.message : 'Commande impossible.');
    } finally {
      setSending(false);
    }
  };

  return (
    <AnimatePresence>
      {open && (
        <div
          className="fixed inset-0 z-50 flex items-end sm:items-stretch justify-end"
          role="dialog"
          aria-modal="true"
          aria-label="Panier"
        >
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.2 }}
            onClick={onClose}
            className="absolute inset-0 bg-[#1B231E]/45 backdrop-blur-xs"
          />

          <motion.aside
            initial={{ x: typeof window !== 'undefined' && window.innerWidth >= 640 ? '100%' : 0, y: typeof window !== 'undefined' && window.innerWidth < 640 ? '100%' : 0 }}
            animate={{ x: 0, y: 0 }}
            exit={{ x: typeof window !== 'undefined' && window.innerWidth >= 640 ? '100%' : 0, y: typeof window !== 'undefined' && window.innerWidth < 640 ? '100%' : 0 }}
            transition={{ type: 'spring', stiffness: 360, damping: 36 }}
            className="relative z-10 w-full sm:max-w-[430px] max-h-[88svh] sm:max-h-none sm:h-full rounded-t-3xl sm:rounded-none sm:rounded-l-3xl bg-[#F7F8F6] border-t sm:border-t-0 sm:border-l border-[#1B231E]/12 flex flex-col shadow-2xl"
          >
            <div className="sm:hidden pt-2.5 pb-1 flex justify-center" aria-hidden="true">
              <span className="w-10 h-1 rounded-full bg-[#1B231E]/20" />
            </div>

            <div className="px-5 sm:px-6 py-3.5 sm:py-5 border-b border-[#1B231E]/10 flex items-center justify-between">
              <div>
                <h2 className="font-display text-[20px] font-semibold tracking-[-0.02em] text-[#1B231E]">
                  Votre panier
                </h2>
                <p className="text-[12px] text-[#4E6C58]">
                  Oran · Expédition 5 jours
                </p>
              </div>
              <button
                type="button"
                onClick={() => {
                  setSubmittedOrder(null);
                  onClose();
                }}
                aria-label="Fermer le panier"
                className="w-10 h-10 rounded-full bg-[#EAECE9] text-[#1B231E] flex items-center justify-center hover:bg-[#74967F]/25 transition-colors cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {FREE_SHIP_DA > 0 && (
            <div className="px-5 sm:px-6 py-3 bg-[#EAECE9]/75 border-b border-[#1B231E]/8">
              <div className="flex justify-between text-[12px] text-[#536058] mb-1.5">
                <span>
                  {remaining === 0
                    ? 'Livraison offerte'
                    : `Encore ${formatDA(remaining)} pour livraison offerte`}
                </span>
                <span className="num-soft text-[#4E6C58]">
                  {Math.round(progress)} %
                </span>
              </div>
              <div className="h-1.5 rounded-full bg-[#1B231E]/10 overflow-hidden">
                <div
                  className="h-full rounded-full bg-gradient-to-r from-[#74967F] via-[#4E6C58] to-[#C29B52] transition-all duration-300"
                  style={{ width: `${progress}%` }}
                />
              </div>
            </div>
            )}

            <div className="flex-1 overflow-y-auto px-5 sm:px-6 py-4 sm:py-5">
              {submittedOrder ? (
                <div className="panel-dark-sage p-6 text-center space-y-3 mt-4">
                  <p className="text-[12px] font-medium text-[#DFC07C]">
                    Commande enregistrée
                  </p>
                  <h3 className="font-display text-[21px] font-semibold text-[#EEF1ED]">
                    Référence {submittedOrder}
                  </h3>
                  <p className="text-[13.5px] leading-[1.6] text-[#CBD7CE]">
                    Merci{customerName ? `, ${customerName}` : ''}. Nous vous appelons
                    très vite pour confirmer la commande.
                  </p>
                  <button
                    type="button"
                    onClick={() => {
                      setSubmittedOrder(null);
                      onClose();
                    }}
                    className="mt-2 btn-gold w-full min-h-[44px]"
                  >
                    Fermer
                  </button>
                </div>
              ) : items.length === 0 ? (
                <div className="h-full flex flex-col items-center justify-center text-center py-10 space-y-2">
                  <p className="font-display font-semibold text-[17px] text-[#1B231E]">
                    Panier vide
                  </p>
                  <p className="text-[13px] text-[#536058] max-w-[240px]">
                    Ajoutez des luminaires ou variateurs pour préparer votre commande.
                  </p>
                </div>
              ) : (
                <ul className="divide-y divide-[#1B231E]/10">
                  {items.map((it) => (
                    <li
                      key={`${it.product.id}-${it.finish}`}
                      className="py-3.5 flex gap-3.5 items-center"
                    >
                      <img loading="lazy" decoding="async"
                        src={it.product.image}
                        alt={it.product.name}
                        referrerPolicy="no-referrer"
                        className="w-16 h-14 object-contain p-1 rounded-xl border border-[#1B231E]/10 shrink-0 bg-white"
                      />
                      <div className="flex-1 min-w-0">
                        <h3 className="font-display font-semibold text-[14.5px] text-[#1B231E] truncate">
                          {it.product.name}
                        </h3>
                        <p className="text-[12px] text-[#536058] truncate">{it.finish}</p>
                        <p className="num-soft text-[14px] text-[#4E6C58] mt-0.5">
                          {formatDA(it.product.price * it.qty)}
                        </p>
                      </div>
                      <div className="inline-flex items-center rounded-full border border-[#1B231E]/14 bg-white">
                        <button
                          type="button"
                          aria-label="Diminuer"
                          onClick={() => onUpdateQty(it.product.id, it.finish, -1)}
                          className="w-9 h-9 sm:w-8 sm:h-8 text-[16px] text-[#536058] hover:text-[#1B231E] cursor-pointer"
                        >
                          −
                        </button>
                        <span className="num-soft w-6 text-center text-[13px]">
                          {it.qty}
                        </span>
                        <button
                          type="button"
                          aria-label="Augmenter"
                          onClick={() => onUpdateQty(it.product.id, it.finish, 1)}
                          className="w-9 h-9 sm:w-8 sm:h-8 text-[16px] text-[#536058] hover:text-[#1B231E] cursor-pointer"
                        >
                          +
                        </button>
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </div>

            {items.length > 0 && !submittedOrder && (
              <form
                onSubmit={handleConfirm}
                className="p-5 sm:p-6 pb-[calc(1.25rem+env(safe-area-inset-bottom))] border-t border-[#1B231E]/10 bg-[#EAECE9]/75 space-y-2.5"
              >
                <div className="flex items-baseline justify-between mb-1">
                  <span className="text-[13px] font-medium text-[#536058]">Total</span>
                  <span className="num-soft text-[20px] sm:text-[22px] text-[#1B231E]">
                    {formatDA(subtotal)}
                  </span>
                </div>

                <div className="grid grid-cols-1 gap-2">
                  <input
                    type="text"
                    required
                    placeholder="Nom complet"
                    value={customerName}
                    onChange={(e) => setCustomerName(e.target.value)}
                    className="h-11 sm:h-10 px-4 rounded-xl border border-[#1B231E]/14 bg-[#F7F8F6] text-[16px] sm:text-[13px] focus:outline-none focus:border-[#4E6C58]"
                  />
                  <div className="grid grid-cols-2 gap-2">
                    <input
                      type="tel"
                      required
                      placeholder="Téléphone"
                      value={customerPhone}
                      onChange={(e) => setCustomerPhone(e.target.value)}
                      className="h-11 sm:h-10 px-4 rounded-xl border border-[#1B231E]/14 bg-[#F7F8F6] text-[16px] sm:text-[13px] focus:outline-none focus:border-[#4E6C58]"
                    />
                    <input
                      type="text"
                      required
                      placeholder="Wilaya (Oran)"
                      value={customerWilaya}
                      onChange={(e) => setCustomerWilaya(e.target.value)}
                      className="h-11 sm:h-10 px-4 rounded-xl border border-[#1B231E]/14 bg-[#F7F8F6] text-[16px] sm:text-[13px] focus:outline-none focus:border-[#4E6C58]"
                    />
                  </div>
                </div>

                {orderError && (
                  <p role="alert" className="text-[13px] text-[#B4533A] font-medium">
                    {orderError}
                  </p>
                )}
                {settings.closed ? (
                  <p className="text-[13px] text-[#B4533A] font-medium">
                    {settings.closedMessage ?? 'La boutique est fermée pour le moment.'}
                  </p>
                ) : (
                  <button
                    type="submit"
                    disabled={sending}
                    className="w-full btn-sage min-h-[46px] disabled:opacity-60"
                  >
                    {sending ? 'Envoi…' : 'Valider la commande · paiement à la livraison'}
                  </button>
                )}
              </form>
            )}
          </motion.aside>
        </div>
      )}
    </AnimatePresence>
  );
};
