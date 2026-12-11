import { NotFoundException } from '@nestjs/common';
import type { PrismaService } from '../prisma/prisma.service';
import { NotificationsService } from './notifications.service';
import type { PushService } from './push.service';

function setup() {
  const prisma = {
    notification: {
      createManyAndReturn: jest.fn().mockResolvedValue([]),
      updateMany: jest.fn().mockResolvedValue({ count: 0 }),
      findFirst: jest.fn(),
      findMany: jest.fn(),
      count: jest.fn(),
    },
    deviceToken: {
      upsert: jest.fn(),
      findMany: jest.fn().mockResolvedValue([]),
      deleteMany: jest.fn().mockResolvedValue({ count: 0 }),
    },
    student: { findMany: jest.fn() },
    user: { findMany: jest.fn() },
    auditLog: { create: jest.fn() },
    $transaction: jest.fn((ops: Promise<unknown>[]) => Promise.all(ops)),
  };
  const push = { send: jest.fn().mockResolvedValue([]) };
  const service = new NotificationsService(prisma as unknown as PrismaService, push as unknown as PushService);
  return { prisma, push, service };
}

describe('NotificationsService', () => {
  describe('notifyUsers', () => {
    it("n'écrit ni n'envoie rien sans destinataire", async () => {
      const { prisma, push, service } = setup();
      await expect(service.notifyUsers([], { type: 'INCIDENT', title: 't', message: 'm' })).resolves.toBe(0);
      expect(prisma.notification.createManyAndReturn).not.toHaveBeenCalled();
      expect(push.send).not.toHaveBeenCalled();
    });

    it('dédoublonne, enregistre en base, envoie et supprime les jetons morts', async () => {
      const { prisma, push, service } = setup();
      prisma.notification.createManyAndReturn.mockResolvedValue([
        { id: 'n1', userId: 'u1' },
        { id: 'n2', userId: 'u2' },
      ]);
      prisma.deviceToken.findMany.mockResolvedValue([
        { token: 'tok-a', userId: 'u1' },
        { token: 'tok-b', userId: 'u2' },
      ]);
      push.send.mockResolvedValue(['tok-b']);

      const count = await service.notifyUsers(['u1', 'u2', 'u1'], {
        type: 'INCIDENT',
        title: 'Panne',
        message: 'Bus arrêté',
        data: { incidentId: 'i1' },
      });

      expect(count).toBe(2);
      const rows = prisma.notification.createManyAndReturn.mock.calls[0][0].data;
      expect(rows.map((r: { userId: string }) => r.userId)).toEqual(['u1', 'u2']);
      // Chaque appareil reçoit l'identifiant de la notification de SON utilisateur
      expect(push.send).toHaveBeenCalledWith([
        { token: 'tok-a', title: 'Panne', body: 'Bus arrêté', data: { incidentId: 'i1', type: 'INCIDENT', notificationId: 'n1' } },
        { token: 'tok-b', title: 'Panne', body: 'Bus arrêté', data: { incidentId: 'i1', type: 'INCIDENT', notificationId: 'n2' } },
      ]);
      expect(prisma.deviceToken.deleteMany).toHaveBeenCalledWith({ where: { token: { in: ['tok-b'] } } });
    });

    it("garde l'historique en base même si l'envoi push échoue", async () => {
      const { prisma, push, service } = setup();
      prisma.notification.createManyAndReturn.mockResolvedValue([{ id: 'n1', userId: 'u1' }]);
      prisma.deviceToken.findMany.mockResolvedValue([{ token: 'tok-a', userId: 'u1' }]);
      push.send.mockRejectedValue(new Error('FCM indisponible'));

      await expect(service.notifyUsers(['u1'], { type: 'DELAY', title: 't', message: 'm' })).rejects.toThrow();
      expect(prisma.notification.createManyAndReturn).toHaveBeenCalledTimes(1);
    });
  });

  describe('dispatch', () => {
    it("ne propage jamais d'erreur vers l'appelant", async () => {
      const { service } = setup();
      jest.spyOn(service, 'notifyUsers').mockRejectedValue(new Error('boom'));
      const logSpy = jest.spyOn((service as any).logger, 'error').mockImplementation(() => undefined);

      expect(() => service.dispatch(['u1'], { type: 'INCIDENT', title: 't', message: 'm' })).not.toThrow();
      await new Promise((resolve) => setImmediate(resolve));
      expect(logSpy).toHaveBeenCalled();
    });
  });

  describe('markRead', () => {
    it("renvoie 404 pour la notification d'un autre utilisateur", async () => {
      const { prisma, service } = setup();
      prisma.notification.findFirst.mockResolvedValue(null);
      await expect(service.markRead('u1', 'n1')).rejects.toBeInstanceOf(NotFoundException);
      expect(prisma.notification.updateMany).toHaveBeenCalledWith(
        expect.objectContaining({ where: { id: 'n1', userId: 'u1', readAt: null } }),
      );
    });

    it('est idempotente : une notification déjà lue est renvoyée telle quelle', async () => {
      const { prisma, service } = setup();
      const readAt = new Date('2026-12-01T10:00:00Z');
      prisma.notification.findFirst.mockResolvedValue({ id: 'n1', readAt });
      await expect(service.markRead('u1', 'n1')).resolves.toEqual({ id: 'n1', readAt });
    });
  });

  describe('registerDevice', () => {
    it('rattache le jeton au compte connecté et oublie les appareils au-delà de la limite', async () => {
      const { prisma, service } = setup();
      prisma.deviceToken.upsert.mockResolvedValue({ id: 'd1', platform: 'ANDROID' });
      prisma.deviceToken.findMany.mockResolvedValue([{ id: 'old1' }, { id: 'old2' }]);

      await service.registerDevice('u1', { token: 'tok', platform: 'ANDROID' });

      expect(prisma.deviceToken.upsert).toHaveBeenCalledWith(
        expect.objectContaining({
          where: { token: 'tok' },
          update: { userId: 'u1', platform: 'ANDROID' },
        }),
      );
      expect(prisma.deviceToken.findMany).toHaveBeenCalledWith(expect.objectContaining({ skip: 10 }));
      expect(prisma.deviceToken.deleteMany).toHaveBeenCalledWith({ where: { id: { in: ['old1', 'old2'] } } });
    });
  });

  describe('announce', () => {
    it("trace l'annonce dans le journal d'audit et cible le bon public", async () => {
      const { prisma, service } = setup();
      prisma.user.findMany.mockResolvedValue([{ id: 'u1' }, { id: 'u2' }]);
      const dispatch = jest.spyOn(service, 'dispatch').mockImplementation(() => undefined);

      const res = await service.announce({ title: ' Fermeture ', message: 'Campus fermé', audience: 'STUDENT' }, 'admin1');

      expect(res).toEqual({ recipients: 2 });
      expect(prisma.user.findMany).toHaveBeenCalledWith(
        expect.objectContaining({ where: { status: 'ACTIVE', role: 'STUDENT' } }),
      );
      expect(prisma.auditLog.create).toHaveBeenCalledWith(
        expect.objectContaining({ data: expect.objectContaining({ userId: 'admin1', action: 'ANNOUNCEMENT_SENT' }) }),
      );
      expect(dispatch).toHaveBeenCalledWith(['u1', 'u2'], { type: 'ANNOUNCEMENT', title: 'Fermeture', message: 'Campus fermé' });
    });
  });
});
