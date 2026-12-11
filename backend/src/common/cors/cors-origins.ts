/**
 * Origines autorisées, lues dans CORS_ORIGINS (séparées par des virgules).
 * Vide = toutes les origines acceptées (développement uniquement).
 * Une seule source pour l'API REST et Socket.IO : les deux ne peuvent plus diverger.
 */
export function corsOrigins(): string[] | true {
  const origins = (process.env.CORS_ORIGINS ?? '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);
  return origins.length > 0 ? origins : true;
}
