import '../../../l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/gym_admin_repository.dart';
import 'join_approval_sheet.dart';
import '../../../app/theme/app_spacing.dart';

/// Public link a Repsi user opens (or scans) to ask to join this gym.
/// The API reads the last path segment as the gym code, so the in-app scanner,
/// a phone camera and a typed code all work.
String gymJoinLink(String slug) => 'https://my.repsi.app/join/$slug';

/// The active gym's code (its slug).
final activeGymCodeProvider = Provider<String>((ref) => ref.watch(authProvider).activeWorkspaceSlug ?? '');

/// Everyone starts with a free personal Repsi account. A gym grows by sharing its code /
/// QR: people ask to join, the owner approves, and they get the gym's features on top
/// (membership, trainer, classes) without a second account.
class GymJoinView extends ConsumerWidget {
  const GymJoinView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final slug = ref.watch(activeGymCodeProvider);
    final requests = ref.watch(joinRequestsProvider);
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final share = _ShareCard(slug: slug);
    final list = _RequestsCard(requests: requests);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text(context.l10n.uiAddMembers, style: AppTypography.heading.copyWith(color: palette.text)),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(joinRequestsProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 380, child: share),
                const SizedBox(width: 20),
                Expanded(child: list),
              ])
            else ...[
              share,
              const SizedBox(height: 16),
              list,
            ],
          ],
        ),
      ),
    );
  }
}

class _ShareCard extends StatelessWidget {
  const _ShareCard({required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final link = gymJoinLink(slug);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: palette.cardBorder,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Members scan this to join', style: AppTypography.sectionHeading.copyWith(color: palette.text)),
        const SizedBox(height: 4),
        Text(
          'They keep their own Repsi account and workouts. You approve them below, then they get your plans, trainer and classes.',
          style: AppTypography.body.copyWith(fontSize: 14, color: palette.textSecondary),
        ),
        const SizedBox(height: 16),
        if (slug.isEmpty)
          Text('Open your business first to see its code.', style: AppTypography.body.copyWith(color: palette.textMuted))
        else ...[
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
              child: Semantics(
                label: 'QR code to join your business',
                image: true,
                child: QrImageView(data: link, size: 200, backgroundColor: Colors.white, gapless: true),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Join code', style: AppTypography.caption.copyWith(color: palette.textMuted)),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: SelectableText(
                slug,
                style: AppTypography.heading.copyWith(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: palette.text),
              ),
            ),
            IconButton(
              tooltip: 'Copy code',
              onPressed: () => _copy(context, slug, 'Join code copied'),
              icon: const Icon(LucideIcons.copy, size: 18),
            ),
          ]),
          const SizedBox(height: 8),
          Text('Trainer code', style: AppTypography.caption.copyWith(color: palette.textMuted)),
          Row(children: [
            Expanded(
              child: SelectableText(
                'TR-$slug',
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: palette.text),
              ),
            ),
            IconButton(
              tooltip: 'Copy trainer code',
              onPressed: () => _copy(context, 'TR-$slug', 'Trainer code copied. Trainers enter it in Profile, Join a gym or studio.'),
              icon: const Icon(LucideIcons.copy, size: 18),
            ),
          ]),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _copy(context, link, 'Join link copied. Paste it in WhatsApp or your group.'),
            icon: const Icon(LucideIcons.link, size: 18),
            label: const Text('Copy join link'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), shape: AppSpacing.buttonShape),
          ),
          const SizedBox(height: 10),
          Text(
            'Tip: print the QR at your front desk. Anyone can also type the code in Repsi, under Profile, Join a gym or studio.',
            style: AppTypography.caption.copyWith(color: palette.textMuted),
          ),
        ],
      ]),
    );
  }

  void _copy(BuildContext context, String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _RequestsCard extends ConsumerWidget {
  const _RequestsCard({required this.requests});
  final AsyncValue<List<JoinRequest>> requests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: palette.cardBorder,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Waiting for approval', style: AppTypography.sectionHeading.copyWith(color: palette.text))),
          if (requests.valueOrNull?.isNotEmpty == true)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
              child: Text('${requests.value!.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
            ),
        ]),
        const SizedBox(height: 8),
        requests.when(
          loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          error: (e, _) => TextButton(
            onPressed: () => ref.invalidate(joinRequestsProvider),
            child: Text(e is ApiError ? '${e.message} Try again' : 'Could not load requests. Try again'),
          ),
          data: (items) => items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(children: [
                    Icon(LucideIcons.userCheck, size: 32, color: palette.textMuted),
                    const SizedBox(height: 8),
                    Text('No one waiting. Share your code to bring members in.',
                        textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: palette.textMuted)),
                  ]),
                )
              : Column(children: [for (final r in items) _RequestRow(request: r)]),
        ),
      ]),
    );
  }
}

class _RequestRow extends ConsumerStatefulWidget {
  const _RequestRow({required this.request});
  final JoinRequest request;

  @override
  ConsumerState<_RequestRow> createState() => _RequestRowState();
}

class _RequestRowState extends ConsumerState<_RequestRow> {
  bool _busy = false;

  Future<void> _act(bool approve) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(gymAdminRepositoryProvider);
    final name = widget.request.name ?? 'Member';
    Map<String, dynamic>? setup;
    if (approve && widget.request.role != 'trainer') {
      setup = await JoinApprovalSheet.show(context, name);
      if (setup == null || !mounted) return; // cancelled
    }
    setState(() => _busy = true);
    try {
      approve
          ? await repo.approveJoin(widget.request.id, setup: (setup?.isEmpty ?? true) ? null : setup)
          : await repo.declineJoin(widget.request.id);
      messenger.showSnackBar(SnackBar(
        content: Text(!approve
            ? 'Request declined.'
            : setup?['plan_id'] != null
                ? '$name joined with their plan set up.'
                : '$name joined. Assign a plan from their member page.'),
      ));
      ref.invalidate(joinRequestsProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ApiError ? e.message : 'Something went wrong. Try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final r = widget.request;
    final initials = (r.name ?? '?').trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w[0].toUpperCase()).join();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: palette.borderLight))),
      child: Row(children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: palette.primarySoft,
          child: Text(initials, style: TextStyle(color: context.palette.primaryDark, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${r.name ?? 'Repsi user'}${r.role == 'trainer' ? ' · wants to coach' : ''}', maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: palette.text)),
            Text(
              [r.phone, r.email, if (r.createdAt != null) DateFormat('d MMM').format(r.createdAt!)].whereType<String>().join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: palette.textMuted),
            ),
            if ((r.message ?? '').isNotEmpty)
              Text('"${r.message}"', maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(color: palette.textSecondary, fontStyle: FontStyle.italic)),
          ]),
        ),
        const SizedBox(width: 8),
        if (_busy)
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
        else ...[
          IconButton(
            tooltip: 'Decline',
            onPressed: () => _act(false),
            icon: Icon(LucideIcons.x, color: palette.textMuted),
          ),
          FilledButton(
            onPressed: () => _act(true),
            style: FilledButton.styleFrom(shape: AppSpacing.buttonShape, visualDensity: VisualDensity.compact),
            child: const Text('Approve'),
          ),
        ],
      ]),
    );
  }
}
