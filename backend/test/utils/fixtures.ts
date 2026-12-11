import * as argon2 from 'argon2';
import { randomUUID } from 'node:crypto';
import type { PrismaService } from '../../src/prisma/prisma.service';

export const PASSWORD = 'MotDePasse-e2e-123';

/**
 * Jeu de données propre à un fichier de test, identifié par un suffixe unique.
 * Chaque fichier crée le sien et le supprime à la fin : les tests ne dépendent pas du seed
 * et peuvent être relancés sur la même base.
 */
export async function createFixtures(prisma: PrismaService) {
  const tag = randomUUID().slice(0, 8);
  const passwordHash = await argon2.hash(PASSWORD, { type: argon2.argon2id });
  const email = (name: string) => `${name}.${tag}@e2e.test`;

  const admin = await prisma.user.create({
    data: { name: `[E2E] Admin ${tag}`, email: email('admin'), passwordHash, role: 'ADMIN' },
  });
  const driver = await prisma.user.create({
    data: {
      name: `[E2E] Chauffeur ${tag}`, email: email('chauffeur'), passwordHash, role: 'DRIVER',
      driver: { create: { licenseNumber: `E2E-${tag}-1` } },
    },
    include: { driver: true },
  });
  const otherDriver = await prisma.user.create({
    data: {
      name: `[E2E] Autre chauffeur ${tag}`, email: email('autre'), passwordHash, role: 'DRIVER',
      driver: { create: { licenseNumber: `E2E-${tag}-2` } },
    },
  });
  const student = await prisma.user.create({
    data: {
      name: `[E2E] Étudiant ${tag}`, email: email('etudiant'), passwordHash, role: 'STUDENT',
      student: { create: { studentNumber: `E2E-${tag}` } },
    },
  });

  const bus = await prisma.bus.create({
    data: { registrationNumber: `E2E-${tag}`, busNumber: `E2E-${tag}`, capacity: 50 },
  });
  const route = await prisma.route.create({
    data: { name: `[E2E] Ligne ${tag}`, startPoint: 'Campus', endPoint: 'Centre-ville' },
  });
  const newTrip = () =>
    prisma.trip.create({
      data: { busId: bus.id, driverId: driver.driver!.id, routeId: route.id, scheduledStart: new Date() },
      select: { id: true },
    });

  const userIds = [admin.id, driver.id, otherDriver.id, student.id];

  return {
    tag,
    email,
    admin,
    driver,
    otherDriver,
    student,
    bus,
    route,
    newTrip,
    /** Supprime tout ce que le fichier a créé, y compris les comptes ouverts par /auth/register. */
    async cleanup() {
      const registered = await prisma.user.findMany({
        where: { email: { endsWith: `.${tag}@e2e.test` } },
        select: { id: true },
      });
      const ids = [...new Set([...userIds, ...registered.map((u) => u.id)])];
      await prisma.trip.deleteMany({ where: { routeId: route.id } });
      await prisma.auditLog.deleteMany({ where: { userId: { in: ids } } });
      await prisma.route.delete({ where: { id: route.id } });
      await prisma.bus.delete({ where: { id: bus.id } });
      // Profils, jetons de rafraîchissement et notifications sont supprimés en cascade
      await prisma.user.deleteMany({ where: { id: { in: ids } } });
    },
  };
}

export type Fixtures = Awaited<ReturnType<typeof createFixtures>>;
