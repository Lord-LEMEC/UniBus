"""Génère les dossiers à envoyer dans Claude Design, un par lot."""
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

PROJECT = Path(sys.argv[1])            # projects/unibus
SHOTS = Path(sys.argv[2])              # scratchpad/shots
OUT = PROJECT / 'claude-design'
CARS = PROJECT / 'code' / 'mobile_app' / 'assets' / 'cars'

if OUT.exists():
    shutil.rmtree(OUT)
OUT.mkdir(parents=True)


def write(path: Path, text: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.strip() + '\n', encoding='utf-8')


def captures(lot: Path, items: dict):
    d = lot / 'captures'
    d.mkdir(parents=True, exist_ok=True)
    for name, src in items.items():
        shutil.copy(SHOTS / src, d / f'{name}.png')


def car_assets(lot: Path):
    d = lot / 'assets-car-reel'
    d.mkdir(parents=True, exist_ok=True)
    for f in CARS.glob('*.webp'):
        Image.open(f).save(d / (f.stem + '.png'))
    write(d / 'A-PROPOS.md', """
# Photos du vrai car (IUA)
Textures redressées à partir des photos du car de l'Institut Universitaire
d'Abidjan, prises par Elisé. Plaques d'immatriculation floutées.
- `flanc_avant_gauche.png` : flanc gauche, avant du car à gauche.
- `flanc_avant_droite.png` : flanc droit (reflet du gauche, texte remis à l'endroit).
- `avant.png` et `arriere.png` : faces avant et arrière.
Dans l'appli, elles habillent un car en 3D qui tourne sur 360° (même car pour
toutes les lignes). À garder : c'est le vrai car, pas un car générique.
""")


COMMUN = """
## Contexte commun (à lire en premier)
- **UniBus** : appli mobile de suivi en temps réel des cars universitaires de
  l'IUA (Institut Universitaire d'Abidjan, Côte d'Ivoire). Projet de soutenance.
- Une seule appli Flutter, deux espaces selon le rôle : **Chauffeur** et
  **Étudiant**. L'espace administrateur (web) est hors de ce travail.
- Langue : **français** partout. Pas de tirets longs dans les textes.
- Format : téléphone portrait, 412 × 915 (Android) et iPhone.
- **Liquid glass obligatoire dans les deux espaces** (choix d'Elisé).
- Aucun logo, nom ou couleur de marque existante (pas de Yango, Uber, Apple...).
- Joindre aussi les fichiers du **lot 01 (socle)** : couleurs, verre, règles.
"""

# ------------------------------------------------------------------ global
write(OUT / 'LISEZ-MOI.md', """
# Dossiers pour Claude Design · UniBus (front-end mobile)

Un dossier par lot. Pour chaque lot :
1. Ouvrir Claude Design, créer un projet (ou une conversation) par lot.
2. Glisser **tout le dossier du lot** et **le dossier `lot-01-socle-design-system`**
   (il contient les couleurs, le verre liquide et les règles anti « look IA »).
3. Coller le contenu de `PROMPT.md` du lot.
4. Récupérer les maquettes et les renvoyer à Claude Code pour l'intégration Flutter.

| Lot | Contenu | Espace |
|-----|---------|--------|
| 01 | Socle : identité, couleurs, verre liquide, typo, règles, photos du car | Commun |
| 02 | Démarrage, connexion, inscription, mot de passe oublié | Commun |
| 03 | Tableau de bord chauffeur et tous ses états, signalement d'incident | Chauffeur |
| 04 | Accueil « Mon car » (car 3D, temps d'attente, « Où est mon car ? ») | Étudiant |
| 05 | Carte en temps réel, fiche du car, fiche d'un arrêt, annonces | Étudiant |
| 06 | « Autour de moi » : arrêt proche, lieux, itinéraire à pied, recherche | Étudiant |
| 07 | Lignes, fiche de ligne, favoris, profil, signalement d'un problème | Étudiant |

Ordre conseillé : 01, puis 03 (chauffeur, priorité du cahier), puis 02, 04 à 07.

Source : cahier des charges « UniBus, CDC fonctionnel et technique v1.0 »
(`../Cahier_des_charges_UniBus.pdf`). Captures : version actuelle de l'appli,
mode démo (données fictives), https://unibus-pink.vercel.app.
""")

