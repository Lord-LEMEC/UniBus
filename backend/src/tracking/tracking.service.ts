import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Subject } from 'rxjs';
import { PrismaService } from '../prisma/prisma.service';
import { ReportLocationDto } from './dto/report-location.dto';
import { PositionStore } from './position-store.service';

export interface LastPosition {
  busId: string;
  tripId: string;
  routeId: string;
  latitude: number;
  longitude: number;
  speed: number | null;
  heading: number | null;
  accuracy: number | null;
  recordedAt: string; // heure de la mesure (horloge du téléphone)
  receivedAt: string; // heure de réception (horloge du serveur)
}

export interface TripStatusEvent {
  tripId: string;
  busId: string;
  routeId: string;
  status: string;
  startedAt: string | null;
  endedAt: string | null;
  at: string;
  /** Transition qui a produit l'événement (TRIP_STARTED, TRIP_RESUMED, TRIP_CANCELLED…) */
  action: string;
}

export interface IncidentEvent {
  name: 'incident:created' | 'incident:updated';
  payload: unknown;
  reporterId: string | null;
}

const LAST_POSITION_TTL_SECONDS = 60 * 60;

@Injectable()
export class TrackingService {
  private readonly staleSeconds: number;
  private readonly sampleSeconds: number;
  private readonly maxAgeMs: number;

  // Flux internes : la passerelle Socket.IO s'y abonne pour diffuser les événements
  readonly location$ = new Subject<LastPosition>();
  readonly tripStatus$ = new Subject<TripStatusEvent>();
  readonly incident$ = new Subject<IncidentEvent>();

  constructor(
    private readonly prisma: PrismaService,
    private readonly store: PositionStore,
    config: ConfigService,
  ) {
    this.staleSeconds = Number(config.get('STALE_POSITION_SECONDS', 30));
    this.sampleSeconds = Number(config.get('HISTORY_SAMPLE_SECONDS', 10));
    this.maxAgeMs = Number(config.get('MAX_POSITION_AGE_MINUTES', 60)) * 60_000;
  }

  async report(dto: ReportLocationDto, userId: string) {
    // Le serveur déduit le chauffeur de la session et le bus du trajet : il ne se fie jamais à un identifiant de bus envoyé par le client
    const driver = await this.prisma.driver.findUnique({ where: { userId }, select: { id: true } });
    if (!driver) throw new ForbiddenException("Aucun profil chauffeur n'est associé à ce compte");

    const trip = await this.prisma.trip.findUnique({
      where: { id: dto.tripId },
      select: { id: true, driverId: true, busId: true, routeId: true, status: true },
    });
    if (!trip) throw new NotFoundException('Trajet introuvable');
    if (trip.driverId !== driver.id) throw new ForbiddenException("Ce trajet ne vous est pas attribué");
    if (trip.status !== 'ACTIVE') {
      throw new ConflictException(`Le trajet n'est pas actif (état : ${trip.status})`);
    }

    const recordedAt = new Date(dto.recordedAt);
    const now = Date.now();
    if (recordedAt.getTime() > now + 60_000) throw new BadRequestException("L'horodatage est dans le futur");
    if (now - recordedAt.getTime() > this.maxAgeMs) throw new BadRequestException('Position trop ancienne');

    const position: LastPosition = {
      busId: trip.busId,
      tripId: trip.id,
      routeId: trip.routeId,
      latitude: dto.latitude,
      longitude: dto.longitude,
      speed: dto.speed ?? null,
      heading: dto.heading ?? null,
      accuracy: dto.accuracy ?? null,
      recordedAt: recordedAt.toISOString(),
      receivedAt: new Date(now).toISOString(),
    };

    // Une position plus ancienne que la dernière connue (file hors ligne retransmise) ne doit ni écraser la position actuelle ni être diffusée
    const previous = await this.readLast(trip.busId);
    const isLatest = !previous || previous.tripId !== trip.id || recordedAt.getTime() > Date.parse(previous.recordedAt);
    if (isLatest) {
      await this.store.set(busKey(trip.busId), JSON.stringify(position), LAST_POSITION_TTL_SECONDS);
      this.location$.next(position);
    }

    const stored = await this.saveToHistory(trip.id, dto, recordedAt);
    return { accepted: true, stored, isLatest };
  }

  publishTripStatus(event: TripStatusEvent) {
    this.tripStatus$.next(event);
  }

  publishIncident(name: IncidentEvent['name'], payload: unknown, reporterId: string | null) {
    this.incident$.next({ name, payload, reporterId });
  }

  // Un trajet terminé ne doit plus apparaître sur la carte
  async clearBus(busId: string) {
    await this.store.del(busKey(busId));
  }

  async peek(busId: string) {
    const position = await this.readLast(busId);
    return position ? this.withFreshness(position) : null;
  }

  async getBusLocation(busId: string) {
    const position = await this.peek(busId);
    if (!position) throw new NotFoundException('Aucune position disponible pour ce bus');
    return position;
  }

  // Positions de tous les bus en circulation : pour charger la carte (étudiant ou administration)
  async listLivePositions() {
    const trips = await this.prisma.trip.findMany({
      where: { status: { in: ['ACTIVE', 'PAUSED'] } },
      select: { busId: true },
    });
    const busIds = [...new Set(trips.map((t) => t.busId))];
    const positions = await Promise.all(busIds.map((id) => this.peek(id)));
    return positions.filter((p) => p !== null);
  }

  // Une ancienne position ne doit jamais être présentée comme une position en direct
  withFreshness(position: LastPosition) {
    const ageSeconds = Math.max(0, Math.round((Date.now() - Date.parse(position.receivedAt)) / 1000));
    return { ...position, ageSeconds, isStale: ageSeconds > this.staleSeconds, staleAfterSeconds: this.staleSeconds };
  }

  // Historique échantillonné : au plus un point toutes les HISTORY_SAMPLE_SECONDS, sauf les points retransmis après une coupure réseau
  private async saveToHistory(tripId: string, dto: ReportLocationDto, recordedAt: Date): Promise<boolean> {
    const savedKey = `tracking:saved:${tripId}`;
    const raw = await this.store.get(savedKey);
    const lastSaved = raw ? Number(raw) : null;
    const t = recordedAt.getTime();

    const shouldStore = lastSaved === null || t < lastSaved || t - lastSaved >= this.sampleSeconds * 1000;
    if (!shouldStore) return false;

    // skipDuplicates : la contrainte unique (trip_id, recorded_at) ignore les points déjà reçus
    const { count } = await this.prisma.tripLocation.createMany({
      data: [
        {
          tripId,
          latitude: dto.latitude,
          longitude: dto.longitude,
          speed: dto.speed,
          heading: dto.heading,
          accuracy: dto.accuracy,
          recordedAt,
        },
      ],
      skipDuplicates: true,
    });
    if (lastSaved === null || t > lastSaved) {
      await this.store.set(savedKey, String(t), 24 * 60 * 60);
    }
    return count > 0;
  }

  private async readLast(busId: string): Promise<LastPosition | null> {
    const raw = await this.store.get(busKey(busId));
    return raw ? (JSON.parse(raw) as LastPosition) : null;
  }
}

const busKey = (busId: string) => `tracking:bus:${busId}`;