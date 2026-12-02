// Observateur d'incidents : se connecte en Socket.IO et affiche les événements incident:created et incident:updated.
// Usage (depuis backend/) : node -r dotenv/config scripts/watch-incidents.js
//  - par défaut, connecté comme administrateur : reçoit tous les nouveaux incidents
//  - connecté comme étudiant ou chauffeur (WATCH_EMAIL=...) : reçoit uniquement les mises à jour de ses propres incidents
// Variables facultatives : API_URL, WS_URL, WATCH_EMAIL

const { io } = require('socket.io-client');

const API = process.env.API_URL || 'http://localhost:3000/api/v1';
const WS = process.env.WS_URL || 'http://localhost:3000';
const EMAIL = process.env.WATCH_EMAIL || 'admin.demo@unibus.test';
const PASSWORD = process.env.SEED_PASSWORD;

async function login() {
  const res = await fetch(API + '/auth/login', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: EMAIL, password: PASSWORD }),
  });
  const data = await res.json();
  if (!res.ok) throw new Error(`Connexion refusée (${res.status}) : ${data.message}`);
  return data;
}

function describe(i) {
  const who = i.reportedBy ? `${i.reportedBy.name} (${i.reportedBy.role})` : 'inconnu';
  const bus = i.bus ? i.bus.busNumber : 'sans bus';
  const pos = i.latitude !== null && i.latitude !== undefined ? `${i.latitude.toFixed(4)}, ${i.longitude.toFixed(4)}` : 'sans position';
  return `${i.type} | ${i.status} | ${bus} | ${pos} | par ${who}\n    "${i.description}"`;
}

async function main() {
  if (!PASSWORD) throw new Error('SEED_PASSWORD manquant : lancer avec  node -r dotenv/config scripts/watch-incidents.js');
  const { accessToken, user } = await login();

  const socket = io(WS, { auth: { token: accessToken } });
  socket.on('connect', () => console.log(`Connecté en tant que ${user.email} (${user.role}) : en attente d'incidents...`));
  socket.on('connect_error', (e) => console.error('Connexion refusée :', e.message));
  socket.on('incident:created', (i) => console.log('\n[NOUVEL INCIDENT]\n  ' + describe(i)));
  socket.on('incident:updated', (i) => console.log('\n[INCIDENT MIS A JOUR]\n  ' + describe(i)));
  socket.on('auth:expired', () => console.log('Jeton expiré : relancer le script'));
  socket.on('disconnect', (reason) => console.log('Déconnecté :', reason));
}

main().catch((e) => {
  console.error(e.message);
  process.exit(1);
});
