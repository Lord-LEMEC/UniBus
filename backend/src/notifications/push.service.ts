import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getMessaging, type Messaging } from 'firebase-admin/messaging';

/** Un message pour un appareil : le contenu peut différer d'un destinataire à l'autre (identifiant de notification). */
export interface PushMessage {
  token: string;
  title: string;
  body: string;
  /** FCM n'accepte que des chaînes dans `data` */
  data?: Record<string, string>;
}

// Codes FCM signifiant que le jeton ne fonctionnera plus jamais (application désinstallée, jeton révoqué)
const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

// Limite imposée par FCM pour sendEach
const FCM_BATCH_SIZE = 500;

/**
 * Seul point de contact avec Firebase : le reste de l'application ne connaît pas FCM.
 * - Variable absente : envoi push désactivé (dev, tests), les notifications restent enregistrées en base.
 * - Variable présente mais invalide : l'application refuse de démarrer, une erreur de config ne doit pas passer inaperçue.
 */
@Injectable()
export class PushService implements OnModuleInit {
  private readonly logger = new Logger(PushService.name);
  private messaging: Messaging | null = null;

  constructor(private readonly config: ConfigService) {}

  onModuleInit() {
    const encoded = this.config.get<string>('FIREBASE_SERVICE_ACCOUNT_BASE64');
    if (!encoded) {
      this.logger.warn('FIREBASE_SERVICE_ACCOUNT_BASE64 absent : envoi push désactivé');
      return;
    }
    try {
      const account = JSON.parse(Buffer.from(encoded, 'base64').toString('utf8'));
      const app = getApps()[0] ?? initializeApp({ credential: cert(account) });
      this.messaging = getMessaging(app);
      this.logger.log('Firebase Cloud Messaging prêt');
    } catch {
      // Message volontairement générique : la clé ne doit jamais apparaître dans les logs
      throw new Error('FIREBASE_SERVICE_ACCOUNT_BASE64 invalide : JSON de compte de service encodé en base64 attendu');
    }
  }

  get enabled(): boolean {
    return this.messaging !== null;
  }

  /** Envoie chaque message et renvoie les jetons morts, pour que l'appelant les supprime. */
  async send(messages: PushMessage[]): Promise<string[]> {
    if (!this.messaging || messages.length === 0) return [];

    const dead: string[] = [];
    for (let i = 0; i < messages.length; i += FCM_BATCH_SIZE) {
      const batch = messages.slice(i, i + FCM_BATCH_SIZE);
      const res = await this.messaging.sendEach(
        batch.map((m) => ({
          token: m.token,
          notification: { title: m.title, body: m.body },
          data: m.data,
          android: { priority: 'high' as const },
          apns: { payload: { aps: { sound: 'default' } } },
        })),
      );
      res.responses.forEach((r, idx) => {
        if (!r.success && r.error && DEAD_TOKEN_CODES.has(r.error.code)) dead.push(batch[idx].token);
      });
      if (res.failureCount > 0) {
        this.logger.warn(`${res.failureCount}/${batch.length} envois push en échec (${dead.length} jetons morts)`);
      }
    }
    return dead;
  }
}
