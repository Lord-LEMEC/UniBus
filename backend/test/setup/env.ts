import { e2eDatabaseUrl } from './database-url';

// Exécuté avant chaque fichier de test, avant le chargement de l'application.
// ConfigModule ne remplace pas une variable déjà définie : les valeurs du .env local sont donc ignorées.
process.env.DATABASE_URL = e2eDatabaseUrl();
process.env.REDIS_URL = ''; // positions en mémoire
process.env.FIREBASE_SERVICE_ACCOUNT_BASE64 = ''; // aucun envoi push réel
process.env.JWT_ACCESS_SECRET = 'e2e-access-secret';
process.env.JWT_ACCESS_TTL = '15m';
process.env.REFRESH_TTL_DAYS = '7';
process.env.CORS_ORIGINS = '';
