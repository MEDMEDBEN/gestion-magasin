import React from 'react';
import { Banknote, Clock, PhoneCall, Truck } from 'lucide-react';
import { formatDA } from '../data/catalog';
import { useCatalog } from '../data/storefront';

/// Bande de services sous la photo d'accueil (2026-12-26) : ce que la boutique
/// garantit, d'un coup d'œil. Textes tirés des Réglages quand ils existent.
export function ServiceStrip() {
  const { settings } = useCatalog();
  const items = [
    { icon: Banknote, title: 'Paiement à la livraison', text: 'Vous payez à réception' },
    {
      icon: Truck,
      title: 'Livraison à domicile',
      text: settings.freeShippingFrom ? `Offerte dès ${formatDA(settings.freeShippingFrom)}` : 'Partout où nous livrons',
    },
    { icon: PhoneCall, title: 'Appel de confirmation', text: 'Chaque commande vérifiée' },
    settings.hours
      ? { icon: Clock, title: 'Magasin ouvert', text: settings.hours }
      : { icon: Clock, title: 'Conseil en magasin', text: 'Une équipe à votre écoute' },
  ];
  return (
    <section aria-label="Nos services" className="m-compact w-full max-w-[1320px] mx-auto px-4 sm:px-10 pt-6 sm:pt-8">
      <ul className="grid grid-cols-2 lg:grid-cols-4 rounded-2xl border border-[color:var(--ink)]/10 bg-[color:var(--surface)] overflow-hidden divide-[color:var(--ink)]/8 lg:divide-x">
        {items.map(({ icon: Icon, title, text }, i) => (
          <li
            key={title}
            className={`flex items-center gap-3 p-3.5 sm:p-4 min-w-0 ${i < 2 ? 'border-b lg:border-b-0 border-[color:var(--ink)]/8' : ''} ${i % 2 === 0 ? 'border-r lg:border-r-0 border-[color:var(--ink)]/8' : ''}`}
          >
            <span className="w-10 h-10 shrink-0 rounded-full bg-[var(--coral-tint)] flex items-center justify-center">
              <Icon className="w-[18px] h-[18px] text-[var(--coral-deep)]" />
            </span>
            <span className="min-w-0">
              <span className="block font-display text-[13px] sm:text-[14px] font-semibold text-[color:var(--ink)] truncate">{title}</span>
              <span className="block text-[12px] text-[color:var(--mid)] truncate">{text}</span>
            </span>
          </li>
        ))}
      </ul>
    </section>
  );
}
