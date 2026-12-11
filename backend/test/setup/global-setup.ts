import { execSync } from 'node:child_process';
import { e2eDatabaseUrl } from './database-url';

// Exécuté une fois avant tous les tests : la base jetable reçoit le schéma à jour.
export default function globalSetup(): void {
  execSync('npx prisma migrate deploy', {
    stdio: 'inherit',
    env: { ...process.env, DATABASE_URL: e2eDatabaseUrl() },
  });
}
