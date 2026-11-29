# UnivBus — Dashboard Administrateur (Membre 4)

Portail d'administration web de **UnivBus**, développé en **Flutter Web**.
Il permet de superviser le réseau de bus universitaires en temps réel et de
gérer l'ensemble des ressources (bus, utilisateurs, lignes, arrêts, trajets,
incidents).

> État actuel : **interface complète alimentée par des données de démonstration**
> (`lib/demo/demo_data.dart`). Le branchement sur l'API REST et Socket.IO du
> backend (Membre 1) est prévu dans une étape suivante.

## Fonctionnalités

- **Connexion** administrateur + protection des routes.
- **Tableau de bord** : statistiques du réseau (bus, bus actifs, chauffeurs,
  étudiants, lignes, trajets, incidents) + carte temps réel des bus.
- **Bus** : liste, recherche, filtres, ajout / modification / désactivation.
- **Utilisateurs** : gestion des chauffeurs et des étudiants (CRUD).
- **Lignes & arrêts** : création de lignes avec itinéraire ordonné.
- **Trajets** : affectation ligne + bus + chauffeur, gestion des statuts.
- **Supervision** : carte des bus en circulation (fraîcheur GPS) + traitement
  des incidents (Nouveau / En cours / Résolu).

## Stack

Flutter Web · Riverpod (état) · GoRouter (navigation) · flutter_map +
latlong2 (cartographie OpenStreetMap) · intl (dates FR).

Le système de design (couleurs, police Inter, cartes arrondies) reprend
celui de l'application mobile de l'équipe, pour une cohérence visuelle totale.

## Lancer le projet

Prérequis : Flutter 3.27 ou plus récent.

```bash
cd admin_dashboard
flutter pub get
flutter run -d chrome
```

En production, fournir une URL de tuiles cartographiques et l'URL de l'API via
`--dart-define` :

```bash
flutter run -d chrome \
  --dart-define=API_BASE_URL=https://api.exemple/api/v1 \
  --dart-define=TILE_URL=https://votre-fournisseur/{z}/{x}/{y}.png
```

## Structure

```
lib/
  main.dart
  core/
    config/app_config.dart     URL API et tuiles, centre de carte, seuils GPS
    theme/                     palette et theme (repris de l'equipe)
    router/app_router.dart     GoRouter + redirection connexion
    widgets/                   composants partages + carte temps reel
  models/                      bus, bus_line, bus_stop, app_user, trip, incident
  providers/providers.dart     Riverpod : auth, donnees, statistiques
  demo/demo_data.dart          DONNEES FICTIVES (a remplacer par l'API)
  features/
    authentication/            ecran de connexion
    dashboard/                 ossature (barre laterale + en-tete) + tableau de bord
    buses/ users/ lines/ trips/ supervision/
test/                          tests unitaires + test de navigation
```

## A faire (prochaines etapes)

- Brancher l'API REST `/api/v1` et les evenements Socket.IO du backend.
- Authentification reelle (`/auth/login`, stockage securise du token).
- Docker + Nginx pour le deploiement.