# ------------------------------------------------------------------ lot 01
lot = OUT / 'lot-01-socle-design-system'
tokens = {
    'chauffeur_clair': {
        'primary': '#1D4ED8', 'primaryDark': '#173A9E', 'navy': '#0F2747',
        'background': '#F4F6FA', 'surface': '#FFFFFF', 'border': '#E2E7F0',
        'textMuted': '#64748B', 'success': '#15803D', 'successSoft': '#DCFCE7',
        'warning': '#B45309', 'warningSoft': '#FEF3C7', 'danger': '#B91C1C', 'dangerSoft': '#FEE2E2',
    },
    'etudiant_nuit': {
        'night': '#050D24', 'navy': '#0B1C45', 'surface': '#0F2150', 'cobalt': '#4C83FF',
        'sky': '#8FB4FF', 'accent': '#FFFFFF', 'accentDeep': '#D6E2FF', 'text': '#FFFFFF',
        'muted': '#9DB0D9', 'hairline': 'rgba(255,255,255,0.15)', 'ink': '#0E1B33', 'live': '#3DDC97',
    },
    'couleurs_lignes': ['#1D4ED8', '#0E9F6E', '#9333EA', '#DB2777', '#EA580C', '#0891B2'],
    'rayons': {'sm': 10, 'md': 16, 'lg': 22, 'xl': 28},
    'espacements': [4, 8, 12, 16, 24, 32],
    'polices': {'texte': 'Plus Jakarta Sans', 'titres_etudiant': 'Unbounded'},
    'verre_etudiant': {'flou': 22, 'teinte': '#0B1A3F', 'opacite_teinte': 0.38,
                       'saturation_dessous': 1.6, 'liseré': 'blanc 55 % en haut à gauche vers 8 %',
                       'reflet': 'bande blanche 10 % sur la moitié haute'},
    'verre_chauffeur': {'flou': 22, 'teinte_claire': '#FFFFFF', 'opacite_claire': 0.78,
                        'teinte_sombre': '#0F2747', 'opacite_sombre': 0.86,
                        'saturation_dessous': 1.24, 'liseré': 'blanc 90 %'},
}
write(lot / 'tokens.json', json.dumps(tokens, ensure_ascii=False, indent=2))
car_assets(lot)
captures(lot, {
    'reference-etudiant-accueil': 'retour/04-mon-car.png',
    'reference-chauffeur-tableau-de-bord': 'chf2/02-accueil.png',
})
write(lot / 'DESIGN_SYSTEM.md', """
# Socle visuel UniBus (état actuel, à faire évoluer)

## Deux ambiances, une même famille
| | Chauffeur | Étudiant |
|---|---|---|
| Ambiance | Plein jour, clair, sobre | « Abidjan la nuit », bleu nuit |
| Priorité | Lisible d'un coup d'œil, en conduite | Effet « whaou », envie d'ouvrir l'appli |
| Animation | **Aucune** (changements d'état nets) | Oui, aux moments clés |
| Verre liquide | Verre clair très opaque sur carte voilée ; verre bleu nuit pour la carte « Bus attribué » | Verre bleu nuit saturé sur la carte nocturne |
| Bouton principal | Plein, coloré selon l'action (vert démarrer, rouge terminer) | Blanc lumineux |

Le cahier (11.1) demande : bleu principal, fonds blancs ou gris clair, cartes
arrondies, icônes modernes, animations discrètes, pas de couleurs agressives.
Le chauffeur suit ça à la lettre. L'étudiant garde le bleu comme couleur
dominante mais en version nuit : c'est un choix assumé d'Elisé.

## Couleurs
Voir `tokens.json` (valeurs exactes du code). L'accent étudiant est **blanc**
(Elisé l'a préféré au doré).

## Typographie
- Texte : Plus Jakarta Sans (les deux espaces).
- Titres étudiant : Unbounded (large, géométrique). À challenger si une police
  plus singulière sert mieux l'identité, sans perdre la lisibilité.

## Verre liquide (obligatoire des deux côtés)
- **Étudiant** : flou 22, teinte bleu nuit `#0B1A3F` à 38 %, la carte dessous
  ressort plus saturée (×1,6), liseré blanc plus fort sur le bord éclairé
  (haut gauche), reflet blanc 10 % sur la moitié haute. Toujours posé sur un fond
  riche (la carte) : sur un aplat, le verre ne se voit pas.
- **Chauffeur** : verre clair très opaque (blanc 78 %) pour que le texte noir
  reste lisible au soleil, flou 22, légère saturation de la carte dessous,
  liseré blanc. Carte « Bus attribué » : verre bleu nuit `#0F2747` à 86 %, texte
  blanc. Le fond est la carte de la ligne du jour, fixe, sous un voile clair.

## Éléments d'identité à conserver
- Le **vrai car de l'IUA** en 3D (photos dans `assets-car-reel/`), ivoire avec
  lettrage cyan « IUA Institut Universitaire d'Abidjan » et trait magenta.
- Côté étudiant : « MON CAR » en lettres géantes détourées derrière le car,
  la carte de nuit bleue, les tracés de lignes lumineux.
""")
write(lot / 'REGLES_ANTI_IA.md', """
# Règles pour éviter le « look généré par une IA »
Synthèse des guides de design du Jarvis d'Elisé (premium-web-design,
frontend-design, mobile-design-thinking, design-flutter-wow), adaptée à UniBus.

## Ce qui trahit une interface générée (à éviter)
- Dégradés violet vers bleu ; violet sans raison ; dégradés sur tous les boutons.
- Toutes les cartes identiques : rectangle arrondi + ombre + icône + titre + texte.
- Grilles parfaitement symétriques, tout centré, rien qui ne dépasse.
- Néon sur fond sombre partout (le néon doit rester rare et justifié).
- Formes décoratives flottantes (bulles, blobs, cercles) sans rôle.
- Animation identique partout (fondu depuis le bas sur chaque élément).
- Icônes génériques en guise de titres de section ; emojis.
- Polices vues partout : Inter, Poppins, Montserrat, Raleway, Space Grotesk, Outfit.

## Ce qui fait « conçu par quelqu'un »
- Partir du **contexte réel** : le vrai car IUA, Abidjan, les quartiers, les
  trajets du campus. Chaque choix visuel doit pouvoir s'expliquer par ce contexte.
- **Une idée forte par écran** (ex. le car 3D en vedette), le reste discret.
- Hiérarchie typographique marquée : très grand contre très petit.
- Données affichées comme des données : chiffres en chasse fixe ou tabulaires
  pour les minutes, plaques, heures.
- Mouvements chorégraphiés aux moments clés seulement (arrivée sur l'accueil,
  « Où est mon car ? »), jamais sur le texte courant. **Aucun côté chauffeur.**
- Le verre liquide sert à lire **par-dessus la carte** : il a une raison d'être.
- Détails soignés : états vides, chargement, erreur, hors ligne, tous dessinés.

## Contraintes du cahier à ne jamais casser
- Une position ancienne n'est **jamais** affichée « en direct » : afficher
  « position non actualisée » + l'heure (seuil 30 s), ou « indisponible ».
- L'heure d'arrivée est une **estimation**, pas une heure garantie : le dire.
- Pas de bouton décoratif ni de fonctionnalité simulée.
- Les données de démo sont marquées comme fictives (bandeau « MODE DÉMO »).
""")
write(lot / 'PROMPT.md', """
# Prompt · Lot 01 · Socle visuel UniBus
""" + COMMUN + """
## Ce que je te demande
Propose le **système de design** commun aux deux espaces de l'appli UniBus,
à partir de l'existant (captures et `tokens.json` joints) :
1. Palette des deux ambiances (chauffeur clair, étudiant nuit) avec rôles des
   couleurs, contrastes vérifiés (texte ≥ 4,5:1).
2. Typographie : titres, texte, chiffres (minutes, heures, plaques), échelle.
3. **Deux variantes de verre liquide** (claire chauffeur, nuit étudiant) :
   flou, teinte, liseré, reflet, ombre, sur quel fond les poser.
4. Composants de base : bouton principal, bouton secondaire, pastille d'état
   (en direct / non actualisée / indisponible / en pause), pastille de ligne,
   champ de saisie, panneau en verre, barre d'onglets, feuille du bas.
5. Iconographie et rayons d'angle.

## Contraintes
- Lis `REGLES_ANTI_IA.md` et `DESIGN_SYSTEM.md` : le résultat ne doit pas
  ressembler à une interface générée.
- Garde l'identité étudiante actuelle (nuit bleue, accent blanc, « MON CAR »,
  vrai car 3D) : **fais-la évoluer, ne la remplace pas**.
- Le chauffeur reste simple et lisible en plein soleil, sans animation.

## À me rendre
Une planche de styles (couleurs, typo, verre, composants) + les valeurs
exactes (hex, tailles, rayons, flou) pour l'intégration Flutter.
""")

