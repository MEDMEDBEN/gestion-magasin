import { ThrottlerStorage, ThrottlerStorageService } from '@nestjs/throttler';
import * as request from 'supertest';
import { RoleCode } from '../src/common/auth.decorators';
import { PrismaService } from '../src/prisma/prisma.service';
import { createE2eApp, createTestUser, E2eApp } from './helpers/e2e-app';

/// Commandes du site (2026-12-06) : prix recalculés par le serveur, garde-fous
/// publics (téléphone, liste noire, fermeture), droits, états, indicateurs.
describe('Boutique en ligne — commandes (e2e)', () => {
  let e2e: E2eApp;
  let prisma: PrismaService;
  let server: E2eApp['server'];
  const suffix = Date.now();
  const PASSWORD = 'MotDePasseTemp1!';
  const userIds: string[] = [];
  const productIds: string[] = [];
  const tokens: Record<string, string> = {};
  let slug = '';
  const mediaIds: string[] = [];
  const png = Buffer.from(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    'base64',
  );
  const phone = `055${String(suffix).slice(-7)}`;
  const phone2 = `056${String(suffix).slice(-7)}`;

  const as = (who: string) => ({
    get: (url: string) =>
      request(server).get(url).set('Authorization', `Bearer ${tokens[who]}`),
    patch: (url: string) =>
      request(server).patch(url).set('Authorization', `Bearer ${tokens[who]}`),
    put: (url: string) =>
      request(server).put(url).set('Authorization', `Bearer ${tokens[who]}`),
    post: (url: string) =>
      request(server).post(url).set('Authorization', `Bearer ${tokens[who]}`),
    delete: (url: string) =>
      request(server).delete(url).set('Authorization', `Bearer ${tokens[who]}`),
  });
  const order = (body: object) =>
    request(server).post('/api/storefront/orders').send(body);

  beforeAll(async () => {
    e2e = await createE2eApp();
    prisma = e2e.prisma;
    server = e2e.server;
    const detail = await prisma.priceTier.findUniqueOrThrow({
      where: { code: 'DETAIL' },
    });
    const product = await prisma.product.create({
      data: {
        sku: `E2E-ORD-${suffix}`,
        barcode: `O${String(suffix).slice(-9)}`,
        name: `Lampe commande ${suffix}`,
        prices: { create: [{ priceTierId: detail.id, priceHt: 100000 }] },
      },
    });
    productIds.push(product.id);
    slug = `lampe-cmd-${suffix}`;
    await prisma.sitePublication.create({
      data: {
        productId: product.id,
        slug,
        title: 'Lampe commande',
        status: 'PUBLIE',
        variants: { create: [{ name: 'Sauge', colorHex: '#74967F' }] },
      },
    });
    for (const [key, role] of [
      ['admin', RoleCode.ADMIN],
      ['vendeur', RoleCode.VENDEUR],
      ['magasinier', RoleCode.MAGASINIER],
    ] as const) {
      const email = `e2e-ord-${key}-${suffix}@test.local`;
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
    await prisma.siteOrder.deleteMany({
      where: { phone: { in: [phone, phone2] } },
    });
    await prisma.siteBlockedPhone.deleteMany({
      where: { phone: '0661000000' },
    });
    await prisma.siteSettings.deleteMany({ where: { id: 1 } });
    await prisma.siteMedia.deleteMany({ where: { id: { in: mediaIds } } });
    await prisma.sitePublication.deleteMany({
      where: { productId: { in: productIds } },
    });
    await prisma.product.deleteMany({ where: { id: { in: productIds } } });
    await prisma.auditLog.deleteMany({ where: { userId: { in: userIds } } });
    await prisma.user.deleteMany({ where: { id: { in: userIds } } });
    await e2e.app.close();
  });

  it('commande : prix du SERVEUR (promo générale comprise), jamais celui du site', async () => {
    await as('admin')
      .put('/api/site/admin/settings')
      .send({ globalPromoPercent: 10 })
      .expect(200);
    const res = await order({
      customerName: 'Lokman Test',
      phone: '+213 ' + phone.slice(1),
      wilaya: 'Oran',
      lines: [{ slug, variant: 'Sauge', quantity: 2, price: 1 }],
    });
    // `price` n'est pas un champ accepté : la requête est refusée telle quelle.
    expect(res.status).toBe(400);
    const ok = await order({
      customerName: 'Lokman Test',
      phone: '+213 ' + phone.slice(1),
      wilaya: 'Oran',
      lines: [{ slug, variant: 'Sauge', quantity: 2 }],
    }).expect(201);
    expect(ok.body.total).toBe(180000); // 2 × (1 000 DA − 10 %)
    const saved = await prisma.siteOrder.findUniqueOrThrow({
      where: { number: ok.body.number },
      include: { lines: true },
    });
    expect(saved.phone).toBe(phone);
    expect(saved.lines[0]).toMatchObject({
      variantName: 'Sauge',
      unitPrice: 90000,
      lineTotal: 180000,
    });
    await as('admin')
      .put('/api/site/admin/settings')
      .send({ globalPromoPercent: null })
      .expect(200);
  });

  it('prix du SITE : affiché par la vitrine ET appliqué à la commande', async () => {
    const pub = await prisma.sitePublication.findUniqueOrThrow({
      where: { slug },
    });
    await as('vendeur')
      .patch(`/api/site/publications/${pub.id}`)
      .send({ sitePrice: 0 })
      .expect(400);
    const saved = await as('vendeur')
      .patch(`/api/site/publications/${pub.id}`)
      .send({ sitePrice: 75000 })
      .expect(200);
    expect(saved.body.sitePrice).toBe(75000);
    expect(saved.body.product.priceHt).toBe(100000); // le tarif reste
    const shown = await request(server)
      .get(`/api/storefront/products/${slug}`)
      .expect(200);
    expect(shown.body.price).toBe(75000);
    const ok = await order({
      customerName: 'Lokman Test',
      phone: phone2,
      wilaya: 'Oran',
      lines: [{ slug, quantity: 2 }],
    }).expect(201);
    expect(ok.body.total).toBe(150000);
    // Promo en nouveau prix : ancien prix barré, nouveau prix facturé.
    await as('vendeur')
      .patch(`/api/site/publications/${pub.id}`)
      .send({ promoFixedPrice: 60000 })
      .expect(200);
    const promo = await request(server)
      .get(`/api/storefront/products/${slug}`)
      .expect(200);
    expect(promo.body).toMatchObject({
      price: 75000,
      promoPrice: 60000,
      promoPercent: 20,
    });
    const promoOrder = await order({
      customerName: 'Lokman Test',
      phone: phone2,
      wilaya: 'Oran',
      lines: [{ slug, quantity: 1 }],
    }).expect(201);
    expect(promoOrder.body.total).toBe(60000);
    await as('vendeur')
      .patch(`/api/site/publications/${pub.id}`)
      .send({ promoFixedPrice: null })
      .expect(200);
    // Vidé : retour au tarif.
    await as('vendeur')
      .patch(`/api/site/publications/${pub.id}`)
      .send({ sitePrice: null })
      .expect(200);
    const back = await request(server)
      .get(`/api/storefront/products/${slug}`)
      .expect(200);
    expect(back.body.price).toBe(100000);
  });

  it('mise en page : admin seul, zones résolues pour le site, médiathèque', async () => {
    const pub = await prisma.sitePublication.findUniqueOrThrow({
      where: { slug },
    });
    // Médiathèque : admin seul ; format contrôlé.
    await as('vendeur')
      .post('/api/site/admin/media')
      .attach('image', png, 'a.png')
      .expect(403);
    await as('admin')
      .post('/api/site/admin/media')
      .attach('image', Buffer.from('pas une image'), 'a.png')
      .expect(422);
    const media = await as('admin')
      .post('/api/site/admin/media')
      .attach('image', png, 'a.png')
      .expect(201);
    mediaIds.push(media.body.id);
    const pic = await request(server)
      .get(`/api/storefront/media/${media.body.id}`)
      .expect(200);
    expect(pic.headers['content-type']).toBe('image/png');

    const sections = [
      { id: 'h', type: 'hero', visible: true },
      {
        id: 'b',
        type: 'banner',
        visible: true,
        title: 'Soldes',
        buttonLabel: 'Voir',
        buttonLink: 'produit',
        buttonPublicationId: pub.id,
        mediaIds: [media.body.id, '01a00000-0000-7000-8000-000000000000'],
      },
      {
        id: 'p',
        type: 'products',
        visible: true,
        publicationIds: [pub.id, '01a00000-0000-7000-8000-000000000001'],
      },
      {
        id: 'c',
        type: 'categoryCards',
        visible: true,
        items: [
          { title: 'Lustres', mediaId: media.body.id },
          { title: 'Spots', mediaId: '01a00000-0000-7000-8000-000000000002' },
        ],
      },
      {
        id: 't',
        type: 'text',
        visible: true,
        title: 'Cadre',
        frame: 'double',
        frameColor: '#C29B52',
        panelColor: '#fbf7ee',
        corners: 'round',
        spacing: 'large',
        shadow: true,
      },
      { id: 'x', type: 'text', visible: false, title: 'Masquée' },
    ];
    await as('vendeur')
      .put('/api/site/admin/settings')
      .send({ sections })
      .expect(403);
    await as('admin')
      .put('/api/site/admin/settings')
      .send({ sections: [{ id: 'z', type: 'script', visible: true }] })
      .expect(400);
    await as('admin')
      .put('/api/site/admin/settings')
      .send({
        sections: [{ id: 'z', type: 'text', visible: true, html: '<b>' }],
      })
      .expect(400);
    // Couleur : « #RRGGBB » seulement (elle finit dans un style CSS).
    for (const bad of ['red', '#fff', '#C29B52;x:1', 'url(x)']) {
      await as('admin')
        .put('/api/site/admin/settings')
        .send({
          sections: [{ id: 'z', type: 'text', visible: true, panelColor: bad }],
        })
        .expect(400);
    }
    await as('admin')
      .put('/api/site/admin/settings')
      .send({ sections })
      .expect(200);

    const site = await request(server)
      .get('/api/storefront/settings')
      .expect(200);
    const out = site.body.sections as {
      id: string;
      images: string[];
      products: string[];
      buttonLink: string | null;
      items: { title: string; image: string | null }[];
    }[];
    expect(out.map((x) => x.id)).toEqual(['h', 'b', 'p', 'c', 't']); // masquée retirée
    expect(out[4]).toMatchObject({
      frame: 'double',
      frameColor: '#C29B52',
      panelColor: '#fbf7ee',
      corners: 'round',
      spacing: 'large',
      shadow: true,
    });
    expect(out[0]).toMatchObject({ frame: 'none', panelColor: null });
    expect(out[1].images).toEqual([`/api/storefront/media/${media.body.id}`]);
    expect(out[1].buttonLink).toBe(`produit/${slug}`);
    expect(out[2].products).toEqual([slug]); // fiche inconnue ignorée
    // Cartes catégories : image de la médiathèque, inconnue → null.
    expect(out[3].items).toEqual([
      {
        title: 'Lustres',
        text: null,
        image: `/api/storefront/media/${media.body.id}`,
      },
      { title: 'Spots', text: null, image: null },
    ]);

    // Retour à l'origine.
    await as('admin')
      .put('/api/site/admin/settings')
      .send({ sections: null })
      .expect(200);
    const reset = await request(server)
      .get('/api/storefront/settings')
      .expect(200);
    expect(reset.body.sections).toBeNull();

    // Suppression : l'image n'est plus servie.
    await as('admin')
      .delete(`/api/site/admin/media/${media.body.id}`)
      .expect(204);
    await request(server)
      .get(`/api/storefront/media/${media.body.id}`)
      .expect(404);
  });

  // Limite publique (5 commandes / 10 min) remise à zéro entre deux tests.
  beforeEach(() =>
    e2e.app
      .get<ThrottlerStorage, ThrottlerStorageService>(ThrottlerStorage)
      .storage.clear(),
  );

  it('garde-fous publics : téléphone, liste noire, boutique fermée', async () => {
    const base = {
      customerName: 'Client',
      wilaya: 'Alger',
      lines: [{ slug, quantity: 1 }],
    };
    await order({ ...base, phone: '0123' }).expect(400);
    await order({
      ...base,
      phone,
      lines: [{ slug, variant: 'Inconnue', quantity: 1 }],
    }).expect(422); // couleur inconnue refusée
    // `null` sur un champ non nul : ignoré, pas d'erreur 500.
    await as('admin')
      .put('/api/site/admin/settings')
      .send({ closed: null })
      .expect(200);
    await as('admin')
      .post('/api/site/admin/blocked-phones')
      .send({ phone: '0661 00 00 00', reason: 'faux' })
      .expect(201);
    await order({ ...base, phone: '0661000000' }).expect(422);
    await as('admin')
      .put('/api/site/admin/settings')
      .send({ closed: true, closedMessage: 'Fermé pour inventaire' })
      .expect(200);
    const closed = await order({ ...base, phone }).expect(422);
    expect(closed.body.message).toBe('Fermé pour inventaire');
    const pub = await request(server)
      .get('/api/storefront/settings')
      .expect(200);
    expect(pub.body.closed).toBe(true);
    await as('admin')
      .put('/api/site/admin/settings')
      .send({ closed: false })
      .expect(200);
  });

  it('droits et états : vendeur traite, magasinier non ; annulation motivée', async () => {
    await as('magasinier').get('/api/site/orders').expect(403);
    await as('vendeur').get('/api/site/admin/settings').expect(403);
    const list = await as('vendeur').get('/api/site/orders').expect(200);
    const mine = (list.body as { id: string; phone: string }[]).find(
      (o) => o.phone === phone,
    )!;
    await as('vendeur')
      .patch(`/api/site/orders/${mine.id}`)
      .send({ callFailed: true })
      .expect(200);
    await as('vendeur')
      .patch(`/api/site/orders/${mine.id}`)
      .send({ status: 'ANNULEE' })
      .expect(400);
    const done = await as('vendeur')
      .patch(`/api/site/orders/${mine.id}`)
      .send({ status: 'CONFIRMEE', internalNote: 'Rappeler à 18 h' })
      .expect(200);
    expect(done.body.status).toBe('CONFIRMEE');
    expect(done.body.callAttempts).toBe(1);
    expect(
      (done.body.events as { status: string }[]).map((e) => e.status),
    ).toEqual(['NOUVELLE', 'INJOIGNABLE', 'CONFIRMEE']);

    const stats = await as('admin')
      .get('/api/site/admin/stats?days=30')
      .expect(200);
    expect(stats.body.confirmed).toBeGreaterThanOrEqual(1);
    expect(stats.body.topWilayas.length).toBeGreaterThanOrEqual(1);
    await as('vendeur').get('/api/site/admin/stats').expect(403);
  });
});
