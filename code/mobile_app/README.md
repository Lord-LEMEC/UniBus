# UniBus · application mobile (chauffeur + étudiant)

Application Flutter unique : après connexion, l'espace affiché dépend du rôle
(`DRIVER` → espace chauffeur, `STUDENT` → espace étudiant, `ADMIN` → renvoi vers le web).

## Lancer

```bash
flutter pub get

# 1. Mode démonstration (aucun backend, données fictives signalées par un bandeau)
flutter run --dart-define=DEMO=true
#    Comptes : chauffeur@demo.unibus / etudiant@demo.unibus, mot de passe demo1234
#    (boutons de connexion rapide sur l'écran de connexion)

# 2. Avec le backend NestJS (émulateur Android : 10.0.2.2 = le PC)
flutter run --dart-define=API_URL=http://10.0.2.2:3000/api/v1 \
            --dart-define=SOCKET_URL=http://10.0.2.2:3000

# 3. Vrai téléphone sur le même Wi-Fi que le PC (remplacer par l'IP du PC)
flutter run --dart-define=API_URL=http://192.168.1.20:3000/api/v1 \
            --dart-define=SOCKET_URL=http://192.168.1.20:3000
```

En production : URLs en `https://` et `wss://` uniquement (le HTTP en clair n'est
autorisé que dans les builds debug, voir `android/app/src/debug/AndroidManifest.xml`).

## Tests

```bash
flutter analyze
flutter test
```

## Organisation (`lib/`)

| Dossier | Rôle |
|---|---|
| `core/config` | `Env` : URLs, mode démo, seuils (30 s, fréquences GPS, taille de file) |
| `core/network` | client Dio (jeton, renouvellement), erreurs lisibles |
| `core/storage` | session chiffrée (Flutter Secure Storage) |
| `core/router` | GoRouter + redirection par rôle |
| `core/utils` | géométrie le long du tracé, formats de date/distance |
| `models` | utilisateur, bus, ligne, arrêt, trajet, point GPS, position diffusée, incident |
| `services` | dépôts API, Socket.IO, GPS (Geolocator), file hors ligne, `demo/` |
| `providers` | injection Riverpod, session, connectivité |
| `features/authentication` | démarrage, connexion, inscription étudiant, mot de passe oublié |
| `features/chauffeur` | tableau de bord, trajet, suivi GPS, incident |
| `features/passager` | carte temps réel, fiche bus, ETA, lignes, favoris, profil |

Contrats attendus du backend : [`../../documentation/CONTRATS_API_MOBILE.md`](../../documentation/CONTRATS_API_MOBILE.md).
