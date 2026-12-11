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
