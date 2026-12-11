# Contrats API utilisés par l'application mobile UniBus

> Ce que l'application mobile (chauffeur + étudiant) attend du backend NestJS.
> À relire et valider par le membre 1 (backend). Les points marqués **[PROPOSITION]**
> ne figurent pas tels quels dans le cahier des charges : ils comblent une ambiguïté.

Base : `/api/v1` · JSON · jeton `Authorization: Bearer <accessToken>` sauf routes publiques.
Erreurs : format NestJS standard `{ statusCode, message: string | string[], error }`.
Le message est affiché tel quel à l'utilisateur : il doit être **en français**.

## 1. Authentification (cahier 9)

| Méthode | Route | Corps | Réponse |
|---|---|---|---|
| POST | `/auth/login` (public) | `{ identifier, password }` | `AuthSession` |
| POST | `/auth/register` (public) | `{ name, email, password, studentNumber, phone? }` | `AuthSession` (rôle STUDENT forcé côté serveur) |
| POST | `/auth/refresh` (public) | `{ refreshToken }` | `{ accessToken, refreshToken }` (rotation : l'ancien refresh est révoqué) |
| POST | `/auth/logout` | `{ refreshToken }` | 204 |
| POST | `/auth/forgot-password` (public) | `{ email }` | 204, **même réponse que le compte existe ou non** |

```json
// AuthSession
{
  "accessToken": "…",
  "refreshToken": "…",
  "user": { "id": "u_1", "name": "Koffi K.", "email": "k@exemple.ci", "role": "DRIVER" }
}
```

`identifier` = e-mail **ou** identifiant (cahier 4.1). Un 401 sur une route protégée
déclenche un seul `/auth/refresh`, puis la requête est rejouée ; si le refresh échoue,
l'application déconnecte l'utilisateur.

## 2. Chauffeur

### GET `/drivers/me/assignment` **[PROPOSITION]**
Le cahier ne précise pas comment le chauffeur lit « son bus, sa ligne et son trajet ».
Cette route renvoie l'affectation courante, **déduite de la session** (le chauffeur ne
choisit jamais son bus, cahier 2.1). 404 ou `{}` si aucune affectation.

```json
{
  "driver": { "name": "Koffi K." },
  "bus": { "id": "b_7", "busNumber": "UB-07", "registrationNumber": "1234 AB 01", "capacity": 70 },
  "route": {
    "id": "r_1", "name": "Ligne 1", "startPoint": "Campus", "endPoint": "Riviera 2",
    "geometry": { "type": "LineString", "coordinates": [[-3.988, 5.346], [-3.953, 5.355]] }
  },
  "trip": { "id": "trip_001", "status": "SCHEDULED", "scheduledStart": "2026-11-28T07:30:00Z",
            "startTime": null, "endTime": null }
}
```
`trip` = trajet en cours s'il existe, sinon le prochain trajet programmé du jour, sinon `null`.

### POST `/trips/:id/start | pause | resume | end`
Sans corps. Réponse : l'objet `trip` mis à jour. Le serveur vérifie que le trajet
appartient au chauffeur connecté (403 sinon) et que la transition est permise (409 sinon) :
`SCHEDULED → IN_PROGRESS ⇄ PAUSED → COMPLETED`.

### POST `/tracking/locations` **[PROPOSITION : envoi par lot]**
Le cahier montre un point unique (6.2). L'application envoie un **lot**, pour renvoyer
la file hors ligne efficacement (1 point en direct, jusqu'à 50 au renvoi).

```json
{ "locations": [
  { "tripId": "trip_001", "latitude": 5.3097, "longitude": -4.0127,
    "speed": 35.5, "heading": 180, "accuracy": 8, "recordedAt": "2026-11-25T12:30:00.000Z" }
] }
```
- `speed` en **km/h**, `heading` en degrés (absent à l'arrêt), `accuracy` en mètres.
- **Aucun `busId` n'est envoyé** : le serveur le déduit du trajet + session (cahier 6.2).
- Le serveur doit **accepter des `recordedAt` passés** (renvoi après coupure) et
  **dédupliquer** sur `(tripId, recordedAt)`.
- Réponses : 2xx = lot accepté et retiré de la file. 4xx (hors 401/429) = lot écarté
  définitivement par l'application. 5xx / réseau = nouvelle tentative plus tard.

### POST `/incidents`
```json
{ "type": "BREAKDOWN", "description": "Crevaison", "tripId": "trip_001",
  "latitude": 5.31, "longitude": -4.01 }
```
Types : `BREAKDOWN, ACCIDENT, TRAFFIC, ROAD_BLOCKED, SECURITY, PASSENGER, OTHER`.
Signalement étudiant : `type: "PASSENGER_REPORT"`, sans trajet ni position **[PROPOSITION]**.

## 3. Étudiant

| Route | Réponse attendue |
|---|---|
| GET `/routes` | liste (ou `{ items: [...] }`) de `route` comme ci-dessus, avec `status` |
| GET `/routes/:id/stops` | `[{ id, name, latitude, longitude, stopOrder, description }]` |
| GET `/buses/active` | `[BusLocation]` dernière position connue de chaque bus en trajet |

```json
// BusLocation
{ "busId": "b_7", "busNumber": "UB-07", "tripId": "trip_001", "routeId": "r_1",
  "latitude": 5.31, "longitude": -4.01, "speed": 32.0, "heading": 90,
  "recordedAt": "2026-11-28T08:02:11Z", "tripStatus": "IN_PROGRESS" }
```

## 4. Socket.IO (cahier 6.3)

Connexion : `io(SOCKET_URL, { transports: ['websocket'], auth: { token: accessToken } })`.

| Sens | Événement | Charge utile |
|---|---|---|
| client → serveur | `bus:subscribe` | `{ routeIds: string[] }` **[PROPOSITION : par ligne]** |
| client → serveur | `bus:unsubscribe` | `{ routeIds: string[] }` |
| serveur → client | `bus:location` | `BusLocation` |
| serveur → client | `trip:status` | `{ tripId, busId, routeId, status }` |
| serveur → client | `incident:created` | `{ type, publicMessage? }` (pas de données personnelles) |
| serveur → client | `service:announcement` | `{ title, message }` |

L'application étudiante **n'émet jamais de position**. Après reconnexion, elle rejoue
ses abonnements et recharge `GET /buses/active`.

## 5. Favoris **[À DÉFINIR]**
La table `favorites` existe (cahier 8) mais aucune route n'est listée (cahier 9).
En attendant, les favoris sont stockés sur le téléphone. Proposition :
`GET /me/favorites`, `PUT /me/favorites/routes/:id`, `DELETE …`, idem pour `stops`.
