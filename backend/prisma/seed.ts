import 'dotenv/config';
import { PrismaClient } from '../src/generated/prisma/client';
import { PrismaPg } from '@prisma/adapter-pg';
import * as argon2 from 'argon2';

const adapter = new PrismaPg({ connectionString: process.env.DATABASE_URL! });
const prisma = new PrismaClient({ adapter });

// Identifiants fixes : le seed peut être relancé sans créer de doublons
const ID = {
  route: '00000000-0000-4000-8000-000000000100',
  trip: '00000000-0000-4000-8000-000000000200',
  stops: [
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000002',
    '00000000-0000-4000-8000-000000000003',
    '00000000-0000-4000-8000-000000000004',
  ],
};

// Coordonnées FICTIVES (longitude négative = ouest de Greenwich)
const STOPS = [
  { name: '[DEMO] Arrêt Campus', lat: 5.3600, lon: -3.9870 },
  { name: '[DEMO] Arrêt Carrefour A', lat: 5.3400, lon: -3.9900 },
  { name: '[DEMO] Arrêt Carrefour B', lat: 5.3200, lon: -3.9950 },
  { name: '[DEMO] Arrêt Centre-ville', lat: 5.3100, lon: -4.0100 },
];

async function main() {
  const password = process.env.SEED_PASSWORD;
  if (!password) throw new Error('SEED_PASSWORD manquant dans .env');
  const hash = await argon2.hash(password, { type: argon2.argon2id });

  await prisma.user.upsert({
    where: { email: 'admin.demo@unibus.test' },
    update: {},
    create: { name: '[DEMO] Administrateur', email: 'admin.demo@unibus.test', passwordHash: hash, role: 'ADMIN' },
  });

  const driverUser = await prisma.user.upsert({
    where: { email: 'chauffeur.demo@unibus.test' },
    update: {},
    create: {
      name: '[DEMO] Chauffeur', email: 'chauffeur.demo@unibus.test', passwordHash: hash, role: 'DRIVER',
      driver: { create: { licenseNumber: 'DEMO-PERMIS-001' } },
    },
    include: { driver: true },
  });

  await prisma.user.upsert({
    where: { email: 'etudiant.demo@unibus.test' },
    update: {},
    create: {
      name: '[DEMO] Étudiant', email: 'etudiant.demo@unibus.test', passwordHash: hash, role: 'STUDENT',
      student: { create: { studentNumber: 'DEMO-ETU-001' } },
    },
  });

  const bus = await prisma.bus.upsert({
    where: { registrationNumber: 'DEMO-0001-CI' },
    update: {},
    create: { registrationNumber: 'DEMO-0001-CI', busNumber: 'DEMO-01', capacity: 50, description: 'Bus fictif de démonstration' },
  });

  // Colonnes PostGIS : SQL brut (Prisma ne les gère pas nativement)
  for (let i = 0; i < STOPS.length; i++) {
    const s = STOPS[i];
    await prisma.$executeRaw`
      INSERT INTO stops (id, name, location, description)
      VALUES (${ID.stops[i]}::uuid, ${s.name}, ST_SetSRID(ST_MakePoint(${s.lon}::float8, ${s.lat}::float8), 4326), 'Arrêt fictif de démonstration')
      ON CONFLICT (id) DO NOTHING`;
  }

  const wkt = 'LINESTRING(' + STOPS.map((s) => `${s.lon} ${s.lat}`).join(', ') + ')';
  await prisma.$executeRaw`
    INSERT INTO routes (id, name, start_point, end_point, geometry, status, updated_at)
    VALUES (${ID.route}::uuid, '[DEMO] Ligne 1', 'Campus', 'Centre-ville', ST_GeomFromText(${wkt}, 4326), 'ACTIVE', NOW())
    ON CONFLICT (id) DO NOTHING`;

  await prisma.routeStop.createMany({
    data: ID.stops.map((stopId, i) => ({ routeId: ID.route, stopId, stopOrder: i + 1 })),
    skipDuplicates: true,
  });

  const existing = await prisma.driverAssignment.findFirst({ where: { driverId: driverUser.driver!.id, busId: bus.id } });
  if (!existing) {
    await prisma.driverAssignment.create({
      data: { driverId: driverUser.driver!.id, busId: bus.id, startDate: new Date() },
    });
  }

  await prisma.trip.upsert({
    where: { id: ID.trip },
    update: { status: 'SCHEDULED', startedAt: null, endedAt: null, scheduledStart: new Date() },
    create: { id: ID.trip, busId: bus.id, driverId: driverUser.driver!.id, routeId: ID.route, scheduledStart: new Date() },
  });

  console.log('Seed de démonstration terminé.');
}

main()
  .catch((e) => { console.error(e); process.exit(1); })
  .finally(() => prisma.$disconnect());