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
