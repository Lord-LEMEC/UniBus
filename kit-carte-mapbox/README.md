# UniBus — Carte de supervision (kit à intégrer) · v1.3

La carte **Mapbox** du portail admin UniBus (https://unibus-site.vercel.app), isolée pour être intégrée dans **n'importe quel site web**, avec exactement le même rendu et les mêmes fonctions.

## ✨ Toutes les fonctionnalités

### 🌍 Carte
- **Mapbox GL JS v2.15** fourni dans le kit (`mapbox-gl.js`) : aucune dépendance CDN.
- **Globe 3D** quand on dézoome (vue de la Terre), carte normale quand on zoome sur la ville. Option `projection: 'mercator'` pour une carte toujours plate.
- **4 fonds de carte** (bouton bleu en haut à droite) : **Nocturne** (sombre), **Clair**, **Satellite** (avec noms de rues), **Relief**.
- Centrée sur **Abidjan** au départ, puis cadrée automatiquement sur les lignes et les bus.
- **Zoom** (+ / −, molette, pincement sur mobile), **Recentrer**, **Plein écran**.
- **Thème clair / sombre** automatique (suit le site ou le système) et **responsive** (ordinateur, tablette, mobile).

### 🛣️ Lignes et arrêts
- Chaque ligne a **sa couleur**, avec un halo.
- Avec `routing: true` : le tracé suit **les vraies rues** (Mapbox Directions) au lieu de traits droits entre arrêts.
- **Arrêts** affichés en points blancs cerclés de la couleur de la ligne ; leurs **noms apparaissent en zoomant**.
- **Clic sur un arrêt** : nom, lignes qui le desservent, **prochains bus avec temps d'arrivée estimé** (3 au maximum).
- **Filtres par ligne** (menu du bouton bleu) : masquer/afficher une ligne avec ses arrêts et ses bus ; chaque ligne affiche **distance · durée** du trajet.

### 🚌 Bus
- Marqueur avec le **numéro du bus** et une couleur selon l'état : **En direct** (vert), **Non actualisée** (orange, plus de 30 s sans position — cahier des charges §6.4), **Hors ligne** (gris) + **légende**.
- **Compteur** « N bus en circulation ».
- **Recherche** d'un bus par son numéro (Entrée → la carte vole jusqu'au bus et ouvre sa fiche).
- **Mode démo** (`simulate: true`) : 4 lignes et 8 bus animés ; **mode réel** (`simulate: false`) : bus mis à jour par `updateBus()` (Socket.IO, API…).

### 🚌 Cars 3D sur la carte (v1.3)
- Les bus sont dessinés **en 3D sur les routes** (même car que `car-3d-unibus-seul.html` : argent champagne, logo IUA, pare-buffle), orientés dans le sens de la marche, avec leur numéro au-dessus (cliquable).
- Bouton **3D** (à droite) : vue inclinée avec les cars 3D ↔ vue classique avec pastilles.
- Fiche du bus : bouton **« Voir le car en 3D »** → grande fenêtre avec le car qui tourne.
- Fichiers nécessaires : `unibus-car3d.js` (à charger **avant** `unibus-carte.js`) et `car-3d-unibus-seul.html` (à côté de la page).
- Options : `buses3d:false` (désactiver), `palette3d:'blanc'`, `car3dLengthPx:46`, `car3dUrl:'car-3d-unibus-seul.html'`.

