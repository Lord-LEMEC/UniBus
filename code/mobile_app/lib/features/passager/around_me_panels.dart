import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/utils/formatters.dart';
import '../../models/bus_location.dart';
import '../../models/transit.dart';
import 'around_me.dart';
import 'eta.dart';
import 'map_panels.dart' show LineNumberDot, mapLineColor;
import '../../core/theme/app_theme.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Vues du panneau « Autour de moi » (maquette Claude Design, lot 06) :
/// accueil, liste d'une catégorie, fiche d'un lieu, recherche, et leurs
/// états (chargement, service indisponible, vol d'oiseau, lieu lointain).

const _orange = AppColors.nightWarning;
const _line = StudentColors.divider;

TextStyle _caption() =>
    displayStyle(10, color: StudentColors.muted, weight: FontWeight.w600).copyWith(letterSpacing: 2);

/// Petit titre de section : « CATÉGORIES », « RÉCENTS »…
class _Caption extends StatelessWidget {
  const _Caption(this.text, {this.top = 18, this.bottom = 10});
  final String text;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: bottom),
    child: Text(text.toUpperCase(), style: _caption()),
  );
}

/// « Reste sur votre téléphone » : la position ne quitte pas l'appareil.
class PrivacyNote extends StatelessWidget {
  const PrivacyNote({super.key, this.long = false});
  final bool long;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: long ? MainAxisSize.max : MainAxisSize.min,
    crossAxisAlignment: long ? CrossAxisAlignment.start : CrossAxisAlignment.center,
    children: [
      const Icon(Icons.lock_rounded, size: 14, color: StudentColors.muted),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          long
              ? 'Votre position sert seulement à calculer les distances. Elle reste sur votre téléphone, '
                    'elle n’est jamais envoyée.'
              : 'Reste sur votre téléphone',
          style: const TextStyle(color: StudentColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.35),
        ),
      ),
    ],
  );
}

/// Tuile carrée à la couleur de la catégorie, icône sombre.
class CategoryTile extends StatelessWidget {
  const CategoryTile({super.key, required this.place, this.size = 40});
  final Place place;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = place.category;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c?.color ?? Colors.white,
        borderRadius: BorderRadius.circular(size * (c == null ? 0.32 : 0.32)),
      ),
      child: Icon(
        place.kind == PlaceKind.stop ? stopIcon(place.stop!) : place.icon,
        size: size * 0.55,
        color: StudentColors.ink,
      ),
    );
  }
}

/// Le campus a son icône d'école, les autres arrêts celle du car.
IconData stopIcon(Stop s) =>
    s.name.toLowerCase().contains('campus') ? Icons.school_rounded : Icons.directions_bus_filled_rounded;

Widget _categoryTile(PlaceCategory c, double size) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(color: c.color, borderRadius: BorderRadius.circular(size * 0.32)),
  child: Icon(c.icon, size: size * 0.55, color: StudentColors.ink),
);

/// Pastilles des 7 catégories, à faire défiler.
class CategoryChips extends StatelessWidget {
  const CategoryChips({super.key, required this.onCategory, this.current, this.loading = false});
  final ValueChanged<PlaceCategory> onCategory;
  final PlaceCategory? current;
  final bool loading;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      children: [
        for (final c in PlaceCategory.values)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _CategoryChip(category: c, selected: current == c, onTap: () => onCategory(c)),
          ),
      ],
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category, required this.selected, required this.onTap});
  final PlaceCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: category.label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(6, 0, 14, 0),
        decoration: BoxDecoration(
          color: selected ? category.color : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? category.color : Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: selected ? StudentColors.ink.withValues(alpha: 0.14) : category.color,
                shape: BoxShape.circle,
              ),
              child: Icon(category.icon, size: 18, color: StudentColors.ink),
            ),
            const SizedBox(width: 8),
            Text(
              category.label,
              style: TextStyle(
                color: selected ? StudentColors.ink : Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Temps à pied aligné à droite : « 8 min » sur « à pied · 570 m ».
class _WalkTime extends StatelessWidget {
  const _WalkTime({required this.walk, this.size = 15.5});
  final WalkInfo walk;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(walkMinutes(walk), style: displayStyle(size)),
      const SizedBox(height: 3),
      Text(walkDetail(walk), style: const TextStyle(color: StudentColors.muted, fontSize: 11.5)),
    ],
  );
}

