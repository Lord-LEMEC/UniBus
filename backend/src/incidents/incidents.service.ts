import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { PrismaService } from '../prisma/prisma.service';
import { TrackingService } from '../tracking/tracking.service';
import { CreateIncidentDto } from './dto/create-incident.dto';
import { ListIncidentsQuery } from './dto/list-incidents.query';
import { UpdateIncidentStatusDto } from './dto/update-incident-status.dto';

// Seulement nom et rôle du signalant : jamais d'e-mail
const INCIDENT_SELECT = {
  id: true,
  type: true,
  description: true,
  latitude: true,
  longitude: true,
  status: true,
  createdAt: true,
  bus: { select: { id: true, busNumber: true } },
  driver: { select: { id: true, user: { select: { name: true } } } },
  trip: { select: { id: true, route: { select: { id: true, name: true } } } },
  reportedBy: { select: { id: true, name: true, role: true } },
} as const;

const TRIP_REF = { id: true, driverId: true, busId: true } as const;

// Transitions autorisées : toute autre donne un 409
const TRANSITIONS: Record<string, string[]> = {
  NEW: ['IN_PROGRESS', 'RESOLVED'],
  IN_PROGRESS: ['RESOLVED'],
  RESOLVED: ['IN_PROGRESS'],
};

@Injectable()
export class IncidentsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly tracking: TrackingService,
  ) {}

  async create(dto: CreateIncidentDto, user: AuthUser) {
    if ((dto.latitude === undefined) !== (dto.longitude === undefined)) {
      throw new BadRequestException('La latitude et la longitude vont ensemble');
    }

    let tripId: string | null = null;
    let driverId: string | null = null;
    let busId: string | null = null;

    if (user.role === 'DRIVER') {
      const driver = await this.prisma.driver.findUnique({ where: { userId: user.id }, select: { id: true } });
      if (!driver) throw new ForbiddenException("Aucun profil chauffeur n'est associé à ce compte");
      driverId = driver.id;

      // Le bus vient toujours du trajet, jamais du client
      const trip = dto.tripId
        ? await this.prisma.trip.findUnique({ where: { id: dto.tripId }, select: TRIP_REF })
        : await this.prisma.trip.findFirst({
            where: { driverId: driver.id, status: { in: ['ACTIVE', 'PAUSED'] } },
            select: TRIP_REF,
          });
      if (dto.tripId) {
        if (!trip) throw new NotFoundException('Trajet introuvable');
        if (trip.driverId !== driver.id) throw new ForbiddenException("Ce trajet ne vous est pas attribué");
      }
      if (trip) {
        tripId = trip.id;
        busId = trip.busId;
      }
    } else if (dto.busId) {
      // Étudiant : on retrouve le trajet en cours de ce bus pour donner le contexte à l'administration
      const bus = await this.prisma.bus.findUnique({ where: { id: dto.busId }, select: { id: true } });
      if (!bus) throw new NotFoundException('Bus introuvable');
      busId = bus.id;
      const trip = await this.prisma.trip.findFirst({
        where: { busId, status: { in: ['ACTIVE', 'PAUSED'] } },
        select: TRIP_REF,
      });
      if (trip) {
        tripId = trip.id;
        driverId = trip.driverId;
      }
    }

    // Sans position fournie, on reprend la dernière position connue du bus
    let latitude = dto.latitude ?? null;
    let longitude = dto.longitude ?? null;
    if (latitude === null && busId) {
      const last = await this.tracking.peek(busId);
      if (last) {
        latitude = last.latitude;
        longitude = last.longitude;
      }
    }

    const incident = await this.prisma.incident.create({
      data: {
        type: dto.type,
        description: dto.description.trim(),
        tripId,
        driverId,
        busId,
        latitude,
        longitude,
        reportedById: user.id,
      },
      select: INCIDENT_SELECT,
    });
    await this.audit(user.id, 'INCIDENT_CREATED', { incidentId: incident.id, type: incident.type });
    this.tracking.publishIncident('incident:created', incident, user.id);
    return incident;
  }

  async findAll(q: ListIncidentsQuery, user: AuthUser) {
    const where = {
      ...this.scope(user),
      ...(q.status && { status: q.status }),
      ...(q.type && { type: q.type }),
      ...(q.busId && { busId: q.busId }),
      ...(q.tripId && { tripId: q.tripId }),
      ...(q.from || q.to
        ? { createdAt: { ...(q.from && { gte: new Date(q.from) }), ...(q.to && { lte: new Date(q.to) }) } }
        : {}),
    };
    const [items, total] = await this.prisma.$transaction([
      this.prisma.incident.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
        select: INCIDENT_SELECT,
      }),
      this.prisma.incident.count({ where }),
    ]);
    return { items, total, page: q.page, limit: q.limit };
  }

  async findOne(id: string, user: AuthUser) {
    // 404 et non 403 : on ne révèle pas l'existence d'un incident qu'on n'a pas le droit de voir
    const incident = await this.prisma.incident.findFirst({ where: { id, ...this.scope(user) }, select: INCIDENT_SELECT });
    if (!incident) throw new NotFoundException('Incident introuvable');
    return incident;
  }

  async updateStatus(id: string, dto: UpdateIncidentStatusDto, actorId: string) {
    const current = await this.prisma.incident.findUnique({
      where: { id },
      select: { status: true, reportedById: true },
    });
    if (!current) throw new NotFoundException('Incident introuvable');
    if (!TRANSITIONS[current.status]?.includes(dto.status)) {
      throw new ConflictException(`Passage impossible de ${current.status} à ${dto.status}`);
    }

    // Changement atomique : la condition sur l'ancien statut évite que deux administrateurs s'écrasent
    const { count } = await this.prisma.incident.updateMany({
      where: { id, status: current.status },
      data: { status: dto.status },
    });
    if (count === 0) throw new ConflictException('Le statut a changé entre-temps, réessayez');

    const incident = await this.prisma.incident.findUniqueOrThrow({ where: { id }, select: INCIDENT_SELECT });
    await this.audit(actorId, 'INCIDENT_STATUS_CHANGED', { incidentId: id, from: current.status, to: dto.status });
    this.tracking.publishIncident('incident:updated', incident, current.reportedById);
    return incident;
  }

  // L'administrateur voit tout ; les autres ne voient que ce qu'ils ont signalé
  private scope(user: AuthUser) {
    return user.role === 'ADMIN' ? {} : { reportedById: user.id };
  }

  private audit(userId: string, action: string, details: object) {
    return this.prisma.auditLog.create({ data: { userId, action, details } });
  }
}