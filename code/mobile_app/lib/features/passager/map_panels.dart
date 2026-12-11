import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/geo.dart' show PathGeometry;
import '../../models/bus_location.dart';
import '../../models/transit.dart';
import '../../providers/core_providers.dart';
import '../../models/service_message.dart';
import '../../widgets/liquid_glass.dart';
import 'around_me.dart' show metersBetween;
import 'bus_3d.dart';
import 'eta.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Composants de la carte en temps réel (maquette Claude Design, lot 05).

const _orange = AppColors.nightWarning;
const _red = AppColors.nightDanger;

/// Couleur d'une ligne, éclaircie pour la carte de nuit.
Color mapLineColor(int index) => Color.lerp(AppColors.lineColor(index), Colors.white, 0.38)!;

/// Pastille ronde du numéro de ligne.
class LineNumberDot extends StatelessWidget {
  const LineNumberDot({super.key, required this.index, this.size = 22});
  final int index;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: AppColors.lineColor(index), shape: BoxShape.circle),
    child: Text(
      '${index + 1}',
      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: size * 0.5),
    ),
  );
}

/// Barre du haut : titre, compte des cars, état de la connexion.
class MapTopBar extends ConsumerWidget {
  const MapTopBar({super.key, required this.title, required this.subtitle, this.onBack, this.error});
  final String title;
  final String subtitle;
  final VoidCallback? onBack;
  final String? error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final socketUp = ref.watch(realtimeConnectedProvider).value ?? false;
    final online = ref.watch(onlineProvider).value ?? true;
    final Widget pill = !online
        ? _pill('Hors ligne', _red, const Icon(Icons.cloud_off_rounded, size: 13, color: _red))
        : socketUp
        ? _pill(
            'Temps réel',
            StudentColors.live,
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(color: StudentColors.live, shape: BoxShape.circle),
            ),
          )
        : _pill(
            'Reconnexion…',
            _orange,
            const SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.6, color: _orange)),
          );

    return LiquidGlass(
      radius: 24,
      padding: EdgeInsets.fromLTRB(onBack == null ? 18 : 6, 10, 10, 10),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(
              tooltip: 'Toutes les lignes',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: displayStyle(16), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text(
                  error ?? subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: error != null ? StudentColors.errorText : StudentColors.muted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          pill,
        ],
      ),
    );
  }

  Widget _pill(String label, Color color, Widget lead) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color.withValues(alpha: 0.4)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        lead,
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5),
        ),
      ],
    ),
  );
}

/// Filtre de ligne avec le nombre de cars en service.
class LineCountChip extends StatelessWidget {
  const LineCountChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
    this.count,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (color != null) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
        ],
        Text(
          label,
          style: TextStyle(
            color: selected ? StudentColors.ink : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 7),
          Container(
            constraints: const BoxConstraints(minWidth: 20),
            height: 20,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              color: selected ? StudentColors.ink : Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.85),
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: count == null ? label : '$label, $count cars',
        child: GestureDetector(
          onTap: onTap,
          child: selected
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                  child: content,
                )
              : LiquidGlass(
                  radius: 999,
                  shadow: false,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: content,
                ),
        ),
      ),
    );
  }
}

