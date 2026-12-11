import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// La carte UniBus officielle (même carte que le portail admin), dans un iframe.
///
/// - [accessToken] : jeton de l'étudiant, envoyé à la page par `postMessage`
///   (renvoyé à chaque changement, il expire au bout de 15 min) ;
/// - [demo] : bus de démonstration du kit, sans serveur ;
/// - [mapboxToken] : jeton public Mapbox, passé après le « # » de l'adresse (rien dans le dépôt) ;
/// - [bottomInset] : place laissée à la barre d'onglets flottante.
class CarteUniBus extends StatefulWidget {
  const CarteUniBus({super.key, required this.accessToken, this.demo = false, this.mapboxToken = '', this.bottomInset = 0});

  final String? accessToken;
  final bool demo;
  final String mapboxToken;
  final double bottomInset;

  @override
  State<CarteUniBus> createState() => _CarteUniBusState();
}

class _CarteUniBusState extends State<CarteUniBus> {
  static int _compteur = 0;
  late final String _viewType = 'unibus-carte-${_compteur++}';
  late final web.HTMLIFrameElement _iframe;
  late final JSFunction _onMessage;

  @override
  void initState() {
    super.initState();
    final query = <String, String>{
      if (widget.demo) 'demo': '1',
      if (widget.mapboxToken.isNotEmpty) 't': widget.mapboxToken,
      if (widget.bottomInset > 0) 'bas': widget.bottomInset.round().toString(),
    };
    _iframe = web.HTMLIFrameElement()
      // Réglages après le « # » : gardés si le serveur réécrit l'adresse, jamais envoyés au serveur.
      ..src = 'carte/carte-etudiant.html${query.isEmpty ? '' : '#${Uri(queryParameters: query).query}'}'
      ..title = 'Carte UniBus en direct'
      ..allow = 'fullscreen; geolocation'
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%';
    // La page charge (ou recharge quand on revient sur l'onglet) : on lui redonne le jeton.
    _iframe.onload = ((web.Event _) => _envoyerJeton()).toJS;
    // Elle annonce aussi « unibus-carte-prete » quand elle est prête.
    _onMessage = ((web.MessageEvent e) {
      if (e.origin != web.window.location.origin) return;
      final data = e.data.dartify();
      if (data is Map && data['type'] == 'unibus-carte-prete') _envoyerJeton();
    }).toJS;
    web.window.addEventListener('message', _onMessage);
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _iframe);
  }

  @override
  void didUpdateWidget(CarteUniBus old) {
    super.didUpdateWidget(old);
    if (old.accessToken != widget.accessToken) _envoyerJeton();
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', _onMessage);
    super.dispose();
  }

  void _envoyerJeton() {
    final token = widget.accessToken;
    if (widget.demo || token == null || token.isEmpty) return;
    _iframe.contentWindow?.postMessage(
      {'type': 'unibus-session', 'accessToken': token}.jsify(),
      web.window.location.origin.toJS,
    );
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
