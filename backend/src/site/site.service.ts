import { HttpStatus, Injectable } from '@nestjs/common';
import { randomUUID } from 'crypto';
import { ActorContext, writeAudit } from '../audit/audit-writer';
import { BusinessException } from '../common/business.exception';
import { ErrorCode } from '../common/error-codes';
import { detectImageFormat } from '../common/image-format';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { StorageService } from '../storage/storage.service';
import {
  CreateSitePublicationDto,
  SitePublicationDto,
  SitePublicationFieldsDto,
  SiteSpecDto,
  SiteStatus,
  StorefrontProductDto,
} from './dto/site.dto';

/// Photos d'une fiche : au plus 20.
const MAX_IMAGES = 20;

const INCLUDE = {
  product: {
    select: {
      id: true,
      name: true,
      sku: true,
      isActive: true,
      prices: { select: { priceTierId: true, priceHt: true } },
    },
  },
  images: { orderBy: { position: 'asc' } },
  variants: { orderBy: { position: 'asc' } },
} satisfies Prisma.SitePublicationInclude;

type Loaded = Prisma.SitePublicationGetPayload<{ include: typeof INCLUDE }>;

/// « Suspension Halo IX » → « suspension-halo-ix ».
export function slugify(text: string): string {
  return (
    text
      .normalize('NFD')
      .replace(/[̀-ͯ]/g, '')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 70)
      .replace(/-+$/g, '') || 'produit'
  );
}

/// Promo active maintenant : pourcentage posé, dans ses dates (si posées).
export function activePromo(
  p: {
    promoPercent: number | null;
    promoStartsAt: Date | null;
    promoEndsAt: Date | null;
  },
  now: Date = new Date(),
): number | null {
  if (!p.promoPercent) return null;
  if (p.promoStartsAt && p.promoStartsAt > now) return null;
  if (p.promoEndsAt && p.promoEndsAt < now) return null;
  return p.promoPercent;
}

/// Prix après promo, centimes entiers (règle 4).
export function promoPrice(price: number, percent: number): number {
  return Math.round((price * (100 - percent)) / 100);
}

/// Prix de vente du site après promo (2026-12-24). Promo de la fiche, dans
/// ses dates : un NOUVEAU PRIX fixe (prioritaire, s'il est sous le prix) ou un
/// pourcentage ; sinon la promo générale (%). `percent` sert au badge.
export function saleOf(
  base: number,
  p: {
    promoPercent: number | null;
    promoFixedPrice: number | null;
    promoStartsAt: Date | null;
    promoEndsAt: Date | null;
  },
  globalPromo: number | null,
  now: Date = new Date(),
): { price: number; percent: number } | null {
  const inDates =
    (!p.promoStartsAt || p.promoStartsAt <= now) &&
    (!p.promoEndsAt || p.promoEndsAt >= now);
  // Même plafond que le % (90) : un nouveau prix sous 10 % du prix est une
  // faute de frappe probable, ignorée.
  if (
    inDates &&
    p.promoFixedPrice &&
    p.promoFixedPrice < base &&
    p.promoFixedPrice * 10 >= base
  ) {
    return {
      price: p.promoFixedPrice,
      percent: Math.max(
        1,
        Math.round(((base - p.promoFixedPrice) * 100) / base),
      ),
    };
  }
  const percent = activePromo(p, now) ?? globalPromo;
  return percent ? { price: promoPrice(base, percent), percent } : null;
}

