import { IoAdapter } from '@nestjs/platform-socket.io';
import type { ServerOptions } from 'socket.io';
import { corsOrigins } from './cors-origins';

/**
 * Applique à Socket.IO la même liste d'origines que l'API REST.
 * Lue au démarrage et non dans le décorateur @WebSocketGateway : un décorateur est évalué
 * à l'import du fichier, avant que ConfigModule ait chargé le fichier .env.
 *
 * Ne concerne que les navigateurs (portail d'administration) : une app mobile native
 * n'envoie pas d'en-tête Origin et n'est pas soumise au CORS.
 */
export class CorsIoAdapter extends IoAdapter {
  override createIOServer(port: number, options?: ServerOptions) {
    return super.createIOServer(port, {
      ...options,
      cors: { origin: corsOrigins(), credentials: true },
    } as ServerOptions);
  }
}
