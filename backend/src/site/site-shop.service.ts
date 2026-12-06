import { HttpStatus, Injectable } from '@nestjs/common';
import { ActorContext, writeAudit } from '../audit/audit-writer';
import { BusinessException } from '../common/business.exception';
import { ErrorCode } from '../common/error-codes';
import { Prisma } from '../generated/prisma/client';
import { SiteOrderStatus } from '../generated/prisma/enums';
import { PrismaService } from '../prisma/prisma.service';
import {
  PlaceOrderDto,
  SiteSettingsInputDto,
  UpdateSiteOrderDto,
} from './dto/site-shop.dto';
import { activePromo, promoPrice } from './site.service';

/// 05/06/07 + 8 chiffres (mobile algérien), espaces et +213 tolérés.
export function normalizePhone(raw: string): string | null {
  let digits = raw.replace(/[^\d+]/g, '');
  if (digits.startsWith('+213')) digits = '0' + digits.slice(4);
  else if (digits.startsWith('00213')) digits = '0' + digits.slice(5);
  return /^0[567]\d{8}$/.test(digits) ? digits : null;
}

const ORDER_INCLUDE = {
  lines: true,
  events: { orderBy: { createdAt: 'asc' } },
} satisfies Prisma.SiteOrderInclude;

const startOfDay = (d: Date) =>
  new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));

/// Commandes, réglages, liste noire et indicateurs du site.
@Injectable()
export class SiteShopService {
  constructor(private readonly prisma: PrismaService) {}

  // ─── Réglages ───────────────────────────────────────────────────────────

  async settings() {
    return (
      (await this.prisma.siteSettings.findUnique({ where: { id: 1 } })) ??
      (await this.prisma.siteSettings.create({ data: { id: 1 } }))
    );
  }

  async updateSettings(dto: SiteSettingsInputDto, actor: ActorContext) {
    await this.settings();
    const data: Prisma.SiteSettingsUpdateInput = {};
    for (const [key, value] of Object.entries(dto)) {
      // `null` refusé par la base sur ces champs : ignoré.
      if (value === undefined) continue;
      if (
        value === null &&
        ['announcementActive', 'closed', 'trendingIds'].includes(key)
      )
        continue;
      (data as Record<string, unknown>)[key] =
        key.endsWith('At') && value ? new Date(value as string) : value;
    }
    return this.prisma.$transaction(async (tx) => {
      const saved = await tx.siteSettings.update({ where: { id: 1 }, data });
      await writeAudit(tx, actor, {
        action: 'UPDATE',
        entityType: 'SiteSettings',
        entityId: '00000000-0000-0000-0000-000000000001',
        newValue: JSON.parse(JSON.stringify(dto)) as Prisma.InputJsonValue,
      });
      return saved;
    });
  }

  /// Promo générale active maintenant, sinon `null`.
  async globalPromo(): Promise<number | null> {
    const s = await this.settings();
    return activePromo({
      promoPercent: s.globalPromoPercent,
      promoStartsAt: s.globalPromoStartsAt,
      promoEndsAt: s.globalPromoEndsAt,
    });
  }

  /// Ce que le site affiche : infos, bandeau, fermeture, promo générale.
  async publicSettings() {
    const s = await this.settings();
    return {
      phone: s.phone,
      whatsapp: s.whatsapp,
      email: s.email,
      address: s.address,
      hours: s.hours,
      facebook: s.facebook,
      instagram: s.instagram,
      announcement: s.announcementActive ? s.announcement : null,
      closed: s.closed,
      closedMessage: s.closed ? s.closedMessage : null,
      globalPromoPercent: await this.globalPromo(),
      freeShippingFrom: s.freeShippingFrom,
      // Tendances de l'accueil : seulement des fiches publiées, dans l'ordre.
      trending: await this.trendingSlugs(s.trendingIds),
    };
  }

  private async trendingSlugs(ids: string[]): Promise<string[]> {
    if (ids.length === 0) return [];
    const pubs = await this.prisma.sitePublication.findMany({
      where: { id: { in: ids }, status: 'PUBLIE', product: { isActive: true } },
      select: { id: true, slug: true },
    });
    return ids
      .map((id) => pubs.find((p) => p.id === id)?.slug)
      .filter((s): s is string => !!s);
  }

