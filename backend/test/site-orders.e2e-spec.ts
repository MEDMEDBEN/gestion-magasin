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
  const phone = `055${String(suffix).slice(-7)}`;

  const as = (who: string) => ({
    get: (url: string) =>
      request(server).get(url).set('Authorization', `Bearer ${tokens[who]}`),
    patch: (url: string) =>
      request(server).patch(url).set('Authorization', `Bearer ${tokens[who]}`),
    put: (url: string) =>
      request(server).put(url).set('Authorization', `Bearer ${tokens[who]}`),
    post: (url: string) =>
      request(server).post(url).set('Authorization', `Bearer ${tokens[who]}`),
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
    await prisma.siteOrder.deleteMany({ where: { phone } });
    await prisma.siteBlockedPhone.deleteMany({
      where: { phone: '0661000000' },
    });
    await prisma.siteSettings.deleteMany({ where: { id: 1 } });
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
