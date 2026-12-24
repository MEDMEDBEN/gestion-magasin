import { HttpStatus, Injectable } from '@nestjs/common';
import { randomUUID } from 'crypto';
import { ActorContext, writeAudit } from '../audit/audit-writer';
import { BusinessException } from '../common/business.exception';
import { ErrorCode } from '../common/error-codes';
import { detectImageFormat } from '../common/image-format';
import { PrismaService } from '../prisma/prisma.service';
import { StorageService } from '../storage/storage.service';

/// Images de la médiathèque : au plus 200.
const MAX_MEDIA = 200;

/// Médiathèque du site (2026-12-24) : images des zones de l'accueil.
@Injectable()
export class SiteMediaService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
  ) {}

  async list() {
    const rows = await this.prisma.siteMedia.findMany({
      orderBy: { createdAt: 'desc' },
      select: { id: true, createdAt: true },
    });
    return rows;
  }

  async add(file: Express.Multer.File | undefined, actor: ActorContext) {
    if (!file?.buffer?.length) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Image absente : champ multipart « image »',
      );
    }
    const format = detectImageFormat(file.buffer);
    if (!format) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Image refusée : JPEG, PNG ou WebP uniquement',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    if ((await this.prisma.siteMedia.count()) >= MAX_MEDIA) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        `${MAX_MEDIA} images au plus : supprimez-en d'anciennes`,
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const key = `site-media/${randomUUID()}.${format.extension}`;
    await this.storage.put(key, file.buffer, format.contentType);
    try {
      return await this.prisma.$transaction(async (tx) => {
        const media = await tx.siteMedia.create({
          data: { storageKey: key, contentType: format.contentType },
          select: { id: true, createdAt: true },
        });
        await writeAudit(tx, actor, {
          action: 'CREATE',
          entityType: 'SiteMedia',
          entityId: media.id,
        });
        return media;
      });
    } catch (error) {
      await this.storage.remove(key);
      throw error;
    }
  }

  async remove(id: string, actor: ActorContext): Promise<void> {
    const media = await this.prisma.siteMedia.findUnique({ where: { id } });
    if (!media) throw SiteMediaService.notFound();
    await this.prisma.$transaction(async (tx) => {
      await tx.siteMedia.delete({ where: { id } });
      await writeAudit(tx, actor, {
        action: 'CANCEL',
        entityType: 'SiteMedia',
        entityId: id,
      });
    });
    // Déjà retirée de la base : un fichier resté sur le disque n'est plus servi.
    await this.storage.remove(media.storageKey).catch(() => undefined);
  }

  async open(id: string) {
    const media = await this.prisma.siteMedia.findUnique({ where: { id } });
    if (!media) throw SiteMediaService.notFound();
    return this.storage.get(media.storageKey);
  }

  private static notFound(): BusinessException {
    return new BusinessException(
      ErrorCode.NOT_FOUND,
      'Image introuvable',
      HttpStatus.NOT_FOUND,
    );
  }
}
