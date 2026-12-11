# DECISIONS.md · UniBus

## D-01 · Une seule app mobile pour chauffeur et étudiant (2026-11-28)
Permis par le cahier (3.2). Redirection par rôle dans GoRouter ; un étudiant ne peut
pas ouvrir `/chauffeur` (et le serveur vérifie de toute façon chaque permission).
Un ADMIN connecté sur mobile est renvoyé vers le tableau de bord web.

## D-02 · Dépôts abstraits + mode démo isolé (2026-11-28)
Chaque accès serveur passe par une interface (`AuthRepository`, `DriverRepository`,
`TransitRepository`, `RealtimeGateway`) avec deux implémentations : API réelle et démo.
**Pour :** le front avance sans attendre le backend ; démontrable en soutenance même
sans serveur. **Contre :** risque d'écart avec le vrai backend → contrats écrits dans
`documentation/CONTRATS_API_MOBILE.md` à faire valider par le membre 1.
Le mode démo n'est actif qu'avec `--dart-define=DEMO=true` et affiche un bandeau
« données fictives » partout (cahier 17). Le GPS du chauffeur reste réel en démo.

## D-03 · Toute position GPS passe par une file locale persistée (2026-11-28)
GPS → file (SharedPreferences, 1000 points max, dédup `tripId@recordedAt`) → envoi par
lots de 50. Une seule voie d'envoi = pas de cas particulier « hors ligne ».
Les plus anciens points sont abandonnés si la limite est atteinte.
Lot refusé en 4xx (hors 401/429) : écarté pour ne pas bloquer la file.

## D-04 · Envoi des positions en HTTP, pas par Socket.IO (2026-11-28)
Le cahier liste `POST /tracking/locations` (9) et seulement des abonnements côté
client Socket.IO (6.3). Le HTTP donne un accusé de réception clair (indispensable pour
vider la file) et passe par le renouvellement de jeton. Coût : un peu plus de
surcharge réseau qu'un socket ; acceptable à 1 requête / 4 s.

## D-05 · Fréquence adaptative côté téléphone (2026-11-28)
Flux Geolocator toutes les 3 s, filtré : envoi toutes les 4 s si vitesse ≥ 1,5 m/s,
toutes les 12 s sinon (cahier 4.2 : 3-5 s / 10-15 s). Mesures de précision > 150 m
rejetées. Valeurs dans `Env`, à ajuster après essais terrain.

## D-06 · Suivi en arrière-plan par service au premier plan, sans ACCESS_BACKGROUND_LOCATION (2026-11-28)
Geolocator démarre un service Android au premier plan avec notification persistante
pendant le trajet. Cela suffit pour continuer écran éteint. **Pour :** pas de
permission « toujours » (revue Play Store stricte, inquiétante pour l'utilisateur).
**Contre :** si Android tue l'app (économiseur agressif), le suivi s'arrête ; au
relancement, un trajet `IN_PROGRESS` relance le suivi automatiquement.
iOS : `UIBackgroundModes = location`, indicateur bleu visible.

## D-07 · Favoris stockés sur le téléphone en attendant l'API (2026-11-28)
Le cahier a la table `favorites` mais pas de route API. Stockage local par
utilisateur ; synchronisation à brancher quand les routes existeront.

## D-08 · ETA calculée sur le téléphone (2026-11-28)
Distance le long du tracé (projection sur la LINESTRING) / vitesse récente bornée
10-60 km/h. Indisponible si position > 30 s, bus hors itinéraire (> 150 m du tracé),
trajet en pause. « Peu fiable » si vitesse < 5 km/h (repli à 18 km/h). Sens détecté
par le cap. Le backend pourra fournir son ETA plus tard (Redis + historique).

## D-09 · Pause = plus aucune position partagée (2026-11-28)
Pendant une pause, le flux GPS est coupé ; les étudiants voient le bus « en pause »
(événement `trip:status`). Ambiguïté du cahier, à confirmer avec l'équipe.

## D-10 · Police Plus Jakarta Sans via google_fonts (2026-11-28)
Téléchargée au premier lancement puis mise en cache ; police système en repli hors
ligne. À embarquer dans `assets/` avant la publication.

## D-11 · Deux personnalités visuelles : étudiant expressif, chauffeur sobre (2026-11-30)
Demande d'Elisé. **Étudiant** : direction « ticket de transport » (fond ivoire tramé,
cartes-tickets perforées, bleu cobalt + accent jaune soleil, titres en Unbounded,
bouton jaune à bord encre qui s'enfonce, apparitions en cascade, compteurs animés,
caméra de carte qui « vole » vers le car). Choisie pour éviter les défauts « appli IA »
listés par les skills `mobile-design` et `frontend-design` (dégradé violet, police
générique, cartes identiques). **Chauffeur** : aplats, aucune animation décorative,
changements d'état nets ; il conduit, il doit lire d'un coup d'œil.

## D-12 · L'étudiant arrive sur son accueil, pas sur la carte (2026-11-30)
Onglets : Mon car (accueil) · Carte · Lignes · Profil. « Mon car » = ligne choisie
par l'étudiant (stockée sur le téléphone, par utilisateur), sinon sa 1re ligne
favorite. « Où est mon car ? » : filtre la carte sur la ligne, vole jusqu'au car en
direct le plus récent et ouvre sa fiche ; s'il n'y a aucun car, montre toute la ligne
et le dit. L'onglet Favoris disparaît : les arrêts favoris sont sur l'accueil.