/// Bandeau hors ligne ou reconnexion, sous les filtres.
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key, required this.offline, required this.lastPosition, required this.onRetry});
  final bool offline;
  final DateTime? lastPosition;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final title = offline ? 'Pas de connexion Internet' : 'Connexion perdue, nouvelle tentative…';
    final text = offline
        ? 'Positions figées${lastPosition == null ? '' : ' depuis ${formatTime(lastPosition!)}'}. '
              'Elles ne sont pas en direct.'
        : 'Positions reçues ${lastPosition == null ? 'il y a peu' : formatAgo(lastPosition!, now)}. '
              'Au-delà de 30 s, elles passeront en « non actualisée ».';
    return LiquidGlass(
      radius: 20,
      tint: offline ? StudentColors.glassTintOffline : StudentColors.glassTint,
      tintOpacity: 0.62,
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Row(
        children: [
          offline
              ? const Icon(Icons.cloud_off_rounded, color: _red)
              : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: _orange)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(text, style: const TextStyle(color: StudentColors.muted, fontSize: 12)),
              ],
            ),
          ),
          if (offline) ...[
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: StudentColors.ink,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: onRetry,
              child: const Text('Réessayer'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Annonce de l'administration (blanche) ou incident sur une ligne (orangé),
/// posée au-dessus du panneau.
class ServiceMessageCard extends StatelessWidget {
  const ServiceMessageCard({super.key, required this.message, required this.receivedAt, required this.onClose});
  final ServiceMessage message;
  final DateTime receivedAt;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final incident = message.isIncident;
    final fg = incident ? Colors.white : StudentColors.ink;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
        decoration: BoxDecoration(
          color: incident ? StudentColors.incident : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: StudentColors.shadow, blurRadius: 18, offset: Offset(0, 8))],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: incident ? Colors.white.withValues(alpha: 0.18) : StudentColors.ink,
                shape: BoxShape.circle,
              ),
              child: Icon(incident ? Icons.traffic_rounded : Icons.campaign_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${incident ? 'INCIDENT' : 'ANNONCE · ADMINISTRATION'} · ${formatAgo(receivedAt, DateTime.now())}',
                    style: TextStyle(
                      color: fg.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w800,
                      fontSize: 10.5,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${message.title} : ${message.message}',
                    style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.3),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Fermer',
              onPressed: onClose,
              icon: Icon(Icons.close_rounded, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

/// État d'un car : libellé et couleur (jamais « en direct » si ancien).
(String, Color) freshnessLabel(BusLocation bus, DateTime now) => bus.paused
    ? ('En pause', Colors.white)
    : switch (bus.freshness(now)) {
        Freshness.live => ('En direct', StudentColors.live),
        Freshness.stale => ('Non actualisée · ${formatTime(bus.recordedAt)}', _orange),
        Freshness.unavailable => ('Indisponible', _red),
      };

/// Rangée « Cars en route » : pastille de ligne, car, minutes et état.
class BusRowCard extends StatelessWidget {
  const BusRowCard({
    super.key,
    required this.bus,
    required this.route,
    required this.index,
    required this.minutes,
    required this.now,
    required this.onTap,
  });

  final BusLocation bus;
  final RouteLine? route;
  final int index;

  /// Texte du temps d'attente (« 2 min »), null si inconnu.
  final String? minutes;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final live = bus.freshness(now) == Freshness.live && !bus.paused;
    final (label, color) = freshnessLabel(bus, now);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                LineNumberDot(index: index, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bus.busNumber ?? bus.busId,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${route?.name ?? ''} · vers ${route?.destination ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: StudentColors.muted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      live ? (minutes ?? '--') : '--',
                      style: displayStyle(18, color: live ? Colors.white : StudentColors.muted),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (bus.paused)
                          const Icon(Icons.pause_rounded, size: 12, color: Colors.white)
                        else if (!live)
                          const Icon(Icons.history_rounded, size: 12, color: _orange)
                        else
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                          ),
                        const SizedBox(width: 4),
                        Text(
                          label,
                          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fiche du car : photo, état, minutes, frise des arrêts, mesures, suivi.
class BusDetailCard extends ConsumerWidget {
  const BusDetailCard({
    super.key,
    required this.bus,
    required this.route,
    required this.index,
    required this.now,
    required this.following,
    required this.onClose,
    required this.onToggleFollow,
    required this.onCenter,
  });

  final BusLocation bus;
  final RouteLine? route;
  final int index;
  final DateTime now;
  final bool following;
  final VoidCallback onClose;
  final VoidCallback onToggleFollow;
  final VoidCallback onCenter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = route;
    final stops = r == null ? const <Stop>[] : ref.watch(stopsByRouteProvider).value?[r.id] ?? const <Stop>[];
    final eta = r == null ? null : estimateArrival(bus: bus, route: r, stops: stops, now: now);
    final fresh = bus.freshness(now);
    final live = fresh == Freshness.live && !bus.paused;
    final unavailable = fresh == Freshness.unavailable && !bus.paused;
    final ago = formatAgo(bus.recordedAt, now);

    // Bandeau d'état, en toutes lettres.
    final (bannerText, bannerColor, bannerIcon) = bus.paused
        ? (
            'En pause depuis ${formatTime(bus.recordedAt)} · trajet suspendu par le chauffeur',
            Colors.white,
            Icons.pause_rounded,
          )
        : switch (fresh) {
            Freshness.live => ('En direct · mis à jour $ago', StudentColors.live, Icons.circle),
            Freshness.stale => (
              'Non actualisée · dernière position à ${formatTime(bus.recordedAt)} ($ago)',
              _orange,
              Icons.history_rounded,
            ),
            Freshness.unavailable => (
              'Position indisponible · le car ne transmet aucune position',
              _red,
              Icons.location_disabled_rounded,
            ),
          };

    final (bigTitle, bigSub) = bus.paused
        ? ('Estimation en attente', 'Le car est à l\'arrêt')
        : unavailable
        ? ('Aucune estimation', 'Aucune donnée reçue')
        : ('Estimation impossible', 'Position trop ancienne');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox(
              width: 70,
              height: 46,
              child: BusStill(heading: 270, dim: !live, size: const Size(70, 46)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Car ${bus.busNumber ?? bus.busId}', style: displayStyle(22)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      LineNumberDot(index: index, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${r?.name ?? ''} · vers ${r?.destination ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Fermer la fiche',
              onPressed: onClose,
              style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.08)),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: bannerColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: bannerColor.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(bannerIcon, size: live ? 9 : 16, color: bannerColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  bannerText,
                  style: TextStyle(color: bannerColor, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Temps d'attente, ou explication quand il n'y en a pas.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (live && eta?.duration != null) ...[
                Text(
                  '${math.max(1, eta!.duration!.inMinutes)}',
                  style: displayStyle(52, weight: FontWeight.w800).copyWith(height: 0.9),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 6, bottom: 6),
                  child: Text('min', style: displayStyle(18, color: StudentColors.muted)),
                ),
              ] else ...[
                for (var i = 0; i < 2; i++)
                  Container(
                    margin: const EdgeInsets.only(right: 6, bottom: 12),
                    width: 26,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('min', style: displayStyle(18, color: StudentColors.muted)),
                ),
              ],
              const VerticalDivider(width: 28, thickness: 1, color: StudentColors.hairline),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        live
                            ? (eta?.nextStop == null
                                  ? (eta?.reason ?? 'Estimation indisponible')
                                  : 'avant ${eta!.nextStop!.name}')
                            : bigTitle,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      Text(
                        live ? 'Temps estimé' : bigSub,
                        style: const TextStyle(color: StudentColors.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!unavailable && r != null && stops.length > 1) ...[
          const SizedBox(height: 14),
          _StopStrip(route: r, stops: stops, bus: bus, nextStop: eta?.nextStop, color: mapLineColor(index), dim: !live),
        ],
        const SizedBox(height: 14),
        if (unavailable)
          Text(
            'Le car ${bus.busNumber ?? bus.busId} est en service sur la ${r?.name ?? 'ligne'} mais n\'envoie pas sa '
            'position. Il n\'apparaît pas sur la carte tant qu\'aucune position n\'est reçue.',
            style: const TextStyle(color: StudentColors.muted, fontSize: 13, height: 1.4),
          )
        else ...[
          Row(
            children: [
              _Metric(
                icon: Icons.straighten_rounded,
                label: 'Distance restante',
                value: !live || eta?.distanceMeters == null ? '-' : formatDistance(eta!.distanceMeters!),
              ),
              _Metric(
                icon: Icons.speed_rounded,
                label: 'Vitesse',
                value: bus.paused ? '0 km/h' : (!live || bus.speed == null ? '-' : '${bus.speed!.round()} km/h'),
              ),
              _Metric(
                icon: Icons.schedule_rounded,
                label: 'Mise à jour',
                value: live || bus.paused ? ago : 'à ${formatTime(bus.recordedAt)}',
                valueColor: live || bus.paused ? Colors.white : _orange,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (live || bus.paused)
            OutlinedButton.icon(
              onPressed: onToggleFollow,
              style: OutlinedButton.styleFrom(
                foregroundColor: following ? StudentColors.ink : Colors.white,
                backgroundColor: following ? Colors.white : Colors.white.withValues(alpha: 0.06),
                side: BorderSide(color: following ? Colors.white : StudentColors.hairline),
                minimumSize: const Size.fromHeight(52),
              ),
              icon: Icon(following ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded),
              label: Text(following ? 'Suivi du car activé' : 'Suivre le car'),
            )
          else
            OutlinedButton.icon(
              onPressed: onCenter,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: StudentColors.hairline),
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(Icons.history_rounded),
              label: const Text('Centrer sur la dernière position'),
            ),
        ],
        const SizedBox(height: 10),
        const Text(
          "L'heure d'arrivée est une estimation, pas une heure garantie.",
          textAlign: TextAlign.center,
          style: TextStyle(color: StudentColors.muted, fontSize: 11.5),
        ),
      ],
    );
  }
}

/// Frise des arrêts de la ligne, avec le car à sa position le long du tracé.
class _StopStrip extends StatelessWidget {
  const _StopStrip({
    required this.route,
    required this.stops,
    required this.bus,
    required this.nextStop,
    required this.color,
    required this.dim,
  });
  final RouteLine route;
  final List<Stop> stops;
  final BusLocation bus;
  final Stop? nextStop;
  final Color color;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final geo = PathGeometry(route.path);
    final len = geo.length <= 0 ? 1.0 : geo.length;
    final stopAt = [for (final s in stops) (geo.project(s.position).along / len).clamp(0.0, 1.0)];
    final busAt = (geo.project(bus.position).along / len).clamp(0.0, 1.0);
    final next = nextStop == null ? -1 : stops.indexWhere((s) => s.id == nextStop!.id);
    final c = dim ? StudentColors.muted : color;

    return SizedBox(
      height: 46,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth - 24;
          double x(double f) => 12 + f * w;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Trait de la ligne : parcouru plein, restant atténué.
              Positioned(
                left: 12,
                width: w,
                top: 11,
                height: 3,
                child: ColoredBox(color: c.withValues(alpha: 0.3)),
              ),
              Positioned(
                left: 12,
                width: busAt * w,
                top: 11,
                height: 3,
                child: ColoredBox(color: c),
              ),
              for (var i = 0; i < stops.length; i++)
                Positioned(
                  left: x(stopAt[i]) - (i == next ? 8 : 5),
                  top: i == next ? 4.5 : 7.5,
                  child: Container(
                    width: i == next ? 16 : 10,
                    height: i == next ? 16 : 10,
                    decoration: BoxDecoration(
                      color: stopAt[i] <= busAt ? c : StudentColors.night,
                      shape: BoxShape.circle,
                      border: Border.all(color: i == next ? Colors.white : c, width: i == next ? 3 : 2),
                    ),
                  ),
                ),
              // Le car.
              Positioned(
                left: x(busAt) - 13,
                top: 0,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c, width: 2),
                  ),
                  child: const Icon(Icons.directions_bus_rounded, size: 16, color: StudentColors.ink),
                ),
              ),
              if (next >= 0)
                Positioned(
                  left: (x(stopAt[next]) - 50).clamp(0.0, box.maxWidth - 100),
                  width: 100,
                  top: 28,
                  child: Text(
                    stops[next].name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11.5),
                  ),
                ),
              if (next != stops.length - 1)
                Positioned(
                  right: 0,
                  width: 120,
                  top: 28,
                  child: Text(
                    stops.last.name,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: StudentColors.muted, fontSize: 11),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value, this.valueColor = Colors.white});
  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: StudentColors.sky),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: valueColor, fontWeight: FontWeight.w800, fontSize: 14),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: StudentColors.muted, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

/// Fiche d'un arrêt : lignes desservies, prochains passages, favori.
class StopDetailCard extends ConsumerWidget {
  const StopDetailCard({
    super.key,
    required this.stop,
    required this.me,
    required this.now,
    required this.onClose,
    required this.onSelectBus,
    required this.onWalk,
  });
  final Stop stop;
  final LatLng? me;
  final DateTime now;
  final VoidCallback onClose;
  final ValueChanged<BusLocation> onSelectBus;
  final VoidCallback onWalk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final stopsByRoute = ref.watch(stopsByRouteProvider).value ?? const <String, List<Stop>>{};
    final buses = ref.watch(liveBusesProvider).values.toList();
    final favorite = ref.watch(favoritesProvider.select((f) => f.stopIds.contains(stop.id)));

    // Lignes qui desservent l'arrêt.
    final serving = [
      for (var i = 0; i < routes.length; i++)
        if ((stopsByRoute[routes[i].id] ?? const <Stop>[]).any((s) => s.id == stop.id)) (i, routes[i]),
    ];

    // Prochains passages : en direct d'abord (par minutes), puis les autres.
    final passages = <(int, RouteLine, BusLocation, Duration?)>[];
    for (final (i, r) in serving) {
      for (final b in buses.where((b) => b.routeId == r.id)) {
        final eta = estimateArrival(bus: b, route: r, stops: stopsByRoute[r.id] ?? const [], target: stop, now: now);
        passages.add((i, r, b, eta.duration));
      }
    }
    passages.sort((a, b) {
      final x = a.$4, y = b.$4;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    });

    final distance = me == null ? null : metersBetween(me!, stop.position);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.directions_bus_filled_rounded, color: StudentColors.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(stop.name, style: displayStyle(20), maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(
                    '${serving.length == 1 ? 'Départ de 1 ligne' : 'Départ des ${serving.length} lignes'}'
                    '${distance == null ? '' : ' · ${formatDistance(distance)}'}',
                    style: const TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
              onPressed: () => ref.read(favoritesProvider.notifier).toggleStop(stop.id),
              icon: Icon(favorite ? Icons.star_rounded : Icons.star_outline_rounded, color: Colors.white),
            ),
            IconButton(
              tooltip: 'Fermer la fiche',
              onPressed: onClose,
              style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.08)),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, r) in serving)
              Container(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: StudentColors.hairline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LineNumberDot(index: i, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      'vers ${r.destination}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Text('Prochains passages', style: displayStyle(17)),
            const Spacer(),
            const Text('Temps estimés', style: TextStyle(color: StudentColors.muted, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 10),
        if (passages.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Aucun car en service sur les lignes de cet arrêt.',
              style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
            ),
          ),
        for (final (i, r, b, d) in passages)
          BusRowCard(
            bus: b,
            route: r,
            index: i,
            minutes: d == null ? null : formatEta(d),
            now: now,
            onTap: () => onSelectBus(b),
          ),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: me == null ? null : onWalk,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: StudentColors.hairline),
            minimumSize: const Size.fromHeight(48),
          ),
          icon: const Icon(Icons.directions_walk_rounded),
          label: Text(me == null ? 'Itinéraire à pied (position requise)' : 'Itinéraire à pied jusqu\'à l\'arrêt'),
        ),
      ],
    );
  }
}
