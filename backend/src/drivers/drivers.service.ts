import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { ListDriversQuery } from './dto/list-drivers.query';
import { UpdateDriverDto } from './dto/update-driver.dto';

const USER_BRIEF = { select: { id: true, name: true, email: true, status: true } } as const;
const BUS_BRIEF = { select: { id: true, busNumber: true } } as const;

@Injectable()
export class DriversService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(q: ListDriversQuery) {
    const now = new Date();
    const where = q.search
      ? {
          OR: [
            { licenseNumber: { contains: q.search, mode: 'insensitive' as const } },
            { user: { name: { contains: q.search, mode: 'insensitive' as const } } },
            { user: { email: { contains: q.search, mode: 'insensitive' as const } } },
          ],
        }
      : {};
    const [rows, total] = await this.prisma.$transaction([
      this.prisma.driver.findMany({
        where,
        orderBy: { user: { name: 'asc' } },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
        select: {
          id: true,
          licenseNumber: true,
          phone: true,
          user: USER_BRIEF,
          // affectation en cours : commencée, et non terminée ou se terminant dans le futur
          assignments: {
            where: { startDate: { lte: now }, OR: [{ endDate: null }, { endDate: { gte: now } }] },
            select: { id: true, startDate: true, endDate: true, bus: BUS_BRIEF },
            take: 1,
          },
        },
      }),
      this.prisma.driver.count({ where }),
    ]);
    const items = rows.map(({ assignments, ...driver }) => ({ ...driver, currentAssignment: assignments[0] ?? null }));
    return { items, total, page: q.page, limit: q.limit };
  }

  async findOne(id: string) {
    const driver = await this.prisma.driver.findUnique({
      where: { id },
      select: {
        id: true,
        licenseNumber: true,
        phone: true,
        user: USER_BRIEF,
        assignments: {
          orderBy: { startDate: 'desc' },
          take: 20,
          select: { id: true, startDate: true, endDate: true, bus: BUS_BRIEF },
        },
        trips: {
          orderBy: { scheduledStart: 'desc' },
          take: 10,
          select: {
            id: true,
            status: true,
            scheduledStart: true,
            startedAt: true,
            endedAt: true,
            route: { select: { id: true, name: true } },
            bus: BUS_BRIEF,
          },
        },
      },
    });
    if (!driver) throw new NotFoundException('Chauffeur introuvable');
    return driver;
  }

  async update(id: string, dto: UpdateDriverDto, actorId: string) {
    await this.findOne(id);
    try {
      const driver = await this.prisma.driver.update({
        where: { id },
        data: { licenseNumber: dto.licenseNumber?.trim(), phone: dto.phone },
        select: { id: true, licenseNumber: true, phone: true, user: USER_BRIEF },
      });
      await this.prisma.auditLog.create({
        data: { userId: actorId, action: 'DRIVER_UPDATED', details: { driverId: id, fields: Object.keys(dto) } },
      });
      return driver;
    } catch (e) {
      if ((e as { code?: string }).code === 'P2002') {
        throw new ConflictException('Ce numéro de permis est déjà utilisé');
      }
      throw e;
    }
  }
}