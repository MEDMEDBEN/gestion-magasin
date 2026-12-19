import { randomUUID } from 'crypto';
import * as request from 'supertest';
import { RoleCode } from '../src/common/auth.decorators';
import { localDate } from '../src/common/document-number';
import { PrismaService } from '../src/prisma/prisma.service';
import { createE2eApp, createTestUser, E2eApp } from './helpers/e2e-app';

/// Tableau de bord d'accueil (P1 n°15, spec §21).
///
/// Éprouvé en priorité : un bloc qu'un rôle n'a PAS le droit de voir est
/// absent (`null`) et non à zéro ; le CA du jour est cloisonné (le vendeur voit
/// le sien, l'admin voit tout) ; les alertes de stock ignorent le TRANSIT ;
/// chacun ne voit QUE ses propres tâches.
describe('Tableau de bord (e2e)', () => {
  let e2e: E2eApp;
  let prisma: PrismaService;
  let server: E2eApp['server'];

  const suffix = Date.now();
  const PASSWORD = 'MotDePasseTemp1!';
  const userIds: string[] = [];
  const productIds: string[] = [];
  const customerIds: string[] = [];
  const supplierIds: string[] = [];

  const ids: Record<string, string> = {};
  const tokens: Record<string, string> = {};
  let magasinId: string;
  let transitId: string;

  const dashboard = (token: string) =>
    request(server)
      .get('/api/dashboard')
      .set('Authorization', `Bearer ${token}`);

  /// Vente VALIDÉE écrite en base : ici on éprouve l'AGRÉGAT, pas la caisse
  /// (le cycle de vente a ses propres tests).
  const sale = (userId: string, totalTtc: number, soldAt = new Date()) =>
    prisma.sale.create({
      data: {
        number: `E2E-DASH-${suffix}-${Math.random().toString(36).slice(2, 8)}`,
        userId,
        locationId: magasinId,
        totalHt: totalTtc,
        totalTax: 0,
        totalTtc,
        paidAmount: totalTtc,
        soldAt,
      },
      select: { id: true },
    });

  /// Vente à CRÉDIT d'un client, échue ou non (`dueDate`). `paidAmount: 0` :
  /// tout reste dû.
  const creditSale = async (customerId: string, totalTtc: number, due: Date) =>
    prisma.sale.create({
      data: {
        number: `E2E-DASH-C-${suffix}-${Math.random().toString(36).slice(2, 8)}`,
        userId: ids.vendeur,
        locationId: magasinId,
        customerId,
        totalHt: totalTtc,
        totalTax: 0,
        totalTtc,
        paidAmount: 0,
        dueDate: due,
        soldAt: new Date(due.getTime() - 24 * 3600 * 1000),
      },
      select: { id: true },
    });

  beforeAll(async () => {
    e2e = await createE2eApp();
    prisma = e2e.prisma;
    server = e2e.server;
    magasinId = (
      await prisma.location.findFirstOrThrow({ where: { type: 'MAGASIN' } })
    ).id;
    transitId = (
      await prisma.location.findFirstOrThrow({ where: { type: 'TRANSIT' } })
    ).id;

    for (const [key, role] of [
      ['admin', RoleCode.ADMIN],
      ['vendeur', RoleCode.VENDEUR],
      ['autreVendeur', RoleCode.VENDEUR],
      ['magasinier', RoleCode.MAGASINIER],
    ] as const) {
      const email = `e2e-dash-${key}-${suffix}@test.local`;
      const user = await createTestUser(prisma, {
        email,
        password: PASSWORD,
        roles: [role],
      });
      userIds.push(user.id);
      ids[key] = user.id;
      tokens[key] = (
        await request(server)
          .post('/api/auth/login')
          .send({ identifier: email, password: PASSWORD })
          .expect(200)
      ).body.accessToken;
    }
  });

  afterAll(async () => {
    await prisma.auditLog.deleteMany({ where: { userId: { in: userIds } } });
    await prisma.customerPayment.deleteMany({
      where: { customerId: { in: customerIds } },
    });
    await prisma.supplierPayment.deleteMany({
      where: { supplierId: { in: supplierIds } },
    });
    await prisma.saleReturn.deleteMany({
      where: { sale: { userId: { in: userIds } } },
    });
    await prisma.sale.deleteMany({ where: { userId: { in: userIds } } });
    await prisma.customer.deleteMany({ where: { id: { in: customerIds } } });
    await prisma.supplier.deleteMany({ where: { id: { in: supplierIds } } });
    await prisma.planningTask.deleteMany({
      where: {
        OR: [
          { assignedToId: { in: userIds } },
          { createdById: { in: userIds } },
        ],
      },
    });
    await prisma.stock.deleteMany({ where: { productId: { in: productIds } } });
    await prisma.product.deleteMany({ where: { id: { in: productIds } } });
    await prisma.user.deleteMany({ where: { id: { in: userIds } } });
    await e2e.app.close();
  });

  it('le résumé est daté de la journée locale (Alger)', async () => {
    const body = (await dashboard(tokens.admin).expect(200)).body;
    expect(body.day).toBe(localDate(new Date()));
  });

  it('un bloc interdit est ABSENT, pas à zéro : le vendeur n’a ni fournisseurs ni réceptions', async () => {
    const body = (await dashboard(tokens.vendeur).expect(200)).body;
    // La matrice ferme les fournisseurs et les achats au vendeur.
    expect(body.suppliers).toBeNull();
    expect(body.purchases).toBeNull();
    // Dettes clients du magasin : ADMIN seul (décision MEDMEDBEN 2026-12-19).
    expect(body.customers).toBeNull();
    // Ce qu'il a le droit de voir est bien là.
    expect(body.sales).not.toBeNull();
    expect(body.tasks).not.toBeNull();
  });

  it('le magasinier ne vend pas : pas de bloc ventes, mais les achats ; pas de dettes', async () => {
    const body = (await dashboard(tokens.magasinier).expect(200)).body;
    expect(body.sales).toBeNull();
    expect(body.purchases).not.toBeNull();
    // Dettes fournisseurs et clients : ADMIN seul (décision du 2026-12-19).
    expect(body.suppliers).toBeNull();
    expect(body.customers).toBeNull();
    expect(body.stock).not.toBeNull();
  });

  it('CA du jour : le vendeur voit le SIEN, l’admin voit tout', async () => {
    const hier = new Date(Date.now() - 36 * 3600 * 1000);
    const avant = (await dashboard(tokens.admin).expect(200)).body.sales;
    await sale(ids.vendeur, 150000);
    await sale(ids.autreVendeur, 250000);
    await sale(ids.vendeur, 990000, hier); // hors journée : ignorée

    const body = (await dashboard(tokens.vendeur).expect(200)).body;
    const mien = body.sales;
    expect(mien).toMatchObject({ count: 1, revenueTtc: 150000 });
    // Vendeur : le jour même seulement (décision MEDMEDBEN du 2026-12-19) ;
    // la vente d'hier n'y est plus, celles des collègues non plus.
    const week = mien.last7Days as { day: string; revenueTtc: number }[];
    expect(week).toEqual([{ day: body.day, revenueTtc: 150000 }]);

    const tout = (await dashboard(tokens.admin).expect(200)).body.sales;
    expect(tout.count).toBe(avant.count + 2);
    expect(tout.revenueTtc).toBe(avant.revenueTtc + 400000);
  });

  /// Audits 21m : les retours sont déduits JOUR PAR JOUR, et seulement du
  /// vendeur de la vente d'origine (jamais du graphique d'un collègue).
  it('7 jours : retours déduits, cloisonnés par vendeur', async () => {
    const week = async (token: string) =>
      (await dashboard(token).expect(200)).body.sales.last7Days as {
        revenueTtc: number;
      }[];
    const [vendeur, autre, admin] = await Promise.all(
      [tokens.vendeur, tokens.autreVendeur, tokens.admin].map(week),
    );
    const vendue = await sale(ids.autreVendeur, 80000);
    await prisma.saleReturn.create({
      data: {
        id: randomUUID(),
        number: `E2E-DASH-RC-${suffix}`,
        saleId: vendue.id,
        userId: ids.vendeur,
        locationId: magasinId,
        refundMethod: 'ESPECES',
        totalHt: 30000,
        totalTax: 0,
        totalTtc: 30000,
        reason: 'Test',
        clientMutationId: randomUUID(),
      },
    });
    expect(await week(tokens.vendeur)).toEqual(vendeur);
    // Vendeur : un seul jour (aujourd'hui) ; admin : 7, aujourd'hui en dernier.
    expect((await week(tokens.autreVendeur)).at(-1)!.revenueTtc).toBe(
      autre.at(-1)!.revenueTtc + 50000,
    );
    expect((await week(tokens.admin)).at(-1)!.revenueTtc).toBe(
      admin.at(-1)!.revenueTtc + 50000,
    );
  });

  it('une vente ANNULÉE ne compte pas dans le CA', async () => {
    const created = await sale(ids.autreVendeur, 700000);
    const avec = (await dashboard(tokens.autreVendeur).expect(200)).body.sales;
    await prisma.sale.update({
      where: { id: created.id },
      data: { status: 'ANNULEE', cancelledAt: new Date() },
    });

    const apres = (await dashboard(tokens.autreVendeur).expect(200)).body.sales;
    expect(apres.count).toBe(avec.count - 1);
    expect(apres.revenueTtc).toBe(avec.revenueTtc - 700000);
  });

  it('alerte de stock : sous le seuil et en rupture ; le TRANSIT ne compte pas', async () => {
    const avant = (await dashboard(tokens.magasinier).expect(200)).body.stock;

    const bas = await prisma.product.create({
      data: {
        sku: `E2E-DASH-BAS-${suffix}`,
        barcode: `E2E-DASH-BAS-BC-${suffix}`,
        name: 'Câble sous le seuil',
        minThreshold: '10',
        stocks: { create: [{ locationId: magasinId, quantity: '3' }] },
      },
    });
    productIds.push(bas.id);
    // Rupture en magasin : les 40 pièces en TRANSIT ne sont pas disponibles.
    const enRoute = await prisma.product.create({
      data: {
        sku: `E2E-DASH-TRANSIT-${suffix}`,
        barcode: `E2E-DASH-TRANSIT-BC-${suffix}`,
        name: 'Disjoncteur en route',
        minThreshold: '5',
        stocks: { create: [{ locationId: transitId, quantity: '40' }] },
      },
    });
    productIds.push(enRoute.id);

    const apres = (await dashboard(tokens.magasinier).expect(200)).body.stock;
    expect(apres.lowCount).toBe(avant.lowCount + 2);
    expect(apres.outOfStockCount).toBe(avant.outOfStockCount + 1);
    expect(apres.low).toContainEqual({
      productId: enRoute.id,
      name: 'Disjoncteur en route',
      quantity: '0.000',
      minThreshold: '5.000',
    });
    expect(apres.low.length).toBeLessThanOrEqual(5);
  });

  it('un produit sans seuil (0) n’est jamais « sous le seuil », même à zéro', async () => {
    const avant = (await dashboard(tokens.magasinier).expect(200)).body.stock;
    const sansSeuil = await prisma.product.create({
      data: {
        sku: `E2E-DASH-SANS-${suffix}`,
        barcode: `E2E-DASH-SANS-BC-${suffix}`,
        name: 'Accessoire sans seuil',
        stocks: { create: [{ locationId: magasinId, quantity: '0' }] },
      },
    });
    productIds.push(sansSeuil.id);

    const apres = (await dashboard(tokens.magasinier).expect(200)).body.stock;
    expect(apres.lowCount).toBe(avant.lowCount);
    expect(apres.outOfStockCount).toBe(avant.outOfStockCount + 1);
  });

  it('mes tâches : celles d’un autre membre ne sont jamais comptées', async () => {
    const jour = (offset: number) =>
      localDate(new Date(Date.now() + offset * 24 * 3600 * 1000));
    /// L'API refuse (à raison) de planifier une échéance déjà passée : le retard
    /// s'obtient en antidatant la tâche créée, comme le temps le ferait.
    const task = async (assignee: string, late = false) => {
      const created = (
        await request(server)
          .post('/api/planning-tasks')
          .set('Authorization', `Bearer ${tokens.admin}`)
          .send({
            title: 'Compter la zone A',
            type: 'COMPTAGE',
            assignedToId: ids[assignee],
            scheduledFor: jour(0),
            dueDate: jour(2),
          })
          .expect(201)
      ).body;
      if (late) {
        await prisma.planningTask.update({
          where: { id: created.id },
          data: { dueDate: new Date(`${jour(-3)}T00:00:00Z`) },
        });
      }
      return created;
    };

    await task('magasinier');
    await task('magasinier', true);
    await task('vendeur', true); // à quelqu'un d'autre

    const body = (await dashboard(tokens.magasinier).expect(200)).body;
    expect(body.tasks).toEqual({ open: 2, late: 1 });
  });

  /// L'argent affiché doit être le MÊME que sur la fiche : un chiffre d'accueil
  /// qui ne réconcilie pas avec l'écran Clients ne vaut rien.
  it('dette clients : un règlement sur une vente NON échue ne fait pas disparaître le retard', async () => {
    const avant = (await dashboard(tokens.admin).expect(200)).body.customers;
    const client = await prisma.customer.create({
      data: { name: `Client dette ${suffix}`, creditLimit: 100000000 },
      select: { id: true },
    });
    customerIds.push(client.id);
    const jour = (offset: number) =>
      new Date(Date.now() + offset * 24 * 3600 * 1000);

    await creditSale(client.id, 600000, jour(-5));
    const aVenir = await creditSale(client.id, 400000, jour(10));

    const avecDette = (await dashboard(tokens.admin).expect(200)).body
      .customers;
    expect(avecDette.debt).toBe(avant.debt + 1000000);
    expect(avecDette.overdue).toBe(avant.overdue + 600000);

    // Le client règle la vente PAS ENCORE DUE : sa créance échue reste entière.
    await prisma.customerPayment.create({
      data: {
        customerId: client.id,
        saleId: aVenir.id,
        userId: ids.admin,
        amount: 400000,
      },
    });

    const apres = (await dashboard(tokens.admin).expect(200)).body.customers;
    expect(apres.debt).toBe(avant.debt + 600000);
    // Le retard ne bouge pas : ce règlement ne soldait rien d'échu.
    expect(apres.overdue).toBe(avant.overdue + 600000);
  });

  it('dette fournisseurs : un fournisseur payé d’avance n’efface pas la dette des autres', async () => {
    const avant = (await dashboard(tokens.admin).expect(200)).body.suppliers;
    const doit = await prisma.supplier.create({
      data: { name: `Fournisseur dû ${suffix}`, openingBalance: 800000 },
      select: { id: true },
    });
    const avance = await prisma.supplier.create({
      data: { name: `Fournisseur avance ${suffix}`, openingBalance: 0 },
      select: { id: true },
    });
    supplierIds.push(doit.id, avance.id);
    // Payé sans rien avoir reçu : son solde est négatif (un avoir).
    await prisma.supplierPayment.create({
      data: {
        supplierId: avance.id,
        userId: ids.admin,
        amount: 500000,
        method: 'ESPECES',
      },
    });

    const apres = (await dashboard(tokens.admin).expect(200)).body.suppliers;
    expect(apres.debt).toBe(avant.debt + 800000);
  });

  it('sans token : refusé', async () => {
    await request(server).get('/api/dashboard').expect(401);
  });

  /// Lecture SENSIBLE : les droits sont relus en BASE. Sans cela, un admin
  /// rétrogradé garderait la vue globale (CA de tout le magasin, dettes)
  /// jusqu'à l'expiration de son access token.
  it('rôle retiré en base : le MÊME token ne donne plus la vue d’admin', async () => {
    const email = `e2e-dash-retro-${suffix}@test.local`;
    const user = await createTestUser(prisma, {
      email,
      password: PASSWORD,
      roles: [RoleCode.ADMIN, RoleCode.VENDEUR],
    });
    userIds.push(user.id);
    const token = (
      await request(server)
        .post('/api/auth/login')
        .send({ identifier: email, password: PASSWORD })
        .expect(200)
    ).body.accessToken;

    // Admin : il voit les ventes de TOUT LE MONDE.
    await sale(ids.vendeur, 310000);
    const commeAdmin = (await dashboard(token).expect(200)).body;
    expect(commeAdmin.sales.count).toBeGreaterThan(0);
    expect(commeAdmin.suppliers).not.toBeNull();

    await prisma.user.update({
      where: { id: user.id },
      data: { roles: { disconnect: [{ code: RoleCode.ADMIN }] } },
    });

    const apres = (await dashboard(token).expect(200)).body;
    expect(apres.sales).toMatchObject({ count: 0, revenueTtc: 0 });
    expect(
      apres.sales.last7Days.every(
        (d: { revenueTtc: number }) => d.revenueTtc === 0,
      ),
    ).toBe(true);
    expect(apres.suppliers).toBeNull();
  });
});
