import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/models/member_model.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_payment_badge.dart';
import '../../../shared/widgets/repsi_search_field.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../members/providers/member_provider.dart';
import '../providers/operations_provider.dart';
import 'check_in_tablets_view.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/repsi_palette.dart';

/// Front desk: today's attendance with check-in/check-out, the sales pipeline, the gym's live
/// check-in QR and the team. Everything is read from and written to the API.
class OperationsView extends ConsumerWidget {
  const OperationsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvas = isDark ? AppColors.darkBackground : context.palette.background;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: canvas,
        appBar: AppBar(
          backgroundColor: canvas,
          title: Text(context.l10n.commonFrontDesk, style: AppTypography.heading.copyWith(color: _text(isDark), fontWeight: FontWeight.w700)),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [Tab(text: context.l10n.commonAttendance), Tab(text: context.l10n.leads), Tab(text: context.l10n.checkInQr), Tab(text: context.l10n.team)],
          ),
        ),
        body: const TabBarView(children: [_AttendanceTab(), _LeadsTab(), _QrTab(), _TeamTab()]),
      ),
    );
  }
}

Color _text(bool d) => d ? AppColors.darkText : AppColors.text;
Color _secondary(bool d) => d ? AppColors.darkTextSecondary : AppColors.textSecondary;
Color _surface(bool d) => d ? AppColors.darkSurface : AppColors.surface;
Color _border(bool d) => d ? AppColors.darkBorder : AppColors.border;

String _err(Object e) => e is ApiError ? e.message : L10n.current.commonSomethingWentWrong;

Widget _skeletonList() => ListView(children: [for (var i = 0; i < 5; i++) RepsiSkeleton.memberListItem()]);

// ─── Attendance ──────────────────────────────────────────────────────────────

class _AttendanceTab extends ConsumerWidget {
  const _AttendanceTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final today = ref.watch(attendanceTodayProvider);
    final inside = ref.watch(insideListProvider);

    Future<void> refresh() async {
      ref.invalidate(attendanceTodayProvider);
      ref.invalidate(insideListProvider);
      await ref.read(insideListProvider.future).catchError((_) => <InsidePerson>[]);
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            decoration: BoxDecoration(
              color: _surface(isDark),
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(color: _border(isDark)),
            ),
            child: today.when(
              loading: () => const SizedBox(height: 52),
              error: (_, __) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Text(context.l10n.errorLoadToday, style: AppTypography.bodySmall.copyWith(color: _secondary(isDark))),
              ),
              data: (t) => IntrinsicHeight(
                child: Row(
                  children: [
                    _Figure(context.l10n.insideNow, '${t.inside}'),
                    VerticalDivider(color: _border(isDark), width: 1),
                    _Figure(context.l10n.commonToday, '${t.total}'),
                    VerticalDivider(color: _border(isDark), width: 1),
                    _Figure(context.l10n.avgStay, t.averageMinutes > 0 ? '${t.averageMinutes}m' : '—'),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Builder(builder: (context) {
            final checkIn = RepsiButton(
              text: context.l10n.checkInMember,
              isFullWidth: true,
              leadingIcon: const Icon(Icons.how_to_reg_rounded, size: 20, color: AppColors.onPrimary),
              onPressed: () => RepsiBottomSheet.show<void>(context: context, title: context.l10n.commonCheckIn, child: const _CheckInSheet()),
            );
            final tablets = RepsiButton(
              text: 'Check-in tablets',
              isFullWidth: true,
              variant: RepsiButtonVariant.outline,
              leadingIcon: Icon(Icons.tablet_android_rounded, size: 20, color: _text(isDark)),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CheckInTabletsView())),
            );
            return MediaQuery.sizeOf(context).width >= 700
                ? Row(children: [
                    Expanded(child: checkIn),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: tablets),
                  ])
                : Column(children: [checkIn, const SizedBox(height: AppSpacing.md), tablets]);
          }),
          const SizedBox(height: AppSpacing.xxl),
          Text(context.l10n.commonInTheGymNow, style: AppTypography.sectionHeading.copyWith(color: _text(isDark), fontSize: 17)),
          const SizedBox(height: AppSpacing.md),
          inside.when(
            loading: () => Column(children: [for (var i = 0; i < 3; i++) RepsiSkeleton.memberListItem()]),
            error: (e, _) => RepsiErrorState(title: context.l10n.errorLoadAttendance, message: _err(e), onRetry: refresh),
            data: (people) => people.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                    child: Text(context.l10n.commonNoOneCheckedIn,
                        textAlign: TextAlign.center, style: AppTypography.bodySmall.copyWith(color: _secondary(isDark))),
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: _surface(isDark),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                      border: Border.all(color: _border(isDark)),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < people.length; i++) ...[
                          if (i > 0) Divider(height: 1, indent: 80, color: _border(isDark)),
                          _InsideRow(key: ValueKey(people[i].attendanceId), person: people[i]),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final String value;

  const _Figure(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Column(
        children: [
          Text(value, style: AppTypography.tabularNumber(fontSize: 22, fontWeight: FontWeight.w700, color: _text(isDark))),
          Text(label, style: AppTypography.caption.copyWith(color: _secondary(isDark))),
        ],
      ),
    );
  }
}

class _InsideRow extends ConsumerStatefulWidget {
  final InsidePerson person;

