import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/env.dart';
import '../core/theme/app_theme.dart';
import '../providers/core_providers.dart';

/// Fonds de carte Mapbox, repris du kit « Carte de supervision » UniBus :
/// Nocturne, Clair, Satellite, Relief.
enum Basemap {
  nocturne('dark-v11', 'Nocturne', Icons.dark_mode_rounded),
  clair('light-v11', 'Clair', Icons.light_mode_rounded),
  satellite('satellite-streets-v12', 'Satellite', Icons.public_rounded),
  relief('outdoors-v12', 'Relief', Icons.terrain_rounded);

  const Basemap(this.styleId, this.label, this.icon);
  final String styleId;
  final String label;
  final IconData icon;

  /// Fond sombre : textes posés dessus en clair.
  bool get isDark => this == nocturne || this == satellite;
}

/// Fond choisi, retenu d'une ouverture à l'autre.
class BasemapNotifier extends Notifier<Basemap> {
  BasemapNotifier(this._key, this._fallback);
  final String _key;
  final Basemap _fallback;

  @override
  Basemap build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return Basemap.values.where((b) => b.name == saved).firstOrNull ?? _fallback;
  }

  void set(Basemap value) {
    state = value;
    ref.read(sharedPreferencesProvider).setString(_key, value.name);
  }
}

/// Espace étudiant : Nocturne par défaut (l'esprit bleu nuit de l'espace).
final studentBasemapProvider = NotifierProvider<BasemapNotifier, Basemap>(
  () => BasemapNotifier('carte.fond.etudiant', Basemap.nocturne),
);

/// Espace chauffeur : Nocturne par défaut, comme l'espace étudiant.
final driverBasemapProvider = NotifierProvider<BasemapNotifier, Basemap>(
  () => BasemapNotifier('carte.fond.chauffeur', Basemap.nocturne),
);

/// Tuiles OpenStreetMap, utilisées si aucun jeton Mapbox n'est fourni.
Widget osmTileLayer() => TileLayer(
      urlTemplate: Env.tileUrl,
      userAgentPackageName: Env.packageName,
      maxZoom: 19,
    );

/// Couche de fond : Mapbox (style choisi) ou, sans jeton, le repli donné.
Widget basemapLayer(Basemap basemap, {Widget Function()? fallback}) {
  if (!Env.hasMapbox) return (fallback ?? osmTileLayer)();
  return TileLayer(
    key: ValueKey('fond-${basemap.name}'),
    urlTemplate: 'https://api.mapbox.com/styles/v1/mapbox/${basemap.styleId}'
        '/tiles/256/{z}/{x}/{y}@2x?access_token={token}',
    additionalOptions: const {'token': Env.mapboxToken},
    userAgentPackageName: Env.packageName,
    maxNativeZoom: 20,
    maxZoom: 20,
  );
}

/// Mention obligatoire des sources de la carte, en bas à gauche.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key, required this.dark});
  final bool dark;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 0, 4),
          child: Text(
            Env.hasMapbox ? '© Mapbox © OpenStreetMap' : "© les contributeurs d'OpenStreetMap",
            style: TextStyle(
              color: (dark ? Colors.white : AppColors.navy).withValues(alpha: 0.65),
              fontSize: 9.5,
            ),
          ),
        ),
      );
}

/// Bouton rond « Fond de carte » du kit : ouvre le choix du fond et, côté
/// étudiant, la légende des états de position (cahier 6.4).
class BasemapButton extends ConsumerWidget {
  const BasemapButton({
    super.key,
    required this.provider,
    this.showLegend = false,
    this.size = 50,
  });

  final NotifierProvider<BasemapNotifier, Basemap> provider;
  final bool showLegend;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sans jeton, aucun fond à choisir : le bouton n'existe que s'il sert.
    if (!Env.hasMapbox && !showLegend) return const SizedBox.shrink();
    final current = ref.watch(provider);
    final text = Theme.of(context).textTheme;

    PopupMenuItem<Basemap> heading(String label) => PopupMenuItem<Basemap>(
          enabled: false,
          height: 30,
          child: Text(
            label.toUpperCase(),
            style: text.labelSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.8),
          ),
        );

    PopupMenuItem<Basemap> legend(Color color, String label) => PopupMenuItem<Basemap>(
          enabled: false,
          height: 32,
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Text(label, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
        );

    return PopupMenuButton<Basemap>(
      tooltip: Env.hasMapbox ? 'Fond de carte' : 'Légende de la carte',
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      onSelected: (b) => ref.read(provider.notifier).set(b),
      itemBuilder: (_) => [
        if (Env.hasMapbox) ...[
          heading('Fond de carte'),
          for (final b in Basemap.values)
            CheckedPopupMenuItem<Basemap>(
              value: b,
              checked: b == current,
              child: Row(
                children: [
                  Icon(b.icon, size: 18),
                  const SizedBox(width: 10),
                  Text(b.label),
                ],
              ),
            ),
        ],
        if (Env.hasMapbox && showLegend) const PopupMenuDivider(),
        if (showLegend) ...[
          heading('État de la position'),
          legend(AppColors.mapLive, 'En direct'),
          legend(AppColors.mapStale, 'Non actualisée'),
          legend(AppColors.mapOff, 'Indisponible'),
        ],
      ],
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.primaryDark],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.4),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Icon(Icons.layers_rounded, color: Colors.white, size: size * 0.42),
      ),
    );
  }
}