# ------------------------------------------------------------------ lot 02
lot = OUT / 'lot-02-authentification'
captures(lot, {
    '01-connexion': 'complements/auth-connexion.png',
    '02-inscription-etudiant': 'complements/auth-inscription.png',
    '03-mot-de-passe-oublie': 'complements/auth-mot-de-passe-oublie.png',
})
write(lot / 'CAHIER_EXTRAITS.md', """
# Extraits du cahier des charges
**4.1 Authentification et comptes**
- Connexion par adresse e-mail ou identifiant et mot de passe.
- Création de compte étudiant, déconnexion et renouvellement sécurisé de session.
- Réinitialisation du mot de passe.
- Gestion des rôles ADMIN, DRIVER et STUDENT.
- Les comptes chauffeurs et administrateurs sont créés ou validés par l'administration.

**4.2** Écran de connexion (chauffeur) : identifiant/e-mail, mot de passe, bouton
de connexion et messages d'erreur.

**10** Information des utilisateurs sur l'usage de leurs données (Côte d'Ivoire).
""")
write(lot / 'ECRANS.md', """
# Écrans et états · Authentification (commun aux deux rôles)

## 1. Démarrage (splash)
Logo texte « UniBus », vérification de la session, puis redirection selon le rôle.

## 2. Connexion
- Champs : « E-mail ou identifiant », « Mot de passe » (afficher/masquer).
- Lien « Mot de passe oublié ? », bouton « Se connecter ».
- « Étudiant sans compte ? Créer un compte ».
- Mention : « Les comptes chauffeurs sont créés par l'administration. »
- États : chargement du bouton, erreur (identifiants faux, réseau, compte
  désactivé), champs vides.
- Mode démo seulement : « Comptes de démonstration (fictifs) » avec deux
  boutons Chauffeur / Étudiant.

## 3. Inscription étudiant
Champs : nom et prénoms, e-mail, numéro étudiant, téléphone (facultatif), mot de
passe (8 caractères mini avec un chiffre), confirmation. Case à cocher
obligatoire : « J'accepte que mes données (nom, e-mail, numéro étudiant) soient
utilisées uniquement pour le service UniBus. » Bouton « Créer mon compte ».
États : erreurs par champ, e-mail déjà utilisé, chargement.

## 4. Mot de passe oublié
Champ e-mail, bouton « Envoyer le lien ». Réponse **neutre** (même message que
le compte existe ou non) : « Si un compte correspond à cette adresse, un lien
de réinitialisation vient d'être envoyé. »
""")
write(lot / 'PROMPT.md', """
# Prompt · Lot 02 · Authentification UniBus
""" + COMMUN + """
## Ce que je te demande
Dessine les 4 écrans d'entrée de l'appli (voir `ECRANS.md`) : démarrage,
connexion, inscription étudiant, mot de passe oublié, avec tous leurs états
(chargement, erreurs, champ invalide).

## Direction
- C'est la **première impression** : elle doit annoncer la qualité de l'appli
  étudiante sans gêner le chauffeur, qui passe par le même écran.
- Verre liquide : un panneau de connexion en verre posé sur un fond riche et
  propre au contexte (par exemple la carte d'Abidjan de nuit avec les tracés des
  lignes, ou le vrai car IUA), jamais sur un aplat.
- Le formulaire reste parfaitement lisible ; le bouton « Se connecter » se voit
  immédiatement.
- Mentions légales et consentement lisibles, pas en tout petit gris.

## À me rendre
Les 4 écrans + leurs états d'erreur et de chargement, en 412 × 915.
""")