  const _InsideRow({super.key, required this.person});

  @override
  ConsumerState<_InsideRow> createState() => _InsideRowState();
}

class _InsideRowState extends ConsumerState<_InsideRow> {
  bool _busy = false;

  Future<void> _checkOut() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(frontDeskActionsProvider).checkOut(widget.person.attendanceId);
      HapticFeedback.lightImpact();
      messenger.showSnackBar(SnackBar(content: Text(L10n.current.opsCheckedOut(widget.person.name))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_err(e))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = widget.person;
    return ListTile(
      contentPadding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.sm),
      leading: RepsiAvatar(name: p.name, imageUrl: p.avatarUrl, size: 48),
      title: Text(p.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.bodySmall.copyWith(color: _text(isDark), fontWeight: FontWeight.w600)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.l10n.opsInAt(DateFormat.jm().format(p.checkIn), p.duration),
            style: AppTypography.caption.copyWith(color: _secondary(isDark))),
        if (p.payment != null) ...[const SizedBox(height: 4), RepsiPaymentBadge(p.payment)],
      ]),
      trailing: _busy
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : TextButton(onPressed: _checkOut, child: Text(context.l10n.commonCheckOut)),
    );
  }
}

class _CheckInSheet extends ConsumerStatefulWidget {
  const _CheckInSheet();

