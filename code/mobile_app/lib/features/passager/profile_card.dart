import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../widgets/liquid_glass.dart';
import 'student_style.dart';

/// Rendu de la carte du profil, choisi par l'étudiant.
enum CardFinish {
  glass('Verre liquide'),
  simple('Simple'),
  palette('Couleur');

  const CardFinish(this.label);
  final String label;
}

/// Style de la carte du profil : rendu et palette (pour [CardFinish.palette]).
@immutable
class ProfileCardStyle {
  const ProfileCardStyle(this.finish, [this.palette = 0]);

  static const initial = ProfileCardStyle(CardFinish.glass);

  final CardFinish finish;

  /// Indice dans [StudentColors.cardPalettes].
  final int palette;

  CardPalette get colors => StudentColors.cardPalettes[palette];

  /// Forme enregistrée : « glass », « simple » ou « palette:2 ».
  String encode() => finish == CardFinish.palette ? 'palette:$palette' : finish.name;

  /// Valeur illisible ou palette disparue : style par défaut.
  static ProfileCardStyle decode(String? raw) {
    if (raw == null) return initial;
    if (raw.startsWith('palette:')) {
      final i = int.tryParse(raw.substring(8));
      if (i == null || i < 0 || i >= StudentColors.cardPalettes.length) return initial;
      return ProfileCardStyle(CardFinish.palette, i);
    }
    for (final f in CardFinish.values) {
      if (f != CardFinish.palette && f.name == raw) return ProfileCardStyle(f);
    }
    return initial;
  }

  @override
  bool operator ==(Object other) => other is ProfileCardStyle && other.finish == finish && other.palette == palette;

  @override
  int get hashCode => Object.hash(finish, palette);
}

/// Style de la carte, gardé sur le téléphone pour chaque compte.
final profileCardStyleProvider = NotifierProvider<ProfileCardStyleController, ProfileCardStyle>(
  ProfileCardStyleController.new,
);

class ProfileCardStyleController extends Notifier<ProfileCardStyle> {
  String get _key {
    final auth = ref.read(authControllerProvider);
    final id = auth is AuthSignedIn ? auth.user.id : 'anonyme';
    return 'unibus.profil.carte.$id';
  }

  @override
  ProfileCardStyle build() {
    ref.watch(authControllerProvider.select((a) => a is AuthSignedIn ? a.user.id : null));
    return ProfileCardStyle.decode(ref.read(sharedPreferencesProvider).getString(_key));
  }

  void choose(ProfileCardStyle style) {
    if (style == state) return;
    state = style;
    ref.read(sharedPreferencesProvider).setString(_key, style.encode());
  }
}

/// Carte du profil : avatar, nom, e-mail, statut, au rendu choisi.
class ProfileCard extends StatelessWidget {
  const ProfileCard({super.key, required this.user, required this.style});
  final AppUser? user;
  final ProfileCardStyle style;

  static const _radius = 28.0;

  @override
  Widget build(BuildContext context) {
    final content = _Content(user: user, onColor: style.finish == CardFinish.palette);
    final Widget card = switch (style.finish) {
      CardFinish.glass => Stack(
        clipBehavior: Clip.none,
        children: [
          // Halos derrière le verre : sans eux, le verre ne se voit pas.
          const Positioned(left: -30, top: -40, child: _Glow(160, StudentColors.cobalt)),
          Positioned(right: -20, bottom: -50, child: _Glow(170, StudentColors.sky.withValues(alpha: 0.7))),
          LiquidGlass(radius: _radius, tintOpacity: 0.3, child: content),
        ],
      ),
      CardFinish.simple => DecoratedBox(
        decoration: BoxDecoration(
          color: StudentColors.surface,
          borderRadius: BorderRadius.circular(_radius),
          border: Border.all(color: StudentColors.hairline),
        ),
        child: content,
      ),
      CardFinish.palette => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_radius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [style.colors.from, style.colors.to],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(color: style.colors.to.withValues(alpha: 0.45), blurRadius: 30, offset: const Offset(0, 14)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_radius),
          child: CustomPaint(painter: const _Sheen(), child: content),
        ),
      ),
    };
    final name = style.finish == CardFinish.palette ? style.colors.name : style.finish.label;
    return Semantics(
      container: true,
      label: 'Carte du profil, rendu $name',
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child),
        ),
        layoutBuilder: (current, previous) => Stack(alignment: Alignment.center, children: [...previous, ?current]),
        child: KeyedSubtree(key: ValueKey(style.encode()), child: card),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.user, required this.onColor});
  final AppUser? user;
  final bool onColor;

  @override
  Widget build(BuildContext context) {
    final soft = onColor ? Colors.white.withValues(alpha: 0.78) : StudentColors.muted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 62,
                height: 62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: onColor ? 0.2 : 0.1),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1.4),
                ),
                child: Text(user?.initials ?? '?', style: displayStyle(21)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.displayName ?? '',
                      style: displayStyle(18),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      user?.email ?? '',
                      style: TextStyle(color: soft, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _Chip(icon: Icons.school_outlined, label: 'Étudiant', onColor: onColor),
              const Spacer(),
              Icon(Icons.directions_bus_rounded, size: 18, color: soft),
              const SizedBox(width: 6),
              Text(
                'UNIBUS',
                style: displayStyle(11, color: soft, weight: FontWeight.w600).copyWith(letterSpacing: 2),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.onColor});
  final IconData icon;
  final String label;
  final bool onColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: onColor ? 0.18 : 0.08),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Colors.white),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5),
        ),
      ],
    ),
  );
}

