import React, { useEffect, useState } from 'react';
import { ArrowUpRight, Menu, ShoppingBag, X } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import { useCatalog } from '../data/storefront';
import LOGO_BADGE from '../assets/images/logo_lokman_badge.jpg';

export type RouteView = 'home' | 'boutique' | 'journal' | 'produit';

interface TopBarProps {
  activeView: RouteView;
  onNavigate: (view: RouteView) => void;
  cartCount: number;
  /// Change à chaque ajout : le bouton rebondit et la bulle apparaît.
  cartNudge?: number;
  onOpenCart: () => void;
}

export const TopBar: React.FC<TopBarProps> = ({
  activeView,
  onNavigate,
  cartCount,
  cartNudge = 0,
  onOpenCart,
}) => {
  const [menuOpen, setMenuOpen] = useState(false);
  const [nudgeShown, setNudgeShown] = useState(false);

  useEffect(() => {
    if (!cartNudge) return;
    setNudgeShown(true);
    const t = window.setTimeout(() => setNudgeShown(false), 6000);
    return () => window.clearTimeout(t);
  }, [cartNudge]);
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
              className="md:hidden inline-flex items-center justify-center w-11 h-11 rounded-full bg-[#F7F8F6]/97 text-[#1B231E] border border-[#1B231E]/12 shadow-[0_8px_20px_-10px_rgba(27,35,30,0.2)] active:scale-95 transition-transform cursor-pointer shrink-0"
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
              className="group shrink-0 rounded-full focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#C29B52]"
            >
              {/* Logo LOKMAN (2026-12-24) : médaillon or sur noir, à la place
                  de l'ancien bouton blanc au nom. */}
              <img
                src={LOGO_BADGE}
                alt="LOKMAN — Lighting the way"
                width={72}
                height={72}
                className="block w-14 h-14 md:w-[72px] md:h-[72px] rounded-full ring-1 ring-[#C29B52]/60 shadow-[0_10px_26px_-8px_rgba(13,17,15,0.55),0_0_22px_-6px_rgba(223,192,124,0.55)] transition-transform duration-200 group-hover:scale-[1.04] group-active:scale-95"
              />
            </a>
          </div>

          {/* Zone 2 : Navigation épurée desktop */}
          <nav
            aria-label="Navigation principale"
            className="pointer-events-auto hidden md:flex items-center gap-7 lg:gap-9 px-6 h-10 rounded-full border border-[#1B231E]/10 bg-[#F7F8F6]/97 shadow-[0_8px_24px_-12px_rgba(27,35,30,0.16)]"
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
                      ? 'text-[#4E6C58] font-semibold'
                      : 'text-[#536058] hover:text-[#1B231E]'
                  }`}
                >
                  {item.label}
                  {active && (
                    <span
                      aria-hidden="true"
                      className="absolute left-0 right-0 -bottom-0.5 h-[2px] rounded-full bg-[#4E6C58]"
                    />
                  )}
                </a>
              );
            })}
          </nav>

          {/* Zone 3 : Panier (Bouton arrondi sauge & or) */}
          <div className="pointer-events-auto relative flex items-center shrink-0">
            <motion.button
              key={cartNudge}
              data-cart-target
              initial={cartNudge ? { scale: 1.18 } : false}
              animate={{ scale: 1 }}
              transition={{ type: 'spring', stiffness: 420, damping: 12 }}
              type="button"
              onClick={() => {
                setNudgeShown(false);
                onOpenCart();
              }}
              className="inline-flex items-center gap-2 px-3.5 sm:px-4 min-h-[44px] md:min-h-[40px] rounded-full bg-[#4E6C58] text-[#F7F8F6] border border-[#4E6C58] font-display text-[12.5px] font-semibold shadow-[0_8px_20px_-8px_rgba(78,108,88,0.45)] hover:bg-[#3f5948] active:scale-95 transition-all cursor-pointer whitespace-nowrap"
            >
              <ShoppingBag className="w-4 h-4 text-[#E5C98A]" />
              <span className="hidden sm:inline">Panier</span>
              <span className="num-soft text-[12px] px-1.5 py-0.5 rounded-full bg-white/16 text-[#F7F8F6]">
                {cartCount}
              </span>
            </motion.button>
            <AnimatePresence>
              {nudgeShown && cartCount > 0 && (
                <motion.button
                  type="button"
                  initial={{ opacity: 0, y: -6, scale: 0.92 }}
                  animate={{ opacity: 1, y: 0, scale: 1 }}
                  exit={{ opacity: 0, y: -6, scale: 0.92 }}
                  transition={{ duration: 0.22 }}
                  onClick={() => {
                    setNudgeShown(false);
                    onOpenCart();
                  }}
                  className="absolute right-0 top-full mt-2.5 whitespace-nowrap rounded-full bg-[#1B231E] text-[#F7F8F6] border border-[#C29B52]/70 px-3.5 py-1.5 text-[12px] font-display font-semibold shadow-[0_10px_24px_-10px_rgba(13,17,15,0.6)] cursor-pointer"
                >
                  <span aria-hidden="true" className="absolute -top-1 right-6 w-2 h-2 rotate-45 bg-[#1B231E] border-l border-t border-[#C29B52]/70" />
                  Terminez votre achat ! <span className="text-[#E5C98A]">→</span>
                </motion.button>
              )}
            </AnimatePresence>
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
              className="absolute inset-0 bg-[#1B231E]/40 "
            />

            <motion.aside
              initial={{ x: '-100%' }}
              animate={{ x: 0 }}
              exit={{ x: '-100%' }}
              transition={{ type: 'spring', stiffness: 360, damping: 36 }}
              className="relative z-10 w-[82vw] max-w-[320px] h-full bg-[#F7F8F6] text-[#1B231E] border-r border-[#1B231E]/10 rounded-r-3xl flex flex-col justify-between p-5 shadow-2xl"
            >
              <div>
                <div className="flex items-center justify-between pb-4 border-b border-[#1B231E]/10">
                  <img src={LOGO_BADGE} alt="LOKMAN" width={56} height={56} className="w-14 h-14 rounded-full ring-1 ring-[#C29B52]/60" />
                  <button
                    type="button"
                    onClick={() => setMenuOpen(false)}
                    aria-label="Fermer le menu"
                    className="w-11 h-11 rounded-full bg-[#EAECE9] border border-[#1B231E]/10 flex items-center justify-center text-[#1B231E] active:scale-95 transition-transform cursor-pointer"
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
                            ? 'bg-[#4E6C58]/12 text-[#4E6C58]'
                            : 'text-[#1B231E] hover:bg-[#EAECE9]/70'
                        }`}
                      >
                        <div className="flex items-baseline gap-3">
                          <span className="num-soft text-[12.5px] text-[#C29B52]">
                            {item.num}
                          </span>
                          <span className="font-display text-[18px] font-semibold tracking-[-0.02em]">
                            {item.label}
                          </span>
                        </div>
                        <ArrowUpRight
                          className={`w-4 h-4 ${
                            active ? 'text-[#4E6C58]' : 'text-[#536058]/50'
                          }`}
                        />
                      </button>
                    );
                  })}
                </nav>
              </div>

              <div className="pt-4 border-t border-[#1B231E]/10 space-y-3">
                {settings.address && (
                  <p className="text-[12px] text-[#536058]">{settings.address}</p>
                )}
                <button
                  type="button"
                  onClick={() => {
                    setMenuOpen(false);
                    onOpenCart();
                  }}
                  className="w-full btn-sage min-h-[46px]"
                >
                  Ouvrir le panier ({cartCount})
                </button>
              </div>
            </motion.aside>
          </div>
        )}
      </AnimatePresence>
    </>
  );
};
