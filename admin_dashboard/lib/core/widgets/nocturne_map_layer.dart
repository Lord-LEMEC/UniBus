// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../config/app_config.dart';

/// Fond de carte « nocturne » repris À L'IDENTIQUE de l'app étudiant de
/// l'équipe (tuiles vectorielles MapTiler + style `unibus_nocturne.json`).
/// Utilisé pour le type de carte « Par défaut » du portail admin.
class NocturneMapLayer extends StatefulWidget {
  const NocturneMapLayer({super.key});

  @override
  State<NocturneMapLayer> createState() => _NocturneMapLayerState();
}

class _NocturneMapLayerState extends State<NocturneMapLayer> {
  static Future<vtr.Theme>? _cachedThemeFuture;

  @override
  void initState() {
    super.initState();
    _cachedThemeFuture ??= _loadNocturneTheme();
  }

  static Future<vtr.Theme> _loadNocturneTheme() async {
    final json = jsonDecode(
      await rootBundle.loadString(AppConfig.nocturneStyleAsset),
    ) as Map<String, dynamic>;
    return vtr.ThemeReader().read(json);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<vtr.Theme>(
      future: _cachedThemeFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          // Pendant le chargement / en cas d'erreur : fond sombre uni.
          return const ColoredBox(color: Color(0xFF0F172A));
        }
        return VectorTileLayer(
          theme: snapshot.data!,
          tileProviders: TileProviders({
            'openmaptiles': NetworkVectorTileProvider(
              urlTemplate: AppConfig.vectorTilesUrl,
              maximumZoom: 14,
            ),
          }),
        );
      },
    );
  }
}