  // ─── Commande passée sur le site (public) ───────────────────────────────

  async placeOrder(dto: PlaceOrderDto, ip: string | undefined) {
    const settings = await this.settings();
    if (settings.closed) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        settings.closedMessage ?? 'La boutique est fermée pour le moment.',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const phone = normalizePhone(dto.phone);
    if (!phone) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Numéro de téléphone invalide (ex. 0550 12 34 56)',
      );
    }
    const blocked = await this.prisma.siteBlockedPhone.findUnique({
      where: { phone },
    });
    const pending = await this.prisma.siteOrder.count({
      where: {
        phone,
        status: 'NOUVELLE',
        createdAt: { gte: new Date(Date.now() - 24 * 3600 * 1000) },
      },
    });
    // Plafond par IP aussi : contre le blocage ciblé d'un vrai numéro et le spam.
    const pendingIp = ip
      ? await this.prisma.siteOrder.count({
          where: {
            ipAddress: ip,
            status: 'NOUVELLE',
            createdAt: { gte: new Date(Date.now() - 24 * 3600 * 1000) },
          },
        })
      : 0;
    if (blocked || pending >= 3 || pendingIp >= 10) {
      // Message neutre : on ne dit pas pourquoi.
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Commande impossible pour le moment : appelez-nous.',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }

    // Prix recalculés ICI, depuis les fiches publiées (jamais ceux du site).
    const tier = await this.prisma.priceTier.findFirst({
      where: { isDefault: true, isActive: true },
      select: { id: true },
    });
    const slugs = [...new Set(dto.lines.map((l) => l.slug))];
    const pubs = await this.prisma.sitePublication.findMany({
      where: {
        slug: { in: slugs },
        status: 'PUBLIE',
        product: { isActive: true },
      },
      include: {
        product: { select: { id: true, prices: true } },
        variants: true,
      },
    });
    const global = await this.globalPromo();
    const lines = dto.lines.map((l) => {
      const pub = pubs.find((p) => p.slug === l.slug);
      const base = pub?.product.prices.find(
        (p) => p.priceTierId === tier?.id,
      )?.priceHt;
      if (!pub || base === undefined) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'Un produit du panier n’est plus disponible : actualisez la page.',
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
      const promo = activePromo(pub) ?? global;
      const unitPrice = promo ? promoPrice(base, promo) : base;
      const variant = l.variant
        ? pub.variants.find((v) => v.name === l.variant)
        : undefined;
      if (l.variant && !variant) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'Une couleur du panier n’est plus disponible : actualisez la page.',
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
      // Prix unique de la fiche, même si la couleur est un autre article.
      return {
        publicationId: pub.id,
        productId: variant?.productId ?? pub.product.id,
        title: pub.title,
        variantName: variant?.name ?? null,
        quantity: l.quantity,
        unitPrice,
        lineTotal: unitPrice * l.quantity,
      };
    });
    const total = lines.reduce((sum, l) => sum + l.lineTotal, 0);

    for (let attempt = 0; ; attempt++) {
      try {
        return await this.prisma.$transaction(async (tx) => {
          const count = await tx.siteOrder.count();
          const order = await tx.siteOrder.create({
            data: {
              number: `CMD-${String(count + 1 + attempt).padStart(5, '0')}`,
              customerName: dto.customerName.trim(),
              phone,
              wilaya: dto.wilaya.trim(),
              commune: dto.commune?.trim() || null,
              address: dto.address?.trim() || null,
              note: dto.note?.trim() || null,
              total,
              ipAddress: ip ?? null,
              lines: { create: lines },
              events: { create: { status: 'NOUVELLE' } },
            },
          });
          return { number: order.number, total };
        });
      } catch (error) {
        const unique =
          error instanceof Prisma.PrismaClientKnownRequestError &&
          error.code === 'P2002';
        if (!unique || attempt >= 4) throw error;
      }
    }
  }

  // ─── Visites (public, sans cookie) ──────────────────────────────────────

  async visit(slug: string | undefined): Promise<void> {
    const day = startOfDay(new Date());
    if (!slug) {
      await this.prisma.siteVisitDay.upsert({
        where: { day },
        create: { day, visits: 1 },
        update: { visits: { increment: 1 } },
      });
      return;
    }
    const pub = await this.prisma.sitePublication.findFirst({
      where: { slug, status: 'PUBLIE' },
      select: { id: true },
    });
    if (!pub) return;
    await this.prisma.siteProductView.upsert({
      where: { publicationId_day: { publicationId: pub.id, day } },
      create: { publicationId: pub.id, day, views: 1 },
      update: { views: { increment: 1 } },
    });
  }

  // ─── Commandes (logiciel) ───────────────────────────────────────────────

  listOrders(status?: SiteOrderStatus) {
    return this.prisma.siteOrder.findMany({
      where: status ? { status } : undefined,
      include: ORDER_INCLUDE,
      orderBy: { createdAt: 'desc' },
      take: 300,
    });
  }

  async updateOrder(id: string, dto: UpdateSiteOrderDto, actor: ActorContext) {
    const before = await this.prisma.siteOrder.findUnique({ where: { id } });
    if (!before) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Commande introuvable',
        HttpStatus.NOT_FOUND,
      );
    }
    if (dto.status === 'ANNULEE' && !dto.cancelReason?.trim()) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Annulation : donnez le motif',
      );
    }
    return this.prisma.$transaction(async (tx) => {
      const status = dto.status ?? (dto.callFailed ? 'INJOIGNABLE' : undefined);
      await tx.siteOrder.update({
        where: { id },
        data: {
          ...(status ? { status } : {}),
          ...(dto.callFailed ? { callAttempts: { increment: 1 } } : {}),
          ...(dto.internalNote !== undefined
            ? { internalNote: dto.internalNote }
            : {}),
          ...(dto.status === 'ANNULEE'
            ? { cancelReason: dto.cancelReason!.trim() }
            : {}),
        },
      });
      if (status || dto.callFailed) {
        await tx.siteOrderEvent.create({
          data: {
            orderId: id,
            status: status ?? before.status,
            userId: actor.userId,
            note: dto.callFailed
              ? 'Appel sans réponse'
              : (dto.cancelReason ?? null),
          },
        });
      }
      await writeAudit(tx, actor, {
        action: dto.status === 'ANNULEE' ? 'CANCEL' : 'UPDATE',
        entityType: 'SiteOrder',
        entityId: id,
        oldValue: { status: before.status },
        newValue: JSON.parse(JSON.stringify(dto)) as Prisma.InputJsonValue,
      });
      return tx.siteOrder.findUniqueOrThrow({
        where: { id },
        include: ORDER_INCLUDE,
      });
    });
  }

  // ─── Liste noire ────────────────────────────────────────────────────────

  blockedPhones() {
    return this.prisma.siteBlockedPhone.findMany({
      orderBy: { createdAt: 'desc' },
    });
  }

  async blockPhone(
    raw: string,
    reason: string | undefined,
    actor: ActorContext,
  ) {
    const phone = normalizePhone(raw);
    if (!phone) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Numéro invalide (ex. 0550 12 34 56)',
      );
    }
    return this.prisma.$transaction(async (tx) => {
      const row = await tx.siteBlockedPhone.upsert({
        where: { phone },
        create: { phone, reason: reason ?? null },
        update: { reason: reason ?? null },
      });
      await writeAudit(tx, actor, {
        action: 'CREATE',
        entityType: 'SiteBlockedPhone',
        entityId: row.id,
        newValue: { phone, reason: reason ?? null },
      });
      return row;
    });
  }

  async unblockPhone(id: string, actor: ActorContext): Promise<void> {
    await this.prisma.$transaction(async (tx) => {
      const row = await tx.siteBlockedPhone.findUnique({ where: { id } });
      if (!row) return;
      await tx.siteBlockedPhone.delete({ where: { id } });
      await writeAudit(tx, actor, {
        action: 'CANCEL',
        entityType: 'SiteBlockedPhone',
        entityId: id,
        oldValue: { phone: row.phone, reason: row.reason },
      });
    });
  }

  // ─── Indicateurs (admin) ────────────────────────────────────────────────

  async stats(days: number) {
    const since = new Date(Date.now() - days * 24 * 3600 * 1000);
    const orders = await this.prisma.siteOrder.findMany({
      where: { createdAt: { gte: since } },
      include: { lines: true, events: { orderBy: { createdAt: 'asc' } } },
    });
    const by = (s: SiteOrderStatus) => orders.filter((o) => o.status === s);
    const confirmedLike = orders.filter((o) =>
      ['CONFIRMEE', 'PREPAREE', 'EXPEDIEE', 'LIVREE'].includes(o.status),
    );
    const delivered = by('LIVREE');
    const revenue = delivered.reduce((s, o) => s + o.total, 0);
    const confirmedRevenue = confirmedLike.reduce((s, o) => s + o.total, 0);
    // Délai moyen avant le premier changement d'état (≈ premier appel).
    const delays = orders
      .map((o) => {
        const first = o.events.find((e) => e.status !== 'NOUVELLE');
        return first ? first.createdAt.getTime() - o.createdAt.getTime() : null;
      })
      .filter((d): d is number => d !== null);
    const visits = await this.prisma.siteVisitDay.aggregate({
      where: { day: { gte: startOfDay(since) } },
      _sum: { visits: true },
    });
    const views = await this.prisma.siteProductView.groupBy({
      by: ['publicationId'],
      where: { day: { gte: startOfDay(since) } },
      _sum: { views: true },
    });
    const pubs = await this.prisma.sitePublication.findMany({
      select: { id: true, title: true },
    });
    const titleOf = new Map(pubs.map((p) => [p.id, p.title]));
    const ordered = new Map<
      string,
      { title: string; quantity: number; revenue: number }
    >();
    for (const o of orders) {
      if (o.status === 'ANNULEE') continue;
      for (const l of o.lines) {
        const key = l.publicationId ?? l.title;
        const cur = ordered.get(key) ?? {
          title: l.title,
          quantity: 0,
          revenue: 0,
        };
        cur.quantity += l.quantity;
        cur.revenue += l.lineTotal;
        ordered.set(key, cur);
      }
    }
    const wilayas = new Map<string, number>();
    for (const o of orders) {
      wilayas.set(o.wilaya, (wilayas.get(o.wilaya) ?? 0) + 1);
    }
    const viewed = views
      .map((v) => ({
        publicationId: v.publicationId,
        title: titleOf.get(v.publicationId) ?? '—',
        views: v._sum.views ?? 0,
        ordered: ordered.get(v.publicationId)?.quantity ?? 0,
      }))
      .sort((a, b) => b.views - a.views);
    const visitCount = visits._sum.visits ?? 0;
    return {
      days,
      orders: orders.length,
      newOrders: by('NOUVELLE').length,
      confirmed: confirmedLike.length,
      delivered: delivered.length,
      cancelled: by('ANNULEE').length,
      unreachable: by('INJOIGNABLE').length,
      revenue,
      confirmedRevenue,
      averageBasket: confirmedLike.length
        ? Math.round(confirmedRevenue / confirmedLike.length)
        : 0,
      confirmationRate: orders.length
        ? confirmedLike.length / orders.length
        : 0,
      averageFirstActionMinutes: delays.length
        ? Math.round(delays.reduce((a, b) => a + b, 0) / delays.length / 60000)
        : null,
      visits: visitCount,
      conversionRate: visitCount ? orders.length / visitCount : 0,
      topProducts: [...ordered.values()]
        .sort((a, b) => b.quantity - a.quantity)
        .slice(0, 10),
      topWilayas: [...wilayas.entries()]
        .map(([wilaya, count]) => ({ wilaya, count }))
        .sort((a, b) => b.count - a.count)
        .slice(0, 10),
      mostViewed: viewed.slice(0, 10),
      viewedNotOrdered: viewed.filter((v) => v.ordered === 0).slice(0, 10),
    };
  }
}