# ------------------------------------------------------------------ lot 03
lot = OUT / 'lot-03-chauffeur'
captures(lot, {
    '01-trajet-programme': 'chf2/02-accueil.png',
    '02-trajet-en-cours': 'chf2/03-trajet.png',
    '03-trajet-suspendu': 'complements/chauffeur-trajet-suspendu.png',
    '04-signaler-incident': 'complements/chauffeur-signaler-incident.png',
})
write(lot / 'CAHIER_EXTRAITS.md', """
# Extraits du cahier des charges
**1.3** Développer une application mobile **simple** pour les chauffeurs.

**2.1 Chauffeur** : se connecter et consulter le bus, la ligne et le trajet
attribués ; démarrer, suspendre, reprendre et terminer un trajet ; transmettre
automatiquement la position GPS, y compris en arrière-plan ; consulter l'état
du GPS et de la connexion Internet ; signaler un incident. Le chauffeur ne peut
pas choisir librement un bus qui ne lui a pas été attribué.

**4.2 Tableau de bord** : nom du chauffeur, bus attribué, ligne, destination,
état du trajet, état du GPS et état du réseau. Le suivi GPS démarre avec le
trajet et s'arrête à sa fin. En cas de coupure réseau, les positions sont
gardées puis renvoyées à la reconnexion.

**5.6 Incident** : type, description, bus et chauffeur, date, position.

**11.2** Rendre les actions principales accessibles rapidement ; gérer les
permissions GPS, les sessions et la perte de connexion.
""")
write(lot / 'ECRANS.md', """
# Écrans et états · Chauffeur

## Tableau de bord (écran unique)
Toujours visible :
- Date du jour, « Bonjour Koffi », avatar (menu : se déconnecter, **bloqué
  pendant un trajet** avec message).
- Pastilles d'état : GPS (en veille / ±8 m / faible / en recherche / désactivé /
  refusé), réseau (en ligne / hors ligne), envoi (à jour / « 12 en attente »).
- Carte « BUS ATTRIBUÉ » : numéro du bus (UB-07), immatriculation, ligne,
  « Depuis … → destination », heure de départ prévue.
- Panneau « Trajet » selon l'état :
  1. **Programmé** : explication du partage GPS, bouton vert « Démarrer le trajet ».
  2. **En cours** : « Position partagée en direct », durée, vitesse, dernier
     envoi ; boutons « Suspendre » (secondaire) et « Terminer » (rouge).
  3. **Suspendu** : « Trajet suspendu : votre position n'est plus partagée.
     Les étudiants voient le bus « en pause ». » ; « Reprendre » et « Terminer ».
  4. **Terminé ou annulé** : message de fin, bouton « Voir le prochain trajet ».
- Mini-carte de suivi pendant le trajet (tracé de la ligne + position).
- Bouton « Signaler un incident ».
- Confirmation avant Démarrer / Suspendre / Terminer.

États à dessiner aussi : aucun bus attribué, aucun trajet programmé, chargement
(blocs fixes, **sans animation**), GPS refusé ou désactivé (bandeau rouge +
bouton « Réglages »), hors ligne avec positions en attente, erreur d'envoi.

## Feuille « Signaler un incident »
Types : Panne, Accident, Embouteillage, Route bloquée, Sécurité, Passager,
Autre. Description (500 caractères). Mention « Votre position actuelle et le
trajet en cours sont joints automatiquement. » Bouton « Envoyer le signalement ».
""")
write(lot / 'PROMPT.md', """
# Prompt · Lot 03 · Espace chauffeur UniBus
""" + COMMUN + """
## Ce que je te demande
Dessine l'espace **chauffeur** (voir `ECRANS.md` et les 4 captures) : le tableau
de bord dans tous ses états et la feuille de signalement d'incident.

## Direction (très importante)
- **Simple, lisible d'un coup d'œil**, utilisable en conduite et en plein soleil :
  gros contrastes, grandes cibles tactiles (≥ 56 px), une seule action principale
  visible à la fois.
- **Aucune animation** : les changements d'état sont nets.
- **Verre liquide clair** (voir lot 01) : fond = carte fixe de la ligne du jour
  sous un voile clair ; panneaux en verre blanc très opaque ; carte « Bus
  attribué » en verre bleu nuit. Le verre ne doit jamais réduire la lisibilité.
- Les boutons d'action restent pleins et colorés selon le sens : vert démarrer,
  rouge terminer, neutre suspendre.
- L'état du GPS et du réseau doit se comprendre sans lire (couleur + icône + mot).

## À me rendre
Le tableau de bord en 4 états de trajet + états d'erreur (GPS refusé, hors ligne,
aucun bus) + la feuille d'incident, en 412 × 915.
""")