/// Barre grise qui scintille (lignes fantômes pendant un chargement).
class _Shimmer extends StatefulWidget {
  const _Shimmer({required this.width, required this.height});
  final double width;
  final double height;

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07 + 0.09 * _c.value),
        borderRadius: BorderRadius.circular(widget.height / 2),
      ),
    ),
  );
}

Widget _ghostRow(int i, {bool number = false}) => Container(
  padding: const EdgeInsets.symmetric(vertical: 14),
  decoration: BoxDecoration(
    border: i == 0 ? null : const Border(top: BorderSide(color: _line)),
  ),
  child: LayoutBuilder(
    builder: (context, box) => Row(
      children: [
        if (number) ...[
          Container(
            width: 22,
            height: 12,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(width: 12),
        ] else ...[
          const _Shimmer(width: 38, height: 38),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Shimmer(width: (box.maxWidth - 120) * (0.7 - i * 0.08), height: 14),
              const SizedBox(height: 8),
              _Shimmer(width: (box.maxWidth - 120) * 0.45, height: 10),
            ],
          ),
        ),
        const _Shimmer(width: 52, height: 18),
      ],
    ),
  ),
);

/// Lignes qui desservent un arrêt (indices dans la liste des lignes). Un arrêt
/// partagé (même nom, même endroit) compte pour toutes ses lignes.
List<(int, RouteLine)> servingLines(Stop stop, List<RouteLine> routes, Map<String, List<Stop>> stopsByRoute) => [
  for (var i = 0; i < routes.length; i++)
    if ((stopsByRoute[routes[i].id] ?? const <Stop>[]).any(
      (s) => s.id == stop.id || (s.name == stop.name && metersBetween(s.position, stop.position) < 60),
    ))
      (i, routes[i]),
];

// ------------------------------------------------------------------ accueil

/// Haut du panneau de la carte : recherche, arrêt le plus proche, catégories
/// et le lieu le plus proche de chacune.
class AroundHome extends ConsumerWidget {
  const AroundHome({
    super.key,
    required this.me,
    required this.nearestStop,
    required this.stopWalk,
    required this.nearest,
    required this.loading,
    required this.down,
    required this.locationDenied,
    required this.onSearch,
    required this.onStop,
    required this.onCategory,
    required this.onPlace,
    required this.onRetry,
    required this.onLocate,
    required this.onOpenSettings,
  });

  final LatLng? me;
  final Stop? nearestStop;
  final WalkInfo? stopWalk;

  /// Lieu le plus proche de chaque catégorie déjà chargée (null : aucun).
  final Map<PlaceCategory, Place?> nearest;
  final bool loading;

