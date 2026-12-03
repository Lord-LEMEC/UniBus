import { Logger, OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import {
  ConnectedSocket,
  MessageBody,
  OnGatewayConnection,
  OnGatewayDisconnect,
  OnGatewayInit,
  SubscribeMessage,
  WebSocketGateway,
  WebSocketServer,
  WsException,
} from '@nestjs/websockets';
import { isUUID } from 'class-validator';
import type { Subscription } from 'rxjs';
import type { Server, Socket } from 'socket.io';
import type { RoleName } from '../common/decorators/roles.decorator';
import { PrismaService } from '../prisma/prisma.service';
import { TrackingService } from './tracking.service';
import { SkipThrottle } from '@nestjs/throttler';

const MAX_SUBSCRIPTIONS = 50;
const busRoom = (busId: string) => `bus:${busId}`;
@SkipThrottle()
// origin: true accepte toutes les origines : à restreindre au déploiement (domaine du portail administrateur)
@WebSocketGateway({ cors: { origin: true, credentials: true } })
// origin: true accepte toutes les origines : à restreindre au déploiement (domaine du portail administrateur)
@WebSocketGateway({ cors: { origin: true, credentials: true } })
export class TrackingGateway implements OnGatewayInit, OnGatewayConnection, OnGatewayDisconnect, OnModuleDestroy {
  private readonly logger = new Logger(TrackingGateway.name);
  private readonly subscriptions: Subscription[] = [];

  @WebSocketServer()
  server!: Server;

  constructor(
    private readonly tracking: TrackingService,
    private readonly jwt: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
  ) {}

  afterInit(server: Server) {
    // Authentification à la poignée de main : un jeton invalide est refusé avant toute connexion
    server.use((socket, next) => {
      this.authenticate(socket)
        .then((auth) => {
          socket.data.user = { id: auth.id, role: auth.role };
          socket.data.exp = auth.exp;
          next();
        })
        .catch(() => next(new Error('Unauthorized')));
    });

    // Diffusion des événements produits par le service de tracking
    this.subscriptions.push(
      this.tracking.location$.subscribe((p) => this.broadcast(p.busId, 'bus:location', this.tracking.withFreshness(p))),
      this.tracking.tripStatus$.subscribe((e) => this.broadcast(e.busId, 'trip:status', e)),
      this.tracking.incident$.subscribe(({ name, payload, reporterId }) => {
        // Les incidents vont à l'administration ; une mise à jour va aussi à la personne qui l'a signalé
        let target = this.server.to('admins');
        if (name === 'incident:updated' && reporterId) target = target.to(`user:${reporterId}`);
        target.emit(name, payload);
      }),
    );
    this.logger.log('Passerelle Socket.IO prête');
  }

  handleConnection(client: Socket) {
    const user = client.data.user as { id: string; role: RoleName };
    // L'administration reçoit tous les bus
    if (user.role === 'ADMIN') void client.join('admins');
        // Salle personnelle : pour recevoir les mises à jour de ses propres incidents
    void client.join(`user:${user.id}`);

    // À l'expiration du jeton, on coupe : le client renouvelle son jeton puis se reconnecte
    const msLeft = Math.max((client.data.exp as number) * 1000 - Date.now(), 0);
    client.data.expiryTimer = setTimeout(() => {
      client.emit('auth:expired');
      client.disconnect(true);
    }, msLeft);
  }

  handleDisconnect(client: Socket) {
    clearTimeout(client.data.expiryTimer as NodeJS.Timeout | undefined);
  }

  @SubscribeMessage('bus:subscribe')
  async subscribe(@ConnectedSocket() client: Socket, @MessageBody() body: { busId?: unknown }) {
    const busId = body?.busId;
    if (typeof busId !== 'string' || !isUUID(busId)) throw new WsException('busId invalide');

    const room = busRoom(busId);
    const current = [...client.rooms].filter((r) => r.startsWith('bus:'));
    if (!client.rooms.has(room) && current.length >= MAX_SUBSCRIPTIONS) {
      throw new WsException(`Trop d'abonnements (maximum ${MAX_SUBSCRIPTIONS})`);
    }
    await client.join(room);

    // On envoie tout de suite la dernière position connue, pour que la carte n'attende pas le prochain point
    const last = await this.tracking.peek(busId);
    if (last) client.emit('bus:location', last);
    return { ok: true, busId };
  }

  @SubscribeMessage('bus:unsubscribe')
  async unsubscribe(@ConnectedSocket() client: Socket, @MessageBody() body: { busId?: unknown }) {
    const busId = body?.busId;
    if (typeof busId !== 'string' || !isUUID(busId)) throw new WsException('busId invalide');
    await client.leave(busRoom(busId));
    return { ok: true, busId };
  }

  onModuleDestroy() {
    this.subscriptions.forEach((s) => s.unsubscribe());
  }

  private broadcast(busId: string, event: string, payload: unknown) {
    this.server.to(busRoom(busId)).to('admins').emit(event, payload);
  }

  private async authenticate(socket: Socket) {
    const header = socket.handshake.headers.authorization;
    const token =
      (socket.handshake.auth?.token as string | undefined) ??
      (header?.startsWith('Bearer ') ? header.slice(7) : undefined);
    if (!token) throw new Error('jeton absent');

    const payload = await this.jwt.verifyAsync<{ sub: string; role: string; exp: number }>(token, {
      secret: this.config.getOrThrow<string>('JWT_ACCESS_SECRET'),
    });
    const user = await this.prisma.user.findUnique({ where: { id: payload.sub }, select: { status: true } });
    if (!user || user.status !== 'ACTIVE') throw new Error('compte inactif');
    return { id: payload.sub, role: payload.role as RoleName, exp: payload.exp };
  }
}