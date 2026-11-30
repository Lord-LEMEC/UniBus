import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../models/enums.dart';
import '../theme/app_colors.dart';

/// Carte blanche arrondie, bloc de base du back-office.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Petite étiquette d'état colorée (actif, en direct, nouveau...).
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.showDot = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: foreground, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bandeau « MODE DÉMO » affiché en haut de l'application, pour indiquer
/// clairement que les données sont fictives (cohérent avec l'app de l'équipe).
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.warnBg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.science_outlined, size: 16, color: AppColors.warnFg),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              'MODE DÉMO · données fictives, aucun serveur réel',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.warnFg,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Étiquette d'état d'activité (Actif / Désactivé / Maintenance), aux couleurs
/// cohérentes dans tout le back-office.
class ActivityStatusChip extends StatelessWidget {
  const ActivityStatusChip({super.key, required this.status});

  final ActivityStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      ActivityStatus.active => (AppColors.liveBg, AppColors.liveFg),
      ActivityStatus.inactive => (AppColors.neutralBg, AppColors.neutralFg),
      ActivityStatus.maintenance => (AppColors.warnBg, AppColors.warnFg),
    };
    return StatusChip(label: status.label, background: bg, foreground: fg);
  }
}

/// Carte de statistique du tableau de bord : icône, valeur, libellé.
///
/// Style « liquid glass » (verre dépoli) demandé par l'équipe : fond
/// translucide flouté ([BackdropFilter]), bordure claire façon reflet et
/// halo coloré par l'accent. L'effet ressort grâce au fond décoratif
/// ([GlassBackdrop]) placé derrière la grille.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.accent = AppColors.sky,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            // Dégradé translucide : plus clair en haut à gauche (reflet).
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.70),
                Colors.white.withValues(alpha: 0.28),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.70),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.18),
                blurRadius: 24,
                spreadRadius: -4,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Puce d'icône, verre teinté par l'accent.
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(alpha: 0.30),
                      accent.withValues(alpha: 0.12),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(height: 16),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                  height: 1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fond décoratif derrière une grille de cartes « liquid glass ».
/// Peint un léger dégradé et quelques halos colorés diffus : c'est ce que
/// le flou des [StatCard] vient dépolir, ce qui donne l'effet de verre.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.skyTint, Color(0xFFF3F7FB)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(top: -40, left: -30, child: _blob(AppColors.sky, 190)),
            Positioned(
                bottom: -50, right: -20, child: _blob(AppColors.gold, 170)),
            Positioned(
                top: 20, right: 140, child: _blob(AppColors.skyDeep, 150)),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }

  static Widget _blob(Color color, double size) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: 0.38),
                color.withValues(alpha: 0.0),
              ],
            ),
          ),
        ),
      );
}

/// Titre de section (titre + sous-titre optionnel).
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: const TextStyle(fontSize: 14, color: AppColors.muted),
          ),
        ],
      ],
    );
  }
}

/// Panneau « module à venir » : utilisé pour les écrans encore à construire
/// (étapes 3 à 7). Montre ce qui est prévu pour la page.
class ComingSoonPanel extends StatelessWidget {
  const ComingSoonPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.plannedFeatures,
  });

  final IconData icon;
  final String title;
  final List<String> plannedFeatures;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SoftCard(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.skyTint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: AppColors.skyDeep, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const StatusChip(
                    label: 'À venir',
                    background: AppColors.warnBg,
                    foreground: AppColors.warnFg,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Cet écran sera construit dans une prochaine étape. Fonctionnalités prévues :',
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              ...plannedFeatures.map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_outline,
                          size: 20, color: AppColors.sky),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          f,
                          style: const TextStyle(
                              fontSize: 14, color: AppColors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
