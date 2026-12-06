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

## 🧭 Carte : itinéraires, temps d'arrivée et cars 3D
- Lignes tracées **par les rues** (Mapbox Directions), distance et durée par ligne et entre arrêts.
- **Prochain arrêt** et **arrivée estimée** (avec trafic) dans la fiche d'un bus ; prochains bus en cliquant sur un arrêt.
- **Optimiser l'ordre** des arrêts d'une ligne (Mapbox Optimization).
- **Cars 3D** sur la carte (gris argenté, logo IUA), orientés selon le cap GPS ; bouton « 3D » et fenêtre « Voir le car en 3D ».
- **Importer les données de test** (Lignes & arrêts) et **Changer mon mot de passe** (cadenas du profil).
- Carte en **mode réel** (`simulate: false`) : seuls les vrais bus du serveur s'affichent, aucun bus de démonstration.

## 🌙 Page de connexion animée
- Fond bleu nuit étoilé et route en virages ; le car UniBus (vrai modèle 3D) roule en portant le formulaire en miniature, puis le formulaire s'agrandit à sa place au repère lumineux.
- Rejouée à chaque retour sur l'écran de connexion ; version simplifiée sur téléphone ; désactivée si « réduire les animations » est activé.

## 📁 Fichiers
- `connexion-route.js` — animation de la page de connexion
- `car-sprite.webp` — le car 3D rendu sous 48 angles (utilisé par l'animation)
- `unibus-car3d.js` — cars 3D dessinés sur la carte
- `car-3d-unibus-seul.html` — le car 3D seul (fenêtre « Voir le car en 3D »)
- `index.html` — interface + connexion
- `admin-data.js` / `admin.css` — sections branchées sur l'API
- `unibus-carte.js` / `unibus-carte.css` — la carte (même code que le kit carte)
- `socket.io.min.js` (v4.8.1), `mapbox-gl.js` / `mapbox-gl.css` (v2.15.0) — bibliothèques hébergées localement

## 🗺️ Carte
Mapbox GL JS **auto-hébergé** (`mapbox-gl.js`, `mapbox-gl.css`) — aucune dépendance CDN.
Pour que la carte fonctionne, remplace `pk.METTRE_ICI_VOTRE_TOKEN_MAPBOX_PUBLIC` dans `index.html` par ton **token public Mapbox** (`pk.`), puis restreins-le par URL. Le token n'est pas versionné ici pour raisons de sécurité ; la démo en ligne est déjà configurée.

