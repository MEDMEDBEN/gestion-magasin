import { useCallback, useEffect, useState } from 'react';

/// Favoris (2026-12-26, demande MEDMEDBEN) : gardés dans ce navigateur
/// seulement (localStorage), sans compte client. Tous les cœurs de la page
/// restent synchronisés par un évènement.
const KEY = 'lookman:favoris';
const EVENT = 'lookman:favoris';

function read(): string[] {
  try {
    const v = JSON.parse(localStorage.getItem(KEY) ?? '[]');
    return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
  } catch {
    return [];
  }
}

export function useFavorites() {
  const [ids, setIds] = useState<string[]>(read);
  useEffect(() => {
    const sync = () => setIds(read());
    window.addEventListener(EVENT, sync);
    window.addEventListener('storage', sync);
    return () => {
      window.removeEventListener(EVENT, sync);
      window.removeEventListener('storage', sync);
    };
  }, []);
  const toggle = useCallback((id: string) => {
    const cur = read();
    const next = cur.includes(id) ? cur.filter((x) => x !== id) : [...cur, id];
    try {
      localStorage.setItem(KEY, JSON.stringify(next));
    } catch {
      // Stockage plein ou bloqué : le cœur reste juste pour cette page.
    }
    setIds(next);
    window.dispatchEvent(new Event(EVENT));
  }, []);
  return { ids, has: (id: string) => ids.includes(id), toggle };
}
