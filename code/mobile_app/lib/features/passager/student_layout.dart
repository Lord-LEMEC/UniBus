import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/liquid_glass.dart';
import 'student_style.dart';

/// Mise en page commune des onglets de l'espace étudiant (Lignes, Profil) :
/// même langage que « Mon car » (surtitre, grand titre, filet), contenu
/// centré sur une largeur de lecture, réglages groupés dans du verre.

/// Largeur de lecture maximale : sur ordinateur, le contenu ne s'étire pas
/// sur tout l'écran.
const kStudentContentWidth = 1120.0;

/// Marges latérales selon la largeur de l'écran.
double studentGutter(double width) => width >= 900 ? 40 : 20;

/// Centre [child] et limite sa largeur.
class StudentContent extends StatelessWidget {
  const StudentContent({super.key, required this.child, this.maxWidth = kStudentContentWidth});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// En-tête d'onglet : surtitre en capitales, grand titre, ligne de résumé
/// facultative, puis un filet.
class StudentPageHeader extends StatelessWidget {
  const StudentPageHeader({super.key, required this.eyebrow, required this.title, this.summary});
  final String eyebrow;
  final String title;

  /// Résumé sous le titre (texte ou rangée d'indicateurs).
  final Widget? summary;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(eyebrow),
        const SizedBox(height: 10),
        Semantics(header: true, child: Text(title, style: displayStyle(wide ? 44 : 34))),
        if (summary != null) ...[
          const SizedBox(height: 12),
          DefaultTextStyle.merge(
            style: const TextStyle(color: StudentColors.muted, fontSize: 14, fontWeight: FontWeight.w500),
            child: summary!,
          ),
        ],
        const SizedBox(height: 18),
        Container(height: 1, color: StudentColors.hairline),
      ],
    );
  }
}

/// Pastille « en direct » : point vert qui respire doucement (immobile si
/// les animations sont réduites).
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, this.on = true, this.size = 8});
  final bool on;
  final double size;

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  void _sync() {
    if (widget.on && !MediaQuery.disableAnimationsOf(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(LiveDot old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.on ? StudentColors.live : StudentColors.muted;
    final s = widget.size;
    return SizedBox(
      width: s * 2.2,
      height: s * 2.2,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            if (widget.on)
              Container(
                width: s * (1 + 1.2 * _c.value),
                height: s * (1 + 1.2 * _c.value),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.35 * (1 - _c.value)),
                ),
              ),
            Container(
              width: s,
              height: s,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// Groupe de réglages : titre en capitales au-dessus, rangées dans un même
/// panneau de verre, séparées par un filet aligné sur le texte.
class GlassGroup extends StatelessWidget {
  const GlassGroup({super.key, this.label, this.footer, required this.children});
  final String? label;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (label != null) ...[
        Padding(padding: const EdgeInsets.only(left: 4), child: SectionLabel(label!)),
        const SizedBox(height: 10),
      ],
      LiquidGlass(
        radius: 22,
        shadow: false,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const Divider(height: 1, thickness: 1, indent: 64, color: StudentColors.hairline),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ),
      if (footer != null) ...[
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(footer!, style: const TextStyle(color: StudentColors.muted, fontSize: 12.5, height: 1.4)),
        ),
      ],
    ],
  );
}

/// Rangée d'un [GlassGroup] : icône dans un carré teinté, titre, sous-titre,
/// chevron. [danger] : action destructive (texte et icône rouges).
class GlassRow extends StatelessWidget {
  const GlassRow({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.danger = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.nightDanger : Colors.white;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: danger ? AppColors.nightDangerSoft : Colors.white.withValues(alpha: 0.08),
                  border: Border.all(color: StudentColors.hairline),
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: const TextStyle(color: StudentColors.muted, fontSize: 13)),
                    ],
                  ],
                ),
              ),
              if (!danger) const Icon(Icons.chevron_right_rounded, color: StudentColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