class _Glow extends StatelessWidget {
  const _Glow(this.size, this.color);
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color.withValues(alpha: 0.6), color.withValues(alpha: 0)]),
      ),
    ),
  );
}

/// Reflet en diagonale sur les cartes en couleur.
class _Sheen extends CustomPainter {
  const _Sheen();

  @override
  void paint(Canvas canvas, Size size) {
    final band = Path()
      ..moveTo(size.width * 0.45, 0)
      ..lineTo(size.width * 0.78, 0)
      ..lineTo(size.width * 0.42, size.height)
      ..lineTo(size.width * 0.1, size.height)
      ..close();
    canvas.drawPath(
      band,
      Paint()
        ..shader = LinearGradient(colors: [Colors.white.withValues(alpha: 0.14), Colors.white.withValues(alpha: 0.02)])
            .createShader(Offset.zero & size),
    );
    final top = Rect.fromLTWH(0, 0, size.width, size.height * 0.45);
    canvas.drawRect(
      top,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.12), Colors.white.withValues(alpha: 0)],
        ).createShader(top),
    );
  }

  @override
  bool shouldRepaint(covariant _Sheen old) => false;
}

/// Choix du rendu (verre, simple, couleur) et de la teinte : un sélecteur
/// segmenté puis une rangée de pastilles, dans un même panneau de verre.
class ProfileCardPicker extends StatelessWidget {
  const ProfileCardPicker({super.key, required this.style, required this.onChanged});
  final ProfileCardStyle style;
  final ValueChanged<ProfileCardStyle> onChanged;

  void _pick(ProfileCardStyle s) {
    HapticFeedback.selectionClick();
    onChanged(s);
  }

  @override
  Widget build(BuildContext context) {
    const palettes = StudentColors.cardPalettes;
    final colored = style.finish == CardFinish.palette;
    return LiquidGlass(
      radius: 22,
      shadow: false,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Segmented(
            value: style.finish,
            onChanged: (f) => _pick(ProfileCardStyle(f, f == CardFinish.palette ? style.palette : 0)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text(
                'Teinte',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
              ),
              const Spacer(),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  colored ? style.colors.name : 'Choisir une couleur',
                  key: ValueKey(colored ? style.palette : -1),
                  style: const TextStyle(color: StudentColors.muted, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < palettes.length; i++)
                _Swatch(
                  palette: palettes[i],
                  selected: colored && style.palette == i,
                  dimmed: !colored,
                  onTap: () => _pick(ProfileCardStyle(CardFinish.palette, i)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sélecteur segmenté : la pastille blanche glisse vers le rendu choisi.
class _Segmented extends StatelessWidget {
  const _Segmented({required this.value, required this.onChanged});
  final CardFinish value;
  final ValueChanged<CardFinish> onChanged;

  static const _icons = {
    CardFinish.glass: Icons.blur_on_rounded,
    CardFinish.simple: Icons.crop_square_rounded,
    CardFinish.palette: Icons.palette_outlined,
  };

  @override
  Widget build(BuildContext context) {
    const n = 3;
    final i = CardFinish.values.indexOf(value);
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: StudentColors.shade.withValues(alpha: 0.22),
        border: Border.all(color: StudentColors.hairline),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth / n;
          // Icônes seulement si chaque segment a la place de son libellé.
          final icons = w >= 124;
          // Même police que le thème (l'animation de style la remplacerait).
          final base = DefaultTextStyle.of(context).style;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: w * i,
                top: 0,
                bottom: 0,
                width: w,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [BoxShadow(color: StudentColors.shadowSoft, blurRadius: 8, offset: Offset(0, 2))],
                  ),
                ),
              ),
              Row(
                children: [
                  for (final f in CardFinish.values)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: f == value,
                        label: 'Rendu ${f.label}',
                        excludeSemantics: true,
                        onTap: () => onChanged(f),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(f),
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (icons) ...[
                                  Icon(
                                    _icons[f],
                                    size: 16,
                                    color: f == value ? StudentColors.ink : StudentColors.muted,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 200),
                                    style: base.copyWith(
                                      color: f == value ? StudentColors.ink : StudentColors.muted,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                    child: Text(f.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.palette, required this.selected, required this.dimmed, required this.onTap});
  final CardPalette palette;
  final bool selected;

  /// Vrai tant que le rendu « Couleur » n'est pas choisi.
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: palette.name,
    child: Semantics(
      button: true,
      selected: selected,
      label: 'Palette ${palette.name}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2),
          ),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: dimmed ? 0.55 : 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [palette.from, palette.to],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              ),
              child: selected ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
            ),
          ),
        ),
      ),
    ),
  );
}
