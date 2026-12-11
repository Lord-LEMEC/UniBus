# CLAUDE.md · Projet UniBus

## Résumé
Application de géolocalisation et de suivi des bus universitaires en temps réel
(projet d'équipe, 4 développeurs, soutenance universitaire). Trois espaces :
**Chauffeur** et **Étudiant** (une seule app mobile Flutter, selon le rôle) et
**Administrateur** (Flutter Web séparé). Serveur central NestJS.

Source de vérité : le cahier des charges « UniBus, CDC fonctionnel et technique v1.0 »
(PDF fourni le 2026-11-28, déposé dans ce dossier : `Cahier_des_charges_UniBus.pdf`).

## Périmètre d'Elisé dans ce dépôt
Front-end de la partie utilisateur, **priorité au chauffeur** : `code/mobile_app/`.
Backend (membre 1) et tableau de bord admin (membre 4) : hors périmètre pour l'instant.

## Stack imposée (cahier 3.1)
- Mobile : Flutter 3.47, Dart 3.13, Riverpod 3, GoRouter 18, Dio, socket_io_client,
  Geolocator 14, flutter_map 8 + latlong2, Flutter Secure Storage.
  Firebase Cloud Messaging : prévu, pas encore branché (fichiers Firebase requis).
- Backend attendu : NestJS, Prisma, PostgreSQL + PostGIS, Redis, Socket.IO, JWT, Argon2id.

## Arborescence
```
projects/unibus/
├── CLAUDE.md · PROGRESS.md · DECISIONS.md · NEXT_SESSION.md
├── Cahier_des_charges_UniBus.pdf
├── claude-design/                         # dossiers par lot pour Claude Design (D-24)
├── documentation/CONTRATS_API_MOBILE.md   # ce que le mobile attend du backend
└── code/mobile_app/                       # app Flutter chauffeur + étudiant
```

## Conventions
- Code et interface en français (identifiants Dart en anglais).
- Thème centralisé dans `lib/core/theme/app_theme.dart` : pas de couleur en dur ailleurs
  (exceptions : blanc/transparent).
- Aucun secret dans le code : URLs via `--dart-define`.
- Mode démo (`DEMO=true`) : données fictives isolées dans `services/demo/`, bandeau visible.
- Règles du cahier à ne jamais casser :
  - le client n'envoie jamais de `busId` : le serveur le déduit du trajet + session ;
  - une position ancienne n'est jamais affichée « en direct » (seuil 30 s) ;
  - l'app étudiante n'émet jamais de position ;
  - pas de bouton décoratif ni de fonctionnalité simulée hors mode démo.

## Commandes
```bash
cd code/mobile_app
flutter analyze && flutter test
flutter run --dart-define=DEMO=true
```
