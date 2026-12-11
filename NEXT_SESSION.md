# NEXT_SESSION.md
> Prompt prêt à coller dans une nouvelle conversation Claude Code

---

Salut Claude, on reprend le travail sur le projet UniBus.

Lis ces fichiers dans l'ordre pour reconstituer le contexte :
1. ./CLAUDE.md (constitution du projet)
2. ./PROGRESS.md (où on en est, section « En cours » et « Notes »)
3. ./DECISIONS.md (surtout D-36 et D-37)
4. ./kit-carte-mapbox/INTEGRATION-FLUTTER.md et ./kit-carte-mapbox/README.md

Résumé de la situation : l'app Flutter étudiant + chauffeur est faite (48 tests verts).
Sur le web, l'onglet Carte affiche maintenant la carte Mapbox officielle de l'équipe
(kit v1.3 dans `code/mobile_app/web/carte/`, widget `CarteUniBus`, écran
`web_map_screen.dart`) ; Android/iOS gardent flutter_map. Vérifié dans Chrome en démo.
La démo est republiée sur https://unibus-pink.vercel.app avec cette carte.

Prochaine étape concrète : (1) faire ajouter `https://unibus-pink.vercel.app` à `CORS_ORIGINS` par le membre 1 pour
le mode réel ; (2) plus tard : `mapbox_maps_flutter` sur Android/iOS.

Confirme-moi que tu as bien lu le contexte et propose-moi un plan d'attaque avant de commencer.
