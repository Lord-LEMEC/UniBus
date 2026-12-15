# UniBus — API backend

API du suivi des bus universitaires en temps réel : comptes et rôles, lignes et arrêts, trajets, position GPS des bus, incidents et notifications push.

| | |
|---|---|
| **URL de production** | `https://unibus-backend-dhhh.onrender.com/api/v1` |
| **Documentation interactive (Swagger)** | `https://unibus-backend-dhhh.onrender.com/docs` |
| **Temps réel** | Socket.IO sur `https://unibus-backend-dhhh.onrender.com` |

> **Premier appel lent :** l'hébergement gratuit met le serveur en veille après 15 minutes sans trafic. Le premier appel peut alors prendre jusqu'à une minute. Prévoyez un délai d'attente d'au moins 60 s sur l'écran de démarrage, ou appelez `GET /health` au lancement de l'app.

Swagger est la référence pour le détail des champs de chaque route. Ce document explique ce que Swagger ne dit pas : l'authentification, le temps réel et les notifications push.

---

## Sommaire

1. [Authentification](#1-authentification)
2. [Routes par rôle](#2-routes-par-rôle)
3. [Temps réel (Socket.IO)](#3-temps-réel-socketio)
4. [Notifications push (Firebase)](#4-notifications-push-firebase)
5. [Conventions de l'API](#5-conventions-de-lapi)
6. [Lancer le backend en local](#6-lancer-le-backend-en-local)

---

## 1. Authentification

Il existe trois rôles : `STUDENT`, `DRIVER` et `ADMIN`. L'inscription publique crée **toujours** un compte étudiant. Les comptes chauffeur et administrateur sont créés par un administrateur.

### Obtenir les jetons

```http
POST /api/v1/auth/login
Content-Type: application/json

{ "email": "etudiant@exemple.com", "password": "••••••••" }
```

```json
{
  "accessToken": "eyJhbGciOi...",
  "refreshToken": "9f3c...",
  "user": { "id": "uuid", "name": "Awa K.", "email": "etudiant@exemple.com", "role": "STUDENT" }
}
```

`POST /auth/register` renvoie la même réponse. Champs obligatoires : `name`, `email`, `password` (8 caractères minimum) et `studentNumber`. Le champ `phone` est facultatif.

Chaque appel authentifié envoie l'en-tête `Authorization: Bearer <accessToken>`.

### Renouveler la session

| Jeton | Durée de vie | Où le stocker |
|---|---|---|
| `accessToken` | 15 minutes par défaut (`JWT_ACCESS_TTL`) | En mémoire |
| `refreshToken` | 7 jours par défaut (`REFRESH_TTL_DAYS`) | Stockage sécurisé (Keychain / Keystore) |

Quand une requête renvoie `401`, appelez `POST /auth/refresh` avec `{ "refreshToken": "..." }`, puis rejouez la requête. La réponse contient une **nouvelle paire** de jetons : l'ancien `refreshToken` ne sert plus, remplacez-le immédiatement.

> ⚠️ **Un seul renouvellement à la fois.** Si un ancien `refreshToken` est réutilisé, le serveur considère qu'il a été volé et **ferme toutes les sessions de l'utilisateur**. C'est ce qui se passe si deux requêtes reçoivent `401` en même temps et lancent chacune leur propre renouvellement : l'utilisateur est alors déconnecté de tous ses appareils.
>
> La solution est de faire passer tous les renouvellements par une seule promesse partagée : le premier appel lance le refresh, les suivants attendent son résultat.

### Autres routes du compte

| Méthode | Route | Rôle |
|---|---|---|
| `GET` | `/auth/me` | Profil de l'utilisateur connecté |
| `POST` | `/auth/logout` | Corps `{ refreshToken }`, répond `204`. Pensez aussi à désenregistrer l'appareil ([§4](#4-notifications-push-firebase)) |
| `POST` | `/auth/change-password` | Corps `{ currentPassword, newPassword }`, répond `204` |

Les routes `login`, `register` et `change-password` sont limitées à **5 appels par minute** par adresse IP. Au-delà, le serveur répond `429`.

---

## 2. Routes par rôle

Toutes les routes commencent par `/api/v1`. Sauf mention contraire, elles demandent un utilisateur connecté, quel que soit son rôle.

### Consultation (tous les rôles)

| Méthode | Route | Description |
|---|---|---|
| `GET` | `/routes`, `/routes/:id` | Lignes |
| `GET` | `/routes/:id/stops` | Arrêts d'une ligne, dans l'ordre |
| `GET` | `/stops`, `/stops/:id` | Arrêts |
| `GET` | `/buses`, `/buses/:id` | Bus |
| `GET` | `/buses/active` | Bus actuellement en service |
| `GET` | `/trips/active` | Trajets en cours |
| `GET` | `/tracking/buses` | Dernière position de tous les bus en service |
| `GET` | `/tracking/buses/:id/location` | Dernière position d'un bus |
| `GET` | `/health` | Santé du serveur, sans authentification |

### Étudiant

| Méthode | Route | Description |
|---|---|---|
| `GET` | `/favorites` | Mes favoris |
| `POST` | `/favorites` | Corps `{ routeId }` **ou** `{ stopId }`, jamais les deux |
| `DELETE` | `/favorites/:id` | Répond `204` |
| `POST` | `/incidents` | Signaler un incident sur un bus (`busId`) |

Mettre une **ligne** en favori abonne l'étudiant aux notifications de cette ligne ([§4](#4-notifications-push-firebase)).

### Chauffeur

| Méthode | Route | Description |
|---|---|---|
| `GET` | `/trips/mine` | Mes trajets |
| `POST` | `/trips/:id/start` | Démarrer un trajet |
| `POST` | `/trips/:id/pause`, `/trips/:id/resume` | Suspendre, puis reprendre |
| `POST` | `/trips/:id/end` | Terminer un trajet |
| `GET` | `/trips/:id/history` | Tracé GPS d'un trajet |
| `POST` | `/tracking/locations` | Envoyer une position (voir ci-dessous) |
| `POST` | `/incidents` | Signaler un incident (par défaut sur le trajet en cours) |

**Envoi de la position GPS.** Le chauffeur envoie un point toutes les 5 à 10 secondes pendant un trajet. La limite est de 120 points par minute.

```json
{
  "tripId": "uuid",
  "latitude": 5.3097,
  "longitude": -4.0127,
  "speed": 35.5,
  "heading": 180,
  "accuracy": 8,
  "recordedAt": "2026-12-11T12:30:00Z"
}
```

`speed` (en km/h), `heading` (en degrés, de 0 à 360) et `accuracy` (en mètres) sont facultatifs. `recordedAt` est l'heure de la mesure GPS, en UTC.

### Incidents

| Méthode | Route | Description |
|---|---|---|
| `POST` | `/incidents` | `type` parmi `BREAKDOWN`, `ACCIDENT`, `DELAY`, `TRAFFIC` et `OTHER`, plus une `description` de 1000 caractères maximum |
| `GET` | `/incidents`, `/incidents/:id` | Liste et détail. Un étudiant ou un chauffeur ne voit que ses propres signalements |

Si `latitude` et `longitude` sont absentes, le serveur utilise la dernière position connue du bus.

### Administrateur

Les routes d'administration sont sous `/admin/*` : `buses`, `stops`, `routes` (dont `PUT /admin/routes/:id/stops`), `users`, `drivers`, `assignments`, `trips`, `stats` et `audit-logs`. Elles sont utilisées par le portail web et non par l'app mobile. Le détail est dans Swagger.

---

## 3. Temps réel (Socket.IO)

Le serveur utilise **Socket.IO** (et non un WebSocket brut) : il faut une bibliothèque client Socket.IO, par exemple `socket_io_client` en Flutter ou `socket.io-client` en JavaScript.

### Connexion

Le jeton d'accès est vérifié à la connexion :

```js
const socket = io('https://unibus-backend-dhhh.onrender.com', {
  auth: { token: accessToken },
  transports: ['websocket'],
});
```

Si le jeton est absent ou invalide, la connexion est refusée et le client reçoit `connect_error` avec le message `Unauthorized`.

**Expiration du jeton.** Le serveur coupe la connexion quand le jeton d'accès expire. Il émet d'abord l'événement `auth:expired`. À la réception, le client renouvelle son jeton ([§1](#renouveler-la-session)), puis se reconnecte avec le nouveau.

### Suivre un bus

```js
socket.emit('bus:subscribe', { busId }, (ack) => { /* { ok: true, busId } */ });
socket.emit('bus:unsubscribe', { busId });
```

Juste après l'abonnement, le serveur envoie la dernière position connue du bus : la carte n'a pas à attendre le prochain point GPS. Un client peut suivre jusqu'à 50 bus à la fois.

### Événements reçus

| Événement | Destinataires | Contenu |
|---|---|---|
| `bus:location` | Abonnés au bus, administrateurs | Position du bus (voir ci-dessous) |
| `trip:status` | Abonnés au bus, administrateurs | `{ tripId, busId, routeId, status, startedAt, endedAt, at, action }`. `action` indique la transition : `TRIP_STARTED`, `TRIP_PAUSED`, `TRIP_RESUMED`, `TRIP_ENDED`, `TRIP_CANCELLED` ou `TRIP_CANCELLED_RUNNING` |
| `incident:created` | Administrateurs | Incident créé |
| `incident:updated` | Administrateurs et auteur du signalement | Changement de statut d'un incident |
| `auth:expired` | Le client concerné | Jeton expiré, la connexion va être coupée |

Contenu de `bus:location` :

```json
{
  "busId": "uuid", "tripId": "uuid", "routeId": "uuid",
  "latitude": 5.3097, "longitude": -4.0127,
  "speed": 35.5, "heading": 180, "accuracy": 8,
  "recordedAt": "2026-12-11T12:30:00Z",
  "receivedAt": "2026-12-11T12:30:01Z",
  "ageSeconds": 4,
  "isStale": false,
  "staleAfterSeconds": 30
}
```

**`isStale`.** Ce champ vaut `true` quand le bus n'a envoyé aucune position depuis plus de `staleAfterSeconds` secondes (perte de réseau du chauffeur, téléphone en veille, etc.). Dans ce cas, affichez le bus grisé avec « Position il y a X min », plutôt que de le montrer comme s'il était à l'heure.

---

## 4. Notifications push (Firebase)

Le serveur envoie les notifications via **Firebase Cloud Messaging (FCM)**. Il enregistre aussi chaque notification en base, ce qui permet à l'app d'afficher un historique, même si une notification push n'est pas arrivée.

### Configuration côté app

1. Récupérez auprès du responsable du backend les fichiers du projet Firebase : `google-services.json` pour Android et `GoogleService-Info.plist` pour iOS. Ils sont propres à l'app et **ne contiennent pas** la clé privée du serveur.
2. Ajoutez le SDK Firebase Messaging, puis demandez la permission d'afficher des notifications (obligatoire sur iOS et sur Android 13 et plus).
3. Après la connexion, enregistrez le jeton FCM de l'appareil :

```http
POST /api/v1/notifications/devices
Authorization: Bearer <accessToken>

{ "token": "<jeton FCM>", "platform": "ANDROID" }
```

`platform` vaut `ANDROID`, `IOS` ou `WEB`. Appelez cette route **à chaque connexion et à chaque changement du jeton** (`onTokenRefresh`). Elle est idempotente : enregistrer deux fois le même jeton ne crée pas de doublon.

4. À la déconnexion, appelez `DELETE /api/v1/notifications/devices/<jeton>` **avant** `POST /auth/logout`. Sinon, l'appareil continue de recevoir les notifications du compte précédent.

Un compte peut avoir jusqu'à 10 appareils. Au-delà, les plus anciens sont retirés automatiquement. Le serveur supprime aussi tout seul les jetons que Firebase signale comme invalides, par exemple après une désinstallation.

### Contenu d'une notification push

Chaque notification contient un `title` et un `body`, qui s'affichent directement, ainsi qu'un champ `data` pour la navigation dans l'app. Toutes les valeurs de `data` sont des **chaînes de caractères**.

Toutes les notifications contiennent `data.type` et `data.notificationId`, l'identifiant de la notification en base pour ce destinataire. Les autres champs dépendent du déclencheur :

| Déclencheur | Destinataires | `data` |
|---|---|---|
| Un chauffeur signale un incident | Étudiants ayant la ligne en favori | `{ type: "INCIDENT", notificationId, incidentId, routeId }` |
| Un administrateur change le statut d'un incident | Auteur du signalement | `{ type: "INCIDENT", notificationId, incidentId, status }` |
| Un administrateur publie une annonce | Étudiants, chauffeurs, ou tous | `{ type: "ANNOUNCEMENT", notificationId }` |
| Un chauffeur démarre un trajet | Étudiants ayant la ligne en favori | `{ type: "TRIP_STARTED", notificationId, tripId, routeId, busId }` |
| Le bus passe à moins de 500 m d'un arrêt | Étudiants ayant l'arrêt en favori | `{ type: "BUS_APPROACHING", notificationId, tripId, routeId, busId, stopId }` |
| Un administrateur annule un trajet en cours | Étudiants ayant la ligne en favori | `{ type: "LINE_INTERRUPTED", notificationId, tripId, routeId, busId }` |

Utilisez `data.type` pour choisir l'écran à ouvrir. L'alerte `BUS_APPROACHING` n'est envoyée qu'**une fois par trajet et par arrêt**. Le type `DELAY` est déjà prévu mais n'est pas encore envoyé. Si l'app reçoit un type qu'elle ne connaît pas, elle doit ouvrir l'écran des notifications.

### Historique dans l'app

| Méthode | Route | Description |
|---|---|---|
| `GET` | `/notifications?page=1&limit=20&unreadOnly=true` | `{ items, total, unread, page, limit }` |
| `GET` | `/notifications/unread-count` | `{ unread }` pour le badge |
| `PATCH` | `/notifications/:id/read` | Marquer une notification comme lue |
| `PATCH` | `/notifications/read-all` | Tout marquer comme lu, renvoie `{ updated }` |
| `POST` | `/notifications/announcements` | Administrateur uniquement : `{ title, message, audience }`, avec `audience` parmi `STUDENT`, `DRIVER` et `ALL` |

Quand l'utilisateur appuie sur une notification push, appelez `PATCH /notifications/<data.notificationId>/read` pour la marquer comme lue. Inutile de recharger la liste.

---

## 5. Conventions de l'API

- **Format** : JSON partout. Dates en ISO 8601 et en UTC. Identifiants en UUID.
- **Pagination** : paramètres `?page=` (à partir de 1) et `?limit=` (20 par défaut, 100 au maximum).
- **Validation stricte** : un champ inconnu dans le corps d'une requête provoque une erreur `400`.
- **Erreurs** : le serveur renvoie le format standard de NestJS.

```json
{ "statusCode": 400, "message": ["password must be longer than or equal to 8 characters"], "error": "Bad Request" }
```

`message` est une **liste** pour les erreurs de validation et une **chaîne** pour les autres erreurs. Votre code doit gérer les deux cas.

| Code | Signification |
|---|---|
| `400` | Données invalides |
| `401` | Jeton absent ou expiré : renouvelez la session ([§1](#renouveler-la-session)) |
| `403` | Rôle insuffisant |
| `404` | Ressource introuvable, ou qui n'appartient pas à l'utilisateur |
| `409` | Conflit, par exemple un e-mail déjà utilisé |
| `429` | Trop de requêtes : réessayez après quelques secondes |

---

## 6. Lancer le backend en local

Prérequis : **Node.js 24.12 ou plus récent**, et Docker pour PostgreSQL/PostGIS et Redis.

```bash
npm ci
cp .env.example .env                 # puis remplissez les valeurs
npx prisma migrate deploy            # crée les tables
npx prisma db seed                   # données de démonstration
npm run start:dev                    # http://localhost:3000/api/v1, Swagger sur /docs
```

La commande `seed` crée trois comptes de démonstration : `etudiant.demo@unibus.test`, `chauffeur.demo@unibus.test` et `admin.demo@unibus.test`. Leur mot de passe est la valeur de `SEED_PASSWORD` dans `.env`.

La ligne réelle **Bingerville – Corniche** (14 arrêts) s'importe avec `npx tsx prisma/lines/bingerville-corniche.ts`. Le script peut être relancé sans créer de doublons : il met à jour les arrêts et le tracé.

Pour tester le temps réel sans l'app, des scripts sont fournis dans `scripts/` :
- `simulate-driver.js` simule un chauffeur qui envoie des positions ;
- `watch-bus.js` et `watch-incidents.js` affichent les événements Socket.IO reçus.

| Commande | Rôle |
|---|---|
| `npm test` | Tests unitaires |
| `npm run test:e2e` | Tests de bout en bout (voir ci-dessous) |
| `npm run lint` | Analyse statique (oxlint) |

Sans `FIREBASE_SERVICE_ACCOUNT_BASE64`, le serveur démarre normalement : les notifications sont enregistrées en base, mais aucune notification push n'est envoyée.

### Tests e2e

Les tests e2e démarrent l'application complète sur une vraie base PostGIS. Ils couvrent l'authentification et le cycle de vie des trajets.

Ils lisent la base dans `E2E_DATABASE_URL`, jamais dans `DATABASE_URL`, et refusent toute base qui n'est pas locale : ils créent et suppriment des données. Les migrations sont appliquées automatiquement au lancement. Chaque fichier de test crée ses propres données et les supprime à la fin. Redis et Firebase sont désactivés.

```bash
docker run -d --rm --name unibus-e2e -e POSTGRES_USER=e2e -e POSTGRES_PASSWORD=e2e \
  -e POSTGRES_DB=unibus_e2e -p 55433:5432 postgis/postgis:16-3.4

E2E_DATABASE_URL=postgresql://e2e:e2e@localhost:55433/unibus_e2e npm run test:e2e

docker stop unibus-e2e   # le conteneur est supprimé à l'arrêt
```

Sous PowerShell, définissez la variable avant de lancer la commande : `$env:E2E_DATABASE_URL = "postgresql://e2e:e2e@localhost:55433/unibus_e2e"`.
