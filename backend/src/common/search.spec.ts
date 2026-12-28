import { searchFilter, searchScore, wordsWhere } from './search';

describe('recherche souple (serveur)', () => {
  it('ignore accents, majuscules, ordre des mots ; tolère une faute', () => {
    expect(searchScore('Électricité Benali', 'benali electricite')).not.toBeNull();
    expect(searchScore('Mohamed Benali', 'bnlai')).toBeNull(); // 2 fautes
    expect(searchScore('Mohamed Benali', 'benalli')).not.toBeNull();
    expect(searchScore('0555 12 34 56', '0555123456')).not.toBeNull();
    expect(searchScore('Mohamed Benali', 'karim')).toBeNull();
  });

  it('classe le début de nom en tête', () => {
    const names = ['Karim Ali', 'Ali Bensaid', 'Salim Kalia'];
    expect(searchFilter(names, 'ali', (n) => n)[0]).toBe('Ali Bensaid');
  });

  it('wordsWhere : un bloc par mot, avec la variante sans accent', () => {
    expect(wordsWhere('  ', (w) => [w])).toBeUndefined();
    expect(wordsWhere('Élec 12', (w) => [w])).toEqual({
      AND: [{ OR: ['élec', 'elec'] }, { OR: ['12'] }],
    });
  });
});