  @override
  ConsumerState<_CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends ConsumerState<_CheckInSheet> {
  Timer? _debounce;
  List<MemberModel> _results = const [];
  bool _searching = false;
  String? _busyId;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _search(String q) {
    _debounce?.cancel();
    if (q.trim().length < 2) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => _searching = true);
      try {
        final list = await ref.read(memberServiceProvider).getMembers(search: q, limit: 20);
        if (mounted) setState(() => _results = list);
      } catch (e) {
        if (mounted) setState(() => _error = _err(e));
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  Future<void> _checkIn(MemberModel m) async {
    setState(() {
      _busyId = m.id;
      _error = null;
    });
    try {
      await ref.read(frontDeskActionsProvider).checkIn(m.id);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L10n.current.opsCheckedIn(m.fullName))));
    } catch (e) {
      // Access rules (expired membership, already inside) come back as a clear message.
      if (mounted) setState(() => _error = _err(e));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RepsiSearchField(hintText: context.l10n.searchNameOrPhone, onChanged: _search),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(_error!, style: AppTypography.caption.copyWith(color: isDark ? AppColors.darkError : context.palette.error)),
          ],
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: _searching
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _results.isEmpty
                    ? Center(
                        child: Text(context.l10n.typeTwoLetters,
                            textAlign: TextAlign.center, style: AppTypography.bodySmall.copyWith(color: _secondary(isDark))),
                      )
                    : ListView.builder(
                        itemCount: _results.length,
                        itemBuilder: (context, i) {
                          final m = _results[i];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: RepsiAvatar(name: m.fullName, imageUrl: m.avatarUrl, size: 52),
                            title: Text(m.fullName, style: AppTypography.bodySmall.copyWith(color: _text(isDark), fontWeight: FontWeight.w600)),
                            subtitle: m.payment == null
                                ? Text(m.status.displayName, style: AppTypography.caption.copyWith(color: _secondary(isDark)))
                                : Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Align(alignment: Alignment.centerLeft, child: RepsiPaymentBadge(m.payment)),
                                  ),
                            trailing: _busyId == m.id
                                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : FilledButton.tonal(onPressed: _busyId == null ? () => _checkIn(m) : null, child: Text(context.l10n.commonCheckIn)),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// ─── Leads ───────────────────────────────────────────────────────────────────

class _LeadsTab extends ConsumerStatefulWidget {
  const _LeadsTab();

  @override
  ConsumerState<_LeadsTab> createState() => _LeadsTabState();
}

class _LeadsTabState extends ConsumerState<_LeadsTab> {
  String _stage = '';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final leads = ref.watch(leadsProvider(_stage));
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xs),
            itemCount: leadStages.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, i) {
              final (key, _) = leadStages[i];
              final label = leadStageLabel(key);
              final selected = key == _stage;
              return ChoiceChip(
                label: Text(label),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => setState(() => _stage = key),
                selectedColor: AppColors.primary,
                labelStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w600, color: selected ? AppColors.onPrimary : _text(isDark)),
                backgroundColor: _surface(isDark),
                side: BorderSide(color: selected ? AppColors.primary : _border(isDark)),
                shape: AppSpacing.buttonShape,
              );
            },
          ),
        ),
        Expanded(
          child: leads.when(
            loading: _skeletonList,
            error: (e, _) => RepsiErrorState(
                title: context.l10n.errorLoadLeads, message: _err(e), onRetry: () => ref.invalidate(leadsProvider(_stage))),
            data: (list) => RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async => ref.invalidate(leadsProvider(_stage)),
              child: list.isEmpty
                  ? ListView(children: [
                      const SizedBox(height: AppSpacing.xxxl),
                      RepsiEmptyState(
                        icon: Icons.person_search_outlined,
                        title: _stage.isEmpty ? context.l10n.noLeadsYet : context.l10n.noLeadsInStage,
                        message: context.l10n.leadsEmptyDesc,
                        actionLabel: context.l10n.addLead,
                        onAction: () => _addLead(context),
                      ),
                    ])
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => Divider(height: 1, indent: AppSpacing.xl, color: _border(isDark)),
                      itemBuilder: (context, i) => _LeadRow(lead: list[i]),
                    ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.md),
            child: RepsiButton(
              text: context.l10n.addLead,
              isFullWidth: true,
              variant: RepsiButtonVariant.outline,
              leadingIcon: Icon(Icons.add_rounded, size: 20, color: _text(isDark)),
              onPressed: () => _addLead(context),
            ),
          ),
        ),
      ],
    );
  }

  void _addLead(BuildContext context) {
    RepsiBottomSheet.show<void>(context: context, title: context.l10n.newLead, child: const _AddLeadSheet());
  }
}

class _LeadRow extends StatelessWidget {
  final LeadItem lead;

  const _LeadRow({required this.lead});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final followUp = lead.nextFollowUp;
    final overdue = followUp != null && followUp.isBefore(DateTime.now()) && lead.status != 'converted' && lead.status != 'lost';
    final meta = [
      if (lead.interest != null) lead.interest!,
      lead.source,
      if (followUp != null && lead.status != 'lost') context.l10n.opsFollowUp(DateFormat('d MMM').format(followUp)),
    ].join(' · ');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 2),
      leading: RepsiAvatar(name: lead.name, size: 40),
      title: Text(lead.name.isEmpty ? lead.phone : lead.name,
          style: AppTypography.bodySmall.copyWith(color: _text(isDark), fontWeight: FontWeight.w600)),
      subtitle: Text(meta,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.caption.copyWith(
            color: overdue ? (isDark ? AppColors.darkWarning : context.palette.warning) : _secondary(isDark),
          )),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceElevated : context.palette.surfaceSecondary,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Text(leadStageLabel(lead.status), style: AppTypography.caption.copyWith(color: _text(isDark), fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _AddLeadSheet extends ConsumerStatefulWidget {
  const _AddLeadSheet();

  @override
  ConsumerState<_AddLeadSheet> createState() => _AddLeadSheetState();
}

class _AddLeadSheetState extends ConsumerState<_AddLeadSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _interest = TextEditingController();
  String _source = 'Walk-in';
  bool _busy = false;

  // Stored on the lead as-is (the web dashboard reports on these values); only the chip label is translated.
  static const _sources = ['Walk-in', 'Instagram', 'Website', 'Referral', 'Google', 'Phone call'];

  String _sourceLabel(String s) => switch (s) {
        'Walk-in' => context.l10n.sourceWalkIn,
        'Website' => context.l10n.sourceWebsite,
        'Referral' => context.l10n.sourceReferral,
        'Phone call' => context.l10n.sourcePhoneCall,
        _ => s,
      };

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _interest.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(frontDeskActionsProvider).addLead(name: _name.text, phone: _phone.text, source: _source, interest: _interest.text);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L10n.current.opsLeadAdded(_name.text.trim()))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_err(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepsiTextField(
              label: context.l10n.name,
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (v) => (v ?? '').trim().length < 2 ? context.l10n.enterTheirName : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            RepsiTextField(
              label: context.l10n.commonMobileNumber,
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
              validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 10 ? context.l10n.commonEnterValidMobile : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            RepsiTextField(label: context.l10n.interestedIn, controller: _interest, hintText: context.l10n.interestedInHint),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final s in _sources)
                  ChoiceChip(label: Text(_sourceLabel(s)), selected: s == _source, onSelected: (_) => setState(() => _source = s)),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            RepsiButton(text: context.l10n.saveLead, isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : _save),
          ],
        ),
      ),
    );
  }
}

