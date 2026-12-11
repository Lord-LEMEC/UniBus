# Code de l'interface UniBus (Flutter)

Extrait ciblé de l'application mobile pour Claude Design : uniquement ce qui
décrit l'interface (pas de fichiers Android/iOS, pas de compilation, aucun secret).

## Où regarder en priorité
- `lib/core/theme/app_theme.dart` : couleurs, espacements, rayons (côté chauffeur, clair).
- `lib/features/passager/student_style.dart` : identité étudiante (nuit, accent blanc, titres Unbounded).
- `lib/widgets/liquid_glass.dart` : verre liquide étudiant.
- `lib/features/chauffeur/widgets/driver_glass.dart` : verre liquide chauffeur (clair) et fond de carte.
- `lib/features/passager/` : écrans étudiant (accueil « Mon car », carte, autour de moi, lignes, profil).
- `lib/features/chauffeur/` : tableau de bord chauffeur.
- `lib/features/authentication/` : connexion, inscription, mot de passe oublié.
- `lib/features/passager/bus_3d.dart` + `assets/cars/` : le vrai car IUA en 3D.

## À savoir
- Données de démonstration fictives dans `lib/services/demo/` (mot de passe démo `demo1234`).
- Version en ligne (démo) : https://unibus-pink.vercel.app
