// Simulateur de chauffeur : démarre le trajet de démo, envoie des positions GPS le long de la ligne de démo, puis termine le trajet.
// Usage (depuis backend/) : node -r dotenv/config scripts/simulate-driver.js
// Prérequis : serveur lancé, Docker actif, "npx prisma db seed" exécuté (remet le trajet de démo à l'état SCHEDULED).
// Variables facultatives : API_URL, DRIVER_EMAIL, TRIP_ID, INTERVAL_MS (3000), STEPS_PER_LEG (8)

const BASE = process.env.API_URL || 'http://localhost:3000/api/v1';
const EMAIL = process.env.DRIVER_EMAIL || 'chauffeur.demo@unibus.test';
const PASSWORD = process.env.SEED_PASSWORD;
const TRIP_ID = process.env.TRIP_ID || '00000000-0000-4000-8000-000000000200';
const INTERVAL_MS = Number(process.env.INTERVAL_MS || 3000);
const STEPS_PER_LEG = Number(process.env.STEPS_PER_LEG || 8);
const SPEED_KMH = 30;

// Arrêts de la ligne de démo : [latitude, longitude]
const WAYPOINTS = [
  [5.36, -3.987],
  [5.34, -3.99],
  [5.32, -3.995],
  [5.31, -4.01],
];

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

function bearing(a, b) {
  const rad = (d) => (d * Math.PI) / 180;
  const deg = (r) => (r * 180) / Math.PI;
  const [lat1, lon1] = [rad(a[0]), rad(a[1])];
  const [lat2, lon2] = [rad(b[0]), rad(b[1])];
  const y = Math.sin(lon2 - lon1) * Math.cos(lat2);
  const x = Math.cos(lat1) * Math.sin(lat2) - Math.sin(lat1) * Math.cos(lat2) * Math.cos(lon2 - lon1);
  return (deg(Math.atan2(y, x)) + 360) % 360;
}

function buildPath() {
  const points = [];
  for (let i = 0; i < WAYPOINTS.length - 1; i++) {
    const a = WAYPOINTS[i];
    const b = WAYPOINTS[i + 1];
    for (let s = 0; s < STEPS_PER_LEG; s++) {
      const t = s / STEPS_PER_LEG;
      points.push({ lat: a[0] + (b[0] - a[0]) * t, lon: a[1] + (b[1] - a[1]) * t, heading: bearing(a, b) });
    }
  }
  const last = WAYPOINTS[WAYPOINTS.length - 1];
  points.push({ lat: last[0], lon: last[1], heading: points[points.length - 1].heading });
  return points;
}

async function api(method, path, token, body) {
  const res = await fetch(BASE + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: 'Bearer ' + token } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  const data = text ? JSON.parse(text) : null;
  if (!res.ok) {
    const err = new Error(`${method} ${path} -> ${res.status} ${data && data.message ? data.message : ''}`);
    err.status = res.status;
    throw err;
  }
  return data;
}

async function main() {
  if (!PASSWORD) {
    throw new Error('SEED_PASSWORD manquant : lancer avec  node -r dotenv/config scripts/simulate-driver.js');
  }
  const { accessToken } = await api('POST', '/auth/login', null, { email: EMAIL, password: PASSWORD });
  console.log('Connecté en tant que', EMAIL);

  try {
    await api('POST', `/trips/${TRIP_ID}/start`, accessToken);
    console.log('Trajet démarré');
  } catch (e) {
    if (e.status === 409) {
      throw new Error(e.message + '\n-> Lance "npx prisma db seed" pour remettre le trajet de démo à zéro, puis recommence.');
    }
    throw e;
  }

  let finished = false;
  const finish = async () => {
    if (finished) return;
    finished = true;
    try {
      await api('POST', `/trips/${TRIP_ID}/end`, accessToken);
      console.log('Trajet terminé');
    } catch (e) {
      console.error(e.message);
    }
  };
  process.on('SIGINT', async () => {
    await finish();
    process.exit(0);
  });

  const path = buildPath();
  for (let i = 0; i < path.length; i++) {
    const p = path[i];
    const res = await api('POST', '/tracking/locations', accessToken, {
      tripId: TRIP_ID,
      latitude: p.lat,
      longitude: p.lon,
      speed: SPEED_KMH,
      heading: p.heading,
      accuracy: 5,
      recordedAt: new Date().toISOString(),
    });
    console.log(`Point ${i + 1}/${path.length} : ${p.lat.toFixed(5)}, ${p.lon.toFixed(5)} (historique : ${res.stored})`);
    await sleep(INTERVAL_MS);
  }
  await finish();
}

main().catch((e) => {
  console.error(e.message);
  process.exit(1);
});
