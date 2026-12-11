import { ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module';
import { CorsIoAdapter } from './common/cors/cors-io.adapter';
import { corsOrigins } from './common/cors/cors-origins';

async function bootstrap() {
  const app = await NestFactory.create<NestExpressApplication>(AppModule);

  // Derrière Nginx : l'adresse du client est lue dans X-Forwarded-For.
  // Sans cela, tous les clients auraient l'adresse du proxy et partageraient la même limite de débit.
  app.set('trust proxy', 1);

  app.setGlobalPrefix('api/v1');
  app.useGlobalPipes(
    new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }),
  );

  // CORS : liste d'origines dans CORS_ORIGINS, partagée avec Socket.IO
  app.enableCors({
    origin: corsOrigins(),
    methods: 'GET,POST,PUT,PATCH,DELETE,OPTIONS',
    allowedHeaders: ['Content-Type', 'Authorization'],
    maxAge: 600,
  });
  app.useWebSocketAdapter(new CorsIoAdapter(app));

  // Documentation Swagger : désactivable avec ENABLE_DOCS=false
  if (process.env.ENABLE_DOCS !== 'false') {
    const config = new DocumentBuilder().setTitle('UniBus API').setVersion('1.0').addBearerAuth().build();
    SwaggerModule.setup('docs', app, SwaggerModule.createDocument(app, config));
  }

  await app.listen(process.env.PORT ?? 3000, '0.0.0.0');
}
void bootstrap();