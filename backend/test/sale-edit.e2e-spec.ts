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

  it('refus : après 3 jours, après un retour, bon d’un autre vendeur', async () => {
    const old = await sell();
    await prisma.sale.update({
      where: { id: old.sale.id },
      data: { soldAt: new Date(Date.now() - 4 * 24 * 3600 * 1000) },
    });
    const body = (productId: string) => ({
      lines: [{ productId, quantity: '1', unitPriceHt: 145000 }],
      paidAmount: 145000,
    });
    const late = await edit(old.sale.id, body(old.productId)).expect(409);
    expect(late.body.message).toMatch(/définitif/);

    const ret = await sell();
    await as(tokens.admin)
      .post(`/api/sales/${ret.sale.id}/returns`)
      .send({
        id: randomUUID(),
        lines: [{ saleLineId: ret.lineId, quantity: '1' }],
        refundMethod: 'ESPECES',
      })
      .expect(201);
    await edit(ret.sale.id, body(ret.productId)).expect(409);

    // Un vendeur ne BAISSE pas un bon (ce serait un retour) : 403.
    const mine = await sell();
    await prisma.sale.update({
      where: { id: mine.sale.id },
      data: { userId: userIds[1] },
    });
    await edit(mine.sale.id, body(mine.productId), tokens.vendeur).expect(403);
    expect(await stockOf(mine.productId)).toBe('7.000');

    const other = await sell();
    await edit(other.sale.id, body(other.productId), tokens.vendeur).expect(
      404,
    );
    expect(await stockOf(other.productId)).toBe('7.000');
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

  it('retour libre : stock rentré, caisse remboursée, CA baissé au jour d’achat', async () => {
    const p = await product();
    const day = '2026-11-02';
    const start = await reportOf(day);
    const before = await drawer();
    const body = {
      id: randomUUID(),
      clientMutationId: randomUUID(),
      purchasedAt: day,
      lines: [{ productId: p, quantity: '2', unitPrice: 145000 }],
      reason: 'Sans ticket',
    };
    await as(tokens.vendeur).post('/api/sales/returns').send(body).expect(403);
    const res = await as(tokens.admin)
      .post('/api/sales/returns')
      .send(body)
      .expect(201);
    expect(res.body).toMatchObject({ saleId: null, totalTtc: 290000 });
    // Rejoué : aucun double effet.
    await as(tokens.admin).post('/api/sales/returns').send(body).expect(201);
    expect(await stockOf(p)).toBe('12.000');
    expect(await drawer()).toBe(before - 290000);
    const after = await reportOf(day);
    expect(after.returnsTtc).toBe(start.returnsTtc + 290000);
    expect(after.revenueTtc).toBe(start.revenueTtc - 290000);
    const list = await as(tokens.admin)
      .get('/api/sales/returns')
      .query({ from: day, to: day })
      .expect(200);
    expect(list.body.map((r: { id: string }) => r.id)).toContain(body.id);
    await as(tokens.admin)
      .get(`/api/sales/returns/${body.id}/pdf`)
      .expect(200);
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
});