# ------------------------------------------------------------------ lot 04
lot = OUT / 'lot-04-etudiant-accueil-mon-car'
car_assets(lot)
captures(lot, {
    '01-accueil-mon-car': 'retour/04-mon-car.png',
    '02-choisir-ma-ligne': 'retour/03-choix-ligne.png',
    '03-accueil-defilement': 'retour/04b-defile.png',
    '04-carrousel-reseau': 'retour/04d-carrousel.png',
})
write(lot / 'CAHIER_EXTRAITS.md', """
# Extraits du cahier des charges
**1.3** Développer une application mobile **intuitive** pour les étudiants.

**4.3 Accueil** : carte interactive, bus actifs, lignes disponibles, arrêts et
accès aux favoris. **Fiche bus** : identifiant, ligne, destination, vitesse si
disponible, prochain arrêt, distance restante, ETA et dernière actualisation.

**6.4** Sans nouvelle position pendant 30 s : afficher « position non
actualisée » avec l'heure de dernière réception ; ETA désactivée ou signalée
peu fiable.

**7** L'ETA est une estimation, pas une heure garantie.
""")
write(lot / 'ECRANS.md', """
# Écrans et états · Accueil étudiant « Mon car »

Demande d'Elisé : à l'ouverture, l'étudiant arrive **d'abord sur son espace**
(pas directement sur la carte), avec le **car en 3D** et un bouton
**« Où est mon car ? »** qui ouvre la carte centrée sur la position du car.

## Contenu actuel (de haut en bas)
1. Pastille « UNIBUS · EN DIRECT », avatar.
2. « Bonjour, » + prénom en très grand.
3. « MON CAR » en lettres géantes détourées, le **vrai car IUA en 3D** passe
   devant et tourne sur un plateau (au doigt, avec inertie, et au défilement).
   Sélecteur de ligne (« Ligne 1 ▾ »).
4. Temps d'attente : « 02 MIN » en très grand, numéro du car, « avant Arrêt A »,
   état (En direct / Non actualisée + heure / Indisponible).
5. Bouton blanc « Où est mon car ? · Le voir en direct sur la carte » →
   transition circulaire vers la carte.
6. Bandeau incliné qui défile avec l'état du réseau.
7. « 01 Le réseau » : carrousel d'une carte par ligne avec le car 3D.
8. « 02 Mes arrêts » : arrêts favoris et leur temps d'attente.

## États
Aucune ligne choisie (inviter à choisir), aucun car en service sur ma ligne,
position ancienne (jamais « en direct »), car en pause, hors ligne, chargement.
""")
write(lot / 'PROMPT.md', """
# Prompt · Lot 04 · Accueil étudiant « Mon car »
""" + COMMUN + """
## Ce que je te demande
Propose l'accueil de l'espace **étudiant** (voir `ECRANS.md`, captures,
photos du car), avec un niveau de design **« whaou »** digne des sites primés
sur **Awwwards** (car 3D mis en scène comme un produit, typographie expressive,
mouvement chorégraphié aux moments clés).

## Direction
- **Garder l'identité actuelle et la sublimer**, pas la remplacer : nuit bleue,
  accent blanc, « MON CAR » géant, vrai car IUA en 3D au centre, verre liquide.
  Elisé a déjà refusé une refonte complète : fais évoluer.
- Le car 3D est la vedette : c'est le vrai car (photos jointes), pas un car
  générique ni d'une marque.
- « Où est mon car ? » est l'action principale : immédiate, sous le pouce.
- Le temps d'attente doit se lire en une seconde, avec son état de fraîcheur.
- Inspirations Awwwards à transposer (pas à copier) : objet 3D sur scène
  façon configurateur automobile, typographie cinétique, défilement qui anime
  la scène, transitions de page soignées.
- Lis `REGLES_ANTI_IA.md` (lot 01).

## À me rendre
L'accueil complet (haut et bas de page) + les états (pas de ligne, pas de car,
position ancienne) + la transition vers la carte, en 412 × 915.
""")

