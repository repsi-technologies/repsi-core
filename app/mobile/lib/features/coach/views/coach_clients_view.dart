import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_search_field.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../nutrition/data/coaching_repository.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart' show SheetError, errorText, showSnack;
import '../coach_api.dart';
import 'coach_client_view.dart';

class CoachClientsView extends ConsumerStatefulWidget {
  const CoachClientsView({super.key});

  @override
  ConsumerState<CoachClientsView> createState() => _CoachClientsViewState();
}

class _CoachClientsViewState extends ConsumerState<CoachClientsView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, p = context.palette;
    final clients = ref.watch(trainerClientsProvider);
    final invites = ref.watch(sentInvitesProvider).valueOrNull ?? const <Json>[];
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(sentInvitesProvider);
            ref.invalidate(trainerClientsProvider);
            await ref.read(trainerClientsProvider.future).then((_) {}, onError: (_) {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 16, AppSpacing.pageHorizontalPadding, 32),
            children: [
              DashPageHeader(l.navClients, actions: [
                DashHeaderAction(icon: LucideIcons.userPlus, tooltip: l.coachAddClient, label: l.coachAddClient, onTap: () => showAddClient(context, ref)),
              ]),
              RepsiSearchField(hintText: l.searchClients, onChanged: (v) => setState(() => _query = v.trim().toLowerCase())),
              const SizedBox(height: 16),
              for (final i in invites)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DashCard(
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                    child: Row(children: [
                      Icon(LucideIcons.mailOpen, size: 20, color: p.textSecondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${i['name']}', style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                          Text(l.coachWaitingAccept, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                        ]),
                      ),
                      TextButton(onPressed: () => _cancel('${i['id']}'), child: Text(l.coachWithdraw)),
                    ]),
                  ),
                ),
              ...clients.when(
                skipLoadingOnReload: true,
                loading: () => const [RepsiSkeleton(height: 72), SizedBox(height: 10), RepsiSkeleton(height: 72)],
                error: (e, _) => [RepsiErrorState(message: errorText(e, l.errorGeneric), onRetry: () => ref.invalidate(trainerClientsProvider))],
                data: (rows) {
                  final shown = rows.where((c) => _query.isEmpty || '${c['name']} ${c['phone'] ?? ''}'.toLowerCase().contains(_query)).toList();
                  if (rows.isEmpty) {
                    return [
                      RepsiEmptyState(
                          icon: LucideIcons.users, title: l.coachFirstClient, message: l.coachFirstClientHint,
                          actionLabel: l.coachAddClient, onAction: () => showAddClient(context, ref)),
                    ];
                  }
                  if (shown.isEmpty) return [Padding(padding: const EdgeInsets.all(24), child: Text(l.noClientsMatch, textAlign: TextAlign.center))];
                  return [
                    DashCard(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(children: [
                        for (final c in shown)
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: RepsiAvatar(name: '${c['name'] ?? ''}', size: 44),
                            title: Text('${c['name'] ?? ''}', style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                            subtitle: Text(_line(l, c), style: AppTypography.caption.copyWith(color: p.textSecondary)),
                            trailing: Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => CoachClientView(
                                    memberId: '${c['client_id']}', name: '${c['name'] ?? ''}', phone: c['phone'] as String?))),
                          ),
                      ]),
                    ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _line(AppLocalizations l, Json c) {
    final last = (c['last_workout'] as Map?)?['title'];
    final status = '${c['membership_status'] ?? ''}'.toUpperCase();
    final plan = switch (status) { 'ACTIVE' => l.coachPlanActive, 'EXPIRED' => l.coachPlanExpired, _ => l.coachNoPlanYet };
    return last == null ? plan : '$plan, ${l.coachLastWorkout('$last')}';
  }

  Future<void> _cancel(String id) async {
    try {
      await ref.read(apiClientProvider).post<dynamic>('/invitations/sent-invites/$id/cancel');
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, context.l10n.errorGeneric), error: true);
    }
    ref.invalidate(sentInvitesProvider);
  }
}

/// Add a client by REP ID or phone number; they accept in their own app. Or share a link or QR code.
Future<void> showAddClient(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final sent = await RepsiBottomSheet.show<bool>(context: context, title: l.coachAddClient, child: const _AddClientSheet());
  if (sent == true) {
    ref.invalidate(sentInvitesProvider);
    if (context.mounted) showSnack(context, l.coachInviteSent);
  }
}

class _AddClientSheet extends ConsumerStatefulWidget {
  const _AddClientSheet();

  @override
  ConsumerState<_AddClientSheet> createState() => _AddClientSheetState();
}

class _AddClientSheetState extends ConsumerState<_AddClientSheet> {
  final _who = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _who.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final who = _who.text.trim();
    if (who.length < 3) return setState(() => _error = context.l10n.coachInviteNeedsId);
    setState(() { _busy = true; _error = null; });
    try {
      await ref.read(apiClientProvider).post<dynamic>('/invitations/invite-by-rep-id', data: {'rep_id': who});
      HapticFeedback.lightImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = errorText(e, context.l10n.errorGeneric); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(l.coachInviteHint, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
      const SizedBox(height: 16),
      RepsiTextField(
          label: l.coachRepIdOrPhone, hintText: 'REP7K2M9Q', controller: _who, textInputAction: TextInputAction.send, onSubmitted: (_) => _send()),
      const SizedBox(height: 12),
      if (_error != null) SheetError(_error!),
      RepsiButton(text: l.coachSendInvite, isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : _send),
      const SizedBox(height: 8),
      TextButton.icon(
        icon: const Icon(LucideIcons.qrCode, size: 18),
        label: Text(l.coachShareLink),
        onPressed: () {
          final router = GoRouter.of(context);
          Navigator.of(context).pop();
          router.push(RouteNames.gymJoin);
        },
      ),
    ]);
  }
}
