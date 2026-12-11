import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreateRouteDto } from './dto/create-route.dto';
import { ListRoutesQuery } from './dto/list-routes.query';
import { UpdateRouteDto } from './dto/update-route.dto';

type RouteRow = {
  id: string;
  name: string;
  startPoint: string;
  endPoint: string;
  status: string;
  geometry: unknown; // GeoJSON LineString, ou null tant que la ligne n'a pas d'arrêts
};

type RouteStopRow = {
  id: string;
  name: string;
  stopOrder: number;
  latitude: number;
  longitude: number;
};

@Injectable()
export class RoutesService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(q: ListRoutesQuery) {
    const where = {
      ...(q.status && { status: q.status }),
      ...(q.search && { name: { contains: q.search, mode: 'insensitive' as const } }),
    };
    const [items, total] = await this.prisma.$transaction([
      this.prisma.route.findMany({
        where,
        orderBy: { name: 'asc' },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
        select: {
          id: true,
          name: true,
          startPoint: true,
          endPoint: true,
          status: true,
          _count: { select: { routeStops: true } },
        },
      }),
      this.prisma.route.count({ where }),
    ]);
    return { items, total, page: q.page, limit: q.limit };
  }

  async findOne(id: string): Promise<RouteRow> {
    const rows = await this.prisma.$queryRaw<RouteRow[]>`
      SELECT id, name, start_point AS "startPoint", end_point AS "endPoint", status::text AS status,
             ST_AsGeoJSON(geometry)::json AS geometry
      FROM routes WHERE id = ${id}::uuid`;
    if (!rows[0]) throw new NotFoundException('Ligne introuvable');
    return rows[0];
  }

  async findStops(id: string) {
    await this.findOne(id);
    return this.prisma.$queryRaw<RouteStopRow[]>`
      SELECT s.id, s.name, rs.stop_order AS "stopOrder",
             ST_Y(s.location) AS latitude, ST_X(s.location) AS longitude
      FROM route_stops rs
      JOIN stops s ON s.id = rs.stop_id
      WHERE rs.route_id = ${id}::uuid
      ORDER BY rs.stop_order`;
  }

  async create(dto: CreateRouteDto, actorId: string) {
    const route = await this.prisma.route.create({
      data: { name: dto.name, startPoint: dto.startPoint, endPoint: dto.endPoint, status: dto.status },
      select: { id: true, name: true, startPoint: true, endPoint: true, status: true },
    });
    await this.audit(actorId, 'ROUTE_CREATED', { routeId: route.id });
    return route;
  }

  async update(id: string, dto: UpdateRouteDto, actorId: string) {
    await this.findOne(id);
    const route = await this.prisma.route.update({
      where: { id },
      data: dto,
      select: { id: true, name: true, startPoint: true, endPoint: true, status: true },
    });
    await this.audit(actorId, 'ROUTE_UPDATED', { routeId: id, fields: Object.keys(dto) });
    return route;
  }

  // On ne supprime jamais une ligne : on la désactive pour conserver l'historique des trajets
  async disable(id: string, actorId: string) {
    await this.findOne(id);
    const route = await this.prisma.route.update({
      where: { id },
      data: { status: 'INACTIVE' },
      select: { id: true, name: true, status: true },
    });
    await this.audit(actorId, 'ROUTE_DISABLED', { routeId: id });
    return route;
  }

  // Remplace l'ensemble des arrêts d'une ligne et reconstruit son tracé dans l'ordre
  async setStops(id: string, stopIds: string[], actorId: string) {
    await this.findOne(id);

    const found = await this.prisma.stop.findMany({ where: { id: { in: stopIds } }, select: { id: true } });
    if (found.length !== stopIds.length) {
      throw new BadRequestException("Un ou plusieurs arrêts n'existent pas");
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.routeStop.deleteMany({ where: { routeId: id } });
      await tx.routeStop.createMany({
        data: stopIds.map((stopId, i) => ({ routeId: id, stopId, stopOrder: i + 1 })),
      });
      await tx.$executeRaw`
        UPDATE routes SET
          geometry = (
            SELECT ST_MakeLine(s.location ORDER BY rs.stop_order)
            FROM route_stops rs JOIN stops s ON s.id = rs.stop_id
            WHERE rs.route_id = ${id}::uuid
          ),
          updated_at = NOW()
        WHERE id = ${id}::uuid`;
    });

    await this.audit(actorId, 'ROUTE_STOPS_SET', { routeId: id, stopCount: stopIds.length });
    return this.findStops(id);
  }

  private audit(userId: string, action: string, details: object) {
    return this.prisma.auditLog.create({ data: { userId, action, details } });
  }
}