# ------------------------------------------------------------------ lot 05
lot = OUT / 'lot-05-etudiant-carte-temps-reel'
captures(lot, {
    '01-carte-toutes-les-lignes': 'me/02-ma-position.png',
    '02-carte-car-selectionne': 'retour/05-carte-centree.png',
    '03-carte-vue-pays': 'me/03-pays.png',
})
write(lot / 'CAHIER_EXTRAITS.md', """
# Extraits du cahier des charges
**4.3 Carte** : visualisation des bus, direction, ligne, arrêts et fiche
d'information du bus. Positions actualisées par Socket.IO.
**Fiche bus** : identifiant, ligne, destination, vitesse si disponible, prochain
arrêt, distance restante, ETA et dernière actualisation.
**Notifications** : approche d'un bus, retard important, interruption d'une
ligne, incident et annonce administrative.
L'interface doit afficher explicitement si la position est récente, ancienne ou
indisponible. Une ancienne position ne doit jamais être présentée comme en direct.
**6.4** « position non actualisée » + heure de dernière réception (30 s).
**7** L'ETA est une estimation ; indisponible ou peu fiable si données insuffisantes.
""")
write(lot / 'ECRANS.md', """
# Écrans et états · Carte en temps réel (étudiant)

## Carte (onglet « Carte »)
- Fond : vraie carte d'Abidjan (OpenStreetMap) recolorée **bleu nuit**, avec
  noms des quartiers, rues et lieux ; zoom jusqu'au pays (Côte d'Ivoire).
  Couleurs demandées par Elisé : fond bleu marine, routes bleues.
- Tracés des lignes lumineux, arrêts, **cars réels en 3D orientés selon leur
  cap**, bulle de temps d'attente au-dessus de chaque car.
- En haut (verre) : titre (« Toutes les lignes » ou « Ligne 1 · vers … »),
  état de connexion (Temps réel / Reconnexion… / Hors ligne) ; filtres de ligne.
- À droite (verre) : rechercher un lieu, ma position, zoom +/−, actualiser.
- Ma position : point bleu, cercle de précision, cône de direction en marchant.
- Panneau du bas à tirer (verre) : « Autour de moi » (lot 06) + « Cars en route ».

## Fiche du car (dans le panneau)
« Car UB-12 », ligne et destination, état de fraîcheur, temps d'attente en
grand « avant Arrêt A », distance, vitesse, dernière mise à jour, bouton
« Suivre le car » (la carte accompagne le car), mention « L'heure d'arrivée est
une estimation, pas une heure garantie. »

## Fiche d'un arrêt
Nom, lignes qui y passent, prochains cars et temps d'attente, ajouter aux favoris.

## Annonces et incidents
Bandeau en bas d'écran (annonce administrative, incident sur une ligne).

## États
Car « en pause », position non actualisée + heure (jamais en direct), position
indisponible, aucune ligne, hors ligne, reconnexion, localisation refusée.
""")
write(lot / 'PROMPT.md', """
# Prompt · Lot 05 · Carte en temps réel (étudiant)
""" + COMMUN + """
## Ce que je te demande
Dessine la carte en temps réel de l'espace étudiant (voir `ECRANS.md` et
captures) : la carte, la fiche du car, la fiche d'un arrêt, les annonces.

## Direction
- La carte **est** l'écran ; tout le reste flotte dessus en **verre liquide**
  (la carte nocturne doit transparaître sous le verre).
- Garder la carte bleu marine aux routes bleues (choix d'Elisé) et les cars
  réels en 3D orientés ; rendre la lecture encore plus immédiate : quel car,
  quelle ligne, dans combien de temps, est-ce frais ?
- Inspiration : cartes interactives primées sur Awwwards (vol de caméra,
  fiche qui monte, épingles soignées) et applis de transport (Transit, Moovit),
  sans reprendre leur marque.
- Distinguer visuellement sans ambiguïté : en direct / non actualisée / en pause
  / indisponible.

## À me rendre
Carte (toutes les lignes, une ligne filtrée), fiche du car, fiche d'arrêt,
bandeau d'annonce, états dégradés, en 412 × 915.
""")

