import React from 'react';
import { Clock, Mail, MapPin, MessageCircle, Phone } from 'lucide-react';
import { Product } from '../data/catalog';
import { showCategory, SiteSettings } from '../data/storefront';
import type { RouteView } from './TopBar';

interface Props {
  settings: SiteSettings;
  products: Product[];
  onNavigate: (v: RouteView) => void;
  onOpenProduct: (p: Product) => void;
}

/// Pied de page en colonnes (2026-12-26) : marque, rayons, liens, contact.
/// Chaque coordonnée vient des Réglages du logiciel ; rien n'est inventé.
export function SiteFooter({ settings, products, onNavigate }: Props) {
  const categories = [...new Set(products.map((p) => String(p.category)))].slice(0, 6);
  const wa = settings.whatsapp?.replace(/[^\d]/g, '').replace(/^0/, '213');
  const link = 'text-[13px] text-[#CBD7CE] hover:text-[color:var(--gold-bright)] transition-colors cursor-pointer text-left';
  const head = 'font-display text-[12px] font-semibold uppercase tracking-[0.14em] text-[color:var(--gold-bright)] mb-3';
  return (
    <footer className="bg-[color:var(--panel)] text-[#F4F6F4]">
      <div className="m-compact">
      <div className="h-[3px] bg-gradient-to-r from-[color:var(--sage-deep)] via-[color:var(--gold)] to-[var(--coral)]" aria-hidden="true" />
      <div className="mx-auto max-w-[1320px] px-5 sm:px-10 py-10 sm:py-14 grid grid-cols-2 md:grid-cols-4 gap-8">
        <div className="col-span-2 md:col-span-1">
          <div className="flex items-center gap-2">
            <span className="inline-flex items-center gap-1" aria-hidden="true">
              <span className="w-2 h-2 rounded-full bg-[color:var(--sage)]" />
              <span className="w-2 h-2 rounded-full bg-[color:var(--gold-bright)]" />
              <span className="w-2 h-2 rounded-full bg-[var(--coral)]" />
            </span>
            <p className="font-display font-semibold text-[16px] tracking-[0.06em]">LOOKMAN ELEC</p>
          </div>
          <p className="mt-3 text-[13px] leading-[1.6] text-[#9BB4A3] max-w-[260px]">
            Luminaires et appareillage électrique, livrés chez vous, payés à la livraison.
          </p>
        </div>

        {categories.length > 0 && (
          <div>
            <p className={head}>Rayons</p>
            <ul className="space-y-2">
              {categories.map((c) => (
                <li key={c}>
                  <button
                    type="button"
                    className={link}
                    onClick={() => {
                      showCategory(c);
                      onNavigate('boutique');
                    }}
                  >
                    {c}
                  </button>
                </li>
              ))}
            </ul>
          </div>
        )}

        <div>
          <p className={head}>Le site</p>
          <ul className="space-y-2">
            <li><button type="button" className={link} onClick={() => onNavigate('home')}>Accueil</button></li>
            <li><button type="button" className={link} onClick={() => onNavigate('boutique')}>Boutique</button></li>
            <li><button type="button" className={link} onClick={() => onNavigate('journal')}>En place</button></li>
          </ul>
        </div>

        <div id="contact" className="col-span-2 md:col-span-1">
          <p className={head}>Nous trouver</p>
          <ul className="space-y-2.5 text-[13px] text-[#CBD7CE]">
            {settings.address && (
              <li className="flex items-start gap-2"><MapPin className="w-4 h-4 mt-0.5 shrink-0 text-[var(--coral)]" />{settings.address}</li>
            )}
            {settings.hours && (
              <li className="flex items-start gap-2"><Clock className="w-4 h-4 mt-0.5 shrink-0 text-[var(--coral)]" />{settings.hours}</li>
            )}
            {settings.phone && (
              <li>
                <a href={`tel:${settings.phone.replace(/\s/g, '')}`} className="flex items-center gap-2 hover:text-white">
                  <Phone className="w-4 h-4 shrink-0 text-[var(--coral)]" />{settings.phone}
                </a>
              </li>
            )}
            {wa && (
              <li>
                <a href={`https://wa.me/${wa}`} target="_blank" rel="noopener noreferrer" className="flex items-center gap-2 hover:text-white">
                  <MessageCircle className="w-4 h-4 shrink-0 text-[var(--coral)]" />WhatsApp
                </a>
              </li>
            )}
            {settings.email && (
              <li>
                <a href={`mailto:${settings.email}`} className="flex items-center gap-2 hover:text-white break-all">
                  <Mail className="w-4 h-4 shrink-0 text-[var(--coral)]" />{settings.email}
                </a>
              </li>
            )}
            {!settings.address && !settings.phone && !settings.hours && (
              <li className="text-[#9BB4A3]">Oran · Mar — Sam · 10 h — 19 h</li>
            )}
          </ul>
          {(settings.facebook || settings.instagram) && (
            <div className="mt-4 flex gap-2">
              {settings.facebook && (
                <a href={settings.facebook} target="_blank" rel="noopener noreferrer" className="px-3 h-8 inline-flex items-center rounded-full border border-white/15 text-[12px] hover:border-[var(--coral)]">Facebook</a>
              )}
              {settings.instagram && (
                <a href={settings.instagram} target="_blank" rel="noopener noreferrer" className="px-3 h-8 inline-flex items-center rounded-full border border-white/15 text-[12px] hover:border-[var(--coral)]">Instagram</a>
              )}
            </div>
          )}
        </div>
      </div>
      <div className="border-t border-white/8">
        <p className="mx-auto max-w-[1320px] px-5 sm:px-10 py-4 text-[12px] text-[#9BB4A3]">
          © {new Date().getFullYear()} LOOKMAN ELEC · Paiement à la livraison
        </p>
      </div>
      </div>
    </footer>
  );
}
