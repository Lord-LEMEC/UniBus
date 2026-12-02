import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

// Transforme le résultat d'un groupBy en { VALEUR: nombre }
function toRecord(rows: object[], key: string): Record<string, number> {
  return Object.fromEntries(
    rows.map((r) => [String((r as Record<string, unknown>)[key]), (r as { _count: { _all: number } })._count._all]),
  );
}
const sum = (r: Record<string, number>) => Object.values(r).reduce((a, b) => a + b, 0);

@Injectable()
export class StatsService {
  constructor(private readonly prisma: PrismaService) {}

  async getStats() {
    // Début du jour il y a 6 jours, en UTC : on affiche les 7 derniers jours, aujourd'hui compris
    const since = new Date();
    since.setUTCHours(0, 0, 0, 0);
    since.setUTCDate(since.getUTCDate() - 6);

    const [buses, users, routes, trips, incidents, stops, inService, perDay] = await Promise.all([
      this.prisma.bus.groupBy({ by: ['status'], _count: { _all: true } }),
      this.prisma.user.groupBy({ by: ['role'], where: { status: 'ACTIVE' }, _count: { _all: true } }),
      this.prisma.route.groupBy({ by: ['status'], _count: { _all: true } }),
      this.prisma.trip.groupBy({ by: ['status'], _count: { _all: true } }),
      this.prisma.incident.groupBy({ by: ['status'], _count: { _all: true } }),
      this.prisma.stop.count(),
      this.prisma.trip.findMany({
        where: { status: { in: ['ACTIVE', 'PAUSED'] } },
        distinct: ['busId'],
        select: { busId: true },
      }),
      this.prisma.$queryRaw<{ day: string; count: number }[]>`
        SELECT to_char(date_trunc('day', scheduled_start), 'YYYY-MM-DD') AS day, count(*)::int AS count
        FROM trips
        WHERE scheduled_start >= ${since} AND status <> 'CANCELLED'
        GROUP BY 1
        ORDER BY 1`,
    ]);

    const b = toRecord(buses, 'status');
    const u = toRecord(users, 'role');
    const r = toRecord(routes, 'status');
    const t = toRecord(trips, 'status');
    const i = toRecord(incidents, 'status');

    // Un point par jour, y compris les jours sans trajet (pour un graphique continu)
    const counts = new Map(perDay.map((row) => [row.day, row.count]));
    const tripsPerDay: { day: string; count: number }[] = [];
    for (let n = 6; n >= 0; n--) {
      const day = new Date(Date.now() - n * 86_400_000).toISOString().slice(0, 10);
      tripsPerDay.push({ day, count: counts.get(day) ?? 0 });
    }

    return {
      generatedAt: new Date().toISOString(),
      buses: {
        total: sum(b),
        active: b.ACTIVE ?? 0,
        inactive: b.INACTIVE ?? 0,
        maintenance: b.MAINTENANCE ?? 0,
        inService: inService.length,
      },
      users: { admins: u.ADMIN ?? 0, drivers: u.DRIVER ?? 0, students: u.STUDENT ?? 0 },
      routes: { total: sum(r), active: r.ACTIVE ?? 0 },
      stops,
      trips: {
        total: sum(t),
        scheduled: t.SCHEDULED ?? 0,
        active: t.ACTIVE ?? 0,
        paused: t.PAUSED ?? 0,
        completed: t.COMPLETED ?? 0,
        cancelled: t.CANCELLED ?? 0,
        inProgress: (t.ACTIVE ?? 0) + (t.PAUSED ?? 0),
      },
      incidents: {
        total: sum(i),
        new: i.NEW ?? 0,
        inProgress: i.IN_PROGRESS ?? 0,
        resolved: i.RESOLVED ?? 0,
        open: (i.NEW ?? 0) + (i.IN_PROGRESS ?? 0),
      },
      tripsPerDay,
    };
  }
}