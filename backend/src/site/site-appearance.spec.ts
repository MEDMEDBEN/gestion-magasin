import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { SiteSettingsInputDto } from './dto/site-shop.dto';
import { SiteShopService } from './site-shop.service';

/// Apparence du site (2026-12-26) : seules des couleurs #RRGGBB entrent et
/// sortent, la valeur finissant dans le CSS public.
describe('Apparence du site', () => {
  const errorsOf = async (body: unknown) =>
    validate(plainToInstance(SiteSettingsInputDto, body), { whitelist: true, forbidNonWhitelisted: true });

  it('accepte une palette et des textes valides', async () => {
    const errors = await errorsOf({
      appearance: {
        colors: { background: '#FFFFFF', primary: '#1e3328', accent: '#E2603F' },
        hero: { title: 'Bienvenue', benefits: ['Livraison 58 wilayas'] },
      },
    });
    expect(errors).toHaveLength(0);
  });

  it('refuse une couleur qui n’est pas #RRGGBB (injection CSS)', async () => {
    for (const bad of ['red', '#FFF', '#12345G', 'url(javascript:alert(1))', '#123456; color: red']) {
      const errors = await errorsOf({ appearance: { colors: { accent: bad } } });
      expect(errors.length).toBeGreaterThan(0);
    }
  });

  it('refuse une clé de couleur inconnue et un texte trop long', async () => {
    expect((await errorsOf({ appearance: { colors: { hack: '#000000' } } })).length).toBeGreaterThan(0);
    expect((await errorsOf({ appearance: { hero: { title: 'x'.repeat(121) } } })).length).toBeGreaterThan(0);
  });

  it('ne publie que les couleurs valides et les textes non vides', () => {
    expect(
      SiteShopService.publicAppearance({
        colors: { accent: '#E2603F', primary: 'nope' },
        hero: { title: '  ', lead: 'Bonjour', benefits: ['A'] },
      }),
    ).toEqual({ colors: { accent: '#E2603F' }, hero: { lead: 'Bonjour', benefits: ['A'] } });
    expect(SiteShopService.publicAppearance(null)).toBeNull();
    expect(SiteShopService.publicAppearance([] as never)).toBeNull();
  });

  it('photo d’accueil : un identifiant UUID seulement', async () => {
    const id = '0f8fad5b-d9cb-469f-a165-70867728950e';
    expect(await errorsOf({ appearance: { hero: { imageId: id } } })).toHaveLength(0);
    for (const bad of ['../etc/passwd', 'https://evil.example/x.jpg', '123']) {
      expect((await errorsOf({ appearance: { hero: { imageId: bad } } })).length).toBeGreaterThan(0);
    }
  });

  it('publie l’adresse de la photo si elle existe, jamais l’identifiant brut', async () => {
    const id = '0f8fad5b-d9cb-469f-a165-70867728950e';
    const make = (found: boolean) =>
      new SiteShopService({
        siteMedia: { findUnique: jest.fn().mockResolvedValue(found ? { id } : null) },
      } as never);
    const raw = { colors: {}, hero: { title: 'Salut', imageId: id } };
    const withImage = await (make(true) as never as { appearanceWithImage: (r: unknown) => Promise<unknown> }).appearanceWithImage(raw);
    expect(withImage).toEqual({ colors: {}, hero: { title: 'Salut', image: `/api/storefront/media/${id}` } });
    const gone = await (make(false) as never as { appearanceWithImage: (r: unknown) => Promise<unknown> }).appearanceWithImage(raw);
    expect(gone).toEqual({ colors: {}, hero: { title: 'Salut' } });
  });
});
