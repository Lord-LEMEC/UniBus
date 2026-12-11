import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreateBusDto } from './dto/create-bus.dto';
import { ListBusesQuery } from './dto/list-buses.query';
import { UpdateBusDto } from './dto/update-bus.dto';

@Injectable()
export class BusesService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(q: ListBusesQuery) {
    const where = {
      ...(q.status && { status: q.status }),
      ...(q.search && {
        OR: [
          { busNumber: { contains: q.search, mode: 'insensitive' as const } },
          { registrationNumber: { contains: q.search, mode: 'insensitive' as const } },
        ],
      }),
    };
    const [items, total] = await this.prisma.$transaction([
      this.prisma.bus.findMany({
        where,
        orderBy: { busNumber: 'asc' },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
      }),
      this.prisma.bus.count({ where }),
    ]);
    return { items, total, page: q.page, limit: q.limit };
  }

  // Bus actuellement en circulation = bus ayant un trajet en cours ou en pause
  findActive() {
    return this.prisma.bus.findMany({
      where: { trips: { some: { status: { in: ['ACTIVE', 'PAUSED'] } } } },
      orderBy: { busNumber: 'asc' },
    });
  }

  async findOne(id: string) {
    const bus = await this.prisma.bus.findUnique({ where: { id } });
    if (!bus) throw new NotFoundException('Bus introuvable');
    return bus;
  }

  async create(dto: CreateBusDto, actorId: string) {
    try {
      const bus = await this.prisma.bus.create({ data: dto });
      await this.audit(actorId, 'BUS_CREATED', { busId: bus.id });
      return bus;
    } catch (e) {
      this.rethrowConflict(e);
    }
  }

  async update(id: string, dto: UpdateBusDto, actorId: string) {
    await this.findOne(id);
    try {
      const bus = await this.prisma.bus.update({ where: { id }, data: dto });
      await this.audit(actorId, 'BUS_UPDATED', { busId: id, fields: Object.keys(dto) });
      return bus;
    } catch (e) {
      this.rethrowConflict(e);
    }
  }

  // On ne supprime jamais un bus : on le désactive pour conserver l'historique des trajets
  async disable(id: string, actorId: string) {
    await this.findOne(id);
    const bus = await this.prisma.bus.update({ where: { id }, data: { status: 'INACTIVE' } });
    await this.audit(actorId, 'BUS_DISABLED', { busId: id });
    return bus;
  }

  private audit(userId: string, action: string, details: object) {
    return this.prisma.auditLog.create({ data: { userId, action, details } });
  }

  private rethrowConflict(e: unknown): never {
    if ((e as { code?: string }).code === 'P2002') {
      throw new ConflictException("Cette immatriculation ou ce numéro de bus existe déjà");
    }
    throw e;
  }
}