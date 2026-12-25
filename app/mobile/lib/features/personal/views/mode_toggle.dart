import '../../../core/providers/smooth_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/personal_provider.dart';

final mySpacesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  ref.smooth();
  ref.watch(authProvider.select((s) => s.user?.id));
  try {
    return await ref.read(authServiceProvider).getMyWorkspaces();
  } catch (_) {
    return const [];
  }
});

/// Whether any of these is a place the person runs or works at, rather than one they train at.
bool worksSomewhere(List<Map<String, dynamic>> spaces) =>
    spaces.any((g) => !const {'USER', 'MEMBER'}.contains('${g['role'] ?? ''}'.toUpperCase()));

/// Personal, and every gym or trainer this person belongs to. Shown only when there is a choice.
/// Personal data stays with the user either way; this only changes which workspace the session uses.
class ModeToggle extends ConsumerStatefulWidget {
  /// Only with this many gyms or trainers to choose from (a gym owner with one gym sees nothing).
  final int minSpaces;
  const ModeToggle({super.key, this.minSpaces = 1});
  @override
  ConsumerState<ModeToggle> createState() => _ModeToggleState();
}

class _ModeToggleState extends ConsumerState<ModeToggle> {
  bool _busy = false;

  Future<void> _switch(String? workspaceId) async {
    setState(() => _busy = true);
    final ok = await ref.read(authProvider.notifier).switchWorkspace(workspaceId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.spaceSwitchFailed)));
      return;
    }
    if (workspaceId == null) ref.read(personalFitnessProvider.notifier).refreshAll();
    context.go(RouteNames.roleDashboard(ref.read(authProvider).user?.role));
  }

  @override
  Widget build(BuildContext context) {
    final gyms = ref.watch(mySpacesProvider).valueOrNull ?? const [];
    // A member's home already shows their personal things next to the gym's, so "Personal" is only a
    // choice for people who also run or work somewhere.
    final personal = worksSomewhere(gyms);
    if (gyms.length < widget.minSpaces || gyms.length + (personal ? 1 : 0) < 2) return const SizedBox.shrink();
    final active = ref.watch(authProvider.select((s) => s.activeWorkspaceId));
    final inGym = active != null && gyms.any((g) => g['workspace_id']?.toString() == active);
    final p = context.palette;
    Widget space(String? id, IconData icon, String label) {
      final on = id == null ? !inGym : id == active;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          selected: on,
          showCheckmark: false,
          avatar: Icon(icon, size: 16, color: on ? p.primaryDark : p.textSecondary),
          label: Text(label),
          onSelected: _busy ? null : (_) { if (!on) _switch(id); },
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          if (personal) space(null, LucideIcons.user, context.l10n.spacePersonal),
          for (final g in gyms)
            space(g['workspace_id']?.toString(), g['kind'] == 'coaching' ? LucideIcons.clipboardList : LucideIcons.building2,
                '${g['name'] ?? g['gym_name'] ?? ''}'),
        ]),
      ),
    );
  }
}
