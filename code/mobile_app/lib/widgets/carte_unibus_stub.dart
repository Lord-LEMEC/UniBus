import 'package:flutter/widgets.dart';

/// Hors web, la carte Mapbox n'existe pas : ce widget ne dessine rien.
class CarteUniBus extends StatelessWidget {
  const CarteUniBus({super.key, required this.accessToken, this.demo = false, this.mapboxToken = '', this.bottomInset = 0});

  final String? accessToken;
  final bool demo;
  final String mapboxToken;
  final double bottomInset;

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
