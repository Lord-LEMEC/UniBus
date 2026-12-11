import type { ConfigService } from '@nestjs/config';
import type { NotificationsService } from '../notifications/notifications.service';
import type { PrismaService } from '../prisma/prisma.service';
import type { PositionStore } from '../tracking/position-store.service';
import type { LastPosition, TrackingService, TripStatusEvent } from '../tracking/tracking.service';
import { distanceMeters, TripAlertsService } from './trip-alerts.service';

// Arrêt de référence, et un point à ~300 m au nord (0,0027° de latitude ≈ 300 m)
const STOP = { id: 'stop-1', name: 'Cité universitaire', latitude: 5.3097, longitude: -4.0127 };
const NEAR = { latitude: 5.3124, longitude: -4.0127 };
const FAR = { latitude: 5.33, longitude: -4.0127 };

function setup() {
  const prisma = {
    $queryRaw: jest.fn().mockResolvedValue([STOP]),
    student: { findMany: jest.fn().mockResolvedValue([{ userId: 'u-stop' }]) },
    trip: {
      findUnique: jest.fn().mockResolvedValue({ route: { name: 'L1' }, bus: { busNumber: 'B-12' } }),
    },
  };
  const notifications = {
    dispatch: jest.fn(),
    routeFollowerIds: jest.fn().mockResolvedValue(['u-route']),
  };
  const locks = new Set<string>();
  const store = {
    setIfAbsent: jest.fn((key: string) => {
      if (locks.has(key)) return Promise.resolve(false);
      locks.add(key);
      return Promise.resolve(true);
    }),
  };
  const config = { get: (_: string, fallback: unknown) => fallback } as unknown as ConfigService;
  const service = new TripAlertsService(
    {} as TrackingService,
    notifications as unknown as NotificationsService,
    prisma as unknown as PrismaService,
    store as unknown as PositionStore,
    config,
  );
  return { prisma, notifications, store, service };
}

const position = (at: { latitude: number; longitude: number }, extra: Partial<LastPosition> = {}): LastPosition => ({
  busId: 'bus-1',
  tripId: 'trip-1',
  routeId: 'route-1',
  speed: null,
  heading: null,
  accuracy: 10,
  recordedAt: '2026-12-11T10:00:00Z',
  receivedAt: '2026-12-11T10:00:01Z',
  ...at,
  ...extra,
});

const tripEvent = (action: string): TripStatusEvent => ({
  tripId: 'trip-1',
  busId: 'bus-1',
  routeId: 'route-1',
  status: 'ACTIVE',
  startedAt: null,
  endedAt: null,
  at: '2026-12-11T10:00:00Z',
  action,
});

describe('distanceMeters', () => {
  it('calcule la distance entre deux points GPS', () => {
    const d = distanceMeters(STOP.latitude, STOP.longitude, NEAR.latitude, NEAR.longitude);
    expect(d).toBeGreaterThan(290);
    expect(d).toBeLessThan(310);
  });
});

describe('TripAlertsService', () => {
  describe('bus qui approche', () => {
    it("prévient les étudiants qui suivent l'arrêt quand le bus entre dans le rayon", async () => {
      const { notifications, prisma, service } = setup();
      await service.onLocation(position(NEAR));

      expect(prisma.student.findMany).toHaveBeenCalledWith(
        expect.objectContaining({ where: expect.objectContaining({ favorites: { some: { stopId: 'stop-1' } } }) }),
      );
      expect(notifications.dispatch).toHaveBeenCalledWith(['u-stop'], {
        type: 'BUS_APPROACHING',
        title: 'Le bus B-12 arrive à Cité universitaire',
        message: 'Ligne L1 : le bus est à moins de 500 m de votre arrêt.',
        data: { tripId: 'trip-1', routeId: 'route-1', busId: 'bus-1', stopId: 'stop-1' },
      });
    });

    it('ne prévient qu’une fois par trajet et par arrêt', async () => {
      const { notifications, service } = setup();
      await service.onLocation(position(NEAR));
      await service.onLocation(position(NEAR));
      await service.onLocation(position(NEAR, { tripId: 'trip-2' }));

      expect(notifications.dispatch).toHaveBeenCalledTimes(2);
    });

    it('ignore un bus hors du rayon', async () => {
      const { notifications, store, service } = setup();
      await service.onLocation(position(FAR));
      expect(store.setIfAbsent).not.toHaveBeenCalled();
      expect(notifications.dispatch).not.toHaveBeenCalled();
    });

    it('ignore une position trop imprécise', async () => {
      const { notifications, prisma, service } = setup();
      await service.onLocation(position(NEAR, { accuracy: 800 }));
      expect(prisma.$queryRaw).not.toHaveBeenCalled();
      expect(notifications.dispatch).not.toHaveBeenCalled();
    });

    it('ne relit pas les arrêts de la ligne à chaque position', async () => {
      const { prisma, service } = setup();
      await service.onLocation(position(FAR));
      await service.onLocation(position(FAR));
      expect(prisma.$queryRaw).toHaveBeenCalledTimes(1);
    });
  });

  describe('changements de trajet', () => {
    it('prévient les étudiants qui suivent la ligne au départ du trajet', async () => {
      const { notifications, service } = setup();
      await service.onTripStatus(tripEvent('TRIP_STARTED'));

      expect(notifications.routeFollowerIds).toHaveBeenCalledWith('route-1');
      expect(notifications.dispatch).toHaveBeenCalledWith(
        ['u-route'],
        expect.objectContaining({ type: 'TRIP_STARTED', title: 'Ligne L1 : départ du bus B-12' }),
      );
    });

    it("signale l'interruption quand un trajet en cours est annulé", async () => {
      const { notifications, service } = setup();
      await service.onTripStatus(tripEvent('TRIP_CANCELLED_RUNNING'));
      expect(notifications.dispatch).toHaveBeenCalledWith(['u-route'], expect.objectContaining({ type: 'LINE_INTERRUPTED' }));
    });

    it('ne prévient pas pour une reprise, une pause ou une fin de trajet', async () => {
      const { notifications, service } = setup();
      for (const action of ['TRIP_RESUMED', 'TRIP_PAUSED', 'TRIP_ENDED', 'TRIP_CANCELLED']) {
        await service.onTripStatus(tripEvent(action));
      }
      expect(notifications.dispatch).not.toHaveBeenCalled();
    });
  });
});
