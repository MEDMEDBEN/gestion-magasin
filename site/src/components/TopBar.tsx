import React, { useEffect, useState } from 'react';
import { ArrowUpRight, Menu, Store, X } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import { useCatalog } from '../data/storefront';
import LOGO_BADGE from '../assets/images/logo_lokman_badge.jpg';

export type RouteView = 'home' | 'boutique' | 'journal' | 'produit';

interface TopBarProps {
  activeView: RouteView;
  onNavigate: (view: RouteView) => void;
}

export const TopBar: React.FC<TopBarProps> = ({
  activeView,
  onNavigate,
}) => {
  const [menuOpen, setMenuOpen] = useState(false);
  const { settings } = useCatalog();

  const navItems: { id: RouteView; num: string; label: string }[] = [
    { id: 'home', num: '01', label: 'Accueil' },
    { id: 'boutique', num: '02', label: 'Boutique' },
    { id: 'journal', num: '03', label: 'En place' },
  ];

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setMenuOpen(false);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  useEffect(() => {
    if (!menuOpen) return;
    const prev = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      document.body.style.overflow = prev;
    };
  }, [menuOpen]);

  const handleNav = (id: RouteView) => {
    setMenuOpen(false);
    onNavigate(id);
  };

  return (
    <>
      <header className="fixed top-0 left-0 right-0 z-40 pointer-events-none px-3 sm:px-8 pt-[max(0.75rem,env(safe-area-inset-top))] sm:pt-4 max-w-full">
        <div className="mx-auto max-w-[1440px] flex items-center justify-between gap-2 sm:gap-6 min-w-0">
          {/* Zone 1 : Menu Mobile Latéral + Marque Lookman Elec (Panel arrondi clair) */}
          <div className="pointer-events-auto flex items-center gap-2 min-w-0">
            <button
              type="button"
              onClick={() => setMenuOpen(true)}
              aria-label="Ouvrir le menu de navigation"
              aria-expanded={menuOpen}
              className="md:hidden inline-flex items-center justify-center w-11 h-11 rounded-full bg-[color:var(--surface)]/97 text-[color:var(--ink)] border border-[color:var(--ink)]/12 shadow-[0_8px_20px_-10px_rgba(27,35,30,0.2)] active:scale-95 transition-transform cursor-pointer shrink-0"
            >
              <Menu className="w-5 h-5" />
            </button>

            <a
              href="#/"
              onClick={(e) => {
                e.preventDefault();
                handleNav('home');
              }}
              aria-label="LOKMAN — Accueil"
              className="group shrink-0 rounded-full focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[color:var(--gold)]"
            >
              {/* Logo LOKMAN (2026-12-24) : médaillon or sur noir, à la place
                  de l'ancien bouton blanc au nom. */}
              <img
                src={LOGO_BADGE}
                alt="LOKMAN — Lighting the way"
                width={72}
                height={72}
                className="block w-14 h-14 md:w-[72px] md:h-[72px] rounded-full ring-1 ring-[color:var(--gold)]/60 shadow-[0_10px_26px_-8px_rgba(13,17,15,0.55),0_0_22px_-6px_rgba(223,192,124,0.55)] transition-transform duration-200 group-hover:scale-[1.04] group-active:scale-95"
              />
            </a>
          </div>

          {/* Zone 2 : Navigation épurée desktop */}
          <nav
            aria-label="Navigation principale"
            className="pointer-events-auto hidden md:flex items-center gap-7 lg:gap-9 px-6 h-10 rounded-full border border-[color:var(--ink)]/10 bg-[color:var(--surface)]/97 shadow-[0_8px_24px_-12px_rgba(27,35,30,0.16)]"
          >
            {navItems.map((item) => {
              const active = activeView === item.id;
              return (
                <a
                  key={item.id}
                  href={`#/${item.id === 'home' ? '' : item.id}`}
                  onClick={(e) => {
                    e.preventDefault();
                    handleNav(item.id);
                  }}
                  className={`relative text-[13px] font-display font-medium whitespace-nowrap shrink-0 py-1.5 transition-colors duration-150 ${
                    active
                      ? 'text-[color:var(--sage-deep)] font-semibold'
                      : 'text-[color:var(--mid)] hover:text-[color:var(--ink)]'
                  }`}
                >
                  {item.label}
                  {active && (
                    <span
                      aria-hidden="true"
                      className="absolute left-0 right-0 -bottom-0.5 h-[2px] rounded-full bg-[var(--coral)]"
                    />
                  )}
                </a>
              );
            })}
          </nav>

          {/* Zone 3 (2026-12-26) : plus de panier, achat direct depuis chaque
              fiche ; le bouton mène à la boutique. */}
          <div className="pointer-events-auto relative flex items-center shrink-0">
            <button
              type="button"
              onClick={() => handleNav('boutique')}
              className="btn-coral min-h-[44px] md:min-h-[40px] !px-4 !text-[12.5px]"
            >
              <Store className="w-4 h-4" />
              <span className="hidden sm:inline">Acheter en ligne</span>
              <span className="sm:hidden">Boutique</span>
            </button>
          </div>
        </div>
      </header>

      {/* Menu Latéral Mobile (Drawer coulissant depuis la gauche) */}
      <AnimatePresence>
        {menuOpen && (
          <div
            className="fixed inset-0 z-50 md:hidden flex"
            role="dialog"
            aria-modal="true"
            aria-label="Menu principal"
          >
            <motion.div
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.2 }}
              onClick={() => setMenuOpen(false)}
              className="absolute inset-0 bg-[color:var(--ink)]/40 "
            />

            <motion.aside
              initial={{ x: '-100%' }}
              animate={{ x: 0 }}
              exit={{ x: '-100%' }}
              transition={{ type: 'spring', stiffness: 360, damping: 36 }}
              className="relative z-10 w-[82vw] max-w-[320px] h-full bg-[color:var(--surface)] text-[color:var(--ink)] border-r border-[color:var(--ink)]/10 rounded-r-3xl flex flex-col justify-between p-5 shadow-2xl"
            >
              <div>
                <div className="flex items-center justify-between pb-4 border-b border-[color:var(--ink)]/10">
                  <img src={LOGO_BADGE} alt="LOKMAN" width={56} height={56} className="w-14 h-14 rounded-full ring-1 ring-[color:var(--gold)]/60" />
                  <button
                    type="button"
                    onClick={() => setMenuOpen(false)}
                    aria-label="Fermer le menu"
                    className="w-11 h-11 rounded-full bg-[color:var(--bg)] border border-[color:var(--ink)]/10 flex items-center justify-center text-[color:var(--ink)] active:scale-95 transition-transform cursor-pointer"
                  >
                    <X className="w-5 h-5" />
                  </button>
                </div>

                <nav className="mt-5 flex flex-col gap-1.5">
                  {navItems.map((item) => {
                    const active = activeView === item.id;
                    return (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => handleNav(item.id)}
                        className={`flex items-center justify-between py-3.5 px-3.5 rounded-2xl text-left cursor-pointer transition-colors ${
                          active
                            ? 'bg-[color:var(--sage-deep)]/12 text-[color:var(--sage-deep)]'
                            : 'text-[color:var(--ink)] hover:bg-[color:var(--bg)]/70'
                        }`}
                      >
                        <div className="flex items-baseline gap-3">
                          <span className="num-soft text-[12.5px] text-[var(--coral)]">
                            {item.num}
                          </span>
                          <span className="font-display text-[18px] font-semibold tracking-[-0.02em]">
                            {item.label}
                          </span>
                        </div>
                        <ArrowUpRight
                          className={`w-4 h-4 ${
                            active ? 'text-[color:var(--sage-deep)]' : 'text-[color:var(--mid)]/50'
                          }`}
                        />
                      </button>
                    );
                  })}
                </nav>
              </div>

              <div className="pt-4 border-t border-[color:var(--ink)]/10 space-y-3">
                {settings.address && (
                  <p className="text-[12px] text-[color:var(--mid)]">{settings.address}</p>
                )}
                <button
                  type="button"
                  onClick={() => handleNav('boutique')}
                  className="w-full btn-coral min-h-[46px]"
                >
                  Voir toute la boutique
                </button>
              </div>
            </motion.aside>
          </div>
        )}
      </AnimatePresence>
    </>
  );
};
