import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../services/realtime_gateway.dart';
import '../../widgets/common.dart';
import '../../widgets/liquid_glass.dart';
import 'lines_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'student_home_screen.dart';
import 'student_providers.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Espace étudiant : accueil (profil + mon car), carte, lignes, profil.
/// Thème nuit et barre de navigation flottante en verre liquide.
class PassengerShell extends ConsumerWidget {
  const PassengerShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(passengerTabProvider);
    final navSpace = kFloatingNavSpace + MediaQuery.paddingOf(context).bottom;

    // Annonces administratives et incidents reçus en temps réel.
    ref.listen<AsyncValue<ServiceMessage>>(serviceMessagesProvider, (_, next) {
      final m = next.value;
      if (m == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          margin: EdgeInsets.fromLTRB(14, 0, 14, navSpace + 6),
          backgroundColor: m.isIncident ? AppColors.warning : StudentColors.surface,
          content: Text(
            '${m.title} : ${m.message}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      );
    });

    return Theme(
      data: studentTheme(),
      child: Scaffold(
        backgroundColor: StudentColors.night,
        body: Stack(
          children: [
            Column(
              children: [
                const SafeArea(bottom: false, child: DemoBanner()),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: IndexedStack(
                      index: tab.index,
                      children: [
                        const StudentHomeScreen(),
                        const PassengerMapScreen(),
                        Padding(
                          padding: EdgeInsets.only(bottom: navSpace),
                          child: const LinesScreen(),
                        ),
                        Padding(
                          padding: EdgeInsets.only(bottom: navSpace),
                          child: const ProfileScreen(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + 14,
              child: _GlassNavBar(
                current: tab,
                onSelect: (t) {
                  HapticFeedback.selectionClick();
                  ref.read(passengerTabProvider.notifier).select(t);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barre d'onglets flottante : pastille blanche qui glisse vers l'onglet actif.
class _GlassNavBar extends StatelessWidget {
  const _GlassNavBar({required this.current, required this.onSelect});
  final StudentTab current;
  final ValueChanged<StudentTab> onSelect;

  static const _items = [
    (StudentTab.home, Icons.confirmation_number_rounded, 'Mon car'),
    (StudentTab.map, Icons.map_rounded, 'Carte'),
    (StudentTab.lines, Icons.route_rounded, 'Lignes'),
    (StudentTab.profile, Icons.person_rounded, 'Profil'),
  ];

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      radius: 32,
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        height: 60,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth / _items.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutBack,
                  left: w * current.index,
                  top: 0,
                  bottom: 0,
                  width: w,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Colors.white, StudentColors.accent],
                      ),
                      boxShadow: [BoxShadow(color: StudentColors.accent.withValues(alpha: 0.25), blurRadius: 16)],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final (tab, icon, label) in _items)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: tab == current,
                          label: label,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onSelect(tab),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  icon,
                                  size: 22,
                                  color: tab == current ? StudentColors.ink : Colors.white.withValues(alpha: 0.75),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: tab == current ? StudentColors.ink : Colors.white.withValues(alpha: 0.75),
                                  ),
                                ),
                              ],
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
      ),
    );
  }
}
