// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

/// Ex. : --dart-define=VECTOR_TILES_URL="https://api.maptiler.com/tiles/v3/{z}/{x}/{y}.pbf?key=VOTRE_CLE"
const _tilesUrl = String.fromEnvironment(
  'VECTOR_TILES_URL',
  defaultValue:
      'https://api.maptiler.com/tiles/v3/{z}/{x}/{y}.pbf?key=VOTRE_CLE',
);

/// Fond de carte UniBus. Sans clé de tuiles, retombe sur OpenStreetMap standard (tests uniquement).
/// Le style vectoriel est lu dans `assets/map/unibus_nocturne.json` (modifiable avec Maputnik).
class UniBusBaseLayer extends StatefulWidget {
  const UniBusBaseLayer({super.key});

  @override
  State<UniBusBaseLayer> createState() => _UniBusBaseLayerState();
}

class _UniBusBaseLayerState extends State<UniBusBaseLayer> {
  static Future<vtr.Theme>? _cachedThemeFuture;

  @override
  void initState() {
    super.initState();
    if (_tilesUrl.isNotEmpty) {
      _cachedThemeFuture ??= _loadNocturneTheme();
    }
  }

  static Future<vtr.Theme> _loadNocturneTheme() async {
    final json = jsonDecode(
      await rootBundle.loadString('assets/map/unibus_nocturne.json'),
    ) as Map<String, dynamic>;
    return vtr.ThemeReader().read(json);
  }

  @override
  Widget build(BuildContext context) {
    if (_tilesUrl.isEmpty) {
      return TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'ci.unibus.mobile',
      );
    }

    return FutureBuilder<vtr.Theme>(
      future: _cachedThemeFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Style de carte invalide : ${snapshot.error}');
          return const ColoredBox(color: Color(0xFF0F172A));
        }
        if (!snapshot.hasData) {
          return const ColoredBox(color: Color(0xFF0F172A));
        }
        return VectorTileLayer(
          theme: snapshot.data!,
          tileProviders: TileProviders({
            'openmaptiles': NetworkVectorTileProvider(
              urlTemplate: _tilesUrl,
              maximumZoom: 14,
            ),
          }),
        );
      },
    );
  }
}
