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
