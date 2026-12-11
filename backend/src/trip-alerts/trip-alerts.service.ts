import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { Subscription } from 'rxjs';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { PositionStore } from '../tracking/position-store.service';
import { TrackingService, type LastPosition, type TripStatusEvent } from '../tracking/tracking.service';

interface StopPoint {
  id: string;
  name: string;
  latitude: number;
  longitude: number;
}

// Les arrêts d'une ligne changent rarement : inutile de les relire en base à chaque point GPS
const ROUTE_STOPS_CACHE_MS = 5 * 60_000;

// Une alerte par trajet et par arrêt : le verrou doit survivre à la durée d'un trajet
const ALERT_LOCK_TTL_SECONDS = 6 * 60 * 60;

const EARTH_RADIUS_METERS = 6_371_000;

/** Distance à vol d'oiseau entre deux points GPS (formule de haversine), en mètres. */
export function distanceMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const rad = (d: number) => (d * Math.PI) / 180;
  const dLat = rad(lat2 - lat1);
  const dLon = rad(lon2 - lon1);
  const a = Math.sin(dLat / 2) ** 2 + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLon / 2) ** 2;
  return 2 * EARTH_RADIUS_METERS * Math.asin(Math.sqrt(a));
}

/**
 * Notifications liées à la circulation des bus.
 * S'abonne aux flux du TrackingService, comme la passerelle Socket.IO : le suivi GPS et les trajets
 * ne connaissent pas les notifications, et une erreur ici ne peut pas faire échouer l'envoi d'une position.
 *
 * - Trajet démarré : étudiants qui suivent la ligne.
 * - Trajet en cours annulé : étudiants qui suivent la ligne.
 * - Bus à moins de APPROACH_RADIUS_METERS d'un arrêt : étudiants qui suivent l'arrêt, une fois par trajet.
 */
@Injectable()
export class TripAlertsService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(TripAlertsService.name);
  private readonly subscriptions: Subscription[] = [];
  private readonly radiusMeters: number;
  private readonly routeStops = new Map<string, { stops: StopPoint[]; expiresAt: number }>();

  constructor(
    private readonly tracking: TrackingService,
    private readonly notifications: NotificationsService,
    private readonly prisma: PrismaService,
    private readonly store: PositionStore,
    config: ConfigService,
  ) {
    this.radiusMeters = Number(config.get('APPROACH_RADIUS_METERS', 500));
  }

  onModuleInit() {
    this.subscriptions.push(
      this.tracking.tripStatus$.subscribe((e) => this.guard(this.onTripStatus(e), 'changement de trajet')),
      this.tracking.location$.subscribe((p) => this.guard(this.onLocation(p), 'position')),
    );
  }

  onModuleDestroy() {
    this.subscriptions.forEach((s) => s.unsubscribe());
  }

  async onTripStatus(e: TripStatusEvent) {
    if (e.action === 'TRIP_STARTED') {
      const trip = await this.tripLabels(e.tripId);
      if (!trip) return;
      const followers = await this.notifications.routeFollowerIds(e.routeId);
      this.notifications.dispatch(followers, {
        type: 'TRIP_STARTED',
        title: `Ligne ${trip.routeName} : départ du bus ${trip.busNumber}`,
        message: 'Le bus est en route. Suivez sa position en direct dans l’application.',
        data: { tripId: e.tripId, routeId: e.routeId, busId: e.busId },
      });
    } else if (e.action === 'TRIP_CANCELLED_RUNNING') {
      const trip = await this.tripLabels(e.tripId);
      if (!trip) return;
      const followers = await this.notifications.routeFollowerIds(e.routeId);
      this.notifications.dispatch(followers, {
        type: 'LINE_INTERRUPTED',
        title: `Ligne ${trip.routeName} : trajet interrompu`,
        message: `Le trajet du bus ${trip.busNumber} a été annulé par l’administration.`,
        data: { tripId: e.tripId, routeId: e.routeId, busId: e.busId },
      });
    }
  }

  async onLocation(p: LastPosition) {
    // Une position trop imprécise pourrait placer le bus près d'un arrêt qu'il n'a pas encore atteint
    if (p.accuracy !== null && p.accuracy > this.radiusMeters) return;

    const stops = await this.stopsOf(p.routeId);
    const near = stops.filter((s) => distanceMeters(p.latitude, p.longitude, s.latitude, s.longitude) <= this.radiusMeters);

    for (const stop of near) {
      // Premier point GPS dans le rayon : on prévient. Les suivants (bus à l'arrêt, embouteillage) sont ignorés
      const first = await this.store.setIfAbsent(`alert:approach:${p.tripId}:${stop.id}`, '1', ALERT_LOCK_TTL_SECONDS);
      if (!first) continue;

      const followers = await this.stopFollowerIds(stop.id);
      if (followers.length === 0) continue;
      const trip = await this.tripLabels(p.tripId);
      if (!trip) return;
      this.notifications.dispatch(followers, {
        type: 'BUS_APPROACHING',
        title: `Le bus ${trip.busNumber} arrive à ${stop.name}`,
        message: `Ligne ${trip.routeName} : le bus est à moins de ${this.radiusMeters} m de votre arrêt.`,
        data: { tripId: p.tripId, routeId: p.routeId, busId: p.busId, stopId: stop.id },
      });
    }
  }

  private async stopsOf(routeId: string): Promise<StopPoint[]> {
    const cached = this.routeStops.get(routeId);
    if (cached && cached.expiresAt > Date.now()) return cached.stops;

    // La position des arrêts est une géométrie PostGIS : Prisma ne sait pas la lire sans SQL
    const stops = await this.prisma.$queryRaw<StopPoint[]>`
      SELECT s.id, s.name, ST_Y(s.location) AS latitude, ST_X(s.location) AS longitude
      FROM route_stops rs
      JOIN stops s ON s.id = rs.stop_id
      WHERE rs.route_id = ${routeId}::uuid
      ORDER BY rs.stop_order`;
    this.routeStops.set(routeId, { stops, expiresAt: Date.now() + ROUTE_STOPS_CACHE_MS });
    return stops;
  }

  private async stopFollowerIds(stopId: string): Promise<string[]> {
    const students = await this.prisma.student.findMany({
      where: { favorites: { some: { stopId } }, user: { status: 'ACTIVE' } },
      select: { userId: true },
    });
    return students.map((s) => s.userId);
  }

  private async tripLabels(tripId: string) {
    const trip = await this.prisma.trip.findUnique({
      where: { id: tripId },
      select: { route: { select: { name: true } }, bus: { select: { busNumber: true } } },
    });
    return trip ? { routeName: trip.route.name, busNumber: trip.bus.busNumber } : null;
  }

  // Une alerte qui échoue est journalisée : elle ne doit jamais casser le flux des positions
  private guard(work: Promise<unknown>, what: string) {
    work.catch((e: unknown) => this.logger.error(`Alerte (${what}) en échec : ${e instanceof Error ? e.message : String(e)}`));
  }
}
