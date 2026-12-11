// La carte UniBus officielle (kit Mapbox de l'équipe, D-37).
//
// Sur le web : une page `web/carte/carte-etudiant.html` affichée dans un
// iframe. Ailleurs (Android, iOS, tests) : rien, l'appelant garde flutter_map.
export 'carte_unibus_stub.dart' if (dart.library.js_interop) 'carte_unibus_web.dart';
