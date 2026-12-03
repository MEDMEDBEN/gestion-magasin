import { activePromo, promoPrice, slugify } from './site.service';

describe('boutique en ligne — règles', () => {
  it('adresse de fiche : minuscules, sans accents, tirets', () => {
    expect(slugify('Suspension Halo IX')).toBe('suspension-halo-ix');
    expect(slugify('  Câble 3G2,5 — rouleau 100 m ')).toBe(
      'cable-3g2-5-rouleau-100-m',
    );
    expect(slugify('***')).toBe('produit');
    expect(slugify('a'.repeat(100))).toHaveLength(70);
  });

  it('promo : active seulement entre ses dates', () => {
    const now = new Date('2026-12-10T12:00:00Z');
    const base = { promoPercent: 20, promoStartsAt: null, promoEndsAt: null };
    expect(activePromo(base, now)).toBe(20);
    expect(activePromo({ ...base, promoPercent: null }, now)).toBeNull();
    expect(
      activePromo({ ...base, promoStartsAt: new Date('2026-12-11') }, now),
    ).toBeNull();
    expect(
      activePromo({ ...base, promoEndsAt: new Date('2026-12-09') }, now),
    ).toBeNull();
    expect(
      activePromo(
        {
          ...base,
          promoStartsAt: new Date('2026-12-01'),
          promoEndsAt: new Date('2026-12-31'),
        },
        now,
      ),
    ).toBe(20);
  });

  it('prix promo : centimes entiers, arrondis', () => {
    expect(promoPrice(150000, 20)).toBe(120000);
    expect(promoPrice(999, 15)).toBe(849); // 849,15 → 849
    expect(promoPrice(1, 50)).toBe(1); // 0,5 → 1 (arrondi)
  });
});
