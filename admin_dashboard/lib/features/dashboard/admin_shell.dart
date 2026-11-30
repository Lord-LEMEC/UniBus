import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../providers/providers.dart';

/// Une entrée de la barre latérale.
class _NavItem {
  const _NavItem(this.route, this.icon, this.label);
  final String route;
  final IconData icon;
  final String label;
}

const List<_NavItem> _navItems = [
  _NavItem('/dashboard', Icons.dashboard_outlined, 'Tableau de bord'),
  _NavItem('/bus', Icons.directions_bus_outlined, 'Bus'),
  _NavItem('/utilisateurs', Icons.people_outline, 'Utilisateurs'),
  _NavItem('/lignes', Icons.route_outlined, 'Lignes & arrêts'),
  _NavItem('/trajets', Icons.alt_route_outlined, 'Trajets'),
  _NavItem('/supervision', Icons.map_outlined, 'Supervision'),
];

/// Ossature du back-office : barre latérale (gauche) + en-tête + contenu.
/// Sur petit écran, la barre latérale se replie dans un tiroir qui se referme
/// automatiquement dès qu'on choisit une entrée du menu.
class AdminShell extends ConsumerWidget {
  const AdminShell({
    super.key,
    required this.child,
    required this.location,
  });

  final Widget child;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    final current = _navItems.firstWhere(
      (i) => location.startsWith(i.route),
      orElse: () => _navItems.first,
    );

    return Scaffold(
      backgroundColor: AppColors.snow,
      drawer: isWide ? null : Drawer(child: _Sidebar(location: location)),
      body: Column(
        children: [
          const DemoBanner(),
          Expanded(
            child: Row(
              children: [
                if (isWide) _Sidebar(location: location),
                Expanded(
                  child: Column(
                    children: [
                      _TopBar(title: current.label, showMenu: !isWide),
                      const Divider(height: 1),
                      Expanded(
                        child: Container(
                          color: AppColors.snow,
                          padding: const EdgeInsets.all(24),
                          child: child,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.location});
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      width: 260,
      color: AppColors.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // En-tête de marque.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.sky,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.directions_bus_rounded,
                      color: AppColors.ink, size: 24),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      AppConfig.appName,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      AppConfig.appSubtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 12),
          // Navigation.
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final item in _navItems)
                  _NavTile(
                    item: item,
                    selected: location.startsWith(item.route),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          _AdminFooter(),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({required this.item, required this.selected});
  final _NavItem item;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? AppColors.skyTint : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            context.go(item.route);
            // Sur téléphone, referme le tiroir pour voir tout de suite la page.
            final scaffold = Scaffold.maybeOf(context);
            if (scaffold?.isDrawerOpen ?? false) {
              scaffold!.closeDrawer();
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 22,
                  color: selected ? AppColors.skyDeep : AppColors.muted,
                ),
                const SizedBox(width: 12),
                Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.skyDeep : AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminFooter extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admin = ref.watch(authProvider);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.skyTintStrong,
            child: Text(
              (admin?.name.isNotEmpty ?? false) ? admin!.name[0] : 'A',
              style: const TextStyle(
                color: AppColors.skyDeep,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  admin?.name ?? 'Administrateur',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  admin?.email ?? '',
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout, size: 20, color: AppColors.muted),
            onPressed: () => ref.read(authProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.showMenu});
  final String title;
  final bool showMenu;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      color: AppColors.snow,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          if (showMenu)
            IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded,
                color: AppColors.muted),
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}
