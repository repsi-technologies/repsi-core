import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/l10n.dart';
import '../../shared/widgets/repsi_empty_state.dart';
import '../auth/providers/auth_provider.dart';

/// Tools the server refuses for this gym right now (`tools_off` on the signed-in user).
/// Turned off by Repsi or not released yet: the owner sees why. Gym-only tools are simply hidden.
final toolsOffProvider = Provider<Map<String, Map<String, dynamic>>>((ref) {
  final list = ref.watch(authProvider.select((s) => s.user?.toolsOff)) ?? const [];
  return {for (final t in list) '${t['key']}': t};
});

/// Opens [page], or the "Turned off by Repsi" page when [tool] is off.
void openTool(BuildContext context, String? tool, Widget page) {
  final off = tool == null ? null : ProviderScope.containerOf(context, listen: false).read(toolsOffProvider)[tool];
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => off == null ? page : ToolOffView(tool: off)));
}

class ToolOffView extends StatelessWidget {
  final Map<String, dynamic> tool;
  const ToolOffView({super.key, required this.tool});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final reason = '${tool['reason'] ?? ''}'.trim();
    return Scaffold(
      appBar: AppBar(title: Text('${tool['label'] ?? ''}')),
      body: Center(
        child: RepsiEmptyState(
          icon: LucideIcons.lock,
          title: tool['why'] == 'not_released' ? l.toolNotReleased : l.toolTurnedOff,
          message: [if (reason.isNotEmpty) reason, l.toolContact('${tool['contact'] ?? 'contact@repsi.app'}')].join('\n\n'),
        ),
      ),
    );
  }
}
