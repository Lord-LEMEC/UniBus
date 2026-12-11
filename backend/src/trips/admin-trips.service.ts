import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { TrackingService } from '../tracking/tracking.service';
import { CreateTripDto } from './dto/create-trip.dto';
import { ListTripsQuery } from './dto/list-trips.query';
import { UpdateTripDto } from './dto/update-trip.dto';

// Écart minimal entre deux trajets d'un même chauffeur ou d'un même bus
const MIN_GAP_MINUTES = 60;
// Tolérance pour programmer un trajet "maintenant"
const MAX_PAST_MINUTES = 5;

const ADMIN_TRIP_SELECT = {
  id: true,
  status: true,
  scheduledStart: true,
  startedAt: true,
  endedAt: true,
  bus: { select: { id: true, busNumber: true } },
  route: { select: { id: true, name: true } },
  driver: { select: { id: true, user: { select: { name: true } } } },
} as const;

type TripIds = { routeId: string; busId: string; driverId: string };

@Injectable()
export class AdminTripsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly tracking: TrackingService,
  ) {}

  async findAll(q: ListTripsQuery) {
    const where = {
      ...(q.status && { status: q.status }),
      ...(q.driverId && { driverId: q.driverId }),
      ...(q.busId && { busId: q.busId }),
      ...(q.routeId && { routeId: q.routeId }),
      ...(q.from || q.to
        ? { scheduledStart: { ...(q.from && { gte: new Date(q.from) }), ...(q.to && { lte: new Date(q.to) }) } }
        : {}),
    };
    const [items, total] = await this.prisma.$transaction([
      this.prisma.trip.findMany({
        where,
        orderBy: { scheduledStart: 'desc' },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
        select: ADMIN_TRIP_SELECT,
      }),
      this.prisma.trip.count({ where }),
    ]);
    return { items, total, page: q.page, limit: q.limit };
  }

  async findOne(id: string) {
    const trip = await this.prisma.trip.findUnique({ where: { id }, select: ADMIN_TRIP_SELECT });
    if (!trip) throw new NotFoundException('Trajet introuvable');
    return trip;
  }

  async create(dto: CreateTripDto, actorId: string) {
    const start = new Date(dto.scheduledStart);
    this.assertNotInPast(start);
    await this.validateSchedule(dto, start);

    const trip = await this.prisma.trip.create({
      data: { routeId: dto.routeId, busId: dto.busId, driverId: dto.driverId, scheduledStart: start },
      select: ADMIN_TRIP_SELECT,
    });
    await this.audit(actorId, 'TRIP_SCHEDULED', { tripId: trip.id });
    return trip;
  }

  // Seul un trajet programmé (pas encore démarré) peut être modifié
  async update(id: string, dto: UpdateTripDto, actorId: string) {
    const current = await this.prisma.trip.findUnique({
      where: { id },
      select: { status: true, routeId: true, busId: true, driverId: true, scheduledStart: true },
    });
    if (!current) throw new NotFoundException('Trajet introuvable');
    if (current.status !== 'SCHEDULED') {
      throw new ConflictException(`Seul un trajet programmé peut être modifié (état : ${current.status})`);
    }

    const next = {
      routeId: dto.routeId ?? current.routeId,
      busId: dto.busId ?? current.busId,
      driverId: dto.driverId ?? current.driverId,
      scheduledStart: dto.scheduledStart ? new Date(dto.scheduledStart) : current.scheduledStart,
    };
    if (dto.scheduledStart) this.assertNotInPast(next.scheduledStart);
    await this.validateSchedule(next, next.scheduledStart, id);

    const trip = await this.prisma.trip.update({ where: { id }, data: next, select: ADMIN_TRIP_SELECT });
    await this.audit(actorId, 'TRIP_UPDATED', { tripId: id, fields: Object.keys(dto) });
    return trip;
  }

  async cancel(id: string, actorId: string) {
    const current = await this.prisma.trip.findUnique({ where: { id }, select: { status: true, busId: true } });
    if (!current) throw new NotFoundException('Trajet introuvable');
    if (!['SCHEDULED', 'ACTIVE', 'PAUSED'].includes(current.status)) {
      throw new ConflictException(`Ce trajet ne peut plus être annulé (état : ${current.status})`);
    }

    const wasRunning = current.status !== 'SCHEDULED';
    // Changement atomique : la condition sur l'état évite une double annulation ou une course avec le chauffeur
    const { count } = await this.prisma.trip.updateMany({
      where: { id, status: { in: ['SCHEDULED', 'ACTIVE', 'PAUSED'] } },
      data: { status: 'CANCELLED', ...(wasRunning && { endedAt: new Date() }) },
    });
    if (count === 0) throw new ConflictException("L'état du trajet a changé, réessayez");

    // Un trajet en cours annulé ne doit plus apparaître sur la carte
    if (wasRunning) await this.tracking.clearBus(current.busId);
    const trip = await this.prisma.trip.findUniqueOrThrow({ where: { id }, select: ADMIN_TRIP_SELECT });
    this.tracking.publishTripStatus({
      tripId: trip.id,
      busId: trip.bus.id,
      routeId: trip.route.id,
      status: trip.status,
      startedAt: trip.startedAt?.toISOString() ?? null,
      endedAt: trip.endedAt?.toISOString() ?? null,
      at: new Date().toISOString(),
      action: wasRunning ? 'TRIP_CANCELLED_RUNNING' : 'TRIP_CANCELLED',
    });
    await this.audit(actorId, 'TRIP_CANCELLED', { tripId: id });
    return trip;
  }

  private assertNotInPast(start: Date) {
    if (start.getTime() < Date.now() - MAX_PAST_MINUTES * 60_000) {
      throw new BadRequestException("L'heure de départ est dans le passé");
    }
  }

  // Toutes les règles de disponibilité, dans l'ordre : ligne, bus, chauffeur, affectation, conflits
  private async validateSchedule(ids: TripIds, start: Date, excludeTripId?: string) {
    const route = await this.prisma.route.findUnique({
      where: { id: ids.routeId },
      select: { status: true, _count: { select: { routeStops: true } } },
    });
    if (!route) throw new NotFoundException('Ligne introuvable');
    if (route.status !== 'ACTIVE') throw new ConflictException("Cette ligne n'est pas active");
    if (route._count.routeStops < 2) throw new ConflictException("Cette ligne n'a pas assez d'arrêts (2 minimum)");

    const bus = await this.prisma.bus.findUnique({ where: { id: ids.busId }, select: { status: true } });
    if (!bus) throw new NotFoundException('Bus introuvable');
    if (bus.status !== 'ACTIVE') throw new ConflictException("Ce bus n'est pas actif");

    const driver = await this.prisma.driver.findUnique({
      where: { id: ids.driverId },
      select: { user: { select: { status: true } } },
    });
    if (!driver) throw new NotFoundException('Chauffeur introuvable');
    if (driver.user.status !== 'ACTIVE') throw new ConflictException('Le compte de ce chauffeur est désactivé');

    // Le chauffeur ne conduit que le bus qui lui est attribué par l'administration
    const assignment = await this.prisma.driverAssignment.findFirst({
      where: {
        driverId: ids.driverId,
        busId: ids.busId,
        startDate: { lte: start },
        OR: [{ endDate: null }, { endDate: { gt: start } }],
      },
      select: { id: true },
    });
    if (!assignment) throw new ConflictException("Ce chauffeur n'est pas affecté à ce bus à cette date");

    const gap = MIN_GAP_MINUTES * 60_000;
    const conflict = await this.prisma.trip.findFirst({
      where: {
        ...(excludeTripId && { id: { not: excludeTripId } }),
        status: { in: ['SCHEDULED', 'ACTIVE', 'PAUSED'] },
        scheduledStart: { gt: new Date(start.getTime() - gap), lt: new Date(start.getTime() + gap) },
        OR: [{ busId: ids.busId }, { driverId: ids.driverId }],
      },
      select: { id: true },
    });
    if (conflict) {
      throw new ConflictException(`Ce chauffeur ou ce bus a déjà un trajet à moins de ${MIN_GAP_MINUTES} minutes`);
    }
  }

  private audit(userId: string, action: string, details: object) {
    return this.prisma.auditLog.create({ data: { userId, action, details } });
  }
}