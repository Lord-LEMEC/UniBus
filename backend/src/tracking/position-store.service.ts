import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Redis } from 'ioredis';

@Injectable()
export class PositionStore implements OnModuleDestroy {
  private readonly logger = new Logger(PositionStore.name);
  private readonly redis: Redis | null = null;
  private readonly memory = new Map<string, { value: string; expiresAt: number }>();
  private lastWarn = 0;

  constructor(config: ConfigService) {
    const url = config.get<string>('REDIS_URL');
    if (!url) {
      this.logger.warn('REDIS_URL absent : les positions sont gardées en mémoire (perdues au redémarrage)');
      return;
    }
    this.redis = new Redis(url, {
      maxRetriesPerRequest: 1,
      enableOfflineQueue: false,
      retryStrategy: (times) => Math.min(times * 500, 5000),
    });
    this.redis.on('connect', () => {
  this.logger.log('Connexion au serveur Redis établie');
     });

this.redis.on('ready', () => {
  this.logger.log('Redis est prêt et opérationnel');
     });

    this.redis.on('error', (e) => this.warn(`Redis indisponible, repli sur la mémoire : ${e.message}`));
  }

  async get(key: string): Promise<string | null> {
    if (this.redis) {
      try {
        return await this.redis.get(key);
      } catch {
        // repli sur la mémoire
      }
    }
    const entry = this.memory.get(key);
    if (!entry) return null;
    if (entry.expiresAt < Date.now()) {
      this.memory.delete(key);
      return null;
    }
    return entry.value;
  }

  async set(key: string, value: string, ttlSeconds: number): Promise<void> {
    if (this.redis) {
      try {
        await this.redis.set(key, value, 'EX', ttlSeconds);
        return;
      } catch {
        // repli sur la mémoire
      }
    }
    this.memory.set(key, { value, expiresAt: Date.now() + ttlSeconds * 1000 });
  }

  /** Pose la clé seulement si elle n'existe pas (SET NX) : renvoie true pour le premier appelant uniquement. */
  async setIfAbsent(key: string, value: string, ttlSeconds: number): Promise<boolean> {
    if (this.redis) {
      try {
        return (await this.redis.set(key, value, 'EX', ttlSeconds, 'NX')) === 'OK';
      } catch {
        // repli sur la mémoire
      }
    }
    const entry = this.memory.get(key);
    if (entry && entry.expiresAt >= Date.now()) return false;
    this.memory.set(key, { value, expiresAt: Date.now() + ttlSeconds * 1000 });
    return true;
  }

  async del(key: string): Promise<void> {
    this.memory.delete(key);
    if (this.redis) {
      try {
        await this.redis.del(key);
      } catch {
        // ignoré : la clé expirera d'elle-même
      }
    }
  }
  
  async onModuleDestroy() {
    this.redis?.disconnect();
  }

  // Évite de remplir les logs quand Redis est éteint
  private warn(message: string) {
    const now = Date.now();
    if (now - this.lastWarn > 30_000) {
      this.lastWarn = now;
      this.logger.warn(message);
    }
  }
}