  /// Le service des lieux ne répond pas.
  final bool down;
  final bool locationDenied;
  final VoidCallback onSearch;
  final ValueChanged<Stop> onStop;
  final ValueChanged<PlaceCategory> onCategory;
  final ValueChanged<Place> onPlace;
  final VoidCallback onRetry;
  final VoidCallback onLocate;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stop = nearestStop;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Autour de moi', style: displayStyle(20))),
            const PrivacyNote(),
          ],
        ),
        const SizedBox(height: 12),
        SearchField(onTap: onSearch),
        const SizedBox(height: 12),
        if (me == null && locationDenied)
          _LocationCard(denied: true, onLocate: onLocate, onOpenSettings: onOpenSettings)
        else if (me == null)
          _LocationCard(denied: false, onLocate: onLocate, onOpenSettings: onOpenSettings)
        else if (stop != null)
          NearestStopCard(stop: stop, walk: stopWalk, onTap: () => onStop(stop)),
        if (down)
          _DownCard(onRetry: onRetry)
        else ...[
          const _Caption('Catégories'),
          CategoryChips(onCategory: onCategory),
          if (me != null && (loading || nearest.values.any((p) => p != null))) ...[
            const _Caption('Le plus proche dans chaque catégorie', top: 20, bottom: 4),
            for (final (i, c) in PlaceCategory.values.indexed)
              if (!nearest.containsKey(c) && loading)
                _ghostRow(i)
              else if (nearest[c] != null)
                _NearestRow(index: i, category: c, place: nearest[c]!, onTap: () => onPlace(nearest[c]!)),
          ],
        ],
      ],
    );
  }
}

class _NearestRow extends StatelessWidget {
  const _NearestRow({required this.index, required this.category, required this.place, required this.onTap});
  final int index;
  final PlaceCategory category;
  final Place place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: index == 0 ? null : const Border(top: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          _categoryTile(category, 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.label,
                  style: TextStyle(
                    color: category.color,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
                Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (place.walk != null) _WalkTime(walk: place.walk!),
        ],
      ),
    ),
  );
}

/// Faux champ « Où allez-vous ? » qui ouvre la recherche.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Où allez-vous ?',
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 1.2),
        ),
        child: const Row(
          children: [
            Icon(Icons.search_rounded, color: StudentColors.muted),
            SizedBox(width: 10),
            Text(
              'Où allez-vous ?',
              style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ],
        ),
      ),
    ),
  );
}

/// « Arrêt le plus proche » : nom, lignes, minutes à pied. Le toucher trace
/// l'itinéraire à pied.
class NearestStopCard extends ConsumerWidget {
  const NearestStopCard({super.key, required this.stop, required this.walk, required this.onTap});
  final Stop stop;
  final WalkInfo? walk;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final byRoute = ref.watch(stopsByRouteProvider).value ?? const <String, List<Stop>>{};
    final lines = servingLines(stop, routes, byRoute);
    final w = walk;
    return Semantics(
      button: true,
      label: 'Arrêt le plus proche, ${stop.name}${w == null ? '' : ', ${walkMinutes(w)} à pied'}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
                  child: Icon(stopIcon(stop), color: StudentColors.ink),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ARRÊT LE PLUS PROCHE', style: _caption(), maxLines: 1),
                      const SizedBox(height: 4),
                      Text(
                        stop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      if (lines.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(spacing: 4, children: [for (final (i, _) in lines) LineNumberDot(index: i, size: 20)]),
                      ],
                    ],
                  ),
                ),
                if (w != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${w.estimated ? '≈ ' : ''}${w.minutes}',
                              style: displayStyle(26, weight: FontWeight.w800),
                            ),
                            TextSpan(text: ' min', style: displayStyle(14)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(walkDetail(w), style: const TextStyle(color: StudentColors.muted, fontSize: 11.5)),
                    ],
                  )
                else
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Position absente : l'inviter à l'activer (ou à l'autoriser dans les réglages).
class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.denied, required this.onLocate, required this.onOpenSettings});
  final bool denied;
  final VoidCallback onLocate;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: StudentColors.hairline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              denied ? Icons.location_disabled_rounded : Icons.my_location_rounded,
              color: denied ? StudentColors.muted : Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    denied ? 'Localisation refusée' : 'Position inconnue',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Autorisez la position pour voir l\'arrêt le plus proche et les lieux autour de vous. '
                    'Les cars restent visibles.',
                    style: TextStyle(color: StudentColors.muted, fontSize: 12.5, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: StudentColors.ink,
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: onLocate,
                child: Text(denied ? 'Autoriser' : 'Me localiser'),
              ),
            ),
            if (denied) ...[
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: StudentColors.hairline),
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: onOpenSettings,
                  child: const Text('Ouvrir les réglages'),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

