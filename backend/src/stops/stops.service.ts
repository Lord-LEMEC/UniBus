import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreateStopDto } from './dto/create-stop.dto';
import { ListStopsQuery } from './dto/list-stops.query';
import { UpdateStopDto } from './dto/update-stop.dto';

type StopRow = {
  id: string;
  name: string;
  description: string | null;
  latitude: number;
  longitude: number;
};

@Injectable()
export class StopsService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(q: ListStopsQuery) {
    const search = q.search?.trim() || null;
    const offset = (q.page - 1) * q.limit;

    const items = await this.prisma.$queryRaw<StopRow[]>`
      SELECT id, name, description, ST_Y(location) AS latitude, ST_X(location) AS longitude
      FROM stops
      WHERE (${search}::text IS NULL OR name ILIKE '%' || ${search}::text || '%')
      ORDER BY name
      LIMIT ${q.limit}::int OFFSET ${offset}::int`;

    const [{ total }] = await this.prisma.$queryRaw<{ total: number }[]>`
      SELECT count(*)::int AS total
      FROM stops
      WHERE (${search}::text IS NULL OR name ILIKE '%' || ${search}::text || '%')`;

    return { items, total, page: q.page, limit: q.limit };
  }

  async findOne(id: string): Promise<StopRow> {
    const rows = await this.prisma.$queryRaw<StopRow[]>`
      SELECT id, name, description, ST_Y(location) AS latitude, ST_X(location) AS longitude
      FROM stops WHERE id = ${id}::uuid`;
    if (!rows[0]) throw new NotFoundException('Arrêt introuvable');
    return rows[0];
  }

  async create(dto: CreateStopDto, actorId: string) {
    const rows = await this.prisma.$queryRaw<StopRow[]>`
      INSERT INTO stops (id, name, location, description)
      VALUES (
        gen_random_uuid(),
        ${dto.name},
        ST_SetSRID(ST_MakePoint(${dto.longitude}::float8, ${dto.latitude}::float8), 4326),
        ${dto.description ?? null}::text
      )
      RETURNING id, name, description, ST_Y(location) AS latitude, ST_X(location) AS longitude`;
    await this.audit(actorId, 'STOP_CREATED', { stopId: rows[0].id });
    return rows[0];
  }

  async update(id: string, dto: UpdateStopDto, actorId: string) {
    const current = await this.findOne(id);
    const rows = await this.prisma.$queryRaw<StopRow[]>`
      UPDATE stops SET
        name = ${dto.name ?? current.name},
        location = ST_SetSRID(ST_MakePoint(
          ${dto.longitude ?? current.longitude}::float8,
          ${dto.latitude ?? current.latitude}::float8), 4326),
        description = ${dto.description ?? current.description}::text
      WHERE id = ${id}::uuid
      RETURNING id, name, description, ST_Y(location) AS latitude, ST_X(location) AS longitude`;
    await this.audit(actorId, 'STOP_UPDATED', { stopId: id, fields: Object.keys(dto) });
    return rows[0];
  }

  async remove(id: string, actorId: string) {
    await this.findOne(id);
    const [{ n }] = await this.prisma.$queryRaw<{ n: number }[]>`
      SELECT count(*)::int AS n FROM route_stops WHERE stop_id = ${id}::uuid`;
    if (n > 0) {
      throw new ConflictException('Cet arrêt est utilisé par une ligne : retirez-le de la ligne avant de le supprimer');
    }
    await this.prisma.$executeRaw`DELETE FROM stops WHERE id = ${id}::uuid`;
    await this.audit(actorId, 'STOP_DELETED', { stopId: id });
  }

  private audit(userId: string, action: string, details: object) {
    return this.prisma.auditLog.create({ data: { userId, action, details } });
  }
}