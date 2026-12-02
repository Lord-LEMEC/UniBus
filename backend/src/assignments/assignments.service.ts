import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreateAssignmentDto } from './dto/create-assignment.dto';
import { ListAssignmentsQuery } from './dto/list-assignments.query';
import { UpdateAssignmentDto } from './dto/update-assignment.dto';

const ASSIGNMENT_SELECT = {
  id: true,
  startDate: true,
  endDate: true,
  driver: { select: { id: true, user: { select: { name: true } } } },
  bus: { select: { id: true, busNumber: true } },
} as const;

@Injectable()
export class AssignmentsService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(q: ListAssignmentsQuery) {
    const now = new Date();
    const where = {
      ...(q.driverId && { driverId: q.driverId }),
      ...(q.busId && { busId: q.busId }),
      // en cours : commencée, et sans fin ou se terminant dans le futur
      ...(q.current && { startDate: { lte: now }, OR: [{ endDate: null }, { endDate: { gt: now } }] }),
    };
    const [items, total] = await this.prisma.$transaction([
      this.prisma.driverAssignment.findMany({
        where,
        orderBy: { startDate: 'desc' },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
        select: ASSIGNMENT_SELECT,
      }),
      this.prisma.driverAssignment.count({ where }),
    ]);
    return { items, total, page: q.page, limit: q.limit };
  }

  async create(dto: CreateAssignmentDto, actorId: string) {
    const start = new Date(dto.startDate);
    const end = dto.endDate ? new Date(dto.endDate) : null;
    if (end && end <= start) throw new BadRequestException('La date de fin doit être après la date de début');

    const driver = await this.prisma.driver.findUnique({
      where: { id: dto.driverId },
      select: { user: { select: { status: true } } },
    });
    if (!driver) throw new NotFoundException('Chauffeur introuvable');
    if (driver.user.status !== 'ACTIVE') throw new ConflictException('Le compte de ce chauffeur est désactivé');

    const bus = await this.prisma.bus.findUnique({ where: { id: dto.busId }, select: { status: true } });
    if (!bus) throw new NotFoundException('Bus introuvable');
    if (bus.status !== 'ACTIVE') throw new ConflictException("Ce bus n'est pas actif");

    await this.assertNoOverlap(dto.driverId, dto.busId, start, end);

    const assignment = await this.prisma.driverAssignment.create({
      data: { driverId: dto.driverId, busId: dto.busId, startDate: start, endDate: end },
      select: ASSIGNMENT_SELECT,
    });
    await this.audit(actorId, 'ASSIGNMENT_CREATED', { assignmentId: assignment.id });
    return assignment;
  }

  // Seule la date de fin se modifie : pour changer de chauffeur ou de bus, on clôt l'affectation et on en crée une autre
  async update(id: string, dto: UpdateAssignmentDto, actorId: string) {
    const current = await this.prisma.driverAssignment.findUnique({
      where: { id },
      select: { id: true, driverId: true, busId: true, startDate: true },
    });
    if (!current) throw new NotFoundException('Affectation introuvable');

    const end = new Date(dto.endDate);
    if (end <= current.startDate) throw new BadRequestException('La date de fin doit être après la date de début');

    await this.assertNoOverlap(current.driverId, current.busId, current.startDate, end, id);

    // Des trajets programmés après la nouvelle fin ne seraient plus couverts par l'affectation
    const dependent = await this.prisma.trip.count({
      where: { driverId: current.driverId, busId: current.busId, status: 'SCHEDULED', scheduledStart: { gte: end } },
    });
    if (dependent > 0) {
      throw new ConflictException('Des trajets programmés dépendent de cette affectation : annulez-les ou déplacez-les avant');
    }

    const assignment = await this.prisma.driverAssignment.update({
      where: { id },
      data: { endDate: end },
      select: ASSIGNMENT_SELECT,
    });
    await this.audit(actorId, 'ASSIGNMENT_UPDATED', { assignmentId: id });
    return assignment;
  }

  // Deux périodes se chevauchent si chacune commence avant la fin de l'autre (une fin égale à un début n'est pas un chevauchement)
  private async assertNoOverlap(driverId: string, busId: string, start: Date, end: Date | null, excludeId?: string) {
    const overlap = {
      ...(excludeId && { id: { not: excludeId } }),
      ...(end && { startDate: { lt: end } }),
      OR: [{ endDate: null }, { endDate: { gt: start } }],
    };
    const [driverBusy, busBusy] = await Promise.all([
      this.prisma.driverAssignment.findFirst({ where: { driverId, ...overlap }, select: { id: true } }),
      this.prisma.driverAssignment.findFirst({ where: { busId, ...overlap }, select: { id: true } }),
    ]);
    if (driverBusy) throw new ConflictException('Ce chauffeur est déjà affecté à un bus sur cette période');
    if (busBusy) throw new ConflictException('Ce bus est déjà affecté à un chauffeur sur cette période');
  }

  private audit(userId: string, action: string, details: object) {
    return this.prisma.auditLog.create({ data: { userId, action, details } });
  }
}