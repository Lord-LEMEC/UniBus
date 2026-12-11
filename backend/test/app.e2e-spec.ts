import type { INestApplication } from '@nestjs/common';
import request from 'supertest';
import type { App } from 'supertest/types';
import { API, createE2eApp } from './utils/e2e-app';

describe('Santé (e2e)', () => {
  let app: INestApplication<App>;

  beforeAll(async () => {
    ({ app } = await createE2eApp());
  });

  afterAll(async () => {
    await app.close();
  });

  it('GET /health répond sans authentification', async () => {
    const res = await request(app.getHttpServer()).get(`${API}/health`).expect(200);
    expect(res.body).toMatchObject({ status: 'ok' });
  });

  it('une route protégée refuse une requête sans jeton', () => {
    return request(app.getHttpServer()).get(`${API}/auth/me`).expect(401);
  });
});
