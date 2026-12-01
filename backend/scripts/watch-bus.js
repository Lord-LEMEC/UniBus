// Observateur : se connecte en Socket.IO comme un étudiant, s'abonne au bus de démo et affiche les événements reçus.
// Usage (depuis backend/) : node -r dotenv/config scripts/watch-bus.js
// Variables facultatives : API_URL, WS_URL, STUDENT_EMAIL, BUS_ID, BAD_TOKEN (pour tester le refus d'un jeton invalide)

const { io } = require('socket.io-client');

const API = process.env.API_URL || 'http://localhost:3000/api/v1';
const WS = process.env.WS_URL || 'http://localhost:3000';
const EMAIL = process.env.STUDENT_EMAIL || 'etudiant.demo@unibus.test';
const PASSWORD = process.env.SEED_PASSWORD;

async function api(method, path, token, body) {
  const res = await fetch(API + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: 'Bearer ' + token } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  const data = text ? JSON.parse(text) : null;
  if (!res.ok) throw new Error(`${method} ${path} -> ${res.status} ${data && data.message ? data.message : ''}`);
  return data;
}

async function main() {
  if (!PASSWORD) throw new Error('SEED_PASSWORD manquant : lancer avec  node -r dotenv/config scripts/watch-bus.js');

  const { accessToken } = await api('POST', '/auth/login', null, { email: EMAIL, password: PASSWORD });
  const busId = process.env.BUS_ID || (await api('GET', '/buses?search=DEMO&limit=1', accessToken)).items[0].id;
  const token = process.env.BAD_TOKEN ? 'jeton-invalide' : accessToken;

  const socket = io(WS, { auth: { token } });
  let lastReceived = null;
  let staleAfter = 30;

  socket.on('connect', () => {
    console.log('Connecté (socket', socket.id + ')');
    socket.emit('bus:subscribe', { busId }, (ack) => console.log('Abonnement au bus :', JSON.stringify(ack)));
  });
  socket.on('connect_error', (e) => console.error('Connexion refusée :', e.message));
  socket.on('bus:location', (p) => {
    lastReceived = Date.now();
    staleAfter = p.staleAfterSeconds || staleAfter;
    console.log(`bus:location  ${p.latitude.toFixed(5)}, ${p.longitude.toFixed(5)}  vitesse=${p.speed}  cap=${p.heading && p.heading.toFixed(0)}  enDirect=${!p.isStale}`);
  });
  socket.on('trip:status', (e) => {
    console.log('trip:status   ', e.status);
    if (e.status === 'COMPLETED') lastReceived = null;
  });
  socket.on('exception', (e) => console.error('Erreur du serveur :', JSON.stringify(e)));
  socket.on('auth:expired', () => console.log('Jeton expiré : il faut renouveler le jeton (/auth/refresh) puis se reconnecter'));
  socket.on('disconnect', (reason) => console.log('Déconnecté :', reason));

  // Ce que doit faire l'application passager : signaler une position qui n'est plus récente
  setInterval(() => {
    if (lastReceived && (Date.now() - lastReceived) / 1000 > staleAfter) {
      console.log(`ATTENTION : position non actualisée depuis ${Math.round((Date.now() - lastReceived) / 1000)} s`);
    }
  }, 5000);
}

main().catch((e) => {
  console.error(e.message);
  process.exit(1);
});
