# Prompt · Lot 01 · Socle visuel UniBus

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