## D-13 · Car 3D de démonstration dessiné en code (2026-11-30)
Projection isométrique (CustomPainter) + perspective, flottement, roues et route qui
défilent, rotation au doigt. Aucun fichier 3D ni réseau nécessaire. À remplacer par
les photos réelles des cars (Elisé les fournira) : paramètre `imageAsset` de
`Bus3DView`, photo détourée en PNG transparent, mêmes animations.
Alternative écartée pour l'instant : vrai modèle .glb (`model_viewer_plus`), lourd et
il faudrait un modèle.

## D-14 · Thème clair imposé (2026-11-30)
L'identité étudiante est pensée en clair ; le mode sombre du téléphone donnait des
fiches sombres sur un accueil ivoire. `themeMode: ThemeMode.light`. Le thème sombre
reste dans le code si on veut le réactiver pour le chauffeur de nuit.

## D-15 · Espace étudiant « Abidjan la nuit » en verre liquide (2026-11-30)
Remplace la direction « ticket ivoire » de D-11 côté étudiant, à la demande d'Elisé
(inspiration Yango, carte comme son image de référence, « liquid glass »).
Codes repris des applis de VTC, sans rien de la marque Yango : carte plein écran
comme décor, cars vus du dessus orientés selon leur cap, bulle d'attente au-dessus du
car, panneau du bas à tirer (liste des cars → fiche du car), commandes flottantes,
mode « suivre le car ». Verre liquide (`widgets/liquid_glass.dart`) : flou + saturation
renforcée de l'arrière-plan, reflet en haut, liseré lumineux. Barre d'onglets
flottante en verre. L'accueil garde le profil + « Mon car » + « Où est mon car ? »,
posé sur la ville de nuit. Le chauffeur reste sobre et clair (D-11 inchangé pour lui).

## D-16 · Fond de carte nuit : Esri Dark Gray recoloré (2026-11-30)
CARTO « dark matter » exige désormais une clé (tuiles « API KEY REQUIRED »).
Esri World Dark Gray Base répond sans clé ; une matrice de couleur le passe en bleu
nuit avec routes bleues. **Contre :** conditions d'usage Esri pour la production
(compte ArcGIS) → URL surchargeable par `--dart-define=NIGHT_TILE_URL=...`
(ex. Stadia ou MapTiler avec clé) avant un vrai déploiement.

## D-17 · Accent blanc au lieu du jaune doré (2026-11-30)
Choix d'Elisé. L'accent de l'espace étudiant (`StudentColors.accent`, ex-`sun`) est
blanc pur, avec une nuance bleutée `accentDeep` pour le relief des dégradés. Texte
sombre (`ink`) sur les éléments blancs. Le vert reste réservé à « En direct ».

## D-18 · Accueil étudiant éditorial inspiré d'Awwwards + vrai car 3D (2026-11-30)
Demande d'Elisé. Principes retenus des sites primés : objet 3D qui réagit au doigt,
typographie cinétique réservée à l'ouverture, bandeau défilant, éléments liés au
défilement, sections numérotées. Mise en œuvre : titre « MON CAR » géant détouré
derrière le car ; prénom qui apparaît lettre par lettre ; minutes aux chiffres
roulants ; bandeau incliné blanc avec l'état du réseau ; carrousel en profondeur
« 01 Le réseau » (un car 3D par ligne) ; transition circulaire vers la carte ;
léger grain de pellicule ; parallaxe du décor.
**Car 3D** (`bus_3d.dart`) : mini moteur maison, boîte en vraie rotation 360°,
élimination des faces cachées, éclairage recalculé à chaque angle, décors peints
par face (vitres, porte, marquage, feux avant/arrière, roues qui tournent), plateau
de showroom avec comète, inertie au doigt, rotation liée au défilement. Sans
WebGL ni modèle .glb : léger, fonctionne aussi sur le web. Les photos réelles
remplaceront le dessin via `imageAsset`.
Piège : repère indirect → image en miroir (textes inversés) ; corrigé par `−a`.

## D-19 · 2026-11-30 · Car 3D habillé des photos réelles
Les 9 photos du car IUA envoyées par Elisé sont redressées en perspective
(`code/mobile_app/tool/textures_car.py`) en 4 textures WebP (`assets/cars/`) :
flanc gauche, flanc droit, avant, arrière. Le moteur 3D maison les plaque sur
une boîte aux proportions du vrai car (12,5 × 2,55 × 3,6 m), éclairées selon
l'angle ; toit et climatiseur dessinés. Même car pour toutes les lignes (la
couleur de ligne reste sur le halo et le plateau).
- Flanc droit : aucune photo nette de face (seulement de biais) → miroir du flanc
  gauche, texte « IUA Institut Universitaire d'Abidjan » effacé puis recollé à
  l'endroit. Une vraie photo bien de face du côté porte l'améliorerait.
- Plaques d'immatriculation floutées. Roues fixes (photo) : plus d'animation des roues.
- Carte : le marqueur dessiné vu du dessus est remplacé par le même car réel en 3D
  (`BusStill`), orienté selon le cap GPS, grisé si la position est ancienne.

