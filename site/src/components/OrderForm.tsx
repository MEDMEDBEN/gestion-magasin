import React, { useState } from 'react';
import { Check, PhoneCall } from 'lucide-react';
import { formatDA, Product } from '../data/catalog';
import { placeOrder, useCatalog } from '../data/storefront';

interface OrderFormProps {
  product: Product;
  variantIdx: number;
  onVariant: (i: number) => void;
  qty: number;
  onQty: (q: number) => void;
}

/// ACHAT DIRECT (2026-12-26, décision MEDMEDBEN : plus de panier) : le
/// formulaire s'ouvre sous « Acheter » sur la fiche. Couleur, quantité,
/// coordonnées, Confirmer → la commande part au logiciel, qui recalcule
/// les prix et applique ses limites (POST /storefront/orders).
export const OrderForm: React.FC<OrderFormProps> = ({ product, variantIdx, onVariant, qty, onQty }) => {
  const { settings } = useCatalog();
  const variants = product.variants ?? [];
  const variant = variants[variantIdx];
  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [wilaya, setWilaya] = useState('');
  const [address, setAddress] = useState('');
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState<string | null>(null);
  const total = product.price * qty;

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setSending(true);
    setError(null);
    try {
      const { number } = await placeOrder({
        customerName: name,
        phone,
        wilaya,
        address: address.trim() || undefined,
        lines: [{ slug: product.id, variant: variant?.name, quantity: qty }],
      });
      setDone(number);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Commande impossible.');
    } finally {
      setSending(false);
    }
  };

  if (done) {
    return (
      <div className="rounded-2xl bg-[#1B231E] text-[#F4F6F4] p-5 sm:p-6 text-center">
        <span className="mx-auto w-11 h-11 rounded-full bg-[var(--coral)] flex items-center justify-center">
          <Check className="w-5 h-5 text-white" />
        </span>
        <p className="mt-3 text-[12px] font-semibold uppercase tracking-[0.14em] text-[#DFC07C]">Commande enregistrée</p>
        <p className="mt-1 font-display text-[21px] font-semibold">Référence {done}</p>
        <p className="mt-2 text-[13.5px] leading-[1.6] text-[#CBD7CE]">
          Merci{name ? `, ${name}` : ''}. Nous vous appelons très vite pour confirmer la commande.
        </p>
        <button
          type="button"
          onClick={() => {
            setDone(null);
            onQty(1);
          }}
          className="mt-4 btn-outline-calm w-full min-h-[44px]"
        >
          Commander un autre article
        </button>
      </div>
    );
  }

  return (
    <form onSubmit={submit} className="rounded-2xl border border-[var(--coral)]/35 bg-white p-4 sm:p-5 space-y-4 shadow-[0_18px_40px_-24px_rgba(201,71,42,0.35)]">
      {variants.length > 0 && (
        <div>
          <div className="flex items-center justify-between text-[12.5px] mb-2">
            <span className="text-[#536058]">Couleur</span>
            <span className="font-display font-semibold text-[#1B231E]">{variant?.name}</span>
          </div>
          <div className="flex flex-wrap gap-2">
            {variants.map((v, i) => (
              <button
                key={v.name}
                type="button"
                onClick={() => onVariant(i)}
                aria-pressed={i === variantIdx}
                className={`flex items-center gap-2 px-3 min-h-[40px] rounded-xl border text-[12.5px] font-display font-medium transition-colors cursor-pointer ${
                  i === variantIdx
                    ? 'border-[var(--coral)] bg-[var(--coral-tint)] text-[#1B231E]'
                    : 'border-[#1B231E]/12 bg-[#F7F8F6] text-[#536058] hover:border-[var(--coral)]/60'
                }`}
              >
                <span className="w-3.5 h-3.5 rounded-full shrink-0 border border-black/15" style={{ backgroundColor: v.hex }} aria-hidden="true" />
                {v.name}
              </button>
            ))}
          </div>
        </div>
      )}

      <div className="flex items-center justify-between gap-3">
        <span className="text-[12.5px] text-[#536058]">Quantité</span>
        <div className="inline-flex items-center h-11 rounded-full border border-[#1B231E]/14 bg-[#F7F8F6]">
          <button type="button" aria-label="Diminuer la quantité" onClick={() => onQty(Math.max(1, qty - 1))} className="w-11 h-full text-[18px] text-[#536058] hover:text-[#1B231E] cursor-pointer">−</button>
          <span className="num-soft w-7 text-center text-[15px] text-[#1B231E]">{qty}</span>
          <button type="button" aria-label="Augmenter la quantité" onClick={() => onQty(Math.min(99, qty + 1))} className="w-11 h-full text-[18px] text-[#536058] hover:text-[#1B231E] cursor-pointer">+</button>
        </div>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
        <input className="field sm:col-span-2" required autoComplete="name" placeholder="Nom complet" value={name} onChange={(e) => setName(e.target.value)} />
        <input className="field" required type="tel" autoComplete="tel" placeholder="Téléphone" value={phone} onChange={(e) => setPhone(e.target.value)} />
        <input className="field" required placeholder="Wilaya (Oran)" value={wilaya} onChange={(e) => setWilaya(e.target.value)} />
        <input className="field sm:col-span-2" autoComplete="street-address" placeholder="Adresse (facultatif)" value={address} onChange={(e) => setAddress(e.target.value)} />
      </div>

      <div className="flex items-baseline justify-between border-t border-[#1B231E]/8 pt-3">
        <span className="text-[13px] text-[#536058]">Total · paiement à la livraison</span>
        <span className="num-soft text-[22px] text-[#1B231E]">{formatDA(total)}</span>
      </div>

      <p className="flex items-start gap-2 text-[12px] leading-[1.5] text-[#536058]">
        <PhoneCall className="w-3.5 h-3.5 mt-[2px] shrink-0 text-[var(--coral)]" aria-hidden="true" />
        La commande est enregistrée dès que vous confirmez, puis notre équipe vous appelle pour la valider.
      </p>
      {error && <p role="alert" className="text-[13px] font-medium text-[var(--coral-deep)]">{error}</p>}
      {settings.closed ? (
        <p className="text-[13px] font-medium text-[var(--coral-deep)]">
          {settings.closedMessage ?? 'La boutique est fermée pour le moment.'}
        </p>
      ) : (
        <button type="submit" disabled={sending} className="btn-coral w-full min-h-[50px] text-[15px]">
          {sending ? 'Envoi…' : `Confirmer la commande · ${formatDA(total)}`}
        </button>
      )}
    </form>
  );
};