/// Le service des lieux ne répond pas : l'arrêt le plus proche reste là.
class _DownCard extends StatelessWidget {
  const _DownCard({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.cloud_off_rounded, color: StudentColors.mutedLight),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lieux indisponibles pour le moment',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Le service des lieux ne répond pas. L\'arrêt le plus proche et les cars restent disponibles.',
                    style: TextStyle(color: StudentColors.muted, fontSize: 13, height: 1.45),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _WhiteButton(icon: Icons.refresh_rounded, label: 'Réessayer', onTap: onRetry, height: 48),
      ],
    ),
  );
}

class _WhiteButton extends StatelessWidget {
  const _WhiteButton({required this.icon, required this.label, required this.onTap, this.height = 52});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onTap,
    style: FilledButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: StudentColors.ink,
      minimumSize: Size.fromHeight(height),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
    ),
    icon: Icon(icon, size: 20),
    label: Text(label),
  );
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Colors.white.withValues(alpha: 0.06),
      side: BorderSide(color: Colors.white.withValues(alpha: 0.28), width: 1.4),
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
    ),
    icon: Icon(icon, size: 20),
    label: Text(label),
  );
}

Widget _backButton(VoidCallback onTap, {String tooltip = 'Retour'}) => Transform.translate(
  offset: const Offset(-8, 0),
  child: IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
  ),
);

// ------------------------------------------------------------------ liste

/// Lieux d'une catégorie, du plus proche à pied au plus loin.
class PlacesListView extends StatelessWidget {
  const PlacesListView({
    super.key,
    required this.category,
    required this.places,
    required this.loading,
    required this.error,
    required this.onSelect,
    required this.onBack,
    required this.onCategory,
    required this.onRetry,
  });

  final PlaceCategory category;
  final List<Place> places;
  final bool loading;
  final String? error;
  final ValueChanged<Place> onSelect;
  final VoidCallback onBack;
  final ValueChanged<PlaceCategory> onCategory;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = category;
    final n = places.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _backButton(onBack),
            _categoryTile(c, 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.label, style: displayStyle(20)),
                  const SizedBox(height: 3),
                  Text(
                    loading
                        ? 'Recherche autour de vous…'
                        : error != null
                        ? 'Lieux indisponibles'
                        : n == 0
                        ? 'Aucun lieu à moins de ${formatDistance(kAroundRadius)}'
                        : '$n lieu${n > 1 ? 'x' : ''} · du plus proche à pied au plus loin',
                    style: const TextStyle(color: StudentColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CategoryChips(current: c, onCategory: onCategory),
        const SizedBox(height: 12),
        if (loading)
          for (var i = 0; i < 4; i++) _ghostRow(i, number: true)
        else if (error != null) ...[
          Text(error!, style: const TextStyle(color: StudentColors.muted, fontSize: 13, height: 1.45)),
          const SizedBox(height: 12),
          _WhiteButton(icon: Icons.refresh_rounded, label: 'Réessayer', onTap: onRetry, height: 48),
        ] else if (n == 0)
          Text(
            'Aucun lieu de ce type n\'est connu d\'OpenStreetMap autour de vous. Essayez une autre catégorie '
            'ou la recherche.',
            style: const TextStyle(color: StudentColors.muted, fontSize: 13, height: 1.45),
          )
        else
          for (final (i, p) in places.indexed) _ListRow(index: i, place: p, color: c.color, onTap: () => onSelect(p)),
      ],
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({required this.index, required this.place, required this.color, required this.onTap});
  final int index;
  final Place place;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final first = index == 0;
    final row = Row(
      children: [
        SizedBox(
          width: 22,
          child: Text(
            '${index + 1}',
            textAlign: TextAlign.center,
            style: displayStyle(14, color: first ? color : StudentColors.muted),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (first)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    'LE PLUS PROCHE',
                    style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
                  ),
                ),
              Text(
                place.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: first ? 16 : 14.5),
              ),
              if (place.address.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  place.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: StudentColors.muted, fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (place.walk != null) _WalkTime(walk: place.walk!, size: first ? 20 : 15.5),
      ],
    );
    if (first) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: row,
            ),
          ),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          border: index > 1 ? const Border(top: BorderSide(color: _line)) : null,
        ),
        child: row,
      ),
    );
  }
}