## D-20 · 2026-11-30 · Carte complète (OpenStreetMap recoloré nuit)
Elisé : la carte ne montrait que sa position et les tracés. Cause : le fond Esri
« Dark Gray Base » est volontairement sans aucun nom (ni villes, ni quartiers, ni
lieux) ; sa couche de noms n'ajoute que « Abidjan ». Remplacé par les tuiles
OpenStreetMap standard (pays, villes, communes, quartiers, rues, écoles,
pharmacies, parkings, carrefours…) recolorées par une matrice : inversion +
rotation de teinte 180° + teinte bleu nuit. Zoom jusqu'à 19.
- Tuiles publiques OSM : acceptables pour la démo, pas pour une app publiée à
  grande échelle (règles d'usage). En production : fournisseur avec clé via
  `--dart-define=NIGHT_TILE_URL=...` (ex. MapTiler, Stadia). Attribution affichée.

## D-21 · 2026-11-30 · « Autour de moi » (lieux, recherche, itinéraire à pied)
Inspiration : collection Awwwards « Maps, Geolocation, StreetView » (filtres par
catégorie, épingles à icône, fiche du lieu, vols de caméra) et applis de transport
en direct (Transit, Moovit : arrêt le plus proche, distance et temps à pied).
- Lieux réels via Nominatim (recherche limitée à 1,6 km autour de soi, 1 requête/s,
  cache) : pharmacies, santé, manger, courses, banques, écoles, carburant.
  Overpass écarté : serveurs publics saturés ou injoignables lors des essais.
- Itinéraire piéton réel : routing.openstreetmap.de (profil piéton) ; à défaut,
  trait direct et durée estimée, signalés comme tels.
- Point bleu : cercle de précision en mètres réels, cône de direction en marchant.
- Affichage progressif selon le zoom : arrêts cachés sous 12,5, bulles des cars
  cachées sous 11, noms des lieux à partir de 15.
- Services publics gratuits : démo uniquement. En production, fournisseur avec clé
  (géocodage + itinéraires) ou passage par le backend.

## D-22 · 2026-12-01 · Refonte « signalétique de gare routière IUA »
Elisé : l'appli « ressemble énormément à un site fait par l'IA ». Audit avec les
guides du Jarvis (premium-web-design « liste noire », frontend-design,
mobile-design-thinking) : verre flouté et coins très arrondis partout, dégradés
sur les boutons, lueurs fluo sur fond sombre, polices Unbounded / Plus Jakarta
Sans, carrousel en perspective, bandeau défilant, texte cinétique, grain.
Direction choisie, propre au contexte (pas un style générique) :
- Couleurs tirées de la livrée du vrai car IUA : ivoire (carrosserie, texte et
  action), cyan du lettrage « IUA » (info, en direct), magenta du trait (mon car,
  onglet actif, rare). Lignes : cyan, magenta, ambre, vert, sable.
- Typo de signalétique de transport : Big Shoulders (titres en capitales),
  Instrument Sans (texte), JetBrains Mono (horaires, plaques, étiquettes).
- Formes : rayons 3 à 10, filets pleins, ombre nette décalée sur le bouton
  principal, aucune lueur ni dégradé ; verre seulement au-dessus de la carte.
- Structure : billet « Mon car » (car 3D sur platine graduée, perforation, talon
  avec minutes à palettes et plaque), tableau des départs façon gare, registre
  des lignes ; barre d'onglets plate ancrée en bas (trait magenta sur l'actif).
- Carte : tracés bordés façon plan de transport, arrêts en pastilles cerclées,
  étiquettes de temps en chasse fixe, épingles carrées.
Supprimés : Marquee, KineticText, RollingText, GrainOverlay, carrousel 3D.
Le côté chauffeur (thème clair sobre) n'est pas touché.
**Annulée le 2026-12-01 à la demande d'Elisé** (« reviens à mon ancien modèle ») :
retour exact au design D-18/D-21 (verre liquide, « MON CAR », carrousel), restauré
depuis les copies de fichiers de Claude Code. La carte complète et « Autour de moi »
sont conservées. Fichiers de la refonte mis de côté hors du projet (dossier
temporaire de session), récupérables tant qu'il existe.

## D-23 · 2026-12-01 · Liquid glass côté chauffeur, version « plein jour »
Elisé veut du liquid glass dans les deux espaces, le chauffeur restant simple.
- Fond : carte fixe de la ligne du jour (aucun geste, aucune animation) sous un
  voile clair ; panneaux en verre blanc très opaque (78 %) pour garder du texte
  noir lisible au soleil ; carte « Bus attribué » en verre bleu nuit (86 %).
