import { Injectable, Logger, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreateAnnouncementDto } from './dto/create-announcement.dto';
import { ListNotificationsQuery } from './dto/list-notifications.query';
import { RegisterDeviceDto } from './dto/register-device.dto';
import { PushService, type PushMessage } from './push.service';

export type NotificationTypeName =
  | 'BUS_APPROACHING'
  | 'DELAY'
  | 'LINE_INTERRUPTED'
  | 'INCIDENT'
  | 'ANNOUNCEMENT'
  | 'TRIP_STARTED';

export interface NotifyInput {
  type: NotificationTypeName;
  title: string;
  message: string;
  /** Contexte pour l'application mobile (ouvrir le bon écran) : chaînes uniquement, comme FCM */
  data?: Record<string, string>;
}

const NOTIFICATION_SELECT = {
  id: true,
  type: true,
  title: true,
  message: true,
  data: true,
  readAt: true,
  createdAt: true,
} as const;

// Au-delà, les appareils les plus anciens sont oubliés (téléphones changés, réinstallations)
const MAX_DEVICES_PER_USER = 10;

// Garde les requêtes sous la limite de paramètres de PostgreSQL lors d'un envoi massif
const WRITE_CHUNK = 1000;

@Injectable()
export class NotificationsService {
  private readonly logger = new Logger(NotificationsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly push: PushService,
  ) {}

  // ─── Appareils ──────────────────────────────────────────────────────────────

  /**
   * Idempotent : l'application peut appeler cette route à chaque démarrage.
   * Un jeton déjà connu change de propriétaire (déconnexion puis connexion d'un autre compte sur le même téléphone).
   */
  async registerDevice(userId: string, dto: RegisterDeviceDto) {
    const device = await this.prisma.deviceToken.upsert({
      where: { token: dto.token },
      create: { userId, token: dto.token, platform: dto.platform },
      update: { userId, platform: dto.platform },
      select: { id: true, platform: true, createdAt: true, updatedAt: true },
    });

    const stale = await this.prisma.deviceToken.findMany({
      where: { userId },
      orderBy: { updatedAt: 'desc' },
      skip: MAX_DEVICES_PER_USER,
      select: { id: true },
    });
    if (stale.length) {
      await this.prisma.deviceToken.deleteMany({ where: { id: { in: stale.map((d) => d.id) } } });
    }
    return device;
  }

  /** Idempotent, et limité aux jetons de l'utilisateur : on ne peut pas désinscrire le téléphone d'un autre. */
  async unregisterDevice(userId: string, token: string) {
    await this.prisma.deviceToken.deleteMany({ where: { userId, token } });
  }

  // ─── Consultation ───────────────────────────────────────────────────────────

  async list(userId: string, q: ListNotificationsQuery) {
    const where = { userId, ...(q.unreadOnly && { readAt: null }) };
    const [items, total, unread] = await this.prisma.$transaction([
      this.prisma.notification.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
        select: NOTIFICATION_SELECT,
      }),
      this.prisma.notification.count({ where }),
      this.prisma.notification.count({ where: { userId, readAt: null } }),
    ]);
    return { items, total, unread, page: q.page, limit: q.limit };
  }

  async unreadCount(userId: string) {
    return { unread: await this.prisma.notification.count({ where: { userId, readAt: null } }) };
  }

  async markRead(userId: string, id: string) {
    // La condition readAt: null conserve la date de première lecture si la route est rappelée
    await this.prisma.notification.updateMany({ where: { id, userId, readAt: null }, data: { readAt: new Date() } });
    // 404 et non 403 : on ne révèle pas l'existence de la notification d'un autre
    const notification = await this.prisma.notification.findFirst({ where: { id, userId }, select: NOTIFICATION_SELECT });
    if (!notification) throw new NotFoundException('Notification introuvable');
    return notification;
  }

  async markAllRead(userId: string) {
    const { count } = await this.prisma.notification.updateMany({
      where: { userId, readAt: null },
      data: { readAt: new Date() },
    });
    return { updated: count };
  }

  // ─── Envoi ──────────────────────────────────────────────────────────────────

  /** Enregistre une notification par destinataire, puis l'envoie sur leurs appareils. */
  async notifyUsers(userIds: string[], input: NotifyInput): Promise<number> {
    const ids = [...new Set(userIds)];
    if (ids.length === 0) return 0;

    const messages: PushMessage[] = [];
    for (let i = 0; i < ids.length; i += WRITE_CHUNK) {
      const chunk = ids.slice(i, i + WRITE_CHUNK);
      // La base d'abord : l'historique existe même si l'envoi push échoue
      const created = await this.prisma.notification.createManyAndReturn({
        data: chunk.map((userId) => ({
          userId,
          type: input.type,
          title: input.title,
          message: input.message,
          data: input.data,
        })),
        select: { id: true, userId: true },
      });
      // Chaque destinataire reçoit l'identifiant de SA notification : l'app peut la marquer comme lue
      const notificationIdByUser = new Map(created.map((n) => [n.userId, n.id]));
      const devices = await this.prisma.deviceToken.findMany({
        where: { userId: { in: chunk } },
        select: { token: true, userId: true },
      });
      for (const d of devices) {
        messages.push({
          token: d.token,
          title: input.title,
          body: input.message,
          data: { ...input.data, type: input.type, notificationId: notificationIdByUser.get(d.userId) ?? '' },
        });
      }
    }

    const dead = await this.push.send(messages);
    if (dead.length) {
      await this.prisma.deviceToken.deleteMany({ where: { token: { in: dead } } });
    }
    return ids.length;
  }

  /**
   * Version « tire et oublie » pour les déclencheurs métier : la requête HTTP d'origine
   * (signalement d'incident…) ne doit ni attendre Firebase ni échouer à cause de lui.
   */
  dispatch(userIds: string[], input: NotifyInput): void {
    this.notifyUsers(userIds, input).catch((err: unknown) => {
      this.logger.error(`Échec de l'envoi des notifications ${input.type}`, err instanceof Error ? err.stack : String(err));
    });
  }

  /** Étudiants actifs ayant la ligne en favori : ce sont eux que concerne un événement sur cette ligne. */
  async routeFollowerIds(routeId: string, excludeUserId?: string): Promise<string[]> {
    const students = await this.prisma.student.findMany({
      where: {
        favorites: { some: { routeId } },
        user: { status: 'ACTIVE', ...(excludeUserId && { id: { not: excludeUserId } }) },
      },
      select: { userId: true },
    });
    return students.map((s) => s.userId);
  }

  async announce(dto: CreateAnnouncementDto, actorId: string) {
    const users = await this.prisma.user.findMany({
      where: { status: 'ACTIVE', role: dto.audience === 'ALL' ? { in: ['STUDENT', 'DRIVER'] } : dto.audience },
      select: { id: true },
    });
    const title = dto.title.trim();
    const message = dto.message.trim();
    await this.prisma.auditLog.create({
      data: { userId: actorId, action: 'ANNOUNCEMENT_SENT', details: { audience: dto.audience, title, recipients: users.length } },
    });
    // Réponse immédiate : l'envoi à des milliers d'appareils continue en arrière-plan
    this.dispatch(users.map((u) => u.id), { type: 'ANNOUNCEMENT', title, message });
    return { recipients: users.length };
  }
}