# ------------------------------------------------------------------ lot 06
lot = OUT / 'lot-06-etudiant-autour-de-moi'
captures(lot, {
    '01-autour-de-moi': 'around/01-autour-de-moi.png',
    '02-pharmacies-proches': 'around/02-pharmacies.png',
    '03-itineraire-a-pied': 'around/04-itineraire.png',
    '04-recherche-ou-allez-vous': 'around/05-recherche.png',
})
write(lot / 'CAHIER_EXTRAITS.md', """
# Extraits du cahier des charges
**3.1 Cartographie** : OpenStreetMap via un fournisseur de tuiles adapté ;
Flutter Map ; OSRM ou service de routage équivalent.
**11.2** Gérer les permissions GPS ; rendre les actions principales accessibles.
**10** Limiter la collecte des données : la position de l'étudiant reste sur son
téléphone (jamais envoyée au serveur).
Fonction ajoutée à la demande d'Elisé : voir ce qui se trouve autour de soi
(et pas seulement sa position et le trajet du car).
""")
write(lot / 'ECRANS.md', """
# Écrans et états · « Autour de moi » (étudiant)

1. **Arrêt le plus proche** (haut du panneau) : nom, distance, minutes à pied ;
   le toucher trace l'itinéraire à pied.
2. **Catégories** : Pharmacies, Santé, Manger, Courses, Banques, Écoles,
   Carburant. Vrais lieux d'Abidjan (OpenStreetMap), triés par distance, avec
   épingles sur la carte.
3. **Fiche d'un lieu** : nom, catégorie, adresse, minutes à pied en grand,
   bouton « Itinéraire à pied », arrêt UniBus le plus proche du lieu.
4. **Itinéraire à pied** : tracé pointillé blanc qui suit les rues.
5. **Recherche « Où allez-vous ? »** : quartier, rue, lieu ; résultats avec
   distance (temps à pied seulement sous 2,5 km).

États : position non autorisée (inviter à l'activer), recherche sans résultat,
service indisponible, chargement d'une catégorie, itinéraire estimé à vol
d'oiseau (signalé comme tel).
""")
write(lot / 'PROMPT.md', """
# Prompt · Lot 06 · « Autour de moi » (étudiant)
""" + COMMUN + """
## Ce que je te demande
Dessine la fonction « Autour de moi » (voir `ECRANS.md` et captures) :
arrêt le plus proche, lieux par catégorie, fiche d'un lieu, itinéraire à pied,
recherche.

## Direction
- S'intègre au panneau et à la carte du lot 05 (même verre liquide nuit).
- Inspiration : cartes interactives primées sur Awwwards (filtres par catégorie,
  épingles à icône, fiche de lieu, mouvements de caméra) ; ne pas imiter une
  appli existante.
- Chaque catégorie a une couleur et une icône propres, lisibles sur la carte
  de nuit sans faire « néon ».
- Le temps à pied est l'information principale d'une fiche.

## À me rendre
Panneau « Autour de moi », liste d'une catégorie, fiche d'un lieu avec
itinéraire, écran de recherche, états vides/erreur, en 412 × 915.
""")

