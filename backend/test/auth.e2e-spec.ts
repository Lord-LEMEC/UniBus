import type { INestApplication } from '@nestjs/common';
import { createHash, randomBytes } from 'node:crypto';
import request from 'supertest';
import type { App } from 'supertest/types';
import type { PrismaService } from '../src/prisma/prisma.service';
import { API, createE2eApp } from './utils/e2e-app';
import { createFixtures, type Fixtures, PASSWORD } from './utils/fixtures';

type Tokens = { accessToken: string; refreshToken: string; user: { id: string; role: string } };

// Les routes /auth sont limitées à 5 requêtes par minute (login, register) : ce fichier reste sous cette limite.
describe('Authentification (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let fx: Fixtures;
  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    ({ app, prisma } = await createE2eApp());
    fx = await createFixtures(prisma);
  });

  afterAll(async () => {
    await fx?.cleanup();
    await app.close();
  });

  describe('inscription', () => {
    it("crée toujours un compte étudiant et renvoie les jetons", async () => {
      const res = await http()
        .post(`${API}/auth/register`)
        .send({ name: 'Nouvel étudiant', email: fx.email('inscrit'), password: PASSWORD, studentNumber: `REG-${fx.tag}` })
        .expect(201);
      const body = res.body as Tokens;
      expect(body.user.role).toBe('STUDENT');
      expect(body.accessToken).toEqual(expect.any(String));
      expect(body.refreshToken).toEqual(expect.any(String));
    });

    it('refuse un champ non prévu, comme un rôle choisi par le client', () => {
      return http()
        .post(`${API}/auth/register`)
        .send({ name: 'Pirate', email: fx.email('pirate'), password: PASSWORD, studentNumber: `PIR-${fx.tag}`, role: 'ADMIN' })
        .expect(400);
    });

    it('refuse un e-mail déjà utilisé (409)', () => {
      return http()
        .post(`${API}/auth/register`)
        .send({ name: 'Doublon', email: fx.email('inscrit'), password: PASSWORD, studentNumber: `DUP-${fx.tag}` })
        .expect(409);
    });
  });

  describe('connexion', () => {
    it('renvoie les jetons, et le jeton d\'accès ouvre /auth/me', async () => {
      const res = await http()
        .post(`${API}/auth/login`)
        .send({ email: fx.student.email, password: PASSWORD })
        .expect(200);
      const { accessToken } = res.body as Tokens;

      const me = await http().get(`${API}/auth/me`).auth(accessToken, { type: 'bearer' }).expect(200);
      expect(me.body).toMatchObject({ id: fx.student.id, role: 'STUDENT', status: 'ACTIVE' });
    });

    it('même réponse 401 pour un mauvais mot de passe et un e-mail inconnu', async () => {
      const wrong = await http()
        .post(`${API}/auth/login`)
        .send({ email: fx.student.email, password: 'mauvais-mot-de-passe' })
        .expect(401);
      const unknown = await http()
        .post(`${API}/auth/login`)
        .send({ email: fx.email('inconnu'), password: PASSWORD })
        .expect(401);
      // Le message ne doit pas révéler quels comptes existent
      expect((wrong.body as { message: string }).message).toBe((unknown.body as { message: string }).message);
    });

    it('refuse un compte désactivé', async () => {
      await prisma.user.update({ where: { id: fx.otherDriver.id }, data: { status: 'DISABLED' } });
      await http()
        .post(`${API}/auth/login`)
        .send({ email: fx.otherDriver.email, password: PASSWORD })
        .expect(401);
    });

    it('refuse un jeton d\'accès invalide', () => {
      return http().get(`${API}/auth/me`).auth('pas-un-jwt', { type: 'bearer' }).expect(401);
    });
  });

  describe('rafraîchissement et déconnexion', () => {
    let session: Tokens;

    beforeAll(async () => {
      const res = await http()
        .post(`${API}/auth/register`)
        .send({ name: 'Session', email: fx.email('session'), password: PASSWORD, studentNumber: `SES-${fx.tag}` })
        .expect(201);
      session = res.body as Tokens;
    });

    it('fait tourner le refresh token : chaque échange en donne un nouveau', async () => {
      const res = await http().post(`${API}/auth/refresh`).send({ refreshToken: session.refreshToken }).expect(200);
      const next = res.body as Tokens;
      expect(next.refreshToken).not.toBe(session.refreshToken);

      // L'ancien jeton ne fonctionne plus...
      await http().post(`${API}/auth/refresh`).send({ refreshToken: session.refreshToken }).expect(401);
      // ...et sa réutilisation a révoqué toutes les sessions, y compris la nouvelle (vol présumé)
      await http().post(`${API}/auth/refresh`).send({ refreshToken: next.refreshToken }).expect(401);
    });

    it('la déconnexion révoque le refresh token', async () => {
      const res = await http()
        .post(`${API}/auth/login`)
        .send({ email: fx.email('session'), password: PASSWORD })
        .expect(200);
      const { refreshToken } = res.body as Tokens;

      await http().post(`${API}/auth/logout`).send({ refreshToken }).expect(204);
      await http().post(`${API}/auth/refresh`).send({ refreshToken }).expect(401);
    });
  });

  describe('changement de mot de passe', () => {
    let session: Tokens;

    beforeAll(async () => {
      const res = await http()
        .post(`${API}/auth/refresh`)
        // Session ouverte directement en base : la limite de 5 connexions par minute est déjà atteinte
        .send({ refreshToken: await openSession(prisma, fx.admin.id) })
        .expect(200);
      session = res.body as Tokens;
    });

    it('refuse un mot de passe actuel incorrect avec 400, pas 401', () => {
      return http()
        .post(`${API}/auth/change-password`)
        .auth(session.accessToken, { type: 'bearer' })
        .send({ currentPassword: 'mauvais-mot-de-passe', newPassword: 'NouveauMotDePasse-1' })
        .expect(400);
    });

    it('change le mot de passe et révoque toutes les sessions', async () => {
      await http()
        .post(`${API}/auth/change-password`)
        .auth(session.accessToken, { type: 'bearer' })
        .send({ currentPassword: PASSWORD, newPassword: 'NouveauMotDePasse-1' })
        .expect(204);
      await http().post(`${API}/auth/refresh`).send({ refreshToken: session.refreshToken }).expect(401);
    });
  });
});

/** Crée un refresh token valide en base, sans passer par /auth/login (limité en débit). */
async function openSession(prisma: PrismaService, userId: string): Promise<string> {
  const token = randomBytes(48).toString('hex');
  await prisma.refreshToken.create({
    data: {
      userId,
      tokenHash: createHash('sha256').update(token).digest('hex'),
      expiresAt: new Date(Date.now() + 60_000),
    },
  });
  return token;
}
