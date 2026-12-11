const LOCAL_HOSTS = new Set(['localhost', '127.0.0.1', '[::1]']);

/**
 * Adresse de la base des tests e2e, lue dans E2E_DATABASE_URL (jamais DATABASE_URL).
 * Les tests créent et suppriment des données : on refuse toute base qui n'est pas locale,
 * pour qu'une mauvaise variable ne puisse jamais toucher la production.
 */
export function e2eDatabaseUrl(): string {
  const url = process.env.E2E_DATABASE_URL;
  if (!url) {
    throw new Error(
      'E2E_DATABASE_URL manquant : lancez une base PostGIS jetable (voir README, section « Tests e2e »).',
    );
  }
  let host: string;
  try {
    host = new URL(url).hostname;
  } catch {
    throw new Error('E2E_DATABASE_URL invalide : URL postgresql:// attendue');
  }
  if (!LOCAL_HOSTS.has(host)) {
    throw new Error(`E2E_DATABASE_URL doit pointer vers une base locale (hôte reçu : ${host})`);
  }
  return url;
}
