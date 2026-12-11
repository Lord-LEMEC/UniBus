# Mettre LA carte UniBus (approuvée) dans l'application étudiante Flutter

Objectif : remplacer l'ancienne carte (`flutter_map`) de l'onglet **Carte** par **la carte UniBus officielle** — exactement la même que le portail admin : globe 3D, style Nocturne, cars 3D gris argenté (logo IUA), lignes par les rues, arrêts, prochain arrêt et temps d'arrivée.

> Version **web** (Vercel) : intégration directe ci-dessous.
> Version **Android/iOS** : garder l'ancienne carte pour l'instant (une WebView serait lourde) ; plus tard, SDK natif `mapbox_maps_flutter` en reprenant le même style.

## 1. Copier les fichiers

Copier **tout le dossier `unibus-carte`** du zip dans le dossier `web/` de l'application Flutter, renommé `carte` :

```
mon_app/
└── web/
    ├── index.html          (celui de Flutter, ne pas toucher)
    └── carte/              ← le contenu du zip
        ├── carte-etudiant.html   ← la page à afficher dans l'onglet Carte
        ├── unibus-carte.js / .css
        ├── unibus-car3d.js
        ├── car-3d-unibus-seul.html
        ├── mapbox-gl.js / .css
        └── socket.io.min.js
```

Flutter recopie `web/carte/` tel quel dans `build/web/carte/` → la carte est servie à `/carte/carte-etudiant.html`.

## 2. Le widget Flutter (web)

Dépendance : `web: ^1.0.0` dans `pubspec.yaml` (Flutter ≥ 3.22).

```dart
// lib/widgets/carte_unibus_web.dart  (à n'utiliser que sur le web : kIsWeb)
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// La carte UniBus officielle (même carte que le portail admin).
/// [accessToken] = jeton de l'étudiant connecté (réponse de POST /api/v1/auth/login).
class CarteUniBus extends StatefulWidget {
  const CarteUniBus({super.key, required this.accessToken});
  final String accessToken;
  @override
  State<CarteUniBus> createState() => _CarteUniBusState();
}

class _CarteUniBusState extends State<CarteUniBus> {
  static int _compteur = 0;
  late final String _viewType = 'unibus-carte-${_compteur++}';
  late final web.HTMLIFrameElement _iframe;

  @override
  void initState() {
    super.initState();
    _iframe = web.HTMLIFrameElement()
      ..src = 'carte/carte-etudiant.html'
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..allow = 'fullscreen';
    // La carte envoie « unibus-carte-prete » quand elle est chargée → on lui donne le jeton.
    _iframe.onload = ((web.Event _) => _envoyerJeton()).toJS;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _iframe);
  }

  @override
  void didUpdateWidget(CarteUniBus old) {
    super.didUpdateWidget(old);
    if (old.accessToken != widget.accessToken) _envoyerJeton(); // jeton renouvelé
  }

  void _envoyerJeton() {
    _iframe.contentWindow?.postMessage(
      {'type': 'unibus-session', 'accessToken': widget.accessToken}.jsify(),
      '*'.toJS,
    );
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
```

Dans l'onglet Carte :

```dart
body: kIsWeb
    ? CarteUniBus(accessToken: session.accessToken)   // la carte officielle
    : const AncienneCarte(),                          // mobile : inchangé pour l'instant
```

⚠️ Penser à renvoyer le nouveau jeton quand il est renouvelé (`/auth/refresh`, il expire au bout de 15 min) : il suffit de reconstruire `CarteUniBus` avec le nouveau `accessToken`.

## 3. À vérifier

- **Mode réel** : la page est en `simulate:false` → **aucun bus de démonstration**. (Pour tester sans serveur : `carte/carte-etudiant.html?demo=1`.)
- **CORS** : le responsable du backend doit ajouter le domaine de l'app (ex. `https://unibus-pink.vercel.app`) dans `CORS_ORIGINS`, sinon la carte ne reçoit pas les données.
- **Temps réel** : la page s'abonne d'elle-même à chaque bus (`bus:subscribe`), car un compte étudiant ne reçoit pas toutes les positions automatiquement.
- **GitHub** : `carte-etudiant.html` contient le token **public** Mapbox. GitHub peut refuser le push (« push protection ») : dans ce cas, remplacer le token par `pk.METTRE_ICI_VOTRE_TOKEN_MAPBOX_PUBLIC` dans le dépôt et garder le vrai pour le déploiement Vercel.
