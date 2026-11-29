import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/app_user.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import 'user_form_dialog.dart';

const double _kTableBreakpoint = 720;

class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  UserRole _tab = UserRole.driver;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final isDriver = _tab == UserRole.driver;
    final users =
        isDriver ? ref.watch(driversProvider) : ref.watch(studentsProvider);

    final q = _query.trim().toLowerCase();
    final filtered = users.where((u) {
      if (q.isEmpty) return true;
      final idNum = (isDriver ? u.licenseNumber : u.studentNumber) ?? '';
      return u.name.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          idNum.toLowerCase().contains(q);
    }).toList();

    return ListView(
      children: [
        Row(
          children: [
            const Expanded(
              child: SectionHeader(
                title: 'Gestion des utilisateurs',
                subtitle: 'Comptes chauffeurs et étudiants',
              ),
            ),
            FilledButton.icon(
              onPressed: () => UserFormDialog.show(context, role: _tab),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Ajouter'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _Tab(
              label: 'Chauffeurs',
              count: ref.watch(driversProvider).length,
              selected: isDriver,
              onTap: () => setState(() => _tab = UserRole.driver),
            ),
            _Tab(
              label: 'Étudiants',
              count: ref.watch(studentsProvider).length,
              selected: !isDriver,
              onTap: () => setState(() => _tab = UserRole.student),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 320,
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Rechercher (nom, e-mail, numéro)',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            if (filtered.isEmpty) {
              return const SoftCard(
                child: Text('Aucun utilisateur ne correspond.',
                    style: TextStyle(color: AppColors.muted)),
              );
            }
            final wide = constraints.maxWidth >= _kTableBreakpoint;
            if (wide) {
              return SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _TableHeader(isDriver: isDriver),
                    const Divider(height: 1),
                    for (int i = 0; i < filtered.length; i++) ...[
                      _UserRow(
                        user: filtered[i],
                        isDriver: isDriver,
                        onEdit: () => UserFormDialog.show(context,
                            existing: filtered[i], role: _tab),
                        onToggle: () => _toggle(filtered[i]),
                      ),
                      if (i < filtered.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
              );
            }
            return Column(
              children: [
                for (final u in filtered) ...[
                  _UserMobileCard(
                    user: u,
                    isDriver: isDriver,
                    onEdit: () =>
                        UserFormDialog.show(context, existing: u, role: _tab),
                    onToggle: () => _toggle(u),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          '${filtered.length} compte${filtered.length > 1 ? 's' : ''} affiché${filtered.length > 1 ? 's' : ''}.',
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
      ],
    );
  }

  void _toggle(AppUser u) {
    final next = u.status == ActivityStatus.inactive
        ? ActivityStatus.active
        : ActivityStatus.inactive;
    ref.read(usersProvider.notifier).setStatus(u.id, next);
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.skyTint : AppColors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: selected ? AppColors.sky : AppColors.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppColors.skyDeep : AppColors.muted,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? AppColors.sky : AppColors.neutralBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.ink : AppColors.muted,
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

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 16,
      backgroundColor: AppColors.skyTintStrong,
      child: Text(
        name.isNotEmpty ? name[0] : '?',
        style: const TextStyle(
            color: AppColors.skyDeep, fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );
  }
}

// --- Tableau (PC) ---

class _TableHeader extends StatelessWidget {
  const _TableHeader({required this.isDriver});
  final bool isDriver;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.muted,
      letterSpacing: 0.3,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          const Expanded(flex: 3, child: Text('NOM', style: style)),
          const Expanded(flex: 4, child: Text('E-MAIL', style: style)),
          Expanded(
              flex: 3,
              child: Text(isDriver ? 'PERMIS' : 'N° ÉTUDIANT', style: style)),
          const Expanded(flex: 3, child: Text('TÉLÉPHONE', style: style)),
          const Expanded(flex: 2, child: Text('STATUT', style: style)),
          const SizedBox(width: 96, child: Text('ACTIONS', style: style)),
        ],
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({
    required this.user,
    required this.isDriver,
    required this.onEdit,
    required this.onToggle,
  });

  final AppUser user;
  final bool isDriver;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isInactive = user.status == ActivityStatus.inactive;
    final idNum = (isDriver ? user.licenseNumber : user.studentNumber) ?? '—';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              children: [
                _Avatar(name: user.name),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(user.name,
                      style: const TextStyle(
                          color: AppColors.ink, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(user.email,
                style: const TextStyle(color: AppColors.muted),
                overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            flex: 3,
            child: Text(idNum, style: const TextStyle(color: AppColors.ink)),
          ),
          Expanded(
            flex: 3,
            child: Text(user.phone ?? '—',
                style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ActivityStatusChip(status: user.status),
            ),
          ),
          SizedBox(
            width: 96,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Modifier',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  color: AppColors.skyDeep,
                ),
                IconButton(
                  tooltip: isInactive ? 'Réactiver' : 'Désactiver',
                  onPressed: onToggle,
                  icon: Icon(
                      isInactive ? Icons.toggle_off_outlined : Icons.toggle_on,
                      size: 22),
                  color: isInactive ? AppColors.muted : AppColors.liveFg,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- Carte (mobile) ---

class _UserMobileCard extends StatelessWidget {
  const _UserMobileCard({
    required this.user,
    required this.isDriver,
    required this.onEdit,
    required this.onToggle,
  });

  final AppUser user;
  final bool isDriver;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isInactive = user.status == ActivityStatus.inactive;
    final idNum = (isDriver ? user.licenseNumber : user.studentNumber) ?? '—';
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(name: user.name),
              const SizedBox(width: 10),
              Expanded(
                child: Text(user.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.ink),
                    overflow: TextOverflow.ellipsis),
              ),
              ActivityStatusChip(status: user.status),
            ],
          ),
          const SizedBox(height: 12),
          _InfoLine(label: 'E-mail', value: user.email),
          const SizedBox(height: 6),
          _InfoLine(
              label: isDriver ? 'Permis' : 'N° étudiant', value: idNum),
          const SizedBox(height: 6),
          _InfoLine(label: 'Téléphone', value: user.phone ?? '—'),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Modifier'),
              ),
              IconButton(
                tooltip: isInactive ? 'Réactiver' : 'Désactiver',
                onPressed: onToggle,
                icon: Icon(
                    isInactive ? Icons.toggle_off_outlined : Icons.toggle_on,
                    size: 24),
                color: isInactive ? AppColors.muted : AppColors.liveFg,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(label,
              style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}
