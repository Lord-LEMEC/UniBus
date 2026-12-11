import { ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { PrismaService } from '../prisma/prisma.service';
import { HistoryQuery } from './dto/history.query';
import { TrackingService } from '../tracking/tracking.service';

type TripStatusName = 'SCHEDULED' | 'ACTIVE' | 'PAUSED' | 'COMPLETED' | 'CANCELLED';

const TRIP_SELECT = {
  id: true,
  status: true,
  scheduledStart: true,
  startedAt: true,
  endedAt: true,
  bus: { select: { id: true, busNumber: true, registrationNumber: true } },
  route: { select: { id: true, name: true, startPoint: true, endPoint: true } },
} as const;

@Injectable()
export class TripsService {
    constructor(
    private readonly prisma: PrismaService,
    private readonly tracking: TrackingService,
  ) {}

  // Trajets en cours (actifs ou en pause) : visibles par tout utilisateur connecté, sans données du chauffeur
  findActive() {
    return this.prisma.trip.findMany({
      where: { status: { in: ['ACTIVE', 'PAUSED'] } },
      select: TRIP_SELECT,
      orderBy: { startedAt: 'asc' },
    });
  }

  // Trajets attribués au chauffeur connecté et pas encore terminés
  async findMine(userId: string) {
    const driver = await this.driverOf(userId);
    return this.prisma.trip.findMany({
      where: { driverId: driver.id, status: { in: ['SCHEDULED', 'ACTIVE', 'PAUSED'] } },
      select: TRIP_SELECT,
      orderBy: { scheduledStart: 'asc' },
    });
  }

  async start(tripId: string, userId: string) {
    const { driver, trip } = await this.ownTrip(tripId, userId);
    this.assertFrom(trip.status, ['SCHEDULED']);

    const bus = await this.prisma.bus.findUnique({ where: { id: trip.busId }, select: { status: true } });
    if (bus?.status !== 'ACTIVE') throw new ConflictException("Ce bus n'est pas disponible");
    const route = await this.prisma.route.findUnique({ where: { id: trip.routeId }, select: { status: true } });
    if (route?.status !== 'ACTIVE') throw new ConflictException("Cette ligne n'est pas active");

    const running = await this.prisma.trip.findFirst({
      where: {
        id: { not: trip.id },
        status: { in: ['ACTIVE', 'PAUSED'] },
        OR: [{ driverId: driver.id }, { busId: trip.busId }],
      },
      select: { id: true },
    });
    if (running) throw new ConflictException('Un autre trajet est déjà en cours pour ce chauffeur ou ce bus');

    return this.transition(trip.id, ['SCHEDULED'], 'ACTIVE', { startedAt: new Date() }, 'TRIP_STARTED', userId);
  }

  async pause(tripId: string, userId: string) {
    const { trip } = await this.ownTrip(tripId, userId);
    this.assertFrom(trip.status, ['ACTIVE']);
    return this.transition(trip.id, ['ACTIVE'], 'PAUSED', {}, 'TRIP_PAUSED', userId);
  }

  async resume(tripId: string, userId: string) {
    const { trip } = await this.ownTrip(tripId, userId);
    this.assertFrom(trip.status, ['PAUSED']);
    return this.transition(trip.id, ['PAUSED'], 'ACTIVE', {}, 'TRIP_RESUMED', userId);
  }

  async end(tripId: string, userId: string) {
    const { trip } = await this.ownTrip(tripId, userId);
    this.assertFrom(trip.status, ['ACTIVE', 'PAUSED']);
    return this.transition(trip.id, ['ACTIVE', 'PAUSED'], 'COMPLETED', { endedAt: new Date() }, 'TRIP_ENDED', userId);
  }

  // Historique GPS : un admin voit tous les trajets, un chauffeur uniquement le sien
  async history(tripId: string, q: HistoryQuery, user: AuthUser) {
    if (user.role === 'DRIVER') {
      await this.ownTrip(tripId, user.id);
    } else {
      const exists = await this.prisma.trip.findUnique({ where: { id: tripId }, select: { id: true } });
      if (!exists) throw new NotFoundException('Trajet introuvable');
    }
    const where = { tripId };
    const [items, total] = await this.prisma.$transaction([
      this.prisma.tripLocation.findMany({
        where,
        orderBy: { recordedAt: 'asc' },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
        // pas d'"id" : c'est un BigInt, que JSON ne sait pas sérialiser
        select: { latitude: true, longitude: true, speed: true, heading: true, accuracy: true, recordedAt: true },
      }),
      this.prisma.tripLocation.count({ where }),
    ]);
    return { items, total, page: q.page, limit: q.limit };
  }

  private async driverOf(userId: string) {
    const driver = await this.prisma.driver.findUnique({ where: { userId }, select: { id: true } });
    if (!driver) throw new ForbiddenException("Aucun profil chauffeur n'est associé à ce compte");
    return driver;
  }

  // Charge le trajet et vérifie qu'il appartient bien au chauffeur connecté
  private async ownTrip(tripId: string, userId: string) {
    const driver = await this.driverOf(userId);
    const trip = await this.prisma.trip.findUnique({
      where: { id: tripId },
      select: { id: true, driverId: true, busId: true, routeId: true, status: true },
    });
    if (!trip) throw new NotFoundException('Trajet introuvable');
    if (trip.driverId !== driver.id) throw new ForbiddenException("Ce trajet ne vous est pas attribué");
    return { driver, trip };
  }

  private assertFrom(current: string, allowed: TripStatusName[]) {
    if (!allowed.includes(current as TripStatusName)) {
      throw new ConflictException(`Action impossible : le trajet est dans l'état ${current}`);
    }
  }

  // Changement d'état atomique : la condition sur l'état empêche deux requêtes simultanées de passer toutes les deux
  private async transition(
    id: string,
    from: TripStatusName[],
    to: TripStatusName,
    extra: { startedAt?: Date; endedAt?: Date },
    action: string,
    userId: string,
  ) {
    const { count } = await this.prisma.trip.updateMany({
      where: { id, status: { in: from } },
      data: { status: to, ...extra },
    });
    if (count === 0) throw new ConflictException("L'état du trajet a changé, réessayez");
       await this.prisma.auditLog.create({ data: { userId, action, details: { tripId: id } } });
    const trip = await this.prisma.trip.findUniqueOrThrow({ where: { id }, select: TRIP_SELECT });

    // Un trajet terminé ne doit plus apparaître sur la carte
    if (to === 'COMPLETED') await this.tracking.clearBus(trip.bus.id);
    this.tracking.publishTripStatus({
      tripId: trip.id,
      busId: trip.bus.id,
      routeId: trip.route.id,
      status: trip.status,
      startedAt: trip.startedAt?.toISOString() ?? null,
      endedAt: trip.endedAt?.toISOString() ?? null,
      at: new Date().toISOString(),
      action,
    });
    return trip;
  }
}