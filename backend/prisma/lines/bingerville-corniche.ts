// Ligne réelle Bingerville → Corniche (relevé terrain du 2026-12-15).
// Idempotent : identifiants fixes, relancer le script met à jour les arrêts et le tracé.
// Lancement : npx tsx prisma/lines/bingerville-corniche.ts (utilise DATABASE_URL)
import 'dotenv/config';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '../../src/generated/prisma/client';

const prisma = new PrismaClient({ adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL! }) });

const ROUTE_ID = '10000000-0000-4000-8000-000000000100';
const stopId = (n: number) => `10000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

// [latitude, longitude, nom], dans l'ordre de passage du car
const STOPS: [number, number, string][] = [
  [5.3520459, -3.8761437, 'Nouvelle gare'],
  [5.3529559, -3.8773547, "Boulangerie Épi d'Or"],
  [5.3547391, -3.8798884, 'Resto Petit Paris'],
  [5.3573715, -3.8849933, 'Paroisse Saint-Augustin'],
  [5.3578509, -3.8911095, 'Lycée garçon'],
  [5.3614223, -3.8953514, 'Socofrais'],
  [5.3619818, -3.9069744, 'Hôtel Free World'],
  [5.3665086, -3.909036, 'Syndicats'],
  [5.3692541, -3.90995, 'Carrefour Adama'],
  [5.3721359, -3.9108592, 'Coup de frein'],
  [5.3744825, -3.9130234, 'Feh kessé'],
  [5.3747175, -3.9169686, 'Ericka Spawn'],
  [5.3741794, -3.9238441, 'Jules Vernes'],
  [5.3729296, -3.9286641, 'Nouveau goudron'],
];

async function main() {
  await prisma.$transaction(async (tx) => {
    for (const [i, [lat, lon, name]] of STOPS.entries()) {
      const n = i + 1;
      const description = n === 1 ? 'Premier arrêt du car' : null;
      await tx.$executeRaw`
        INSERT INTO stops (id, name, location, description)
        VALUES (${stopId(n)}::uuid, ${name}, ST_SetSRID(ST_MakePoint(${lon}::float8, ${lat}::float8), 4326), ${description})
        ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, location = EXCLUDED.location, description = EXCLUDED.description`;
    }

    await tx.$executeRaw`
      INSERT INTO routes (id, name, start_point, end_point, status, updated_at)
      VALUES (${ROUTE_ID}::uuid, 'Bingerville – Corniche', 'Bingerville', 'Corniche', 'ACTIVE', NOW())
      ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, start_point = EXCLUDED.start_point,
        end_point = EXCLUDED.end_point, updated_at = NOW()`;

    // Ordre des arrêts remplacé en entier : plus simple et sûr qu'une mise à jour ligne par ligne
    await tx.routeStop.deleteMany({ where: { routeId: ROUTE_ID } });
    await tx.routeStop.createMany({
      data: STOPS.map((_, i) => ({ routeId: ROUTE_ID, stopId: stopId(i + 1), stopOrder: i + 1 })),
    });

    // Même calcul du tracé que RoutesService
    await tx.$executeRaw`
      UPDATE routes SET geometry = (
        SELECT ST_MakeLine(s.location ORDER BY rs.stop_order)
        FROM route_stops rs JOIN stops s ON s.id = rs.stop_id
        WHERE rs.route_id = ${ROUTE_ID}::uuid
      ) WHERE id = ${ROUTE_ID}::uuid`;
  }, { maxWait: 30_000, timeout: 120_000 }); // base distante (Oregon) : les délais par défaut de 2 s et 5 s sont trop courts
  console.log(`Ligne Bingerville – Corniche à jour (${STOPS.length} arrêts).`);
}

main()
  .catch((e) => { console.error(e); process.exit(1); })
  .finally(() => prisma.$disconnect());