// ─── Check-in QR ─────────────────────────────────────────────────────────────

class _QrTab extends ConsumerWidget {
  const _QrTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ref.watch(gymQrProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => RepsiErrorState(title: context.l10n.errorLoadQr, message: _err(e), onRetry: () => ref.invalidate(gymQrProvider)),
          data: (qr) => ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: [
              Text(
                context.l10n.qrDesc,
                style: AppTypography.bodySmall.copyWith(color: _secondary(isDark)),
              ),
              const SizedBox(height: AppSpacing.xl),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  decoration: BoxDecoration(
                    color: Colors.white, // QR codes need a light quiet zone in either theme
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    border: Border.all(color: _border(isDark)),
                  ),
                  child: Semantics(
                    label: context.l10n.qrSemantics,
                    image: true,
                    child: QrImageView(data: qr.payload, size: 232, backgroundColor: Colors.white, gapless: true),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(qr.label, textAlign: TextAlign.center, style: AppTypography.labelLarge.copyWith(color: _text(isDark))),
              if (qr.expiresAt != null)
                Text(context.l10n.opsQrRotates(DateFormat('d MMM, h:mm a').format(qr.expiresAt!)),
                    textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: _secondary(isDark))),
              const SizedBox(height: AppSpacing.xl),
              TextButton.icon(
                onPressed: () => ref.invalidate(gymQrProvider),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.l10n.refresh),
              ),
            ],
          ),
        );
  }
}

// ─── Team ────────────────────────────────────────────────────────────────────

class _TeamTab extends ConsumerWidget {
  const _TeamTab();

  static String _role(String r) => r.isEmpty ? '' : r[0] + r.substring(1).toLowerCase().replaceAll('_', ' ');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ref.watch(teamProvider).when(
          loading: _skeletonList,
          error: (e, _) => RepsiErrorState(title: context.l10n.errorLoadTeam, message: _err(e), onRetry: () => ref.invalidate(teamProvider)),
          data: (team) => ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.sm),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      context.l10n.opsTeamHeader(team.length),
                      style: AppTypography.headingSmall.copyWith(color: _text(isDark), fontWeight: FontWeight.bold),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => context.push(RouteNames.addTrainer),
                      icon: const Icon(Icons.person_add_rounded, size: 16),
                      label: Text(context.l10n.addTrainer),
                      style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44), 
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final p in team)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  leading: RepsiAvatar(name: p.name, size: 40),
                  title: Text(p.isSelf ? context.l10n.opsYou(p.name) : p.name,
                      style: AppTypography.bodySmall.copyWith(color: _text(isDark), fontWeight: FontWeight.w600)),
                  subtitle: Text(p.email, style: AppTypography.caption.copyWith(color: _secondary(isDark))),
                  trailing: Text(p.active ? _role(p.role) : context.l10n.commonInactive,
                      style: AppTypography.caption.copyWith(color: _secondary(isDark), fontWeight: FontWeight.w600)),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(context.l10n.teamDesc,
                    textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: _secondary(isDark))),
              ),
            ],
          ),
        );
  }
}
