import '../../../core/providers/smooth_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/personal_provider.dart';

final _myGymsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  ref.smooth();
  ref.watch(authProvider.select((s) => s.user?.id));
  try {
    return await ref.read(authServiceProvider).getMyWorkspaces();
  } catch (_) {
    return const [];
  }
});

/// "Personal | Gym" switch, shown only to people who belong to a gym (as member or trainer).
/// Personal data stays with the user either way; this only changes which workspace the session uses.
class ModeToggle extends ConsumerStatefulWidget {
  const ModeToggle({super.key});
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not switch. Try again.')));
      return;
    }
    if (workspaceId == null) ref.read(personalFitnessProvider.notifier).refreshAll();
    context.go(RouteNames.roleDashboard(ref.read(authProvider).user?.role));
  }

  @override
  Widget build(BuildContext context) {
    final gyms = ref.watch(_myGymsProvider).valueOrNull ?? const [];
    if (gyms.isEmpty) return const SizedBox.shrink();
    final active = ref.watch(authProvider.select((s) => s.activeWorkspaceId));
    final inGym = active != null && gyms.any((g) => g['workspace_id']?.toString() == active);
    final gym = gyms.firstWhere((g) => g['workspace_id']?.toString() == active, orElse: () => gyms.first);
    final role = (gym['role'] ?? '').toString().toUpperCase();
    final gymLabel = role == 'TRAINER' ? 'Trainer' : 'Gym';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          const ButtonSegment(value: false, icon: Icon(LucideIcons.user, size: 16), label: Text('Personal')),
          ButtonSegment(
              value: true,
              icon: const Icon(LucideIcons.building2, size: 16),
              label: Text('$gymLabel · ${(gym['name'] ?? gym['gym_name'] ?? 'Gym')}', overflow: TextOverflow.ellipsis)),
        ],
        selected: {inGym},
        onSelectionChanged: _busy ? null : (s) => _switch(s.first ? gym['workspace_id']?.toString() : null),
      ),
    );
  }
}