- Boutons d'action inchangés (pleins, colorés selon l'action). Aucune animation.
- `DriverGlass` / `DriverBackdrop` séparés du verre étudiant (code étudiant non modifié).
- Corrigé au passage : la démo web plantait à « Démarrer le trajet »
  (`getServiceStatusStream` n'existe pas dans un navigateur) ; libellé « Suspendre »
  coupé en « Suspen… ».

## D-24 · 2026-12-01 · Dossiers pour Claude Design, un par lot
`claude-design/` : 7 lots (socle, authentification, chauffeur, accueil étudiant,
carte, autour de moi, lignes/profil), chacun avec PROMPT.md prêt à coller,
ECRANS.md (écrans et états), CAHIER_EXTRAITS.md, captures actuelles, et zip.
Le cahier des charges PDF est maintenant dans le projet
(`Cahier_des_charges_UniBus.pdf`). Code étudiant volontairement non modifié
(choix d'Elisé : le nouveau design viendra de Claude Design). Régénérer :
`python claude-design/generer_dossiers.py <projet> <dossier_captures>`.

## D-25 · 2026-12-01 · Maquette Claude Design du lot 03 (chauffeur) intégrée
Maquette reçue : `claude-design/maquettes-recues/lot-03-chauffeur.html` (8 états de
trajet, 8 cas d'erreur, 4 états du signalement). Intégré dans le code Flutter :
- barre d'état groupée en verre (pastille ronde colorée + mot) ;
- carte « Bus attribué » compacte pendant le trajet ;
- confirmation avant Démarrer, Suspendre et Terminer (pastille, question,
  conséquence, bouton plein + « Annuler ») ;
- barre d'état pleine du trajet (en direct / hors ligne : positions gardées /
  position non transmise depuis…), mesures séparées par des filets ;
- suspendu : « Durée » + « En pause depuis » (heure de pause gardée par le suivi
  GPS), « Reprendre le trajet » en grand, « Terminer » en rouge doux ;
- terminé : durée totale + positions envoyées ; annulé ; « Voir le prochain trajet » bleu ;
- bandeaux : GPS refusé / désactivé (rouge, « Réglages »), positions en attente
  hors ligne, envoi refusé (« Réessayer » = envoi immédiat de la file) ;
- démarrer / reprendre grisé tant que le GPS est refusé ou coupé ;
- mini-carte : étiquette « Suivi en direct » / « Bus en pause » ;
- signalement : grille de grandes cases, contexte joint (bus · ligne · heure),
  champ manquant signalé en rouge.
Non repris : barre d'état du téléphone et cadre de la maquette (décor).

## D-26 · 2026-12-01 · Maquette Claude Design du lot 04 (accueil étudiant) intégrée
Maquette : `claude-design/maquettes-recues/lot-04-etudiant-accueil.html`. Identité
conservée (nuit, accent blanc, « MON CAR », vrai car IUA, verre liquide). Ajouts :
- sous le car : angle affiché (« 43° Flanc droit ») et vues rapides Avant / Droit /
  Arrière / Gauche (vue de trois-quarts, approche douce, rotation auto suspendue 5 s) ;
- carte d'attente avec étiquette d'état et plaque : en direct, non actualisée + heure
  (chiffres remplacés par des plaquettes grises), en pause, aucun car, aucune ligne
  (pastilles de ligne directement dans la carte) ;
- bouton principal fixé au-dessus des onglets ; son texte suit l'état (Choisir ma ligne,
  Voir le réseau, dernière position…) et rappelle « UB-12 · 2 min · en direct » après
  défilement ; les annonces s'affichent au-dessus de lui ;
- car grisé quand aucun car ne roule ; badge « Ma ligne » et nombre de cars dans le
  carrousel ; « Mes arrêts » en un seul panneau + mention « estimations » ;
- choix de la ligne : grands numéros détourés à la couleur de la ligne, cars en direct, coche.

## D-27 · 2026-12-02 · Maquette Claude Design du lot 05 (carte en temps réel) intégrée
Maquette : `claude-design/maquettes-recues/lot-05-etudiant-carte.html`. Nouveaux
composants dans `map_panels.dart` :
- barre du haut : « N cars en direct · M en service », flèche retour sur une ligne
  filtrée, état Temps réel / Hors ligne / Reconnexion… ; hors ligne : « Positions
  figées à HH:MM » ;
- filtres de ligne avec le nombre de cars ; bulle des cars avec la pastille du numéro
  de ligne, heure en orange et liseré si la position est ancienne, icône pause ;
- bandeau sous les filtres : « Pas de connexion Internet » (Réessayer) ou
  « Connexion perdue, nouvelle tentative… » ;
- fiche du car : photo du vrai car, bandeau d'état en toutes lettres, minutes en grand
  ou explication (estimation impossible / en attente / aucune), frise des arrêts avec
  le car à sa position réelle le long du tracé, 3 mesures, suivre le car ou « Centrer
  sur la dernière position » ;
- fiche d'arrêt : lignes desservies, prochains passages (temps vers CET arrêt, état
  de chaque car), favori, itinéraire à pied ;
- annonce (blanche) et incident (orangé) en carte au-dessus du panneau, fermable ; le
  bandeau du bas n'est plus doublé sur l'onglet Carte ;
- localisation refusée : « Autour de moi » propose « Autoriser » / « Ouvrir les
  réglages », bouton de position barré.
Non repris : épingle d'incident sur la carte (l'événement ne porte pas de position côté
étudiant) et icône d'école sur l'arrêt du campus.

## D-28 · 2026-12-02 · Maquette Claude Design du lot 06 (autour de moi) intégrée
Maquette : `claude-design/maquettes-recues/lot-06-etudiant-autour-de-moi.html`. Code :
`around_me.dart` (lieux, temps à pied, épingles) et `around_me_panels.dart` (vues).
- **Temps à pied réels pour toute une liste** : table du calculateur piéton OSRM
  (`/table`, une requête pour 25 lieux) au lieu d'une estimation. Avantage : listes
  triées « du plus proche à pied », chiffres identiques à l'itinéraire. Inconvénient :
  une requête de plus par catégorie ; en cas d'échec, estimation signalée par « ≈ ».
