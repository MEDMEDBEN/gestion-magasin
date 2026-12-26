import React, { useState } from 'react';
import { PhoneCall } from 'lucide-react';
import { motion } from 'motion/react';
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
      <div className="rounded-2xl bg-[color:var(--ink)] text-[#F4F6F4] p-5 sm:p-6 text-center">
        <SuccessCheck />
        <p className="mt-3 text-[12px] font-semibold uppercase tracking-[0.14em] text-[color:var(--gold-bright)]">Commande enregistrée</p>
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
            <span className="text-[color:var(--mid)]">Couleur</span>
            <span className="font-display font-semibold text-[color:var(--ink)]">{variant?.name}</span>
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
                    ? 'border-[var(--coral)] bg-[var(--coral-tint)] text-[color:var(--ink)]'
                    : 'border-[color:var(--ink)]/12 bg-[color:var(--surface)] text-[color:var(--mid)] hover:border-[var(--coral)]/60'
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
        <span className="text-[12.5px] text-[color:var(--mid)]">Quantité</span>
        <div className="inline-flex items-center h-11 rounded-full border border-[color:var(--ink)]/14 bg-[color:var(--surface)]">
          <button type="button" aria-label="Diminuer la quantité" onClick={() => onQty(Math.max(1, qty - 1))} className="w-11 h-full text-[18px] text-[color:var(--mid)] hover:text-[color:var(--ink)] cursor-pointer">−</button>
          <span className="num-soft w-7 text-center text-[15px] text-[color:var(--ink)]">{qty}</span>
          <button type="button" aria-label="Augmenter la quantité" onClick={() => onQty(Math.min(99, qty + 1))} className="w-11 h-full text-[18px] text-[color:var(--mid)] hover:text-[color:var(--ink)] cursor-pointer">+</button>
        </div>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
        <input className="field sm:col-span-2" required autoComplete="name" placeholder="Nom complet" value={name} onChange={(e) => setName(e.target.value)} />
        <input className="field" required type="tel" autoComplete="tel" placeholder="Téléphone" value={phone} onChange={(e) => setPhone(e.target.value)} />
        <input className="field" required placeholder="Wilaya (Oran)" value={wilaya} onChange={(e) => setWilaya(e.target.value)} />
        <input className="field sm:col-span-2" autoComplete="street-address" placeholder="Adresse (facultatif)" value={address} onChange={(e) => setAddress(e.target.value)} />
      </div>

      <div className="flex items-baseline justify-between border-t border-[color:var(--ink)]/8 pt-3">
        <span className="text-[13px] text-[color:var(--mid)]">Total · paiement à la livraison</span>
        <span className="num-soft text-[22px] text-[color:var(--ink)]">{formatDA(total)}</span>
      </div>

      <p className="flex items-start gap-2 text-[12px] leading-[1.5] text-[color:var(--mid)]">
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

/// Coche verte de confirmation (2026-12-26) : le rond apparaît, la coche se
/// trace, un léger halo s'étend — moins d'une seconde.
function SuccessCheck() {
  return (
    <span className="relative mx-auto block w-14 h-14" role="img" aria-label="Commande confirmée">
      <motion.span
        aria-hidden="true"
        className="absolute inset-0 rounded-full bg-[#2E9E5B]"
        initial={{ scale: 1, opacity: 0.45 }}
        animate={{ scale: 1.7, opacity: 0 }}
        transition={{ duration: 0.7, delay: 0.25, ease: 'easeOut' }}
      />
      <motion.svg
        viewBox="0 0 56 56"
        className="relative w-14 h-14"
        initial={{ scale: 0.6, opacity: 0 }}
        animate={{ scale: 1, opacity: 1 }}
        transition={{ type: 'spring', stiffness: 420, damping: 22 }}
      >
        <circle cx="28" cy="28" r="28" fill="#2E9E5B" />
        <motion.path
          d="M17 29 L25 37 L40 21"
          fill="none"
          stroke="#fff"
          strokeWidth="4.5"
          strokeLinecap="round"
          strokeLinejoin="round"
          initial={{ pathLength: 0 }}
          animate={{ pathLength: 1 }}
          transition={{ duration: 0.32, delay: 0.15, ease: [0.65, 0, 0.35, 1] }}
        />
      </motion.svg>
    </span>
  );
}
