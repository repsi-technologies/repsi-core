import '../../../core/providers/smooth_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_time.dart';
import '../../../core/providers/api_provider.dart';
import '../../../core/web/classic_web.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart';

/// The page a tablet opens. The key sits in the `#fragment`, so it never reaches a server log.
String kioskLink(String token) => '${ClassicWeb.origin}/kiosk#$token';

class CheckInTablet {
  final String id, name;
  final DateTime? lastUsedAt;

  const CheckInTablet({required this.id, required this.name, this.lastUsedAt});

  factory CheckInTablet.fromJson(Map<String, dynamic> j) =>
      CheckInTablet(id: '${j['id']}', name: '${j['name'] ?? ''}', lastUsedAt: parseApiDateTime(j['last_used_at']));
}

final checkInTabletsProvider = FutureProvider.autoDispose<List<CheckInTablet>>((ref) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get<List<dynamic>>('/attendance/kiosks');
  return (res.data ?? const []).whereType<Map<String, dynamic>>().map(CheckInTablet.fromJson).toList();
});

/// Tablets at the entrance where members type their mobile number to check in.
class CheckInTabletsView extends ConsumerStatefulWidget {
  const CheckInTabletsView({super.key});

  @override
  ConsumerState<CheckInTabletsView> createState() => _CheckInTabletsViewState();
}

class _CheckInTabletsViewState extends ConsumerState<CheckInTabletsView> {
  Future<void> _add() async {
    final created = await RepsiBottomSheet.show<(String, String)>(
      context: context,
      title: 'Add a tablet',
      child: const _AddTabletSheet(),
    );
    if (created == null || !mounted) return;
    ref.invalidate(checkInTabletsProvider);
    await RepsiBottomSheet.show<void>(
      context: context,
      title: 'Open this on ${created.$1}',
      child: _TabletLinkSheet(link: kioskLink(created.$2)),
    );
  }

  Future<void> _remove(CheckInTablet t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${t.name}?'),
        content: const Text('It stops taking check-ins straight away. Past visits stay in your records.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Remove', style: TextStyle(color: ctx.palette.error)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiClientProvider).delete('/attendance/kiosks/${t.id}');
      ref.invalidate(checkInTabletsProvider);
      if (mounted) showSnack(context, '${t.name} removed.');
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tablets = ref.watch(checkInTabletsProvider);
    return OwnerToolScaffold(
      title: 'Check-in tablets',
      onRefresh: () async => ref.invalidate(checkInTabletsProvider),
      children: [
        Text(
          'Put a tablet or spare phone at the entrance. Members type their mobile number, see their photo, '
          'and they are checked in. It never shows payments: if someone can\'t enter, it asks them to see the front desk.',
          style: AppTypography.bodySecondary.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: AppSpacing.lg),
        RepsiButton(
          text: 'Add a tablet',
          isFullWidth: true,
          leadingIcon: const Icon(Icons.add_rounded, size: 20, color: Colors.white),
          onPressed: _add,
        ),
        const SizedBox(height: AppSpacing.xxl),
        ...tablets.when(
          loading: () => [RepsiSkeleton.memberListItem(), RepsiSkeleton.memberListItem()],
          error: (e, _) => [Text(errorText(e), style: AppTypography.bodySmall.copyWith(color: p.textSecondary))],
          data: (list) => [
            for (final t in list)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: RepsiCard(
                  child: Row(children: [
                    Icon(Icons.tablet_android_rounded, color: p.text),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t.name, style: AppTypography.labelLarge.copyWith(color: p.text)),
                        Text(
                          t.lastUsedAt == null ? 'Not used yet' : 'Last used ${prettyDateTime(t.lastUsedAt!)}',
                          style: AppTypography.caption.copyWith(color: p.textSecondary),
                        ),
                      ]),
                    ),
                    TextButton(
                      onPressed: () => _remove(t),
                      child: Text('Remove', style: TextStyle(color: p.error)),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _AddTabletSheet extends ConsumerStatefulWidget {
  const _AddTabletSheet();

  @override
  ConsumerState<_AddTabletSheet> createState() => _AddTabletSheetState();
}

class _AddTabletSheetState extends ConsumerState<_AddTabletSheet> {
  final _name = TextEditingController(text: 'Front entrance');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.length < 2) return setState(() => _error = 'Give the tablet a name.');
    setState(() => _busy = true);
    try {
      final res = await ref.read(apiClientProvider).post<Map<String, dynamic>>('/attendance/kiosks', data: {'name': name});
      if (mounted) Navigator.pop(context, (name, '${res.data!['token']}'));
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RepsiTextField(
              label: 'Name', hintText: 'Front entrance', controller: _name, errorText: _error, onSubmitted: (_) => _create()),
          const SizedBox(height: AppSpacing.lg),
          RepsiButton(text: 'Create link', isFullWidth: true, isLoading: _busy, onPressed: _create),
        ],
      );
}

class _TabletLinkSheet extends StatelessWidget {
  final String link;

  const _TabletLinkSheet({required this.link});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Scan this with the tablet\'s camera. The link is shown only once, so open it now.',
          style: AppTypography.bodySecondary.copyWith(color: p.textSecondary)),
      const SizedBox(height: AppSpacing.lg),
      Center(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: QrImageView(data: link, size: 220, backgroundColor: Colors.white),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      RepsiButton(
        text: 'Copy link',
        variant: RepsiButtonVariant.outline,
        isFullWidth: true,
        onPressed: () {
          Clipboard.setData(ClipboardData(text: link));
          showSnack(context, 'Link copied.');
        },
      ),
      const SizedBox(height: AppSpacing.sm),
      RepsiButton(text: 'Done', isFullWidth: true, onPressed: () => Navigator.pop(context)),
    ]);
  }
}