# ------------------------------------------------------------------ lot 07
lot = OUT / 'lot-07-etudiant-lignes-favoris-profil'
captures(lot, {
    '01-lignes': 'retour/06-lignes.png',
    '02-fiche-ligne': 'complements/etudiant-fiche-ligne.png',
    '03-profil': 'retour/07-profil.png',
})
write(lot / 'CAHIER_EXTRAITS.md', """
# Extraits du cahier des charges
**2.2 Étudiant** : consulter les lignes, les arrêts et la direction des bus ;
afficher le prochain arrêt et une estimation du temps d'arrivée ; ajouter des
lignes ou des arrêts aux favoris ; recevoir des notifications et signaler un
problème.
**4.3 Favoris** : ajout et suppression de lignes ou d'arrêts.
**10** Information des utilisateurs sur l'usage de leurs données.
""")
write(lot / 'ECRANS.md', """
# Écrans et états · Lignes, favoris, profil (étudiant)

## Lignes (onglet)
Une entrée par ligne : nom, « Campus → destination », nombre de cars en service,
étoile favori. Toucher → fiche de ligne.

## Fiche de ligne
« Vers Riviera 2 », « Depuis Campus », bouton « Voir la ligne sur la carte »,
cars en route (numéro + état de fraîcheur), frise des arrêts dans l'ordre avec
« Prochain bus : 2 min (estimation) » et étoile favori par arrêt.

## Profil (onglet)
Nom, e-mail, « Signaler un problème » (feuille : description 10 à 500
caractères, envoyer), « Mes données » (texte d'information : nom, e-mail et
numéro étudiant utilisés uniquement pour le service ; position jamais envoyée
au serveur), « Se déconnecter ».

États : aucune ligne publiée, lignes indisponibles (erreur + réessayer),
aucun favori, envoi du signalement en cours / réussi / échoué.
""")
write(lot / 'PROMPT.md', """
# Prompt · Lot 07 · Lignes, favoris et profil (étudiant)
""" + COMMUN + """
## Ce que je te demande
Dessine l'onglet Lignes, la fiche d'une ligne (frise des arrêts), les favoris
et le profil avec le signalement d'un problème (voir `ECRANS.md`, captures).

## Direction
- Même famille que l'accueil et la carte (nuit bleue, accent blanc, verre
  liquide là où il y a un fond riche).
- Éviter la liste de cartes toutes identiques : la frise des arrêts peut devenir
  l'élément fort (comme un plan de ligne), avec la position des cars dessus.
- Les informations de temps restent des estimations, dites comme telles.

## À me rendre
Lignes, fiche de ligne, profil, feuille de signalement, états vides/erreur,
en 412 × 915.
""")

# Archives zip à côté de chaque dossier (pratique pour l'envoi).
for d in sorted(p for p in OUT.iterdir() if p.is_dir()):
    shutil.make_archive(str(d), 'zip', root_dir=d)

for d in sorted(OUT.iterdir()):
    print(d.name, sum(1 for _ in d.rglob('*')) if d.is_dir() else d.stat().st_size)
