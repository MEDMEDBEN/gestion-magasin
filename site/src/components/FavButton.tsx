import React from 'react';
import { Heart } from 'lucide-react';
import { motion } from 'motion/react';
import { useFavorites } from '../data/favorites';

/// Cœur « j'aime » d'un article (2026-12-26). Petit rond blanc posé sur la photo.
export function FavButton({ id, name, className = '' }: { id: string; name: string; className?: string }) {
  const { has, toggle } = useFavorites();
  const on = has(id);
  return (
    <motion.button
      type="button"
      whileTap={{ scale: 0.85 }}
      onClick={(e) => {
        e.stopPropagation();
        toggle(id);
      }}
      aria-pressed={on}
      aria-label={on ? `Retirer ${name} des favoris` : `Ajouter ${name} aux favoris`}
      title={on ? 'Retirer des favoris' : 'Ajouter aux favoris'}
      className={`w-9 h-9 rounded-full bg-white/95 border border-[color:var(--ink)]/10 shadow-sm flex items-center justify-center cursor-pointer hover:scale-105 transition-transform ${className}`}
    >
      <motion.span key={String(on)} initial={{ scale: on ? 0.4 : 1 }} animate={{ scale: 1 }} transition={{ type: 'spring', stiffness: 500, damping: 14 }}>
        <Heart className={`w-4 h-4 ${on ? 'fill-[var(--coral)] text-[var(--coral)]' : 'text-[color:var(--ink)]'}`} />
      </motion.span>
    </motion.button>
  );
}
