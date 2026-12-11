import type { INestApplication } from '@nestjs/common';
import request from 'supertest';
import type { App } from 'supertest/types';
import type { PrismaService } from '../src/prisma/prisma.service';
import { type TripStatusEvent, TrackingService } from '../src/tracking/tracking.service';
import { API, createE2eApp, login } from './utils/e2e-app';
import { createFixtures, type Fixtures, PASSWORD } from './utils/fixtures';

type TripBody = { id: string; status: string; startedAt: string | null; endedAt: string | null };

describe('Cycle de vie des trajets (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let fx: Fixtures;
  let tripId: string;
  const token = { driver: '', otherDriver: '', student: '', admin: '' };
  const events: TripStatusEvent[] = [];
  const http = () => request(app.getHttpServer());

  // Action d'un chauffeur sur un trajet
  const act = (action: string, as: string, id = tripId) =>
    http().post(`${API}/trips/${id}/${action}`).auth(as, { type: 'bearer' });

  beforeAll(async () => {
    ({ app, prisma } = await createE2eApp());
    fx = await createFixtures(prisma);
    tripId = (await fx.newTrip()).id;
    app.get(TrackingService).tripStatus$.subscribe((e) => events.push(e));

    token.driver = await login(app, fx.driver.email, PASSWORD);
    token.otherDriver = await login(app, fx.otherDriver.email, PASSWORD);
    token.student = await login(app, fx.student.email, PASSWORD);
    token.admin = await login(app, fx.admin.email, PASSWORD);
  });

  afterAll(async () => {
    await fx?.cleanup();
    await app.close();
  });

  describe('contrôle d\'accès', () => {
    it('le chauffeur voit son trajet dans /trips/mine', async () => {
      const res = await http().get(`${API}/trips/mine`).auth(token.driver, { type: 'bearer' }).expect(200);
      expect((res.body as TripBody[]).map((t) => t.id)).toContain(tripId);
    });

    it('un étudiant ne peut pas démarrer un trajet (403)', () => {
      return act('start', token.student).expect(403);
    });

    it("un chauffeur ne peut pas démarrer le trajet d'un autre (403)", () => {
      return act('start', token.otherDriver).expect(403);
    });

    it('un identifiant qui n\'est pas un UUID est refusé (400)', () => {
      return act('start', token.driver, 'pas-un-uuid').expect(400);
    });

    it('un étudiant n\'a pas accès aux routes admin (403)', () => {
      return http().get(`${API}/admin/trips`).auth(token.student, { type: 'bearer' }).expect(403);
    });
  });

  describe('transitions', () => {
    it('refuse une pause avant le démarrage (409)', () => {
      return act('pause', token.driver).expect(409);
    });

    it('démarre le trajet', async () => {
      const res = await act('start', token.driver).expect(200);
      const trip = res.body as TripBody;
      expect(trip.status).toBe('ACTIVE');
      expect(trip.startedAt).not.toBeNull();
    });

    it('refuse un second démarrage (409)', () => {
      return act('start', token.driver).expect(409);
    });

    it('le trajet apparaît dans /trips/active, sans les données du chauffeur', async () => {
      const res = await http().get(`${API}/trips/active`).auth(token.student, { type: 'bearer' }).expect(200);
      const trip = (res.body as (TripBody & Record<string, unknown>)[]).find((t) => t.id === tripId);
      expect(trip).toBeDefined();
      expect(trip).not.toHaveProperty('driver');
    });

    it('suspend, reprend puis termine le trajet', async () => {
      expect((await act('pause', token.driver).expect(200)).body).toMatchObject({ status: 'PAUSED' });
      expect((await act('resume', token.driver).expect(200)).body).toMatchObject({ status: 'ACTIVE' });

      const ended = (await act('end', token.driver).expect(200)).body as TripBody;
      expect(ended.status).toBe('COMPLETED');
      expect(ended.endedAt).not.toBeNull();
    });

    it('refuse toute action sur un trajet terminé (409)', async () => {
      await act('end', token.driver).expect(409);
      await act('resume', token.driver).expect(409);
    });

    it('trace chaque transition dans le journal d\'audit', async () => {
      const logs = await prisma.auditLog.findMany({
        where: { userId: fx.driver.id },
        orderBy: { createdAt: 'asc' },
        select: { action: true, details: true },
      });
      expect(logs.map((l) => l.action)).toEqual(['TRIP_STARTED', 'TRIP_PAUSED', 'TRIP_RESUMED', 'TRIP_ENDED']);
      expect(logs.every((l) => (l.details as { tripId: string }).tripId === tripId)).toBe(true);
    });

    it('publie un événement temps réel par transition, avec son action', () => {
      const mine = events.filter((e) => e.tripId === tripId);
      expect(mine.map((e) => [e.action, e.status])).toEqual([
        ['TRIP_STARTED', 'ACTIVE'],
        ['TRIP_PAUSED', 'PAUSED'],
        ['TRIP_RESUMED', 'ACTIVE'],
        ['TRIP_ENDED', 'COMPLETED'],
      ]);
    });
  });

  describe('historique GPS', () => {
    it("l'admin consulte l'historique de n'importe quel trajet", async () => {
      const res = await http().get(`${API}/trips/${tripId}/history`).auth(token.admin, { type: 'bearer' }).expect(200);
      expect(res.body).toMatchObject({ items: [], total: 0, page: 1 });
    });

    it("un chauffeur ne voit pas l'historique du trajet d'un autre (403)", () => {
      return http().get(`${API}/trips/${tripId}/history`).auth(token.otherDriver, { type: 'bearer' }).expect(403);
    });
  });

  describe('annulation par un admin', () => {
    it('annule un trajet en cours et le signale comme interruption', async () => {
      const running = await fx.newTrip();
      await act('start', token.driver, running.id).expect(200);

      const res = await http()
        .post(`${API}/admin/trips/${running.id}/cancel`)
        .auth(token.admin, { type: 'bearer' })
        .expect(200);
      expect(res.body).toMatchObject({ status: 'CANCELLED' });
      expect((res.body as TripBody).endedAt).not.toBeNull();

      const last = events.filter((e) => e.tripId === running.id).at(-1);
      expect(last?.action).toBe('TRIP_CANCELLED_RUNNING');
    });

    it('le chauffeur ne peut plus agir sur un trajet annulé (409)', async () => {
      const cancelled = await prisma.trip.findFirstOrThrow({
        where: { routeId: fx.route.id, status: 'CANCELLED' },
        select: { id: true },
      });
      await act('resume', token.driver, cancelled.id).expect(409);
    });
  });
});