// ------------------------------------------------------------------ fiche

/// Fiche d'un lieu : temps à pied d'abord, itinéraire, arrêt UniBus le plus
/// proche du lieu et son prochain car.
class PlaceDetailView extends StatelessWidget {
  const PlaceDetailView({
    super.key,
    required this.place,
    required this.me,
    required this.route,
    required this.routing,
    required this.nearestStop,
    required this.now,
    required this.onClose,
    required this.onWalk,
    required this.onStopWalk,
    required this.onStop,
  });

  final Place place;
  final LatLng? me;

  /// Itinéraire affiché (null : aucun).
  final WalkRoute? route;

  /// Calcul de l'itinéraire en cours.
  final bool routing;
  final Stop? nearestStop;
  final DateTime now;
  final VoidCallback onClose;
  final VoidCallback onWalk;
  final VoidCallback onStopWalk;
  final ValueChanged<Stop> onStop;

  @override
  Widget build(BuildContext context) {
    final straight = me == null ? null : metersBetween(me!, place.position);
    final far = straight != null && straight > kWalkableMeters;
    final walk = route?.info ?? place.walk ?? (straight == null ? null : WalkInfo.estimate(straight));
    final bird = route?.estimated ?? false;
    final shown = route != null;
    final subtitle = switch (place.kind) {
      PlaceKind.quarter || PlaceKind.stop => [place.kindLabel, ?place.quarter].join(' · '),
      _ =>
        '${place.kindLabel}${place.street == null && place.quarter == null ? '' : ' · '}'
            '${[?place.street, ?place.quarter].join(', ')}',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CategoryTile(place: place, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: displayStyle(19).copyWith(height: 1.15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: StudentColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Fermer',
              onPressed: onClose,
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.08)),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (walk == null)
          const Text(
            'Activez votre position pour connaître le temps à pied.',
            style: TextStyle(color: StudentColors.muted, fontSize: 13),
          )
        else if (far)
          _BigFigure(
            value: formatDistance(straight).replaceAll(' km', ''),
            unit: 'km',
            title: 'Trop loin à pied',
            subtitle: 'Distance à vol d’oiseau',
          )
        else
          _BigFigure(
            icon: Icons.directions_walk_rounded,
            value: '${walk.estimated ? '≈' : ''}${walk.minutes}',
            unit: 'min',
            title: walk.estimated ? '${formatDistance(walk.meters)} à vol d’oiseau' : walkDetail(walk),
            subtitle: 'Arrivée vers ${formatTime(now.add(walk.duration))}',
          ),
        if (bird) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _orange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _orange.withValues(alpha: 0.4)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.straighten_rounded, size: 18, color: _orange),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Itinéraire à pied indisponible. Estimation à vol d\'oiseau : le trajet réel sera plus long.',
                    style: TextStyle(color: _orange, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!far && me != null) ...[
          const SizedBox(height: 14),
          if (routing)
            const _GhostButton(icon: Icons.hourglass_top_rounded, label: 'Calcul de l’itinéraire…', onTap: null)
          else if (bird)
            _GhostButton(icon: Icons.refresh_rounded, label: 'Recalculer par les rues', onTap: onWalk)
          else if (shown)
            _GhostButton(icon: Icons.close_rounded, label: 'Arrêter l’itinéraire', onTap: onStopWalk)
          else
            _WhiteButton(icon: Icons.directions_walk_rounded, label: 'Itinéraire à pied', onTap: onWalk),
        ],
        if (place.kind != PlaceKind.stop && nearestStop != null)
          StopLink(place: place, stop: nearestStop!, compact: shown, now: now, onTap: () => onStop(nearestStop!)),
      ],
    );
  }
}