- **Overpass écarté** (une requête pour les 7 catégories) : serveurs publics saturés
  (502/504) au test du 02/12. Nominatim reste la source, en file d'une requête par seconde.
- **« Le plus proche dans chaque catégorie »** chargé catégorie par catégorie (environ
  10 s la première fois, lignes fantômes en attendant), puis en cache : ouvrir une
  catégorie est alors immédiat. Rechargé après 200 m de déplacement.
- **Recherche dans le panneau** (plus de loupe à droite de la carte) : en-tête et
  boutons masqués pendant la recherche ; arrêts UniBus cherchés sur le téléphone ; 3
  récents gardés dans le téléphone (SharedPreferences).
- **États** : service indisponible (l'arrêt le plus proche reste), vol d'oiseau (tirets,
  « ≈ », message orange, « Recalculer par les rues »), lieu à plus de 2,5 km (distance
  seule, arrêt UniBus le plus proche du lieu et son prochain car, en estimation).
- **Gardé du lot 05** : la fiche d'un arrêt (prochains passages, favori) quand on touche
  « Arrêt le plus proche », plutôt que la carte simplifiée de la maquette.
- **Défauts trouvés en vérifiant** : pastilles, champ de recherche et carte de l'arrêt
  inactivables au lecteur d'écran (action masquée avec le libellé) ; panneau du bas
  recréé en double après la recherche (clé stable ajoutée) ; un arrêt de même nom sur
  une autre ligne comptait comme le même arrêt (désormais : même nom et moins de 60 m).


## D-29 · 2026-12-02 · Parcours « Démarrer le trajet » vérifié, premiers tests de widgets
- **Vérifié en vrai** (démo web, Chrome sans fenêtre) : tableau de bord → « Démarrer le
  trajet » → confirmation → « Démarrer » → trajet en cours, sans erreur de page.
  Captures : `documentation/captures/chauffeur-confirmation-demarrer.png` (nouvelle),
  `chauffeur-tableau-de-bord.png` et `chauffeur-trajet-en-cours.png` (remplacées).
- **Défaut corrigé** : dans les confirmations Démarrer / Suspendre / Terminer, le lecteur
  d'écran n'annonçait que « Démarrer » et « Annuler », jamais la question ni la
  conséquence. Question en titre (`Semantics(header, namesRoute)`) et conséquence en
  nœud séparé dans `confirmDriverAction` (`driver_ui.dart`). Aucun changement visuel.
- **Redirections par rôle** sorties du routeur en fonction pure `redirectFor` (testable
  sans lancer l'app). Au passage : `/chauffeurX` ne passe plus pour `/chauffeur`
  (avant : simple « commence par »).
- **Tests ajoutés** (21 au total) : `router_redirect_test.dart` (6 : démarrage,
  déconnecté, chauffeur, étudiant, admin, faux préfixe) et `driver_trip_panel_test.dart`
  (3, GPS simulé + dépôt de démo : confirmation lue et « Annuler » sans effet ; démarrage
  → en cours + suivi actif ; GPS refusé → rien ne démarre). Contre-épreuve faite : sans
  la correction, le test d'accessibilité échoue.
- **Constaté, non modifié** : sur la démo web, « Dernier envoi » vieillit quand le
  navigateur ne bouge pas (un navigateur ne renvoie une position que si elle change ;
  Android en envoie une toutes les 3 s). Propre au web, pas à l'app installée.
- **Piège** : sous Windows, `flutter build web` lancé juste après une modification du
  code donne parfois un build incomplet (`favicon.png`, `manifest.json`,
  `AssetManifest.bin.json` absents, 404), serveur arrêté ou non ; la compilation suivante
  est complète. Toujours vérifier ces trois fichiers avant de servir ou de publier.
- Republié le 2026-12-02 sur https://unibus-pink.vercel.app (200, `main.dart.js` en ligne
  identique au build local, `.env.local` et `.vercel/` en 404).

## D-30 · 2026-12-02 · Car 3D refait en vrai maillage
Elisé : « des parties du car sont déformées, certaines dépassent les dimensions du car ».
Causes trouvées dans l'ancien moteur (`bus_3d.dart`) : boîte de quatre photos plates
aux coins arrondis transparents (trous et débords aux arêtes), avant/arrière arrêtés
au pare-chocs alors que les flancs descendent au sol, toit plat posé en retrait (haut
des flancs qui dépasse), roues peintes à plat, vue sans perspective.
- **Nouveau moteur, sans dépendance** : maillage construit une fois (fin pour l'accueil,
  léger pour les marqueurs de carte) : caisse aux coins arrondis, pare-brise incliné
  (recul 0,42 m), bord du toit arrondi, climatiseur arrondi, trappes, vraies roues en
  volume habillées de la jante photographiée, rétroviseurs « antennes ».
- **Photos plaquées triangle par triangle** (`drawVertices` + texture), éclairage par
  sommet (diffus, reflet qui glisse en tournant, liseré à la couleur de la ligne,
  ombre douce près du sol), perspective réelle (caméra à 30 m), faces cachées
  éliminées. Bonus « showroom » : reflet du car sur le plateau, phares et feux arrière
  allumés, flaques de lumière devant le car.
- **Photos rendues opaques** (coins transparents remplis par les couleurs voisines)
  pour qu'aucun trou n'apparaisse sur la forme. Originaux : non versionnés (copie
  faite le 02/12 dans le dossier temporaire de la session).
- Rétroviseurs dessinés seulement quand l'avant est visible (sinon ils dépassaient
  au-dessus du toit, vus de l'arrière).
- API inchangée (`Bus3DView`, `BusStill`, vues rapides) ; captures :
  `documentation/captures/etudiant-car-3d-*.png`, `etudiant-carte-marqueurs-3d.png`.
- **Corrigé le jour même** (capture d'Elisé : volet qui sortait de l'arrière, taches
  blanches flottantes) : la caméra de la perspective et du tri des faces était placée
  à 66° au lieu des 24° de la projection (axes cos/sin inversés), ce qui grossissait
  l'arrière de travers et affichait des faces cachées. Faces désormais éliminées par
  leur normale géométrique (triangles réorientés à la construction : les roues du
  côté droit et les rétroviseurs étaient à l'envers). Flaques de phares au sol
  retirées ; halos des feux seulement quand ils regardent la caméra. Vérifié sur 24
  angles (tous les 15°) rendus hors de l'app.
- À surveiller : fluidité sur un vrai téléphone (≈ 2 000 triangles recalculés à chaque
  image, deux fois avec le reflet) ; si besoin, couper le reflet sur mobile.

## D-31 · 2026-12-02 · Fond de carte Mapbox (kit « Carte de supervision »)
Elisé a fourni le kit web de la carte de supervision (Mapbox GL JS) et demande de
remplacer toute la carte de l'app par celle-ci.
- Le kit est en JavaScript : il ne tourne pas tel quel dans Flutter. On garde
  flutter_map et on charge les **mêmes fonds Mapbox** (tuiles des styles
  `dark-v11` Nocturne, `light-v11` Clair, `satellite-streets-v12` Satellite,
  `outdoors-v12` Relief) sur les cinq cartes : accueil et carte étudiant, carte
  compacte et fond du tableau de bord chauffeur.
- Bouton rond bleu « Fond de carte » du kit (`lib/widgets/basemap.dart`) : choix du
  fond, retenu d'une ouverture à l'autre ; côté étudiant, il montre aussi la légende
  « État de la position » (En direct / Non actualisée / Indisponible, mots déjà
  utilisés dans l'app ; le kit dit « Hors ligne »).
- Par défaut : Nocturne côté étudiant, Clair côté chauffeur.
- Gardé de l'app (pas repris du kit) : cars 3D, bulles d'attente, chips de lignes,
  panneau « Autour de moi ». Les 8 bus et 4 lignes fictifs du kit ne sont pas
  repris : l'app a déjà ses données démo isolées.
- Jeton : public (`pk.…`), jamais dans le code. Il est dans
  `code/mobile_app/mapbox.local.json` (ignoré par git), passé par
  `--dart-define-from-file=mapbox.local.json`. Sans jeton, repli sur les tuiles
  OpenStreetMap et le bouton ne propose plus de fond. Le jeton fourni appartient à
  un autre compte Mapbox (celui du kit) : en production, créer le sien et le
  restreindre aux URL du site.

## D-32 · 2026-12-03 · Espace chauffeur aux couleurs de l'espace étudiant
- **Demande d'Elisé** : du verre liquide côté chauffeur et les mêmes couleurs que
  l'étudiant.
- **Choix** : la route `/chauffeur` reçoit `studentTheme()` (bleu nuit, police
  Unbounded pour « Bonjour » et « Trajet »). `DriverGlass` utilise désormais
  `LiquidGlass` (flou, saturation, reflet, liseré), teinte bleu nuit un peu plus
  opaque que côté étudiant pour rester lisible en conduite ; la carte « Bus
  attribué » est en verre cobalt. Fond du tableau de bord : carte Nocturne sous un
  voile bleu nuit ; fond chauffeur par défaut passé de Clair à Nocturne (D-31).
- **Couleurs d'état** : teintes claires `night*` ajoutées dans `AppColors`
  (succès, attente, danger, info et leurs fonds translucides) et `Tone.night`,
  pour les pastilles GPS/réseau/envoi, notes, bandeaux, fenêtre de confirmation,
  fiche incident et étiquette de la petite carte. Les boutons d'action pleins
  (Démarrer vert, Terminer rouge) gardent leurs couleurs.
- **Inconvénient** : un écran sombre est un peu moins lisible en plein soleil
  qu'un écran clair. Le chauffeur peut toujours choisir le fond Clair sur la
  petite carte, mais le verre reste bleu nuit.
- Aucune animation ajoutée côté chauffeur ; comportement inchangé (21 tests OK).

## D-33 · 2026-12-04 · Branchement sur le backend réel (Render)
- **Source** : documentation PDF de l'équipe backend, Swagger du serveur
  (`/docs-json`) et réponses réelles relevées avec les comptes de démo (mot de
  passe dans `projects/unibus/.env`, ignoré par git, jamais affiché).
- **Adresses par défaut** : API `https://unibus-backend-dhhh.onrender.com/api/v1`,
  Socket.IO `https://unibus-backend-dhhh.onrender.com` (surchargeables par
  `--dart-define`). Délais portés à 60 s : le serveur gratuit s'endort.
- **Écarts corrigés** :
  - connexion : champ `email` (et non `identifier`) ;
  - « mot de passe oublié » : aucune route côté serveur → lien affiché en démo
    seulement ;
  - affectation chauffeur : pas de route dédiée → `GET /trips/mine` (trajet en
    cours/suspendu prioritaire, sinon prochain programmé) + `GET /routes/:id`
    pour le tracé ;
  - trajet en cours = statut `ACTIVE` ; dates `startedAt` / `endedAt` ;
  - GPS : `POST /tracking/locations` reçoit UNE position (tripId, latitude,
    longitude, speed, heading, accuracy, recordedAt), jamais de busId ; la file
    hors ligne est renvoyée point par point ; 409 pendant une pause (rejeté,
    retiré de la file) ;
  - positions des bus : `GET /tracking/buses` croisé avec `GET /trips/active`
    (numéro du bus, pause, trajets terminés écartés) ;
  - temps réel : connexion avec `auth.token`, abonnement **bus par bus**
    `bus:subscribe { busId }` (accusé `{ok, busId}`), événements `bus:location`
    et `trip:status` (statuts ACTIVE / PAUSED / COMPLETED) ;
  - incidents : types BREAKDOWN, ACCIDENT, DELAY, TRAFFIC, OTHER (les types
    « Route bloquée », « Sécurité », « Passager » retirés, « Retard » ajouté) ;
    signalement étudiant envoyé en OTHER ;
  - nom affiché sans étiquette « [DEMO] » des comptes de test.
- **Essai réel** (accord d'Elisé) : trajet de démo démarré, 3 positions,
  pause, reprise, fin ; tout reçu en temps réel par le compte étudiant. Trajet
  reprogrammé ensuite à l'identique avec le compte admin.
- **Bloquant web (à faire côté backend)** : le serveur ne renvoie aucun
  `Access-Control-Allow-Origin` (testé pour unibus-pink.vercel.app et
  localhost). Un navigateur bloque donc la version web tant que l'équipe
  backend n'ajoute pas l'adresse du site à sa liste CORS. L'app Android n'est
  pas concernée. Essai web fait dans un navigateur de test sans sécurité web.
- **Pas encore branché** : favoris côté serveur (`/favorites`, gardés sur le
  téléphone pour l'instant), changement de mot de passe, profil `/auth/me`.
- Tests : `test/backend_contract_test.dart` rejoue les formats réels (27 tests).
- **Relais Vercel (même jour, « go » d'Elisé)** : en attendant le CORS côté
  backend, la version branchée appelle `https://unibus-reel.vercel.app/api/v1`,
  que Vercel relaie vers Render (`code/mobile_app/deploy/reel/vercel.json`, copié
  dans `build/web` avant le déploiement). Même origine : plus de blocage
  navigateur. Le temps réel (WebSocket) reste direct vers Render. Essai en ligne
  avec un navigateur normal : connexion étudiant (lignes, tracé, arrêts) et
  chauffeur (bus, ligne, trajet programmé) OK. Limite : au réveil du serveur
  gratuit, le premier appel relayé peut échouer une fois.

## D-34 · 2026-12-04 · Connexion « la route et le car », carte du profil personnalisable
- **Source** : croquis d'Elisé (ordinateur : route + car 3D qui apporte la carte de
  connexion ; téléphone : séparation en forme de route avec car miniature) et
  référence d'une carte de profil personnalisable. Remplace le lot 02 de Claude Design.
- **Car** : le même car réel que les marqueurs de carte (`BusStill`), orienté selon la
  tangente de la route. Pas de second modèle 3D à maintenir.
- **Chorégraphie** : fonction pure du temps (`StageTimeline`), testée sans écran.
  Ordinateur : arrêt à gauche de la carte, carte repliée sur le toit puis dépliée
  (dépassement de 5 %), passages toutes les 5 s derrière la carte (le verre floute
  le car). Téléphone : passage toutes les 10 s.
- **Départ après connexion** : `AuthController.login/register(beforeEnter:)` attend
  l'animation après l'enregistrement de la session et avant de changer d'écran.
  Jamais en cas d'échec : la carte reste en place avec le message d'erreur.
- **Accessibilité** : réglage « réduire les animations » respecté (scène posée,
  départ immédiat) ; route et car exclus du lecteur d'écran.
- **Écrans de connexion en bleu nuit** (`authTheme()`), comme l'espace étudiant
  (verre liquide conservé). « Mot de passe oublié » garde l'ancien en-tête.
- **Carte du profil** : verre liquide (défaut), simple, ou une des 6 palettes
  (`StudentColors.cardPalettes`, texte blanc lisible). Choix gardé sur le téléphone
  par compte (`unibus.profil.carte.<id>`), pas encore synchronisé avec le serveur.

## D-35 · 2026-12-04 · « Autour de moi » retiré de la carte
- **Demande d'Elisé**, avec une capture : sur la démo web en grand écran, le panneau du
  bas de la carte était entièrement gris (erreur d'affichage de Flutter en version
  publiée). Non reproduit quand la localisation est refusée ; le contenu propre à une
  position connue était celui d'« Autour de moi ».
- **Retiré de l'écran carte** : bloc « Autour de moi », recherche « Où allez-vous ? »,
  catégories et épingles de lieux, chargement des lieux les plus proches (Nominatim).
- **Gardé** : cars, lignes, arrêts (fiche, itinéraire à pied OSRM), « Ma position »,
  annonces. Les fichiers `around_me*.dart` restent (fiche d'arrêt, itinéraire) ; le
  code des lieux non utilisé pourra être supprimé plus tard.
- **Garde-fou** : `test/passenger_map_test.dart` monte la carte en démo (390 et 1920 px,
  localisation refusée ou accordée) et échoue à la moindre erreur d'affichage.

## D-36 · Lignes et Profil : mise en page professionnelle (2026-12-05)
**Contexte** : Elisé trouvait la disposition de ces onglets « faite par l'IA » (cartes
étirées sur toute la largeur, tuiles de choix, gros bouton de déconnexion) ; le travail
doit être livré à une entreprise.
**Choix** : contenu centré (1120 px max), en-tête éditorial identique à « Mon car »,
lignes en grille de cartes de verre, réglages groupés façon iOS, sélecteur segmenté.
Les briques vivent dans `student_layout.dart` pour être réutilisées (lot 07 : favoris).
**Gardé** : verre liquide, couleurs, informations et libellés d'accessibilité.


## D-37 · Carte étudiant : passage à la carte Mapbox de l'équipe (2026-12-05, fait)
**Contexte** : l'équipe a validé une carte Mapbox commune (kit v1.3, celle du portail
admin) et Elisé veut la mettre à la place de la carte flutter_map de l'onglet Carte.
**Choix (proposé par le guide du kit)** : version web uniquement, via iframe
(`HtmlElementView`) sur `web/carte/carte-etudiant.html`, jeton étudiant transmis par
`postMessage`. Android/iOS : flutter_map conservé, `mapbox_maps_flutter` plus tard.
**Contre** : écart avec la stack du cahier (flutter_map 8), dépendance au CORS du backend,
deux cartes différentes selon la plateforme.
**Secret** : token Mapbox seulement dans le coffre, placeholder dans le dépôt.

**Mise en œuvre (2026-12-05)** :
- Par-dessus la carte : seulement l'annonce de l'administration. Le panneau « Cars en
  route » et le bouton ⋮ ne sont pas repris sur le web, la carte Mapbox a déjà
  recherche, fonds, 3D, zoom et fiches avec temps d'arrivée (pas de doublon).
- Réglages passés après le `#` de l'adresse de l'iframe (démo, token public, marge de la
  barre d'onglets) : survit aux réécritures d'URL et n'est jamais envoyé au serveur.
- `postMessage` limité à l'origine du site, dans les deux sens.
- Jeton étudiant relu dans le stockage de session chaque minute (renouvellement 15 min).
- Le kit dans le dépôt garde le placeholder ; le token est injecté au build par
  `--dart-define-from-file=mapbox.local.json` (gitignoré).


## D-38 · Fiabilité du temps réel et du suivi GPS (2026-12-11, fait)
**Contexte** : relecture du code mobile confrontée au backend réel (`backend/src`).
Plusieurs défauts invisibles en démo, visibles en conditions réelles.
**Choix** :
- **Socket : jeton relu à chaque connexion** (`setAuthFn`). Le serveur coupe la socket à
  l'expiration du jeton (15 min, `auth:expired`), et la bibliothèque ne se reconnecte pas
  seule après un refus : reconnexion manuelle avec un jeton renouvelé, délai croissant
  (1 s → 60 s). `enableForceNew()` : pas de socket d'un ancien compte réutilisée.
  Le jeton est renouvelé d'avance s'il expire dans moins d'une minute (`exp` du JWT).
- **Un seul renouvellement à la fois** (`ApiClient.refreshSession`, partagé par l'API REST,
  la socket et la carte web). Seul un refus du serveur (400/401/403 sur `/auth/refresh`)
  termine la session : une panne ou un 5xx ne déconnecte plus.
- **Déconnexion = GPS arrêté** : le suivi écoute la session ; la file reste en mémoire.
- **File hors ligne envoyée point par point** : un point refusé (trop ancien, trajet clos)
  n'emporte plus les 49 autres. La position la plus récente passe en premier (le serveur
  range les plus anciennes dans l'historique sans les diffuser), puis l'arriéré à
  ~100 points/min (limite serveur : 120/min). File vidée AVANT la pause (attente ≤ 10 s).
- **Fraîcheur calculée avec `ageSeconds` du serveur**, pas avec l'horloge du téléphone du
  chauffeur : une horloge décalée ne fait plus passer une position ancienne « en direct ».
- **Annonces lues sur `GET /notifications`** (toutes les 60 s, puis marquées lues) : le
  serveur ne diffuse ni `service:announcement` ni `incident:created` aux étudiants.
- **Couleurs** : `StudentColors` (et palettes lieux / car 3D) déplacées dans
  `app_theme.dart` ; plus aucune couleur en dur ailleurs. `student_style.dart` les ré-exporte.
**Non vérifié** : reconnexion socket contre le vrai serveur (pas de test automatisé possible
sans serveur Socket.IO) ; à valider sur téléphone en laissant la carte ouverte plus de 15 min.
