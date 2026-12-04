# UniBus — Tableau de bord administrateur (Web)

Portail d'administration du réseau de bus universitaire **UniBus**.

> **Version web autonome** (HTML / CSS / JavaScript) avec carte **Mapbox GL** temps réel.
> Remplace l'ancienne maquette ; carte réelle d'Abidjan, design sobre et bleu (cahier des charges §11).

## 🌐 Démo en ligne
https://unibus-site.vercel.app

## ▶️ Lancer en local
Ouvrir `index.html` dans un navigateur, ou servir le dossier :

```bash
npx serve .
# puis ouvrir http://localhost:3000
```

> ⚠️ En local, le serveur UniBus refuse les requêtes (CORS : seul `https://unibus-site.vercel.app` est autorisé). Pour tester en local, demander au responsable du backend d'ajouter `http://localhost:3000` à `CORS_ORIGINS`.

## 🧩 Contenu (branché sur l'API UniBus)
Serveur : `https://unibus-backend-dhhh.onrender.com/api/v1` — connexion réservée aux comptes **ADMIN**.

| Section | Routes utilisées |
|---|---|
| Connexion | `/auth/login`, `/auth/refresh`, `/auth/me`, `/auth/logout` |
| Vue d'ensemble | `/admin/stats`, `/admin/audit-logs` |
| Supervision (carte) | `/routes`, `/routes/:id/stops`, `/buses`, `/admin/trips`, `/tracking/buses` + Socket.IO (`bus:location`, `trip:status`, `incident:created`) |
| Bus | `/buses`, `/admin/buses` (ajout, modification, désactivation) |
| Chauffeurs & étudiants | `/admin/drivers`, `/admin/users` (création de comptes ADMIN/DRIVER/STUDENT, (dés)activation, mot de passe), `/admin/assignments` |
| Lignes & arrêts | `/routes`, `/stops`, `/admin/routes` (+ ordre des arrêts), `/admin/stops` |
| Trajets | `/admin/trips` (programmation, annulation) |
| Incidents | `/incidents`, `/incidents/:id/status` |

⚠️ Le serveur limite à 60 requêtes/minute : chaque section se charge à l'ouverture, les positions arrivent par Socket.IO.

## 📁 Fichiers
- `index.html` — interface + connexion
- `admin-data.js` / `admin.css` — sections branchées sur l'API
- `unibus-carte.js` / `unibus-carte.css` — la carte (même code que le kit carte)
- `socket.io.min.js` (v4.8.1), `mapbox-gl.js` / `mapbox-gl.css` (v2.15.0) — bibliothèques hébergées localement

## 🗺️ Carte
Mapbox GL JS **auto-hébergé** (`mapbox-gl.js`, `mapbox-gl.css`) — aucune dépendance CDN.
Pour que la carte fonctionne, remplace `pk.METTRE_ICI_VOTRE_TOKEN_MAPBOX_PUBLIC` dans `index.html` par ton **token public Mapbox** (`pk.`), puis restreins-le par URL. Le token n'est pas versionné ici pour raisons de sécurité ; la démo en ligne est déjà configurée.