/// Grand chiffre de la fiche : « 8 min » ou « 3,3 km ».
class _BigFigure extends StatelessWidget {
  const _BigFigure({this.icon, required this.value, required this.unit, required this.title, required this.subtitle});
  final IconData? icon;
  final String value;
  final String unit;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      if (icon != null) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Icon(icon, size: 34, color: Colors.white),
        ),
        const SizedBox(width: 10),
      ],
      Text(
        value,
        style: displayStyle(icon == null ? 56 : 64, weight: FontWeight.w800).copyWith(height: 0.9, letterSpacing: -2.5),
      ),
      const SizedBox(width: 6),
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(unit, style: displayStyle(17)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Container(
          padding: const EdgeInsets.only(left: 12, bottom: 2),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: Colors.white.withValues(alpha: 0.14))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(color: StudentColors.muted, fontSize: 12)),
            ],
          ),
        ),
      ),
    ],
  );
}

/// Arrêt UniBus le plus proche du lieu, et son prochain car.
class StopLink extends ConsumerWidget {
  const StopLink({
    super.key,
    required this.place,
    required this.stop,
    required this.compact,
    required this.now,
    required this.onTap,
  });
  final Place place;
  final Stop stop;
  final bool compact;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final byRoute = ref.watch(stopsByRouteProvider).value ?? const <String, List<Stop>>{};
    final buses = ref.watch(liveBusesProvider).values;
    final lines = servingLines(stop, routes, byRoute);
    final m = metersBetween(stop.position, place.position);
    final w = WalkInfo.estimate(m);

    // Prochain car vers cet arrêt (estimation, comme sur la fiche d'arrêt).
    (BusLocation, RouteLine, Duration)? next;
    for (final (_, r) in lines) {
      for (final b in buses.where((b) => b.routeId == r.id)) {
        final d = estimateArrival(bus: b, route: r, stops: byRoute[r.id] ?? const [], target: stop, now: now).duration;
        if (d != null && (next == null || d < next.$3)) next = (b, r, d);
      }
    }
    final campus = stopIcon(stop) == Icons.school_rounded;

