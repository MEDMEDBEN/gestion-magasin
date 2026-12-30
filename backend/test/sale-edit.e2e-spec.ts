import { randomUUID } from 'crypto';
import * as request from 'supertest';
import { RoleCode } from '../src/common/auth.decorators';
import { amountText } from '../src/common/pdf/pdf';
import { PrismaService } from '../src/prisma/prisma.service';
import { createE2eApp, createTestUser, E2eApp } from './helpers/e2e-app';

const DUE_DATE = '2099-12-31';

/// Modification d'un bon dans les 3 jours (décision MEDMEDBEN du 2026-12-07).
///
/// Éprouvé : seuls les ÉCARTS bougent — stock par le journal, espèces par la
/// caisse ouverte, dette client ; numéro de facture gardé ; rejouable sans
/// double effet ; refus après 3 jours, après un retour, sur le bon d'un autre.
describe('Modification de bon (e2e)', () => {
  let e2e: E2eApp;
  let prisma: PrismaService;
  let server: E2eApp['server'];

  const suffix = String(Date.now()).slice(-6);
  const PASSWORD = 'MotDePasseTemp1!';
  const userIds: string[] = [];
  const productIds: string[] = [];
  const customerIds: string[] = [];
  const tokens: Record<string, string> = {};
  let magasinId = '';
  let detailId = '';
  let tva19Id = '';
  let counter = 0;

  const as = (token: string) => ({
    get: (url: string) =>
      request(server).get(url).set('Authorization', `Bearer ${token}`),
    post: (url: string) =>
      request(server).post(url).set('Authorization', `Bearer ${token}`),
    put: (url: string) =>
      request(server).put(url).set('Authorization', `Bearer ${token}`),
    delete: (url: string) =>
      request(server).delete(url).set('Authorization', `Bearer ${token}`),
  });

  const product = async () => {
    const n = ++counter;
    const created = await prisma.product.create({
      data: {
        sku: `E2E-EDT-${suffix}-${n}`,
        barcode: `E2E-EDT-BC-${suffix}-${n}`,
        name: `Produit retour ${n}`,
        taxRateId: tva19Id,
        lastPurchasePriceHt: 100000,
        prices: { create: [{ priceTierId: detailId, priceHt: 145000 }] },
      },
    });
    productIds.push(created.id);
    await prisma.stock.create({
      data: { productId: created.id, locationId: magasinId, quantity: '10' },
    });
    return created.id;
  };
  const stockOf = async (productId: string) =>
    (
      await prisma.stock.findUniqueOrThrow({
        where: { productId_locationId: { productId, locationId: magasinId } },
      })
    ).quantity.toFixed(3);

  /// Vente de 3 × 1 450 = 4 350,00 : payée comptant, ou à crédit. Le produit
  /// garde TVA 19 % en base, mais la TVA est retirée (2026-10-05) : TTC = HT.
  /// `unitPriceHt` : prix modifié (au-dessus du coût), pour des montants qui
  /// ne se divisent pas juste.
  const sell = async (credit = false, unitPriceHt?: number) => {
    const p = await product();
    let customerId: string | undefined;
    if (credit) {
      customerId = (
        await prisma.customer.create({
          data: {
            name: `Client EDT ${suffix}-${++counter}`,
            creditLimit: 10_000_000,
          },
        })
      ).id;
      customerIds.push(customerId);
    }
    const sale = (
      await as(tokens.admin)
        .post('/api/sales')
        .send({
          customerId,
          lines: [
            {
              productId: p,
              quantity: '3',
              ...(unitPriceHt && { unitPriceHt, priceEdited: true }),
            },
          ],
          paidAmount: credit ? 0 : 435000,
          ...(credit && { dueDate: DUE_DATE }),
        })
        .expect(201)
    ).body as { id: string; lines: { id: string }[]; totalTtc: number };
    return { sale, productId: p, lineId: sale.lines[0].id, customerId };
  };
  const giveBack = (
    saleId: string,
    lineId: string,
    quantity: string,
    refundMethod: 'ESPECES' | 'DETTE',
    extra: Record<string, unknown> = {},
  ) =>
    as(tokens.admin)
      .post(`/api/sales/${saleId}/returns`)
      .send({
        id: randomUUID(),
        lines: [{ saleLineId: lineId, quantity }],
        refundMethod,
        reason: 'Article défectueux',
        ...extra,
      });

  beforeAll(async () => {
    e2e = await createE2eApp();
    prisma = e2e.prisma;
    server = e2e.server;
    magasinId = (
      await prisma.location.findFirstOrThrow({ where: { type: 'MAGASIN' } })
    ).id;
    detailId = (
      await prisma.priceTier.findUniqueOrThrow({ where: { code: 'DETAIL' } })
    ).id;
    tva19Id = (await prisma.taxRate.findFirstOrThrow({ where: { rate: 19 } }))
      .id;
    await prisma.storeSettings.upsert({
      where: { id: 1 },
      create: { id: 1, nif: '000016001234567', rc: '16/00-1234567B20' },
      update: { nif: '000016001234567', rc: '16/00-1234567B20' },
    });
    for (const [key, role] of [
      ['admin', RoleCode.ADMIN],
      ['vendeur', RoleCode.VENDEUR],
    ] as const) {
      const email = `e2e-edt-${key}-${suffix}@test.local`;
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
    // Caisse de l'admin : les ventes comptant et les remboursements y passent.
    await as(tokens.admin)
      .post('/api/cash-sessions')
      .send({ locationId: magasinId, openingFloat: 1_000_000 })
      .expect(201);
  });

  afterAll(async () => {
    await prisma.storeSettings.deleteMany();
    const sales = await prisma.sale.findMany({
      where: { userId: { in: userIds } },
      select: { id: true },
    });
    const saleIds = sales.map((s) => s.id);
    await prisma.customerPayment.deleteMany({
      where: { saleId: { in: saleIds } },
    });
    await prisma.saleReturn.deleteMany({
      where: {
        OR: [{ saleId: { in: saleIds } }, { userId: { in: userIds } }],
      },
    });
    await prisma.cashMovement.deleteMany({
      where: { userId: { in: userIds } },
    });
    await prisma.stockMovement.deleteMany({
      where: { productId: { in: productIds } },
    });
    await prisma.saleLine.deleteMany({ where: { saleId: { in: saleIds } } });
    await prisma.sale.deleteMany({ where: { id: { in: saleIds } } });
    await prisma.cashSession.deleteMany({ where: { userId: { in: userIds } } });
    await prisma.stock.deleteMany({ where: { productId: { in: productIds } } });
    await prisma.productPrice.deleteMany({
      where: { productId: { in: productIds } },
    });
    await prisma.product.deleteMany({ where: { id: { in: productIds } } });
    await prisma.customer.deleteMany({ where: { id: { in: customerIds } } });
    await prisma.auditLog.deleteMany({ where: { userId: { in: userIds } } });
    await prisma.user.deleteMany({ where: { id: { in: userIds } } });
    await e2e.app.close();
  });

  const drawer = async () =>
    (await as(tokens.admin).get('/api/cash-sessions/current').expect(200)).body
      .currentAmount as number;
  const edit = (
    saleId: string,
    body: Record<string, unknown>,
    token = tokens.admin,
  ) => as(token).put(`/api/sales/${saleId}`).send(body);

  it('comptant : 3 → 1 article, stock et espèces rendus, facture gardée, rejouable', async () => {
    const { sale, productId } = await sell();
    const invoice = (
      await as(tokens.admin).get(`/api/sales/${sale.id}`).expect(200)
    ).body.invoiceNumber;
    const before = await drawer();
    const body = {
      lines: [{ productId, quantity: '1', unitPriceHt: 145000 }],
      paidAmount: 145000,
    };
    const res = await edit(sale.id, body).expect(200);
    expect(res.body).toMatchObject({
      totalTtc: 145000,
      paidAmount: 145000,
      remainingAmount: 0,
      invoiceNumber: invoice,
    });
    expect(res.body.editedAt).toBeTruthy();
    expect(await stockOf(productId)).toBe('9.000');
    expect(await drawer()).toBe(before - 290000);
    // Rejouer le même état final ne change plus rien.
    await edit(sale.id, body).expect(200);
    expect(await stockOf(productId)).toBe('9.000');
    expect(await drawer()).toBe(before - 290000);
    // Un article de plus, payé : il sort du stock, l'argent entre.
    await edit(sale.id, {
      lines: [{ productId, quantity: '2', unitPriceHt: 145000 }],
      paidAmount: 290000,
    }).expect(200);
    expect(await stockOf(productId)).toBe('8.000');
    expect(await drawer()).toBe(before - 145000);
  });

  it('versement : le client annule le reste, la dette suit', async () => {
    const { sale, productId, customerId } = await sell(true);
    // Versement de 1 000,00 à la vente : on refait le bon avec ce versement.
    await edit(sale.id, {
      customerId,
      lines: [{ productId, quantity: '3', unitPriceHt: 145000 }],
      paidAmount: 100000,
      dueDate: DUE_DATE,
    }).expect(200);
    const debt = async () =>
      (await as(tokens.admin).get(`/api/customers/${customerId}`).expect(200))
        .body.balanceDue as number;
    expect(await debt()).toBe(335000);
    // Le client garde 1 article : reste 450,00.
    const res = await edit(sale.id, {
      customerId,
      lines: [{ productId, quantity: '1', unitPriceHt: 145000 }],
      paidAmount: 100000,
    }).expect(200);
    expect(res.body.remainingAmount).toBe(45000);
    expect(await debt()).toBe(45000);
    expect(await stockOf(productId)).toBe('9.000');
  });

  /// Main libre (décision MEDMEDBEN du 2026-12-19) : plus de délai, le
  /// vendeur baisse SES bons ; un bon avec retours reste figé tant que ses
  /// retours ne sont pas annulés ; jamais le bon d'un autre.
  it('main libre : toute date, le vendeur baisse SON bon ; retours d’abord annulés', async () => {
    const body = (productId: string) => ({
      lines: [{ productId, quantity: '1', unitPriceHt: 145000 }],
      paidAmount: 145000,
    });
    const old = await sell();
    await prisma.sale.update({
      where: { id: old.sale.id },
      data: { soldAt: new Date(Date.now() - 40 * 24 * 3600 * 1000) },
    });
    await edit(old.sale.id, body(old.productId)).expect(200);
    expect(await stockOf(old.productId)).toBe('9.000');

    const ret = await sell();
    const done = await giveBack(ret.sale.id, ret.lineId, '1', 'ESPECES').expect(
      201,
    );
    await edit(ret.sale.id, body(ret.productId)).expect(409);
    // Le retour annulé, le bon redevient modifiable.
    await as(tokens.admin)
      .post(`/api/sales/returns/${done.body.id}/cancel`)
      .expect(201);
    await edit(ret.sale.id, body(ret.productId)).expect(200);
    expect(await stockOf(ret.productId)).toBe('9.000');

    // Le vendeur BAISSE son propre bon, même ancien : permis, tracé.
    const mine = await sell();
    await prisma.sale.update({
      where: { id: mine.sale.id },
      data: {
        userId: userIds[1],
        soldAt: new Date(Date.now() - 10 * 24 * 3600 * 1000),
      },
    });
    const before = await drawer();
    await edit(mine.sale.id, body(mine.productId), tokens.vendeur).expect(200);
    expect(await stockOf(mine.productId)).toBe('9.000');
    expect(await drawer()).toBe(before - 290000);

    const other = await sell();
    await edit(other.sale.id, body(other.productId), tokens.vendeur).expect(
      404,
    );
    expect(await stockOf(other.productId)).toBe('7.000');
  });

  it('corriger l’encaissé : jusqu’à zéro, même avec un retour, dette et caisse suivent', async () => {
    const { sale, lineId, productId } = await sell();
    // Retour d'1 article par DETTE impossible (rien dû) : en espèces.
    await giveBack(sale.id, lineId, '1', 'ESPECES').expect(201);
    const paid = (amount: number, token = tokens.admin) =>
      as(token).put(`/api/sales/${sale.id}/paid`).send({ paidAmount: amount });
    // Au moins ce qui a déjà été rendu en espèces (1 450,00).
    await paid(100000).expect(409);
    const before = await drawer();
    const res = await paid(145000).expect(200);
    expect(res.body).toMatchObject({
      paidAmount: 145000,
      remainingAmount: 290000,
    });
    expect(res.body.dueDate).toBeTruthy();
    expect(await drawer()).toBe(before - 290000);
    // Rejouer la même valeur ne bouge rien.
    await paid(145000).expect(200);
    expect(await drawer()).toBe(before - 290000);
    // Au plus le total du bon.
    await paid(435001).expect(409);
    expect(await stockOf(productId)).toBe('8.000');

    // Bon d'un autre : 404 pour le vendeur ; le sien : permis, jusqu'à 0.
    await paid(200000, tokens.vendeur).expect(404);
    const mine = await sell();
    await prisma.sale.update({
      where: { id: mine.sale.id },
      data: { userId: userIds[1] },
    });
    const zero = await as(tokens.vendeur)
      .put(`/api/sales/${mine.sale.id}/paid`)
      .send({ paidAmount: 0 })
      .expect(200);
    expect(zero.body).toMatchObject({ paidAmount: 0, remainingAmount: 435000 });
    const audit = await prisma.auditLog.findFirst({
      where: { entityId: mine.sale.id, action: 'UPDATE' },
      orderBy: { createdAt: 'desc' },
    });
    expect(audit?.oldValue).toMatchObject({ paidAmount: 435000 });
    expect(audit?.newValue).toMatchObject({ paidAmount: 0 });
  });

  it('annuler un retour : stock ressorti, caisse ou dette remises, plus compté', async () => {
    // Espèces : l'argent rendu revient dans la caisse.
    const cash = await sell();
    const before = await drawer();
    const r1 = await giveBack(cash.sale.id, cash.lineId, '2', 'ESPECES').expect(
      201,
    );
    expect(await stockOf(cash.productId)).toBe('9.000');
    expect(await drawer()).toBe(before - 290000);
    const c1 = await as(tokens.admin)
      .post(`/api/sales/returns/${r1.body.id}/cancel`)
      .expect(201);
    expect(c1.body.cancelledAt).toBeTruthy();
    expect(await stockOf(cash.productId)).toBe('7.000');
    expect(await drawer()).toBe(before);
    const seen = (
      await as(tokens.admin).get(`/api/sales/${cash.sale.id}`).expect(200)
    ).body;
    expect(seen.returnedTtc).toBe(0);
    // Deux fois : 409 ; les quantités se rendent à nouveau.
    await as(tokens.admin)
      .post(`/api/sales/returns/${r1.body.id}/cancel`)
      .expect(409);
    await giveBack(cash.sale.id, cash.lineId, '3', 'ESPECES').expect(201);

    // Dette : l'avoir est contre-passé, le reste dû remonte.
    const credit = await sell(true);
    const r2 = await giveBack(
      credit.sale.id,
      credit.lineId,
      '1',
      'DETTE',
    ).expect(201);
    const due = async () =>
      (await as(tokens.admin).get(`/api/sales/${credit.sale.id}`).expect(200))
        .body.remainingAmount as number;
    expect(await due()).toBe(290000);
    await as(tokens.admin)
      .post(`/api/sales/returns/${r2.body.id}/cancel`)
      .expect(201);
    expect(await due()).toBe(435000);
    expect(await stockOf(credit.productId)).toBe('7.000');

    // Le vendeur : ses retours seulement.
    const theirs = await sell();
    const r3 = await giveBack(
      theirs.sale.id,
      theirs.lineId,
      '1',
      'ESPECES',
    ).expect(201);
    await as(tokens.vendeur)
      .post(`/api/sales/returns/${r3.body.id}/cancel`)
      .expect(404);
  });

  it('le vendeur fait les retours de SES ventes, et des retours libres', async () => {
    const mine = await sell();
    await prisma.sale.update({
      where: { id: mine.sale.id },
      data: { userId: userIds[1] },
    });
    const send = (saleId: string, lineId: string) =>
      as(tokens.vendeur)
        .post(`/api/sales/${saleId}/returns`)
        .send({
          id: randomUUID(),
          lines: [{ saleLineId: lineId, quantity: '1' }],
          refundMethod: 'ESPECES',
          reason: 'Erreur',
        });
    const done = await send(mine.sale.id, mine.lineId).expect(201);
    expect(await stockOf(mine.productId)).toBe('8.000');
    await as(tokens.vendeur)
      .post(`/api/sales/returns/${done.body.id}/cancel`)
      .expect(201);
    expect(await stockOf(mine.productId)).toBe('7.000');

    const other = await sell();
    await send(other.sale.id, other.lineId).expect(404);

    const free = await as(tokens.vendeur)
      .post('/api/sales/returns')
      .send({
        id: randomUUID(),
        clientMutationId: randomUUID(),
        purchasedAt: new Date().toLocaleDateString('en-CA', {
          timeZone: 'Africa/Algiers',
        }),
        lines: [
          { productId: other.productId, quantity: '1', unitPrice: 145000 },
        ],
        reason: 'Retour sans bon',
      })
      .expect(201);
    expect(free.body.saleId).toBeNull();
    expect(await stockOf(other.productId)).toBe('8.000');
  });

  it('historique = rapport : CA net des retours, bon modifié recompté', async () => {
    const day = new Date().toLocaleDateString('en-CA', {
      timeZone: 'Africa/Algiers',
    });
    const both = async () => {
      const [hist, report] = await Promise.all([
        as(tokens.admin)
          .get('/api/sales')
          .query({ from: day, to: day })
          .expect(200),
        as(tokens.admin)
          .get('/api/reports/sales')
          .query({ from: day, to: day })
          .expect(200),
      ]);
      expect(hist.body.summary.revenueTtc).toBe(report.body.totals.revenueTtc);
      expect(hist.body.summary.returnsTtc).toBe(report.body.totals.returnsTtc);
      expect(hist.body.summary.marginHt).toBe(report.body.totals.marginHt);
      return hist.body.summary.revenueTtc as number;
    };
    const start = await both();
    const { sale, productId } = await sell();
    expect(await both()).toBe(start + 435000);
    const edited = await edit(sale.id, {
      lines: [{ productId, quantity: '2', unitPriceHt: 145000 }],
      paidAmount: 290000,
    }).expect(200);
    expect(await both()).toBe(start + 290000);
    await as(tokens.admin)
      .post(`/api/sales/${sale.id}/returns`)
      .send({
        id: randomUUID(),
        lines: [{ saleLineId: edited.body.lines[0].id, quantity: '1' }],
        refundMethod: 'ESPECES',
      })
      .expect(201);
    expect(await both()).toBe(start + 145000);
    const one = (
      await as(tokens.admin).get(`/api/sales/${sale.id}`).expect(200)
    ).body;
    expect(one.returnedTtc).toBe(145000);
  });

  it('passager : paie la moitié, garde une dette, règle son bon ensuite', async () => {
    const p = await product();
    const sale = (
      await as(tokens.admin)
        .post('/api/sales')
        .send({
          lines: [{ productId: p, quantity: '2', unitPriceHt: 145000 }],
          paidAmount: 145000,
        })
        .expect(201)
    ).body;
    expect(sale.remainingAmount).toBe(145000);
    const pay = await as(tokens.admin)
      .post('/api/payments/customer')
      .send({ clientMutationId: randomUUID(), saleId: sale.id, amount: 145000 })
      .expect(201);
    expect(pay.body).toMatchObject({ customerId: null, balanceDue: 0 });
    const after = (
      await as(tokens.admin).get(`/api/sales/${sale.id}`).expect(200)
    ).body;
    expect(after.remainingAmount).toBe(0);
    const history = await as(tokens.admin)
      .get(`/api/sales/${sale.id}/payments`)
      .expect(200);
    expect(history.body).toHaveLength(1);
    // Jamais au-delà du reste dû.
    await as(tokens.admin)
      .post('/api/payments/customer')
      .send({ clientMutationId: randomUUID(), saleId: sale.id, amount: 1 })
      .expect(422);
  });

  it('passager à crédit : un retour déduit de la dette de son bon', async () => {
    const p = await product();
    const sale = (
      await as(tokens.admin)
        .post('/api/sales')
        .send({
          lines: [{ productId: p, quantity: '2', unitPriceHt: 145000 }],
          paidAmount: 0,
        })
        .expect(201)
    ).body;
    await as(tokens.admin)
      .post(`/api/sales/${sale.id}/returns`)
      .send({
        id: randomUUID(),
        lines: [{ saleLineId: sale.lines[0].id, quantity: '1' }],
        refundMethod: 'DETTE',
      })
      .expect(201);
    const after = (
      await as(tokens.admin).get(`/api/sales/${sale.id}`).expect(200)
    ).body;
    expect(after.remainingAmount).toBe(145000);
    expect(await stockOf(p)).toBe('9.000');
  });

  /// Rapport d'un jour : CA net et retours.
  const reportOf = async (day: string) =>
    (
      await as(tokens.admin)
        .get('/api/reports/sales')
        .query({ from: day, to: day })
        .expect(200)
    ).body.totals as { revenueTtc: number; returnsTtc: number };
  const today = () =>
    new Date().toLocaleDateString('en-CA', { timeZone: 'Africa/Algiers' });

  it('suppression : retour partiel puis bon supprimé — tout revient, plus rien ne compte', async () => {
    const day = today();
    const start = await reportOf(day);
    const { sale, productId, lineId } = await sell();
    await giveBack(sale.id, lineId, '1', 'ESPECES').expect(201);
    const before = await drawer();
    // Le vendeur ne supprime pas.
    await as(tokens.vendeur).delete(`/api/sales/${sale.id}`).expect(403);
    const res = await as(tokens.admin)
      .delete(`/api/sales/${sale.id}`)
      .expect(200);
    // 4 350 payés − 1 450 déjà rendus par le retour.
    expect(res.body.refunded).toBe(290000);
    expect(await drawer()).toBe(before - 290000);
    expect(await stockOf(productId)).toBe('10.000');
    expect(await reportOf(day)).toEqual(start);
    const list = await as(tokens.admin)
      .get('/api/sales')
      .query({ from: day, to: day })
      .expect(200);
    expect(list.body.data.map((s: { id: string }) => s.id)).not.toContain(
      sale.id,
    );
    await as(tokens.admin).delete(`/api/sales/${sale.id}`).expect(404);
  });

  it('suppression d’un bon à crédit : la dette du client disparaît', async () => {
    const { sale, customerId } = await sell(true);
    await as(tokens.admin)
      .post('/api/payments/customer')
      .send({
        clientMutationId: randomUUID(),
        customerId,
        saleId: sale.id,
        amount: 100000,
      })
      .expect(201);
    const before = await drawer();
    const res = await as(tokens.admin)
      .delete(`/api/sales/${sale.id}`)
      .expect(200);
    expect(res.body.refunded).toBe(100000);
    expect(await drawer()).toBe(before - 100000);
    const customer = (
      await as(tokens.admin).get(`/api/customers/${customerId}`).expect(200)
    ).body;
    expect(customer.balanceDue).toBe(0);
  });

  it('retour libre : stock rentré, caisse remboursée, CA baissé au jour du RETOUR', async () => {
    const p = await product();
    const bought = '2026-11-02';
    const day = today();
    const [startBought, start] = [await reportOf(bought), await reportOf(day)];
    const before = await drawer();
    const body = {
      id: randomUUID(),
      clientMutationId: randomUUID(),
      purchasedAt: bought,
      lines: [{ productId: p, quantity: '2', unitPrice: 145000 }],
      reason: 'Sans ticket',
    };
    // Le vendeur aussi fait des retours libres depuis le 2026-12-19 (testé
    // plus haut) ; ici l'admin.
    const res = await as(tokens.admin)
      .post('/api/sales/returns')
      .send(body)
      .expect(201);
    expect(res.body).toMatchObject({ saleId: null, totalTtc: 290000 });
    // Rejoué : aucun double effet.
    await as(tokens.admin).post('/api/sales/returns').send(body).expect(201);
    expect(await stockOf(p)).toBe('12.000');
    expect(await drawer()).toBe(before - 290000);
    // Décision MEDMEDBEN du 2026-12-30 : le jour d'achat ne bouge pas, c'est
    // le CA du jour du retour qui baisse.
    expect(await reportOf(bought)).toEqual(startBought);
    const after = await reportOf(day);
    expect(after.returnsTtc).toBe(start.returnsTtc + 290000);
    expect(after.revenueTtc).toBe(start.revenueTtc - 290000);
    const list = await as(tokens.admin)
      .get('/api/sales/returns')
      .query({ from: day, to: day })
      .expect(200);
    expect(list.body.map((r: { id: string }) => r.id)).toContain(body.id);
    await as(tokens.admin).get(`/api/sales/returns/${body.id}/pdf`).expect(200);
    // Annulé (2026-12-19) : stock, caisse et CA du jour reviennent.
    await as(tokens.admin)
      .post(`/api/sales/returns/${body.id}/cancel`)
      .expect(201);
    expect(await stockOf(p)).toBe('10.000');
    expect(await drawer()).toBe(before);
    expect(await reportOf(day)).toEqual(start);
    // Toujours imprimable, marqué annulé.
    await as(tokens.admin).get(`/api/sales/returns/${body.id}/pdf`).expect(200);
    // Date d'achat future : refusée.
    await as(tokens.admin)
      .post('/api/sales/returns')
      .send({
        ...body,
        id: randomUUID(),
        clientMutationId: randomUUID(),
        purchasedAt: '2099-01-01',
      })
      .expect(422);
  });

  it('modification = action à part : comptée à SON jour, la vente garde le sien', async () => {
    const sold = '2026-11-05';
    const day = today();
    const { sale, productId } = await sell();
    // La vente date du 5 novembre (midi, heure d'Alger).
    await prisma.sale.update({
      where: { id: sale.id },
      data: { soldAt: new Date('2026-11-05T11:00:00Z') },
    });
    const [startSold, start] = [await reportOf(sold), await reportOf(day)];
    const other = await product();
    // Échange aujourd'hui : 3 → 1 du premier produit, + 2 d'un autre.
    const res = await edit(sale.id, {
      lines: [
        { productId, quantity: '1', unitPriceHt: 145000 },
        { productId: other, quantity: '2', unitPriceHt: 145000 },
      ],
      paidAmount: 435000,
    }).expect(200);
    expect(res.body.totalTtc).toBe(435000);
    expect(res.body.originalTotalTtc).toBe(435000);
    expect(res.body.editCount).toBe(1);
    // Même total : aucun jour ne bouge en argent.
    expect(await reportOf(sold)).toEqual(startSold);
    expect(await reportOf(day)).toEqual(start);

    // Ajout aujourd'hui : + 1 du deuxième produit → + 1 450,00 AUJOURD'HUI.
    const more = await edit(sale.id, {
      lines: [
        { productId, quantity: '1', unitPriceHt: 145000 },
        { productId: other, quantity: '3', unitPriceHt: 145000 },
      ],
      paidAmount: 580000,
    }).expect(200);
    expect(more.body.totalTtc).toBe(580000);
    expect(more.body.originalTotalTtc).toBe(435000);
    expect(await reportOf(sold)).toEqual(startSold);
    const after = await reportOf(day);
    expect(after.revenueTtc).toBe(start.revenueTtc + 145000);

    // L'historique des modifications : deux lignes à part, renvoi vers le bon.
    const edits = (
      await as(tokens.admin)
        .get('/api/sales/edits')
        .query({ from: day, to: day })
        .expect(200)
    ).body.filter((e: { saleId: string }) => e.saleId === sale.id);
    expect(edits.map((e: { kind: string }) => e.kind).sort()).toEqual([
      'AJOUT',
      'ECHANGE',
    ]);
    const exchange = edits.find((e: { kind: string }) => e.kind === 'ECHANGE');
    expect(exchange.totalTtcDelta).toBe(0);
    expect(exchange.saleNumber).toBeTruthy();
    expect(
      exchange.lines
        .map((l: { quantityDelta: string }) => l.quantityDelta)
        .sort(),
    ).toEqual(['-2.000', '2.000']);
    // Historique des ventes = rapport, aux deux dates.
    for (const d of [sold, day]) {
      const hist = (
        await as(tokens.admin)
          .get('/api/sales')
          .query({ from: d, to: d })
          .expect(200)
      ).body.summary;
      expect(hist.revenueTtc).toBe((await reportOf(d)).revenueTtc);
    }
    // Le tableau de bord du jour compte l'ajout d'aujourd'hui.
    const dash = (
      await as(tokens.admin).get('/api/dashboard').expect(200)
    ).body;
    const todayDash = dash.sales.last30Days.find(
      (d: { day: string }) => d.day === day,
    );
    expect(todayDash.revenueTtc).toBe(dash.sales.revenueTtc);
  });
  it('échange sur un bon et sans bon : une transaction, différence à la caisse, bon d’échange', async () => {
    const day = today();
    const start = await reportOf(day);
    const { sale, productId, lineId } = await sell();
    const other = await product();
    const before = await drawer();
    const body = {
      id: randomUUID(),
      clientMutationId: randomUUID(),
      saleId: sale.id,
      saleLines: [{ saleLineId: lineId, quantity: '1' }],
      takenLines: [{ productId: other, quantity: '2' }],
    };
    const res = await as(tokens.admin)
      .post('/api/sales/exchanges')
      .send(body)
      .expect(201);
    // Rendu 1 450,00, pris 2 × 1 450,00 : le client paie 1 450,00.
    expect(res.body.return.totalTtc).toBe(145000);
    expect(res.body.sale.totalTtc).toBe(290000);
    expect(res.body.differenceTtc).toBe(145000);
    expect(res.body.return.exchangeSaleId).toBe(res.body.sale.id);
    expect(res.body.sale.exchangeReturnId).toBe(res.body.return.id);
    // Rejoué : aucun double effet.
    await as(tokens.admin).post('/api/sales/exchanges').send(body).expect(201);
    expect(await drawer()).toBe(before + 145000);
    expect(await stockOf(productId)).toBe('8.000');
    expect(await stockOf(other)).toBe('8.000');
    // CA du jour : vente 4 350 + échange (2 900 − 1 450).
    expect((await reportOf(day)).revenueTtc).toBe(
      start.revenueTtc + 435000 + 145000,
    );
    const hist = (
      await as(tokens.admin)
        .get('/api/sales/returns')
        .query({ from: day, to: day })
        .expect(200)
    ).body.find((r: { id: string }) => r.id === body.id);
    expect(hist.exchangeTotalTtc).toBe(290000);
    expect(hist.exchangeLines).toHaveLength(1);
    await as(tokens.admin)
      .get(`/api/sales/returns/${body.id}/pdf`)
      .expect(200);

    // Sans bon : rendu 3 000,00, pris 1 × 1 450,00 → 1 550,00 rendus.
    const free = await product();
    const before2 = await drawer();
    const res2 = await as(tokens.admin)
      .post('/api/sales/exchanges')
      .send({
        id: randomUUID(),
        clientMutationId: randomUUID(),
        freeLines: [{ productId: free, quantity: '1', unitPrice: 300000 }],
        takenLines: [{ productId: other, quantity: '1' }],
        customerName: 'Client échange',
      })
      .expect(201);
    expect(res2.body.differenceTtc).toBe(-155000);
    expect(await drawer()).toBe(before2 - 155000);
    expect(await stockOf(free)).toBe('11.000');

    // Rien à rendre : refusé.
    await as(tokens.admin)
      .post('/api/sales/exchanges')
      .send({
        id: randomUUID(),
        clientMutationId: randomUUID(),
        takenLines: [{ productId: other, quantity: '1' }],
      })
      .expect(422);
  });
});
