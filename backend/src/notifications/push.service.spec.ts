import type { ConfigService } from '@nestjs/config';
import { PushService } from './push.service';

const sendEach = jest.fn();

jest.mock('firebase-admin/app', () => ({
  getApps: () => [],
  initializeApp: jest.fn(() => ({})),
  cert: jest.fn((account: unknown) => account),
}));
jest.mock('firebase-admin/messaging', () => ({
  getMessaging: () => ({ sendEach }),
}));

function serviceWith(value: string | undefined) {
  const config = { get: () => value } as unknown as ConfigService;
  const service = new PushService(config);
  jest.spyOn((service as any).logger, 'warn').mockImplementation(() => undefined);
  jest.spyOn((service as any).logger, 'log').mockImplementation(() => undefined);
  return service;
}

const msg = (token: string) => ({ token, title: 't', body: 'b' });

const encodedAccount = Buffer.from(JSON.stringify({ project_id: 'demo' })).toString('base64');

describe('PushService', () => {
  beforeEach(() => sendEach.mockReset());

  it('est désactivé sans clé de service, et send ne fait rien', async () => {
    const service = serviceWith(undefined);
    service.onModuleInit();
    expect(service.enabled).toBe(false);
    await expect(service.send([msg('tok')])).resolves.toEqual([]);
    expect(sendEach).not.toHaveBeenCalled();
  });

  it('refuse de démarrer avec une clé invalide, sans la recopier dans le message', () => {
    const service = serviceWith('pas-du-json-secret');
    expect(() => service.onModuleInit()).toThrow(/FIREBASE_SERVICE_ACCOUNT_BASE64 invalide/);
    expect(() => service.onModuleInit()).not.toThrow(/pas-du-json-secret/);
  });

  it('renvoie uniquement les jetons morts', async () => {
    const service = serviceWith(encodedAccount);
    service.onModuleInit();
    sendEach.mockResolvedValue({
      failureCount: 2,
      responses: [
        { success: true },
        { success: false, error: { code: 'messaging/registration-token-not-registered' } },
        { success: false, error: { code: 'messaging/internal-error' } },
      ],
    });

    await expect(service.send(['ok', 'dead', 'retry'].map(msg))).resolves.toEqual(['dead']);
  });

  it('envoie à chaque appareil son propre contenu', async () => {
    const service = serviceWith(encodedAccount);
    service.onModuleInit();
    sendEach.mockResolvedValue({ failureCount: 0, responses: [{ success: true }, { success: true }] });

    await service.send([
      { token: 'a', title: 't', body: 'b', data: { notificationId: 'n1' } },
      { token: 'b', title: 't', body: 'b', data: { notificationId: 'n2' } },
    ]);

    const sent = sendEach.mock.calls[0][0] as { token: string; data: Record<string, string> }[];
    expect(sent.map((m) => [m.token, m.data.notificationId])).toEqual([['a', 'n1'], ['b', 'n2']]);
  });

  it('découpe les envois par lots de 500 (limite FCM)', async () => {
    const service = serviceWith(encodedAccount);
    service.onModuleInit();
    sendEach.mockImplementation((messages: unknown[]) =>
      Promise.resolve({ failureCount: 0, responses: messages.map(() => ({ success: true })) }),
    );

    await service.send(Array.from({ length: 1201 }, (_, i) => msg(`tok-${i}`)));

    expect(sendEach.mock.calls.map(([m]) => m.length)).toEqual([500, 500, 201]);
  });
});