    return Padding(
      padding: EdgeInsets.only(top: compact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact) ...[Text('ARRÊT UNIBUS LE PLUS PROCHE DU LIEU', style: _caption()), const SizedBox(height: 8)],
          Material(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    if (campus)
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
                        child: const Icon(Icons.school_rounded, size: 22, color: StudentColors.ink),
                      )
                    else
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: StudentColors.night,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: lines.isEmpty ? StudentColors.sky : mapLineColor(lines.first.$1),
                            width: 4,
                          ),
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                stop.name,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                              for (final (i, _) in lines) LineNumberDot(index: i, size: 18),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${compact ? 'Arrêt UniBus le plus proche · ' : ''}'
                            'à ${formatDistance(m)} du lieu · ${w.minutes} min à pied',
                            style: const TextStyle(color: StudentColors.muted, fontSize: 12.5),
                          ),
                          if (!compact) ...[
                            const SizedBox(height: 6),
                            if (next != null)
                              Row(
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(color: StudentColors.live, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text:
                                                '${next.$1.busNumber ?? next.$1.busId} · ${next.$2.name} · '
                                                'dans ${formatEta(next.$3)}',
                                          ),
                                          const TextSpan(
                                            text: ' (estimation)',
                                            style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                      style: const TextStyle(
                                        color: StudentColors.live,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              const Text(
                                'Aucun car en approche pour le moment',
                                style: TextStyle(
                                  color: StudentColors.muted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ recherche

/// Recherche « Où allez-vous ? » : récents, catégories, résultats triés par
/// distance, aucun résultat. Occupe la hauteur de l'écran au-dessus des onglets.
class PlaceSearchPanel extends ConsumerStatefulWidget {
  const PlaceSearchPanel({
    super.key,
    required this.me,
    required this.near,
    required this.stops,
    required this.onBack,
    required this.onPick,
    required this.onCategory,
  });

  /// Position de l'étudiant (distances), ou null.
  final LatLng? me;

  /// Centre de recherche (position, sinon centre de la carte).
  final LatLng near;

  /// Arrêts UniBus, cherchés sur le téléphone.
  final List<Stop> stops;
  final VoidCallback onBack;
  final ValueChanged<Place> onPick;
  final ValueChanged<PlaceCategory> onCategory;

  @override
  ConsumerState<PlaceSearchPanel> createState() => _PlaceSearchPanelState();
}

class _PlaceSearchPanelState extends ConsumerState<PlaceSearchPanel> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  List<Place> _results = const [];
  bool _loading = false;
  String? _error;
  String _done = '';
  int _seq = 0;

  static String _norm(String s) {
    const from = 'àâäáãèéêëìíîïòóôöõùúûüçñ';
    const to = 'aaaaaeeeeiiiiooooouuuucn';
    final low = s.toLowerCase();
    final b = StringBuffer();
    for (final ch in low.split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString();
  }

  void _onChanged(String text) {
    setState(() {});
    _debounce?.cancel();
    if (text.trim().length < 2) {
      setState(() {
        _results = const [];
        _error = null;
        _loading = false;
        _done = '';
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 600), () => _run(text.trim()));
  }

  double _dist(Place p) => widget.me == null ? 0 : metersBetween(widget.me!, p.position);

  Future<void> _run(String text) async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    final q = _norm(text);
    final local = [
      for (final s in {for (final s in widget.stops) s.name: s}.values)
        if (_norm(s.name).contains(q)) Place.fromStop(s),
    ];
    try {
      final remote = text.length >= 3
          ? await ref.read(placesServiceProvider).search(text, near: widget.near)
          : const <Place>[];
      if (!mounted || seq != _seq) return;
      final all = [...local, ...remote]..sort((a, b) => _dist(a).compareTo(_dist(b)));
      setState(() {
        _results = all;
        _done = text;
      });
    } catch (_) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = local;
        _done = text;
        _error = local.isEmpty ? 'Recherche indisponible. Vérifiez la connexion.' : null;
      });
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  void _pick(Place p) {
    ref.read(recentPlacesProvider.notifier).add(p);
    widget.onPick(p);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _text.text.trim();
    final recents = ref.watch(recentPlacesProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      children: [
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 10, bottom: 12),
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
        Row(
          children: [
            _backButton(widget.onBack),
            Expanded(
              child: Container(
                height: 52,
                padding: const EdgeInsets.only(left: 14, right: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.2),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        autofocus: true,
                        onChanged: _onChanged,
                        onSubmitted: (t) => t.trim().length >= 2 ? _run(t.trim()) : null,
                        textInputAction: TextInputAction.search,
                        cursorColor: Colors.white,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                        decoration: const InputDecoration(
                          hintText: 'Où allez-vous ?',
                          hintStyle: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w700),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (q.isNotEmpty)
                      IconButton(
                        tooltip: 'Effacer',
                        onPressed: () {
                          _text.clear();
                          _onChanged('');
                          _focus.requestFocus();
                        },
                        icon: const Icon(Icons.cancel_rounded, size: 20, color: StudentColors.muted),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(minHeight: 2, color: Colors.white, backgroundColor: Colors.transparent),
          ),
        if (q.length < 2) ...[
          if (recents.isNotEmpty) ...[
            const _Caption('Récents', top: 20, bottom: 4),
            for (final (i, p) in recents.indexed)
              _ResultRow(index: i, place: p, me: widget.me, recent: true, onTap: () => _pick(p)),
          ],
          const _Caption('Chercher par catégorie', top: 20),
          CategoryChips(onCategory: widget.onCategory),
          const SizedBox(height: 22),
          const Text(
            'Tapez un quartier, une rue ou un lieu. Le temps à pied s\'affiche jusqu\'à 2,5 km.',
            style: TextStyle(color: StudentColors.muted, fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 14),
          const PrivacyNote(long: true),
        ] else if (_error != null) ...[
          const SizedBox(height: 20),
          Text(_error!, style: const TextStyle(color: StudentColors.muted, fontSize: 13.5)),
          const SizedBox(height: 12),
          _WhiteButton(icon: Icons.refresh_rounded, label: 'Réessayer', onTap: () => _run(q), height: 48),
        ] else if (_results.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text('${_results.length} RÉSULTAT${_results.length > 1 ? 'S' : ''}', style: _caption()),
                ),
                if (widget.me != null)
                  const Text(
                    'Triés par distance',
                    style: TextStyle(color: StudentColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),
          for (final (i, p) in _results.indexed)
            _ResultRow(index: i, place: p, me: widget.me, query: q, onTap: () => _pick(p)),
        ] else if (!_loading && _done == q) ...[
          const SizedBox(height: 40),
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), shape: BoxShape.circle),
              child: const Icon(Icons.search_off_rounded, size: 30, color: StudentColors.mutedLight),
            ),
          ),
          const SizedBox(height: 16),
          Text('Aucun résultat pour « $q »', textAlign: TextAlign.center, style: displayStyle(18)),
          const SizedBox(height: 8),
          const Text(
            'Vérifiez l\'orthographe, ou cherchez un quartier, une rue ou un lieu d\'Abidjan.',
            textAlign: TextAlign.center,
            style: TextStyle(color: StudentColors.muted, fontSize: 13.5, height: 1.5),
          ),
          const _Caption('Ou cherchez par catégorie', top: 26),
          CategoryChips(onCategory: widget.onCategory),
        ],
      ],
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.index,
    required this.place,
    required this.me,
    required this.onTap,
    this.query = '',
    this.recent = false,
  });
  final int index;
  final Place place;
  final LatLng? me;
  final String query;
  final bool recent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = me == null ? null : metersBetween(me!, place.position);
    final where = place.quarter ?? place.street;
    final leading = recent
        ? Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), shape: BoxShape.circle),
            child: const Icon(Icons.history_rounded, size: 20, color: StudentColors.muted),
          )
        : place.category != null || place.kind == PlaceKind.stop
        ? CategoryTile(place: place, size: 38)
        : Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(place.icon, size: 20, color: Colors.white),
          );

    // Partie tapée mise en évidence dans le nom.
    final name = place.name;
    final at = query.isEmpty ? -1 : name.toLowerCase().indexOf(query.toLowerCase());
    final nameStyle = TextStyle(
      color: query.isEmpty ? Colors.white : StudentColors.mutedLight,
      fontWeight: FontWeight.w800,
      fontSize: 15,
    );

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          border: index == 0 ? null : const Border(top: BorderSide(color: _line)),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    at < 0
                        ? TextSpan(text: name)
                        : TextSpan(
                            children: [
                              TextSpan(text: name.substring(0, at)),
                              TextSpan(
                                text: name.substring(at, at + query.length),
                                style: const TextStyle(color: Colors.white),
                              ),
                              TextSpan(text: name.substring(at + query.length)),
                            ],
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: nameStyle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [place.kindLabel, ?where].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: StudentColors.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (d != null) ...[
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDistance(d),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                  // Temps à pied seulement jusqu'à 2,5 km (au-delà, le car).
                  if (!recent && d <= kWalkableMeters) ...[
                    const SizedBox(height: 3),
                    Text(
                      '≈ ${WalkInfo.estimate(d).minutes} min à pied',
                      style: const TextStyle(color: StudentColors.muted, fontSize: 11.5),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
