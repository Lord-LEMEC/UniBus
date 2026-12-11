import type { ConfigService } from '@nestjs/config';
import { PushService } from './push.service';

const sendEachForMulticast = jest.fn();

jest.mock('firebase-admin/app', () => ({
  getApps: () => [],
  initializeApp: jest.fn(() => ({})),
  cert: jest.fn((account: unknown) => account),
}));
jest.mock('firebase-admin/messaging', () => ({
  getMessaging: () => ({ sendEachForMulticast }),
}));

function serviceWith(value: string | undefined) {
  const config = { get: () => value } as unknown as ConfigService;
  const service = new PushService(config);
  jest.spyOn((service as any).logger, 'warn').mockImplementation(() => undefined);
  jest.spyOn((service as any).logger, 'log').mockImplementation(() => undefined);
  return service;
}

const encodedAccount = Buffer.from(JSON.stringify({ project_id: 'demo' })).toString('base64');

describe('PushService', () => {
  beforeEach(() => sendEachForMulticast.mockReset());

  it('est désactivé sans clé de service, et send ne fait rien', async () => {
    const service = serviceWith(undefined);
    service.onModuleInit();
    expect(service.enabled).toBe(false);
    await expect(service.send(['tok'], { title: 't', body: 'b' })).resolves.toEqual([]);
    expect(sendEachForMulticast).not.toHaveBeenCalled();
  });

  it('refuse de démarrer avec une clé invalide, sans la recopier dans le message', () => {
    const service = serviceWith('pas-du-json-secret');
    expect(() => service.onModuleInit()).toThrow(/FIREBASE_SERVICE_ACCOUNT_BASE64 invalide/);
    expect(() => service.onModuleInit()).not.toThrow(/pas-du-json-secret/);
  });

  it('renvoie uniquement les jetons morts', async () => {
    const service = serviceWith(encodedAccount);
    service.onModuleInit();
    sendEachForMulticast.mockResolvedValue({
      failureCount: 2,
      responses: [
        { success: true },
        { success: false, error: { code: 'messaging/registration-token-not-registered' } },
        { success: false, error: { code: 'messaging/internal-error' } },
      ],
    });

    await expect(service.send(['ok', 'dead', 'retry'], { title: 't', body: 'b' })).resolves.toEqual(['dead']);
  });

  it('découpe les envois par lots de 500 (limite FCM)', async () => {
    const service = serviceWith(encodedAccount);
    service.onModuleInit();
    sendEachForMulticast.mockImplementation(({ tokens }: { tokens: string[] }) =>
      Promise.resolve({ failureCount: 0, responses: tokens.map(() => ({ success: true })) }),
    );

    await service.send(Array.from({ length: 1201 }, (_, i) => `tok-${i}`), { title: 't', body: 'b' });

    expect(sendEachForMulticast.mock.calls.map(([m]) => m.tokens.length)).toEqual([500, 500, 201]);
  });
});
