# PROGRESS.md
> Dernière mise à jour : 2026-12-05

## État global
Front-end mobile (chauffeur en priorité + étudiant) codé et testé, utilisable en mode
démo sans backend. Reste à le brancher sur le vrai backend NestJS et à valider la chaîne
« téléphone chauffeur → GPS → backend → Socket.IO → carte étudiant » sur un vrai téléphone
(priorité absolue du cahier, 18.2).

## Fait
- [x] Projet Flutter `code/mobile_app` (Android + iOS), paquets imposés par le cahier
- [x] Socle : thème UniBus (bleu, clair + sombre), `Env` par `--dart-define`, client Dio
      avec renouvellement de jeton, session chiffrée, erreurs en français
- [x] Authentification : démarrage, connexion e-mail/identifiant, inscription étudiant
      (consentement données), mot de passe oublié (message neutre), redirection par rôle
- [x] **Chauffeur** : tableau de bord (nom, bus, ligne, destination, état du trajet,
      état GPS, réseau, file d'envoi), démarrer / suspendre / reprendre / terminer avec
      confirmation, suivi GPS adaptatif 4 s / 12 s, service Android au premier plan,
      file hors ligne persistée (limite 1000, dédup, renvoi par lots), reprise auto du
      suivi après relancement, mini-carte suivie, signalement d'incident avec position,
      déconnexion bloquée pendant un trajet
- [x] **Étudiant** : carte temps réel (lignes colorées, arrêts, bus orientés),
      fraîcheur explicite (direct / non actualisée + heure / indisponible), fiche bus
      (prochain arrêt, distance, ETA, vitesse, dernière actualisation), fiche arrêt,
      lignes, détail de ligne (frise des arrêts + ETA), favoris, profil, signalement,
      annonces et incidents en direct, ma position (locale uniquement)
- [x] Mode démo isolé (`DEMO=true`) avec bandeau « données fictives »
- [x] Permissions Android/iOS ; HTTP en clair limité aux builds debug
- [x] 21 tests verts (file hors ligne, contrat JSON GPS, ETA, fraîcheur ;
      redirections par rôle, panneau de trajet chauffeur),
      `flutter analyze` sans aucun problème
- [x] Contrats API attendus du backend : `documentation/CONTRATS_API_MOBILE.md`

- [x] APK debug compilée en mode démo
      (`code/mobile_app/build/app/outputs/flutter-apk/app-debug.apk`)

- [x] Version web (mode démo) ajoutée pour Elisé, qui a un iPhone (un APK ne s'installe pas
      sur iOS ; une version iOS native exige un Mac + Xcode). Publiée le 2026-11-28 en
      déploiement Vercel temporaire, puis réclamé par Elisé sur son compte (équipe
      acme-a84f, projet sans nom `prj_UWmo…`) : https://swift-magenta-szcyfes.tmp.now
      (répond 200). Les URL *.vercel.app de ce déploiement sont protégées (302 vers
      connexion). À faire : renommer le projet « unibus » dans Vercel. Republier : `flutter build web --release
      --dart-define=DEMO=true` puis `npx vercel deploy --temporary` dans `build/web`
      (ou `vercel login` pour un lien durable).

- [x] 2026-11-30 · Refonte espace étudiant : accueil « Mon car » (profil, ticket avec car
      3D animé, ETA vers son arrêt, compteurs, arrêts favoris), choix de sa ligne, bouton
      « Où est mon car ? » qui vole jusqu'au car sur la carte et ouvre sa fiche
- [x] 2026-11-30 · Espace chauffeur simplifié : plus d'animation décorative, aplats
- [x] 2026-11-30 · Rendu vérifié par captures automatiques (Chrome sans fenêtre),
      voir `documentation/captures/` ; 4 défauts corrigés (car décentré, texte peint
      flou, annonce illisible, bouton inaccessible au lecteur d'écran)

- [x] 2026-11-30 · Version web republiée dans le projet Vercel `unibus` :
      **https://unibus-pink.vercel.app** (vérifié : 200, `.env.local` et `.vercel/` non
      exposés). Republier : `flutter build web --release --dart-define=DEMO=true`, puis
      dans `build/web` : `npx vercel link --yes --project unibus` et
      `npx vercel deploy --prod --yes` (le build efface le lien), puis supprimer le
      `.env.local` créé par la CLI. L'ancien lien temporaire peut être supprimé.

- [x] 2026-11-30 · Espace étudiant refait « Abidjan la nuit » : carte bleu nuit (comme
      l'image de référence d'Elisé), verre liquide, cars vus du dessus avec bulle
      d'attente, panneau du bas à tirer + fiche car + mode suivi, barre d'onglets
      flottante, accueil posé sur la ville de nuit ; republié sur unibus-pink.vercel.app

- [x] 2026-11-30 · Accueil étudiant style Awwwards : vrai car 3D 360° sur plateau
      (inertie, défilement), titre géant, prénom cinétique, minutes roulantes, bandeau
      défilant, carrousel « Le réseau » avec un car 3D par ligne, transition circulaire ;
      accent blanc au lieu du doré ; republié sur unibus-pink.vercel.app

## En cours
- [x] 2026-12-05 · **Carte Mapbox de l'équipe dans l'onglet Carte (version web)** :
      kit v1.3 copié dans `code/mobile_app/web/carte/`, widget `lib/widgets/carte_unibus.dart`
      (iframe sur le web, rien ailleurs par import conditionnel), écran
      `lib/features/passager/web_map_screen.dart` branché avec `kIsWeb` dans `passenger_shell.dart`.
      Carte seule en plein écran + carte d'annonce de l'administration ; Android/iOS
      gardent flutter_map (`map_screen.dart` inchangé, 48 tests verts).
      Vérifié dans Chrome (build release démo) : 8 cars 3D, lignes par les rues, légende et
      zoom au-dessus de la barre d'onglets, aucune erreur console.
- [x] 2026-12-05 · Démo republiée sur https://unibus-pink.vercel.app avec la carte Mapbox
      (vérifiée en ligne : 8 cars, 7 en circulation)
- [x] 2026-12-11 · **Relecture + correctifs de fiabilité (D-38)** : socket qui se
      reconnecte avec un jeton neuf, pas de déconnexion sur panne serveur, GPS arrêté à la
      déconnexion, file hors ligne point par point (direct en premier), fraîcheur selon
      l'horloge du serveur, annonces via `GET /notifications`, couleurs centralisées.
      61 tests verts (13 nouveaux dans `test/robustness_test.dart`).
- [ ] Valider sur téléphone : carte étudiante ouverte plus de 15 min, les cars restent en direct
- [ ] Demander au membre 1 d'ajouter `https://unibus-pink.vercel.app` à `CORS_ORIGINS`
      (sinon la carte en mode réel ne reçoit pas les données)
- (l'APK n'a pas encore été installée ni essayée sur un téléphone)

## À faire (priorisé)
- [x] 2026-11-30 · Photos réelles du car reçues : car 3D habillé des vraies photos
      (accueil, carrousel des lignes) et marqueur de carte remplacé par le car réel
      orienté selon son cap (D-19). Plaques floutées. Vérifié sur captures, analyse
      propre, 12 tests OK, republié sur https://unibus-pink.vercel.app.
- [x] 2026-11-30 · Position de l'étudiant (« vous êtes ici ») : auto à la 1re ouverture
      de la carte, suivi continu, second essai approximatif si le GPS tarde (8 s ne
      suffisaient pas sur iPhone en intérieur), messages clairs (refus, GPS coupé,
      introuvable), point dessiné au-dessus des cars. Avant : seulement via le bouton,
      échec silencieux.
- [x] 2026-11-30 · Carte complète : pays, villes, communes, quartiers, rues et lieux
      autour de soi (OSM recoloré nuit, D-20). Vérifié sur captures, republié.
- [x] 2026-11-30 · « Autour de moi » (D-21) : arrêt le plus proche, lieux réels par
      catégorie (21 pharmacies trouvées autour de l'université), fiche du lieu,
      itinéraire à pied réel en pointillés, recherche « Où allez-vous ? », cercle de
      précision. Vérifié sur captures, analyse propre, 12 tests OK, republié.
- [x] 2026-12-01 · Refonte visuelle étudiant « signalétique de gare routière IUA »
      (D-22) pour ne plus ressembler à une appli générée : couleurs de la livrée du
      car, typo de signalétique, billet, tableau des départs, carte façon plan de
      transport. Vérifié sur captures, analyse propre, 12 tests OK, republié.
- [x] 2026-12-01 · Refonte D-22 ANNULÉE à la demande d'Elisé : retour à l'ancien modèle
      (verre liquide, « MON CAR »), carte complète et « Autour de moi » conservées.
      Analyse propre, 12 tests OK, republié.
- [x] 2026-12-01 · Lot chauffeur : liquid glass « plein jour » (D-23), démo web du
      trajet réparée, bouton « Suspendre » entier. Analyse propre, 12 tests OK, republié.
- [x] 2026-12-01 · 7 dossiers pour Claude Design dans `claude-design/` (D-24), avec zip.
- [x] 2026-12-01 · Kit initial de Claude Design reçu (reproduction de l'existant, rien à intégrer)
- [x] 2026-12-01 · Maquette du lot 03 (chauffeur) intégrée (D-25). Vérifié sur captures,
      analyse propre, 12 tests OK, republié.
- [x] 2026-12-01 · Maquette du lot 04 (accueil étudiant) intégrée (D-26). Vérifié sur
      captures, analyse propre, 12 tests OK, republié.
- [x] 2026-12-02 · Maquette du lot 05 (carte en temps réel) intégrée (D-27). Vérifié sur
      captures, analyse propre, 12 tests OK, republié.
- [x] 2026-12-02 · Accueil étudiant : la carte de fond (décalée au défilement) débordait
      vers le haut et recouvrait le bandeau « MODE DÉMO » ; découpée (signalé par Elisé).
- [x] 2026-12-02 · Maquette du lot 06 (autour de moi) intégrée (D-28) : accueil du panneau
      (recherche, arrêt le plus proche, catégories, le plus proche de chacune), liste
      d'une catégorie triée par temps à pied réel, fiche d'un lieu, itinéraire, recherche
      « Où allez-vous ? » (récents, résultats, aucun résultat), états chargement, service
      indisponible, vol d'oiseau, lieu lointain. Vérifié sur captures avec les vraies
      données OSM, analyse propre, 12 tests OK. Republié sur https://unibus-pink.vercel.app
      (vérifié : 200, nouveau code servi, `.env.local` et `.vercel/` en 404).
- [x] 2026-12-02 · Passage « Démarrer le trajet » vérifié sur captures (confirmation
      comprise) ; confirmations chauffeur rendues lisibles au lecteur d'écran (D-29)
- [x] 2026-12-02 · Tests de widgets : redirections par rôle (6) et panneau de trajet
      chauffeur (3). Analyse propre, 21 tests OK. Republié sur https://unibus-pink.vercel.app.
- [x] 2026-12-02 · Car 3D refait en vrai maillage (D-30) : plus de parties déformées ni
      qui dépassent ; forme arrondie, pare-brise incliné, roues en volume, rétroviseurs,
      reflets, phares, reflet au sol. Vérifié sur captures (4 angles + marqueurs de carte),
      analyse propre, 21 tests OK. Republié sur https://unibus-pink.vercel.app.
- [x] 2026-12-02 · Car 3D corrigé (capture d'Elisé) : volet qui sortait de l'arrière et
      taches blanches flottantes (caméra mal placée dans le moteur, D-30). Vérifié sur
      24 angles et dans l'app web, 21 tests OK. Republié sur https://unibus-pink.vercel.app.
- [x] 2026-12-02 · Bandeau défilant incliné de l'accueil étudiant (« RÉSEAU EN DIRECT ·
      UB-12 · LIGNE 1… ») retiré à la demande d'Elisé, avec le composant `Marquee`
      devenu inutile. Vérifié sur capture, analyse propre, 21 tests OK. Republié.
- [x] D-31 : fonds de carte Mapbox du kit « Carte de supervision » sur les cinq cartes
      (Nocturne, Clair, Satellite, Relief), bouton « Fond de carte » + légende des états.
      Vérifié sur captures (4 fonds étudiant, fond chauffeur), analyse propre, 21 tests OK.
      Republié le 2026-12-02 sur https://unibus-pink.vercel.app (même empreinte en local
      et en ligne, `.env.local` et `.vercel/` en 404). Build : ajouter
      `--dart-define-from-file=mapbox.local.json`.
- [x] D-32 : espace chauffeur en bleu nuit et verre liquide, comme l'espace étudiant.
      Vérifié sur captures (accueil, confirmation, trajet en cours, incident),
      analyse propre, 21 tests OK. Republié le 2026-12-03 sur https://unibus-pink.vercel.app
      (même empreinte en local et en ligne, .env.local et .vercel/ en 404).
- [x] Barre d'angle du car 3D (« 34° Avant » et vues Avant/Droit/Arrière/Gauche)
      retirée de l'accueil à la demande d'Elisé ; le car tourne toujours au doigt.
      21 tests OK. Republié le 2026-12-03 sur https://unibus-pink.vercel.app.
- [x] En-tête de connexion en verre liquide : logo et nom « UniBus » dans une capsule de
      verre, pastille du bus en verre, halos lumineux derrière. 21 tests OK.
      Republié le 2026-12-03 sur https://unibus-pink.vercel.app.
- [x] D-33 : app branchée sur le backend réel (Render) : connexion, lignes, arrêts,
      tracé, affectation chauffeur, actions de trajet, GPS, positions des bus,
      temps réel, incidents. Essai réel étudiant + chauffeur OK, 27 tests OK.
      Blocage CORS contourné par un relais Vercel (essai en ligne OK, navigateur normal).
      Publié le 2026-12-04 sur https://unibus-reel.vercel.app (unibus-pink reste en démo).
- [x] D-34 : connexion et inscription d'après les croquis d'Elisé (lot 02 sans
      Claude Design) : `road_stage.dart`. Ordinateur : route qui se dessine, car réel
      qui apporte la carte en verre, repasse toutes les 5 s, repart en marche arrière
      avec la carte après une connexion réussie. Téléphone : séparation en route
      ondulée, car miniature toutes les 10 s. Carte du profil personnalisable
      (verre liquide, simple, 6 palettes), gardée par compte (`profile_card.dart`).
      40 tests OK, analyse propre. Publié le 2026-12-04 sur https://unibus-pink.vercel.app
      (« publie » d'Elisé) ; captures et retouches encore à faire. unibus-reel non republié.
- [x] D-35 : « Autour de moi » retiré de la carte (demande d'Elisé, capture d'un panneau
      du bas tout gris sur grand écran). Restent : cars, lignes, arrêts (fiche + itinéraire
      à pied), ma position, annonces. `test/passenger_map_test.dart` : carte en démo,
      390 et 1920 px, localisation refusée ou accordée, sans erreur. 44 tests OK.
      Publié le 2026-12-04 sur https://unibus-pink.vercel.app (« publie » d'Elisé).
- [x] Carte : les 5 commandes (fond de carte, ma position, zoom +/−, actualiser) rangées
      derrière un bouton « ⋮ » (`MapToolsDial`, fermé par défaut, cascade à l'ouverture).
      Demande d'Elisé pour dégager la carte. 45 tests OK. Publiée le 2026-12-04 sur unibus-pink.vercel.app (vérifiée en ligne).
- [x] Lignes et Profil : même fond que Mon car (la ville de nuit). `_CityBackdrop` devenu
      `CityBackdrop` (parallaxe optionnelle), posé une seule fois dans `PassengerShell`
      derrière ces deux onglets (pas une carte par écran). Test ajouté. 46 tests OK.
      Publié le 2026-12-05 sur unibus-pink.vercel.app (vérifié en ligne).
- [x] Carte : bouton « ⋮ » déplacé en bas à droite, posé au-dessus du panneau « Cars en
      route » (il le suit quand on le tire, s'efface si le panneau dépasse 45 %). Les
      commandes sortent vers le haut (`MapToolsDial(upward: true)`). L'annonce laisse
      72 px à droite pour ne pas le couvrir. 47 tests OK. Publié le 2026-12-05 (vérifié en ligne).
- [x] Page d'une ligne (Ligne 1, 2, 3...) : même décor que Mon car (`_OnCity` dans
      `line_detail_screen.dart`, Scaffold et barre du haut transparents), aussi sur
      « Ligne introuvable ». Test ajouté. 48 tests OK. Publié le 2026-12-05 (version en ligne identique au build).
- [x] `partage/car-3d-unibus.html` (226 Ko, autonome, hors ligne) : le car 3D de « Mon car »
      à envoyer à un membre de l'équipe. Port WebGL fidèle de `bus_3d.dart` (même maillage,
      4 photos intégrées, éclairage, plateau, reflet, phares), vues rapides, couleurs des
      lignes, rotation auto, capture PNG. Vérifié dans Chrome (1280 et 390 px, aucune erreur).
      À régénérer si `bus_3d.dart` ou les photos changent.
- [x] `partage/car-3d-unibus-seul.html` (215 Ko) : le car 3D seul, à intégrer dans une autre
      page (iframe). Fond transparent, remplit son conteneur, rotation auto et au doigt.
      Options d'adresse : rotation, angle, couleur, ombre, gestes. Testé dans une page hôte.
- [x] Lignes et Profil refaits pour un rendu professionnel (demande d'Elisé, livraison
      entreprise), verre liquide gardé. Nouveau `student_layout.dart` : largeur de lecture
      max 1120 px, en-tête éditorial (surtitre, titre Unbounded, résumé, filet), `GlassGroup`
      et `GlassRow` (réglages groupés), `LiveDot`. Lignes : grille 1/2/3 colonnes de
      `LineCard` (badge numéroté, frise Départ/Terminus, cars en direct, arrêts, Voir).
      Profil : 2 colonnes dès 860 px (Ma carte + Apparence / Assistance, Confidentialité,
      Session), sélecteur segmenté + teintes, déconnexion en rangée rouge. Vérifié sur
      captures 1440 et 390 px. 48 tests OK. Publié le 2026-12-05 (version en ligne identique au build).
- Piège : le premier `flutter build web` après `flutter test` sort un dossier incomplet
  (et `flutter test` abîme aussi un `build/web` déjà compilé : `carte/` vidé, favicon et
  manifest perdus → 404 sur la carte en ligne le 2026-12-05). AVANT chaque déploiement :
  compiler (deux fois si besoin) puis vérifier que `build/web/carte/` contient 8 fichiers
  et que `favicon.png`, `manifest.json`, `flutter_service_worker.js` sont là
  (pas de favicon, manifest ni AssetManifest). Relancer la construction une fois.
- [ ] Captures de D-34 (ordinateur 1440 × 900, téléphone 390 × 844) puis retouches
- [ ] Lot suivant dans Claude Design : 07 (lignes, favoris, profil)
- [ ] Fournisseur de tuiles, géocodage et itinéraires avec clé avant une vraie mise en service (D-20, D-21)
- [ ] Photo bien de face du flanc côté porte (aujourd'hui : miroir du flanc gauche)
- [ ] Faire valider `CONTRATS_API_MOBILE.md` par le membre backend (4 points [PROPOSITION])
- [ ] Tester la chaîne complète sur un vrai téléphone Android (backend branché, D-33)
- [ ] Essais terrain : ajuster fréquences GPS, seuil de précision, consommation batterie
- [ ] Firebase Cloud Messaging (notifications d'approche, retards, annonces app fermée)
- [ ] Synchroniser les favoris avec le serveur quand l'API existera
- [ ] Embarquer la police dans `assets/`, icône et écran de lancement UniBus

## Décisions clés prises (voir DECISIONS.md pour détails)
- Une app mobile pour deux rôles, mode démo isolé derrière des interfaces
- Toute position passe par une file locale persistée, envoyée en HTTP par lots
- Service au premier plan, sans permission de localisation « toujours »
- ETA calculée sur le téléphone le long du tracé, désactivée si données invalides

## Pièges rencontrés et solutions
- Car 3D « Mon car » sur le web : le reflet au sol (dessiné à l'envers puis effacé par un
  dégradé `dstIn`) laissait voir le toit inversé, détaché sous le plateau → reflet découpé
  à la zone du dégradé (`clipRect` dans `_reflection`, `bus_3d.dart`). Corrigé, vérifié
  et republié sur Vercel le 2026-12-05.
- Flutter web + iframe (`HtmlElementView`) : l'iframe capte les clics des widgets posés
  dessus (barre d'onglets bloquée sur la carte) → paquet officiel `pointer_interceptor`
  autour de la barre d'onglets (`passenger_shell.dart`) et de la carte d'annonce
  (`web_map_screen.dart`). Corrigé, vérifié et republié sur Vercel le 2026-12-05.
- Serveur qui réécrit `page.html` en `page` (npx serve, possible sur Vercel) : les
  paramètres `?…` sont perdus → la carte reçoit ses réglages après le `#`
  (`#demo=1&t=pk…&bas=92`), gardé par les redirections et jamais envoyé au serveur
- Tuiles CARTO dark : « API KEY REQUIRED » depuis 2026 → Esri Dark Gray + matrice
- Texte peint dans un plan isométrique (police < 1 px) mal rendu → composer en grand
  puis réduire le canevas (`_text` dans `bus_3d.dart`)
- Bouton personnalisé avec seulement onTapDown/onTapUp : invisible pour le lecteur
  d'écran → l'action passe par `onTap`
- Captures automatiques : activer l'arbre d'accessibilité Flutter
  (`flt-semantics-placeholder`) puis cliquer le nœud le plus précis, pas le parent
- `GoogleFonts.plusJakartaSansTextTheme()` refusé par l'analyseur (Flutter 3.47) →
  `fontFamily: GoogleFonts.plusJakartaSans().fontFamily` dans `ThemeData`
- Rejouer une requête avec le même Dio dans un `QueuedInterceptorsWrapper` peut bloquer →
  rejeu avec le client de renouvellement séparé
- Build Android : « sdkmanager did not install NDK 28.2 » → aucun NDK sur le PC.
  `sdkmanager` est devenu un alias de la nouvelle CLI `android` qui refuse `ndk;x` :
  installer avec `android.exe sdk install "ndk/28.2.13676358"` (2,1 Go, fait le 2026-11-28)
- Les longs heredocs bash échouent dans ce terminal → écrire les fichiers avec l'outil Write
- `Semantics(excludeSemantics: true)` autour d'un GestureDetector masque aussi le toucher
  pour le lecteur d'écran → passer `onTap` au `Semantics` lui-même
- Retirer un enfant d'un `Stack` avant le panneau du bas le recrée (panneau en double) →
  clé stable (`ValueKey('panneau-du-bas')`) sur le `Positioned.fill` du panneau
- Overpass (lieux OSM) : serveurs publics saturés (502/504) le 2026-12-02 → Nominatim
  + table OSRM (`routed-foot/table`) pour les temps à pied d'une liste
- Captures de la maquette Claude Design : capturer la toile entière (2600 px) puis
  découper chaque `[data-screen-label]` ; les paramètres `?row=&item=` décalent tout
- `flutter build web` juste après une modification du code (Windows) : build parfois
  incomplet (404 sur `favicon.png`, `manifest.json`, `AssetManifest.bin.json`) ; la
  compilation suivante est complète → vérifier ces trois fichiers avant de publier
- Tests de widgets du chauffeur : surcharger `locationServiceProvider` (faux GPS),
  `onlineProvider`, `sharedPreferencesProvider` et `authControllerProvider` ; démonter
  l'arbre en fin de test pour libérer les minuteries du suivi
- Republication Vercel : le mode automatique la bloque sans accord explicite d'Elisé ;
  après `vercel link`, supprimer `build/web/.vercel` et `build/web/.env.local`

## Notes importantes pour la prochaine session
- **Carte Mapbox (2026-12-05)** : token Mapbox public rangé dans `secrets/api-keys.md`
  (`MAPBOX_PUBLIC_TOKEN`, finit par ...LVRw). Dans le kit, il est remplacé par
  `pk.METTRE_ICI_VOTRE_TOKEN_MAPBOX_PUBLIC` : à injecter au build Vercel, jamais commité.
  Points à trancher : en mode `DEMO=true` charger `?demo=1` ; CORS du backend
  (`https://unibus-pink.vercel.app` dans `CORS_ORIGINS`, à demander au membre 1) ;
  restreindre `postMessage('*')` à l'origine du site ; garder le verre liquide et le
  panneau « Cars en route » par-dessus la carte ? (à décider avec Elisé) ;
  `test/passenger_map_test.dart` attend flutter_map : à adapter (tests hors web).
  Fichier `trajet-3d.html` du kit non conservé (reçu seulement en aperçu).
  Republier sur Vercel uniquement avec l'accord explicite d'Elisé.
- Tester : `cd code/mobile_app && flutter run --dart-define=DEMO=true`
  (chauffeur@demo.unibus / etudiant@demo.unibus, mot de passe demo1234)
- Sur émulateur, le GPS se simule dans les « Extended controls » > Location.
