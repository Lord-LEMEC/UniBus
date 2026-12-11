import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { AddFavoriteDto } from './dto/add-favorite.dto';

type StopCoords = { id: string; latitude: number; longitude: number };

@Injectable()
export class FavoritesService {
  constructor(private readonly prisma: PrismaService) {}

  /** Le JWT contient l'id de l'utilisateur ; les favoris sont rattachés au profil étudiant. */
  private async studentIdOf(userId: string): Promise<string> {
    const student = await this.prisma.student.findUnique({ where: { userId }, select: { id: true } });
    if (!student) throw new ForbiddenException('Profil étudiant introuvable');
    return student.id;
  }

  async list(userId: string) {
    const studentId = await this.studentIdOf(userId);
    const rows = await this.prisma.favorite.findMany({
      where: { studentId },
      include: {
        route: { select: { id: true, name: true, startPoint: true, endPoint: true, status: true } },
        stop: { select: { id: true, name: true, description: true } },
      },
    });

    // La géométrie PostGIS n'est pas exposée par Prisma : coordonnées des arrêts en SQL brut.
    const stopIds = rows.flatMap((r) => (r.stopId ? [r.stopId] : []));
    const coords = stopIds.length
      ? await this.prisma.$queryRaw<StopCoords[]>`
          SELECT id, ST_Y(location) AS latitude, ST_X(location) AS longitude
          FROM stops WHERE id = ANY(${stopIds}::uuid[])`
      : [];
    const byId = new Map(coords.map((c) => [c.id, c]));

    return rows.map((r) => ({
      id: r.id,
      type: r.routeId ? ('ROUTE' as const) : ('STOP' as const),
      route: r.route,
      stop: r.stop
        ? { ...r.stop, latitude: byId.get(r.stop.id)?.latitude ?? null, longitude: byId.get(r.stop.id)?.longitude ?? null }
        : null,
    }));
  }

  async add(userId: string, dto: AddFavoriteDto) {
    const { routeId, stopId } = dto;
    if ((routeId && stopId) || (!routeId && !stopId)) {
      throw new BadRequestException('Fournir routeId ou stopId, mais pas les deux');
    }
    const studentId = await this.studentIdOf(userId);

    if (routeId) {
      const route = await this.prisma.route.findUnique({ where: { id: routeId }, select: { status: true } });
      if (!route || route.status !== 'ACTIVE') throw new NotFoundException('Ligne introuvable');
    } else if (stopId) {
      const stop = await this.prisma.stop.findUnique({ where: { id: stopId }, select: { id: true } });
      if (!stop) throw new NotFoundException('Arrêt introuvable');
    }

    const existing = await this.prisma.favorite.findFirst({
      where: { studentId, routeId: routeId ?? null, stopId: stopId ?? null },
      select: { id: true },
    });
    if (existing) throw new ConflictException('Déjà dans les favoris');

    return this.prisma.favorite.create({
      data: { studentId, routeId: routeId ?? null, stopId: stopId ?? null },
      select: { id: true, routeId: true, stopId: true },
    });
  }

  async remove(userId: string, id: string): Promise<void> {
    const studentId = await this.studentIdOf(userId);
    // Le filtre sur studentId empêche de supprimer le favori d'un autre étudiant (404, pas 403).
    const { count } = await this.prisma.favorite.deleteMany({ where: { id, studentId } });
    if (count === 0) throw new NotFoundException('Favori introuvable');
  }
}
