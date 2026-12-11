import { type INestApplication, ValidationPipe } from '@nestjs/common';

/**
 * Configuration HTTP commune au serveur et aux tests e2e.
 * Les tests passent par ici pour tester exactement les mêmes règles que la production (préfixe, validation).
 */
export function configureApp(app: INestApplication): void {
  app.setGlobalPrefix('api/v1');
  app.useGlobalPipes(
    new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }),
  );
}