/// BOUTIQUE EN LIGNE (décision MEDMEDBEN du 2026-12-03) : les fiches produit
/// du site, gérées dans le logiciel, et leur lecture publique par le site.
@Injectable()
export class SiteService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
  ) {}

  // ─── Logiciel (vendeur, admin) ──────────────────────────────────────────

  async list(): Promise<SitePublicationDto[]> {
    const tier = await this.defaultTierId();
    const rows = await this.prisma.sitePublication.findMany({
      include: INCLUDE,
      orderBy: [{ position: 'asc' }, { updatedAt: 'desc' }],
    });
    return rows.map((r) => SiteService.toDto(r, tier));
  }

  async get(id: string): Promise<SitePublicationDto> {
    return SiteService.toDto(await this.load(id), await this.defaultTierId());
  }

  async create(
    dto: CreateSitePublicationDto,
    actor: ActorContext,
  ): Promise<SitePublicationDto> {
    const product = await this.prisma.product.findUnique({
      where: { id: dto.productId },
      select: {
        id: true,
        name: true,
        sitePublication: { select: { id: true } },
      },
    });
    if (!product) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Article introuvable',
        HttpStatus.NOT_FOUND,
      );
    }
    if (product.sitePublication) {
      throw new BusinessException(
        ErrorCode.CONFLICT,
        'Cet article a déjà sa fiche sur le site',
        HttpStatus.CONFLICT,
      );
    }
    const title = dto.title ?? product.name;
    const slug = await this.freeSlug(dto.slug ?? slugify(title));
    const id = await this.prisma.$transaction(async (tx) => {
      const created = await tx.sitePublication.create({
        data: {
          productId: product.id,
          slug,
          title,
          // Mêmes champs simples qu'à la modification (déjà validés).
          ...(SiteService.scalarFields(dto) as Omit<
            Prisma.SitePublicationUncheckedCreateInput,
            'productId' | 'slug' | 'title'
          >),
        },
      });
      await this.applyRelations(tx, created.id, dto);
      await writeAudit(tx, actor, {
        action: 'CREATE',
        entityType: 'SitePublication',
        entityId: created.id,
        newValue: { productId: product.id, slug, title },
      });
      return created.id;
    });
    return this.get(id);
  }

  async update(
    id: string,
    dto: SitePublicationFieldsDto,
    actor: ActorContext,
  ): Promise<SitePublicationDto> {
    const before = await this.load(id);
    if (dto.slug && dto.slug !== before.slug) {
      const taken = await this.prisma.sitePublication.findUnique({
        where: { slug: dto.slug },
        select: { id: true },
      });
      if (taken) {
        throw new BusinessException(
          ErrorCode.CONFLICT,
          'Cette adresse est déjà utilisée par une autre fiche',
          HttpStatus.CONFLICT,
        );
      }
    }
    await this.prisma.$transaction(async (tx) => {
      await tx.sitePublication.update({
        where: { id },
        data: {
          ...(dto.title !== undefined ? { title: dto.title } : {}),
          ...(dto.slug !== undefined ? { slug: dto.slug } : {}),
          ...SiteService.scalarFields(dto),
        },
      });
      await this.applyRelations(tx, id, dto);
      await writeAudit(tx, actor, {
        action: 'UPDATE',
        entityType: 'SitePublication',
        entityId: id,
        oldValue: {
          status: before.status,
          title: before.title,
          sitePrice: before.sitePrice,
          promoPercent: before.promoPercent,
          promoFixedPrice: before.promoFixedPrice,
          promoStartsAt: before.promoStartsAt,
          promoEndsAt: before.promoEndsAt,
        },
        newValue: JSON.parse(
          JSON.stringify({ ...dto, variants: undefined }),
        ) as Prisma.InputJsonValue,
      });
    });
    return this.get(id);
  }

  async remove(id: string, actor: ActorContext): Promise<void> {
    const before = await this.load(id);
    await this.prisma.$transaction(async (tx) => {
      await tx.sitePublication.delete({ where: { id } });
      await writeAudit(tx, actor, {
        action: 'CANCEL',
        entityType: 'SitePublication',
        entityId: id,
        oldValue: { slug: before.slug, title: before.title },
      });
    });
    for (const image of before.images) {
      await this.storage.remove(image.storageKey);
    }
  }

  async addImage(
    id: string,
    file: Express.Multer.File | undefined,
    actor: ActorContext,
  ): Promise<SitePublicationDto> {
    if (!file?.buffer?.length) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Photo absente : champ multipart « image »',
      );
    }
    const format = detectImageFormat(file.buffer);
    if (!format) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Photo refusée : JPEG, PNG ou WebP uniquement',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const pub = await this.load(id);
    if (pub.images.length >= MAX_IMAGES) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        `${MAX_IMAGES} photos au plus par fiche`,
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const key = `site/${id}/${randomUUID()}.${format.extension}`;
    await this.storage.put(key, file.buffer, format.contentType);
    try {
      await this.prisma.$transaction(async (tx) => {
        const image = await tx.sitePublicationImage.create({
          data: {
            publicationId: id,
            storageKey: key,
            position: pub.images.length,
          },
        });
        await writeAudit(tx, actor, {
          action: 'UPDATE',
          entityType: 'SitePublication',
          entityId: id,
          newValue: { imageAdded: image.id },
        });
      });
    } catch (error) {
      // Rien d'orphelin : la photo n'est gardée que si la base l'a notée.
      await this.storage.remove(key);
      throw error;
    }
    return this.get(id);
  }

  async removeImage(
    id: string,
    imageId: string,
    actor: ActorContext,
  ): Promise<SitePublicationDto> {
    const image = await this.prisma.sitePublicationImage.findFirst({
      where: { id: imageId, publicationId: id },
    });
    if (!image) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Photo introuvable sur cette fiche',
        HttpStatus.NOT_FOUND,
      );
    }
    await this.prisma.$transaction(async (tx) => {
      await tx.sitePublicationImage.delete({ where: { id: imageId } });
      await writeAudit(tx, actor, {
        action: 'UPDATE',
        entityType: 'SitePublication',
        entityId: id,
        oldValue: { imageRemoved: imageId },
      });
    });
    await this.storage.remove(image.storageKey);
    return this.get(id);
  }

  /// Photo d'une fiche, pour le logiciel (quel que soit son état).
  async openImage(imageId: string) {
    const image = await this.prisma.sitePublicationImage.findUnique({
      where: { id: imageId },
    });
    if (!image) throw SiteService.photoNotFound();
    return this.storage.get(image.storageKey);
  }

  // ─── Vitrine publique (le site, sans compte) ────────────────────────────

  async storefront(): Promise<StorefrontProductDto[]> {
    const tier = await this.defaultTierId();
    const rows = await this.prisma.sitePublication.findMany({
      where: { status: 'PUBLIE', product: { isActive: true } },
      include: INCLUDE,
      orderBy: [{ position: 'asc' }, { updatedAt: 'desc' }],
    });
    const slugs = new Map(rows.map((r) => [r.id, r.slug]));
    // Promo générale (réglages) : appliquée aux fiches sans promo propre.
    const settings = await this.prisma.siteSettings.findUnique({
      where: { id: 1 },
    });
    const global = settings
      ? activePromo({
          promoPercent: settings.globalPromoPercent,
          promoStartsAt: settings.globalPromoStartsAt,
          promoEndsAt: settings.globalPromoEndsAt,
        })
      : null;
    const shown = rows
      .map((r) => SiteService.toPublic(r, tier, slugs, global))
      .filter((p): p is StorefrontProductDto => p !== null);
    // Ordre de la boutique (Vitrine) : manuel, aléatoire à chaque visite, ou
    // les plus récentes d'abord.
    if (settings?.shopOrder === 'random') {
      for (let i = shown.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [shown[i], shown[j]] = [shown[j], shown[i]];
      }
    } else if (settings?.shopOrder === 'newest') {
      const created = new Map(rows.map((r) => [r.slug, r.createdAt.getTime()]));
      shown.sort((a, b) => created.get(b.slug)! - created.get(a.slug)!);
    }
    return shown;
  }

  async storefrontProduct(slug: string): Promise<StorefrontProductDto> {
    const all = await this.storefront();
    const found = all.find((p) => p.slug === slug);
    if (!found) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Produit introuvable',
        HttpStatus.NOT_FOUND,
      );
    }
    return found;
  }

  /// Photo PUBLIQUE : seulement celle d'une fiche publiée d'un article actif.
  async openPublicImage(imageId: string) {
    const image = await this.prisma.sitePublicationImage.findFirst({
      where: {
        id: imageId,
        publication: { status: 'PUBLIE', product: { isActive: true } },
      },
    });
    if (!image) throw SiteService.photoNotFound();
    return this.storage.get(image.storageKey);
  }

  // ─── Interne ────────────────────────────────────────────────────────────

  private async load(id: string): Promise<Loaded> {
    const row = await this.prisma.sitePublication.findUnique({
      where: { id },
      include: INCLUDE,
    });
    if (!row) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Fiche introuvable',
        HttpStatus.NOT_FOUND,
      );
    }
    return row;
  }

  private async defaultTierId(): Promise<string | null> {
    const tier = await this.prisma.priceTier.findFirst({
      where: { isDefault: true, isActive: true },
      select: { id: true },
    });
    return tier?.id ?? null;
  }

  /// Adresse libre : « halo-ix », sinon « halo-ix-2 », « halo-ix-3 »…
  private async freeSlug(base: string): Promise<string> {
    const taken = new Set(
      (
        await this.prisma.sitePublication.findMany({
          where: { slug: { startsWith: base } },
          select: { slug: true },
        })
      ).map((r) => r.slug),
    );
    if (!taken.has(base)) return base;
    for (let n = 2; ; n++) {
      if (!taken.has(`${base}-${n}`)) return `${base}-${n}`;
    }
  }

  /// Couleurs (remplacées en bloc) et ordre des photos, DANS la transaction.
  private async applyRelations(
    tx: Prisma.TransactionClient,
    id: string,
    dto: SitePublicationFieldsDto,
  ): Promise<void> {
    const images = await tx.sitePublicationImage.findMany({
      where: { publicationId: id },
      select: { id: true },
    });
    const own = new Set(images.map((i) => i.id));
    if (dto.imageOrder) {
      if (dto.imageOrder.some((imageId) => !own.has(imageId))) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'Ordre des photos : une photo n’appartient pas à cette fiche',
        );
      }
      for (const [position, imageId] of dto.imageOrder.entries()) {
        await tx.sitePublicationImage.update({
          where: { id: imageId },
          data: { position },
        });
      }
    }
    if (dto.relatedIds) {
      const found = await tx.sitePublication.count({
        where: { id: { in: dto.relatedIds.filter((r) => r !== id) } },
      });
      if (found !== new Set(dto.relatedIds.filter((r) => r !== id)).size) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'Fiches associées : une fiche est introuvable',
        );
      }
    }
    if (dto.variants) {
      const productIds = dto.variants
        .map((v) => v.productId)
        .filter((p): p is string => !!p);
      if (productIds.length > 0) {
        const count = await tx.product.count({
          where: { id: { in: productIds } },
        });
        if (count !== new Set(productIds).size) {
          throw new BusinessException(
            ErrorCode.VALIDATION_FAILED,
            'Couleurs : un article du stock est introuvable',
          );
        }
      }
      if (dto.variants.some((v) => v.imageId && !own.has(v.imageId))) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'Couleurs : une photo n’appartient pas à cette fiche',
        );
      }
      await tx.sitePublicationVariant.deleteMany({
        where: { publicationId: id },
      });
      if (dto.variants.length > 0) {
        await tx.sitePublicationVariant.createMany({
          data: dto.variants.map((v, position) => ({
            publicationId: id,
            name: v.name,
            colorHex: v.colorHex.toUpperCase(),
            productId: v.productId ?? null,
            imageId: v.imageId ?? null,
            position,
          })),
        });
      }
    }
  }

  /// Champs simples présents dans la requête (absent = inchangé).
  private static scalarFields(
    dto: SitePublicationFieldsDto,
  ): Prisma.SitePublicationUncheckedUpdateInput {
    const out: Prisma.SitePublicationUncheckedUpdateInput = {};
    const keys = [
      'tagline',
      'description',
      'category',
      'status',
      'promoPercent',
      'sitePrice',
      'promoFixedPrice',
      'dimensions',
      'seoTitle',
      'seoDescription',
      'position',
    ] as const;
    for (const key of keys) {
      if (dto[key] !== undefined)
        (out as Record<string, unknown>)[key] = dto[key];
    }
    if (dto.promoStartsAt !== undefined) {
      out.promoStartsAt = dto.promoStartsAt
        ? new Date(dto.promoStartsAt)
        : null;
    }
    if (dto.promoEndsAt !== undefined) {
      out.promoEndsAt = dto.promoEndsAt ? new Date(dto.promoEndsAt) : null;
    }
    if (dto.badges !== undefined) out.badges = [...new Set(dto.badges)];
    if (dto.specs !== undefined) {
      out.specs = dto.specs.map((s) => ({ label: s.label, value: s.value }));
    }
    if (dto.relatedIds !== undefined) out.relatedIds = dto.relatedIds;
    return out;
  }

  private static tariffOf(row: Loaded, tierId: string | null): number | null {
    return (
      row.product.prices.find((p) => p.priceTierId === tierId)?.priceHt ?? null
    );
  }

  /// Prix affiché sur le site : celui posé pour le site, sinon le tarif.
  static priceOf(row: Loaded, tierId: string | null): number | null {
    return row.sitePrice ?? SiteService.tariffOf(row, tierId);
  }

  static toDto(row: Loaded, tierId: string | null): SitePublicationDto {
    return {
      id: row.id,
      slug: row.slug,
      title: row.title,
      tagline: row.tagline,
      description: row.description,
      category: row.category,
      status: row.status as SiteStatus,
      promoPercent: row.promoPercent,
      sitePrice: row.sitePrice,
      promoFixedPrice: row.promoFixedPrice,
      promoStartsAt: row.promoStartsAt,
      promoEndsAt: row.promoEndsAt,
      badges: row.badges,
      specs: (row.specs ?? []) as unknown as SiteSpecDto[],
      dimensions: row.dimensions,
      relatedIds: row.relatedIds,
      seoTitle: row.seoTitle,
      seoDescription: row.seoDescription,
      position: row.position,
      product: {
        id: row.product.id,
        name: row.product.name,
        sku: row.product.sku,
        isActive: row.product.isActive,
        priceHt: SiteService.tariffOf(row, tierId),
      },
      images: row.images.map((i) => ({
        id: i.id,
        alt: i.alt,
        position: i.position,
      })),
      variants: row.variants.map((v) => ({
        id: v.id,
        name: v.name,
        colorHex: v.colorHex,
        productId: v.productId,
        imageId: v.imageId,
      })),
      updatedAt: row.updatedAt,
    };
  }

  /// Ce que voit le site. Sans prix au tarif par défaut : pas en vente,
  /// donc pas affiché (`null`).
  static toPublic(
    row: Loaded,
    tierId: string | null,
    slugs: Map<string, string>,
    globalPromo: number | null = null,
  ): StorefrontProductDto | null {
    const price = SiteService.priceOf(row, tierId);
    if (price === null) return null;
    const sale = saleOf(price, row, globalPromo);
    const url = (imageId: string) => `/api/storefront/images/${imageId}`;
    return {
      slug: row.slug,
      title: row.title,
      tagline: row.tagline,
      description: row.description,
      category: row.category,
      price,
      promoPrice: sale?.price ?? null,
      promoPercent: sale?.percent ?? null,
      badges: row.badges,
      specs: (row.specs ?? []) as unknown as SiteSpecDto[],
      dimensions: row.dimensions,
      images: row.images.map((i) => url(i.id)),
      variants: row.variants.map((v) => ({
        name: v.name,
        colorHex: v.colorHex,
        image: v.imageId ? url(v.imageId) : null,
      })),
      related: row.relatedIds
        .map((id) => slugs.get(id))
        .filter((s): s is string => !!s),
      seoTitle: row.seoTitle,
      seoDescription: row.seoDescription,
    };
  }

  private static photoNotFound(): BusinessException {
    return new BusinessException(
      ErrorCode.NOT_FOUND,
      'Photo introuvable',
      HttpStatus.NOT_FOUND,
    );
  }
}
