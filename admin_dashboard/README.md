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

## 🧩 Contenu (cahier des charges §5)
- **Connexion / Création de compte** (mode démo, session `localStorage`)
- **Vue d'ensemble** : statistiques du réseau (bus, bus actifs, chauffeurs, étudiants, lignes, trajets, incidents) + activité récente
- **Supervision** : carte **Mapbox temps réel** (Abidjan) — lignes, bus animés, clic → fiche bus, états **En direct / Non actualisée / Hors ligne** (§6.4), 4 fonds **Nocturne / Clair / Satellite / Relief**, recherche, plein écran, zoom
- Sections : **Bus · Chauffeurs & étudiants · Lignes & arrêts · Trajets · Incidents**
- **Mode clair / sombre**, **responsive** (desktop / tablette / mobile)

## 🗺️ Carte
Mapbox GL JS **auto-hébergé** (`mapbox-gl.js`, `mapbox-gl.css`) — aucune dépendance CDN.
Pour que la carte fonctionne, remplace `pk.METTRE_ICI_VOTRE_TOKEN_MAPBOX_PUBLIC` dans `index.html` par ton **token public Mapbox** (`pk.`), puis restreins-le par URL. Le token n'est pas versionné ici pour raisons de sécurité ; la démo en ligne est déjà configurée.

## 📁 Fichiers
- `index.html` — l'application complète (UI + logique + carte)
- `mapbox-gl.js`, `mapbox-gl.css` — bibliothèque Mapbox GL JS (v2.15.0)
