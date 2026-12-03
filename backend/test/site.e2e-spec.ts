import * as request from 'supertest';
import { RoleCode } from '../src/common/auth.decorators';
import { PrismaService } from '../src/prisma/prisma.service';
import { createE2eApp, createTestUser, E2eApp } from './helpers/e2e-app';

/// Boutique en ligne (2026-12-03). Éprouvé : le vendeur et l'admin gèrent
/// les fiches, le magasinier non ; la vitrine PUBLIQUE (sans compte) ne
/// montre que les fiches publiées d'articles actifs ayant un prix, sans
/// stock ni coût ; une photo n'est publique que si sa fiche l'est.
describe('Boutique en ligne (e2e)', () => {
  let e2e: E2eApp;
  let prisma: PrismaService;
  let server: E2eApp['server'];
  const suffix = Date.now();
  const PASSWORD = 'MotDePasseTemp1!';
  const userIds: string[] = [];
  const productIds: string[] = [];
  const tokens: Record<string, string> = {};
  let detailId = '';
  // PNG 1 × 1 valide.
  const png = Buffer.from(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    'base64',
  );

  const product = async (n: number, price?: number) => {
    const created = await prisma.product.create({
      data: {
        sku: `E2E-SITE-${suffix}-${n}`,
        barcode: `S${String(suffix).slice(-8)}${n}`,
        name: `Suspension Halo ${n}`,
        lastPurchasePriceHt: 50000,
        prices:
          price === undefined
            ? undefined
            : { create: [{ priceTierId: detailId, priceHt: price }] },
      },
    });
    productIds.push(created.id);
    return created.id;
  };

  const as = (who: string) => ({
    get: (url: string) =>
      request(server).get(url).set('Authorization', `Bearer ${tokens[who]}`),
    post: (url: string) =>
      request(server).post(url).set('Authorization', `Bearer ${tokens[who]}`),
    patch: (url: string) =>
      request(server).patch(url).set('Authorization', `Bearer ${tokens[who]}`),
    delete: (url: string) =>
      request(server).delete(url).set('Authorization', `Bearer ${tokens[who]}`),
  });

  beforeAll(async () => {
    e2e = await createE2eApp();
    prisma = e2e.prisma;
    server = e2e.server;
    detailId = (
      await prisma.priceTier.findUniqueOrThrow({ where: { code: 'DETAIL' } })
    ).id;
    for (const [key, role] of [
      ['admin', RoleCode.ADMIN],
      ['vendeur', RoleCode.VENDEUR],
      ['magasinier', RoleCode.MAGASINIER],
    ] as const) {
      const email = `e2e-site-${key}-${suffix}@test.local`;
      const user = await createTestUser(prisma, {
        email,
        password: PASSWORD,
        roles: [role],
      });
      userIds.push(user.id);
      tokens[key] = (
        await request(server)
          .post('/api/auth/login')
          .send({ identifier: email, password: PASSWORD })
          .expect(200)
      ).body.accessToken;
    }
  });

  afterAll(async () => {
    await prisma.sitePublication.deleteMany({
      where: { productId: { in: productIds } },
    });
    await prisma.product.deleteMany({ where: { id: { in: productIds } } });
    await prisma.auditLog.deleteMany({ where: { userId: { in: userIds } } });
    await prisma.user.deleteMany({ where: { id: { in: userIds } } });
    await e2e.app.close();
  });

  it('droits : vendeur et admin publient, le magasinier non', async () => {
    const p = await product(1, 150000);
    await as('magasinier')
      .post('/api/site/publications')
      .send({ productId: p })
      .expect(403);
    await as('magasinier').get('/api/site/publications').expect(403);
    const res = await as('vendeur')
      .post('/api/site/publications')
      .send({ productId: p, title: 'Halo IX — sauge' })
      .expect(201);
    expect(res.body.slug).toBe('halo-ix-sauge');
    expect(res.body.status).toBe('BROUILLON');
    expect(res.body.product.priceHt).toBe(150000);
    // Une seule fiche par article.
    await as('admin')
      .post('/api/site/publications')
      .send({ productId: p })
      .expect(409);
    // Sans compte : refusé.
    await request(server).get('/api/site/publications').expect(401);
  });

  it('vitrine publique : publiées seulement, prix et promo, ni stock ni coût', async () => {
    const pub = await product(2, 200000);
    const draft = await product(3, 90000);
    const noPrice = await product(4);
    const created = await as('vendeur')
      .post('/api/site/publications')
      .send({
        productId: pub,
        title: `Lampe publiée ${suffix}`,
        status: 'PUBLIE',
        promoPercent: 25,
        category: 'Suspensions',
        specs: [{ label: 'Puissance', value: '12 W' }],
        variants: [{ name: 'Sauge', colorHex: '#74967f' }],
      })
      .expect(201);
    await as('vendeur')
      .post('/api/site/publications')
      .send({ productId: draft, title: `Brouillon ${suffix}` })
      .expect(201);
    await as('vendeur')
      .post('/api/site/publications')
      .send({
        productId: noPrice,
        title: `Sans prix ${suffix}`,
        status: 'PUBLIE',
      })
      .expect(201);

    const list = await request(server)
      .get('/api/storefront/products')
      .expect(200);
    const titles = (list.body as { title: string }[]).map((p) => p.title);
    expect(titles).toContain(`Lampe publiée ${suffix}`);
    expect(titles).not.toContain(`Brouillon ${suffix}`);
    expect(titles).not.toContain(`Sans prix ${suffix}`);

    const one = await request(server)
      .get(`/api/storefront/products/${created.body.slug}`)
      .expect(200);
    expect(one.body).toMatchObject({
      price: 200000,
      promoPercent: 25,
      promoPrice: 150000,
      category: 'Suspensions',
      specs: [{ label: 'Puissance', value: '12 W' }],
      variants: [{ name: 'Sauge', colorHex: '#74967F', image: null }],
    });
    // Rien d'interne ne sort.
    const raw = JSON.stringify(one.body);
    for (const leak of [
      'sku',
      'productId',
      'lastPurchase',
      'stock',
      'quantity',
    ]) {
      expect(raw).not.toContain(leak);
    }
  });

  it('photos : contrôle du format ; publique seulement si la fiche est publiée', async () => {
    const p = await product(5, 10000);
    const created = await as('admin')
      .post('/api/site/publications')
      .send({ productId: p, title: `Photo ${suffix}` })
      .expect(201);
    const id = created.body.id as string;
    await as('vendeur')
      .post(`/api/site/publications/${id}/images`)
      .attach('image', Buffer.from('pas une image'), 'faux.jpg')
      .expect(422);
    const withPhoto = await as('vendeur')
      .post(`/api/site/publications/${id}/images`)
      .attach('image', png, 'photo.png')
      .expect(201);
    const imageId = withPhoto.body.images[0].id as string;

    // Brouillon : la photo n'est pas publique, mais le logiciel la lit.
    await request(server).get(`/api/storefront/images/${imageId}`).expect(404);
    await as('vendeur')
      .get(`/api/site/publications/images/${imageId}`)
      .expect(200);

    await as('vendeur')
      .patch(`/api/site/publications/${id}`)
      .send({ status: 'PUBLIE' })
      .expect(200);
    const photo = await request(server)
      .get(`/api/storefront/images/${imageId}`)
      .expect(200);
    expect(photo.headers['content-type']).toBe('image/png');

    // Une photo d'une autre fiche ne peut pas être mise en ordre ici.
    await as('vendeur')
      .patch(`/api/site/publications/${id}`)
      .send({ imageOrder: ['01a00000-0000-7000-8000-000000000000'] })
      .expect(400);
  });

  it('adresse : générée unique, une adresse prise est refusée', async () => {
    const a = await product(6, 1000);
    const b = await product(7, 1000);
    const first = await as('admin')
      .post('/api/site/publications')
      .send({ productId: a, title: `Double ${suffix}` })
      .expect(201);
    const second = await as('admin')
      .post('/api/site/publications')
      .send({ productId: b, title: `Double ${suffix}` })
      .expect(201);
    expect(second.body.slug).toBe(`${first.body.slug}-2`);
    await as('admin')
      .patch(`/api/site/publications/${second.body.id}`)
      .send({ slug: first.body.slug })
      .expect(409);
    // Supprimer la fiche ne touche pas l'article.
    await as('admin')
      .delete(`/api/site/publications/${second.body.id}`)
      .expect(204);
    expect(await prisma.product.count({ where: { id: b } })).toBe(1);
  });
});