### 🗂️ Fiche d'un bus (clic sur le bus)
- Ligne, **chauffeur**, **vitesse**, **état de la position**.
- **Prochain arrêt** (calculé d'après la position du bus sur le tracé) et **arrivée estimée** « ~5 min · vers 14:32 » (avec trafic quand Mapbox le connaît), mise à jour toutes les 30 s.
- Une seule fiche par bus (re-cliquer la ferme), **3 fiches maximum** à la fois (fermer avec ×), la fiche **suit le bus** quand il roule.

### 🧭 Outils d'itinéraire (utilisables seuls)
- `UniBusCarte.route()` : trajet routier, distance et durée entre des arrêts (gardé 7 jours dans le navigateur).
- `UniBusCarte.optimize()` : **meilleur ordre de passage** (départ et arrivée fixes, 12 arrêts max).
- `UniBusCarte.eta()` : temps de trajet entre deux points, avec trafic.

### 🛡️ Fiabilité
- Caméra protégée : la carte ne se « dérègle » plus (valeurs invalides) et **se répare seule** si besoin.
- Rien n'est recalculé quand la carte est cachée (onglet/section non visible) : pas d'erreurs, moins de batterie.
- Le style ne touche **que** la carte (classe `.unibus-carte`) : aucun impact sur le reste du site.

### ❓ « Chez moi la carte est plate, pas en globe »
Le globe vient de **Mapbox GL JS v2.9 ou plus** (le kit fournit la v2.15). La carte est plate si :
- le site charge **une autre version** de Mapbox (ex. v1 depuis un CDN) au lieu du `mapbox-gl.js` du kit ;
- il utilise **une autre bibliothèque** (Leaflet, MapLibre ancienne, `flutter_map` dans l'app Flutter…) : ces cartes en tuiles sont toujours plates ;
- l'option `projection: 'mercator'` est passée.
→ Utiliser les fichiers `mapbox-gl.js` / `mapbox-gl.css` **du kit** et `UniBusCarte.init()` sans changer `projection`.

## 📁 Contenu

| Fichier | Rôle |
|---|---|
| `index.html` | page de démo prête à ouvrir (bus de démonstration) |
| `carte-etudiant.html` | **la carte de l'application étudiante** : mode réel, Nocturne, 3D, jeton de l'étudiant reçu de l'app (voir `INTEGRATION-FLUTTER.md`) |
| `INTEGRATION-FLUTTER.md` | le code Flutter (web) à coller dans l'onglet Carte |
| `trajet-3d.html` | **animation** : le car 3D roule du point A au point B par les vraies rues, immeubles 3D, ciel, caméra qui suit (×1 / ×5 / ×15) |
| `exemple-api.html` | la carte branchée sur le **vrai serveur UniBus** (connexion admin, Socket.IO, cars 3D) |
| `socket.io.min.js` | Socket.IO v4.8.1 : positions des bus en temps réel |
| `LISEZ-MOI.txt` | le résumé en 1 minute |
| `unibus-carte.js` | toute la logique de la carte |
| `unibus-car3d.js` | les cars 3D dessinés sur la carte |
| `car-3d-unibus-seul.html` | le car 3D seul (fenêtre « Voir le car en 3D ») |
| `unibus-carte.css` | le style (limité à `.unibus-carte`, n'affecte pas le reste du site) |
| `mapbox-gl.js`, `mapbox-gl.css` | la bibliothèque Mapbox GL JS v2.15.0 |

## ▶️ Tester

La carte doit être **servie par un serveur** (pas en double-clic `file://`) :

```bash
npx serve .
# puis ouvrir http://localhost:3000
```

## 🧩 Intégrer dans son site (3 étapes)

Copier les 6 fichiers `mapbox-gl.*`, `unibus-carte.*`, `unibus-car3d.js` et `car-3d-unibus-seul.html` dans le site, puis :

```html
<!-- dans <head> -->
<link rel="stylesheet" href="mapbox-gl.css">
<link rel="stylesheet" href="unibus-carte.css">

<!-- là où la carte doit apparaître -->
<div id="carte-unibus"></div>

<!-- avant </body> -->
<script src="mapbox-gl.js"></script>
<script src="unibus-car3d.js"></script>
<script src="unibus-carte.js"></script>
<script>
  var carte = UniBusCarte.init('#carte-unibus', {
    token: 'pk.VOTRE_TOKEN_MAPBOX_PUBLIC'
  });
</script>
```

Police recommandée (facultatif) : **Inter** (Google Fonts).

### Options de `UniBusCarte.init(conteneur, options)`

| Option | Défaut | Description |
|---|---|---|
| `token` | — | **token public Mapbox** (`pk.…`), obligatoire |
| `style` | `'dark-v11'` | fond au démarrage : `dark-v11`, `light-v11`, `satellite-streets-v12`, `outdoors-v12` |
| `theme` | `'auto'` | `'auto'` (suit `<html data-theme>` puis le système), `'light'`, `'dark'` |
| `height` | `'74vh'` | hauteur de la carte (ex. `'600px'`) |
| `center` / `zoom` | Abidjan, `11.4` | position initiale |
| `projection` | `'globe'` | `'globe'` (globe 3D en dézoomant) ou `'mercator'` (carte plate) |
| `routing` | `false` | `true` = tracé par les routes (Mapbox Directions) au lieu de traits droits, distance/durée par ligne, prochain arrêt et **temps d'arrivée** |
| `maxPopups` | `3` | nombre max de fiches bus ouvertes en même temps |
| `toolbar` | `true` | `false` pour masquer les boutons Recentrer / Plein écran |
| `simulate` | `true` | `false` = pas de bus de démo (pour brancher les vraies données) |
| `lines` | 4 lignes d'Abidjan | `[{ id, name, color, coords:[[lng,lat],…] }]` |
| `buses` | 8 bus de démo | `[{ no, line, state, driver, … }]` |

## 🔌 Brancher le backend UniBus (lignes, arrêts, positions)

C'est exactement ce que fait le portail admin (`admin-data.js` du site). Avec un jeton d'accès (`POST /api/v1/auth/login`) :

```js
var API = 'https://unibus-backend-dhhh.onrender.com/api/v1';
var carte = UniBusCarte.init('#carte-unibus', { token: 'pk.…', simulate: false });

// 1) Lignes + arrêts : GET /routes puis GET /routes/:id/stops (le tracé est déduit des arrêts)
carte.setLines([
  { id: route.id, name: route.name, color: '#2563EB',
    stops: stops.map(s => ({ id: s.id, name: s.name, latitude: s.latitude, longitude: s.longitude, order: s.stopOrder })) }
]);

// 2) Positions : GET /tracking/buses au chargement, puis Socket.IO en direct
var socket = io('https://unibus-backend-dhhh.onrender.com', { auth: { token: accessToken } });
socket.on('bus:location', function (p) {
  carte.updateBus({ no: numeroDuBus(p.busId), lng: p.longitude, lat: p.latitude,
                    line: p.routeId, speed: p.speed, state: p.isStale ? 'stale' : 'live' });
});
```

⚠️ Le serveur limite à **60 requêtes / minute** par visiteur : préférer Socket.IO au rafraîchissement en boucle.

### Exemple générique

```js
var carte = UniBusCarte.init('#carte-unibus', { token: '...', simulate: false });

socket.on('bus:position', function (p) {
  carte.updateBus({
    no: p.numero,          // '03'
    lng: p.lng, lat: p.lat,
    line: p.ligneId,       // 'L1' (id d'une ligne)
    driver: p.chauffeur,
    speed: p.vitesse,      // km/h
    nextStop: p.prochainArret,
    state: 'live'          // 'live' | 'stale' | 'off'
  });
});
```

Avec `simulate: false`, un bus sans nouvelle position depuis **30 s** passe automatiquement en **Non actualisée** ; il revient **En direct** à la position suivante.

### Autres méthodes

```js
carte.focusBus('03');                 // centre et ouvre la fiche
carte.removeBus('03');  carte.clearBuses();
carte.closeAllPopups();               // ferme toutes les fiches ouvertes
carte.setLines(lignes);               // remplace lignes + arrêts (points blancs cliquables)
carte.setStatus('Aucun bus en circulation'); // message au centre (null pour masquer)
carte.setStyle('satellite-streets-v12');
carte.setTheme('dark');               // 'auto' | 'light' | 'dark'
carte.setLineVisible('L2', false);
carte.recenter();  carte.fullscreen();
carte.on('busclick', function (bus) { console.log(bus.no); });
carte.destroy();
carte.map;                            // l'objet mapboxgl.Map, pour aller plus loin
```

## 🔑 Token Mapbox

Le token de démo est un token **public** (`pk.…`). En production, chacun devrait utiliser **son propre token**
(compte gratuit sur https://account.mapbox.com) et le **restreindre aux URL de son site**.
Ne jamais utiliser un token secret (`sk.…`) dans une page web.

## 🧭 Itinéraires, ordre optimal et temps d'arrivée (v1.1)

Avec `routing: true` :
- les lignes suivent **les vraies rues** (Mapbox Directions) et le menu affiche **distance · durée** de chaque ligne ;
- la fiche d'un bus indique le **prochain arrêt** et l'**arrivée estimée** (avec trafic quand Mapbox le connaît), mise à jour toutes les 30 s ;
- un clic sur un **arrêt** liste les **prochains bus** avec leur temps estimé.

Outils utilisables seuls :

```js
UniBusCarte.route([[lng,lat], …], token)     // → { coords, distance (m), duration (s), legs }  (2 à 25 points)
UniBusCarte.optimize([[lng,lat], …], token)  // → { order, distance, duration }  départ/arrivée fixes (3 à 12 points)
UniBusCarte.eta([lng,lat], [lng,lat], token) // → secondes, avec trafic
```

Ces services Mapbox sont gratuits jusqu'à ~100 000 requêtes / mois. Les temps sont des **estimations**.
