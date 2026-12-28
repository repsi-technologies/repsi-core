import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../finance_tools/owner_tools_common.dart';
import '../records/gym_access_views.dart';
import 'owner_offers_api.dart';
import '../../../shared/money.dart';

/// Offers & coupons for owners (mirrors the web dashboard's coupons manager): create codes for
/// festival offers or referrals, edit limits and dates, switch them on and off. Staff apply a code
/// when assigning or renewing a membership.
class OwnerOffersView extends ConsumerStatefulWidget {
  const OwnerOffersView({super.key});

  @override
  ConsumerState<OwnerOffersView> createState() => _OwnerOffersViewState();
}

class _OwnerOffersViewState extends ConsumerState<OwnerOffersView> {
  bool _showInactive = false;
  final Set<String> _toggling = {};

  Future<void> _edit([Coupon? coupon]) async {
    final saved = await RepsiBottomSheet.show<Coupon>(
      context: context,
      title: coupon == null ? 'New coupon' : 'Edit ${coupon.code}',
      child: _CouponForm(coupon: coupon),
    );
    if (saved != null && mounted) {
      ref.invalidate(ownerCouponsProvider);
      showSnack(context, coupon == null ? '${saved.code} is ready to use.' : '${saved.code} updated.');
    }
  }

  Future<void> _toggle(Coupon c) async {
    if (c.isActive) {
      final ok = await confirmOwnerAction(
        context,
        title: 'Turn off ${c.code}?',
        confirmLabel: 'Turn off',
        destructive: true,
        content: Text(
          'Staff can no longer apply this code. Memberships that already used it keep their discount, '
          'and you can turn it back on any time.',
          style: AppTypography.body.copyWith(color: context.palette.textSecondary),
        ),
      );
      if (!ok || !mounted) return;
    }
    setState(() => _toggling.add(c.id));
    try {
      await ref.read(ownerOffersApiProvider).update(c.id, {'is_active': !c.isActive});
      if (mounted) showSnack(context, c.isActive ? '${c.code} turned off.' : '${c.code} is live again.');
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, 'Could not update the coupon.'), error: true);
    } finally {
      if (mounted) setState(() => _toggling.remove(c.id));
      ref.invalidate(ownerCouponsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final coupons = ref.watch(ownerCouponsProvider);
    final hasAny = coupons.valueOrNull?.isNotEmpty ?? false;

    return OwnerToolScaffold(
      title: 'Offers & coupons',
      onRefresh: () => ref.refresh(ownerCouponsProvider.future).then((_) {}, onError: (_) {}),
      floatingActionButton: hasAny
          ? FloatingActionButton.extended(
              onPressed: () => _edit(),
              icon: const Icon(LucideIcons.plus, size: 20),
              label: const Text('New coupon'),
            )
          : null,
      children: [
        Text('Apply a code when assigning or renewing a membership. Coupons are switched off, never deleted.',
            style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
        const SizedBox(height: AppSpacing.md),
        coupons.when(
          loading: () => const OwnerListSkeleton(rows: 4, rowHeight: 120),
          error: (e, _) => RepsiErrorState(
            title: 'Could not load coupons',
            message: errorText(e),
            onRetry: () => ref.invalidate(ownerCouponsProvider),
          ),
          data: (all) {
            if (all.isEmpty) {
              return RepsiEmptyState(
                icon: LucideIcons.ticketPercent,
                title: 'No coupons yet',
                message: 'Create one for a festival offer, a referral or a corporate tie-up.',
                actionLabel: 'Create coupon',
                onAction: () => _edit(),
              );
            }
            final now = DateTime.now();
            final live = all.where((c) => c.isActive).length;
            final used = all.fold<int>(0, (a, c) => a + c.redemptions);
            final shown = all.where((c) => _showInactive || c.isActive).toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              OwnerPanel(
                child: Row(children: [
                  Expanded(child: OwnerStat(label: 'Active codes', value: formatCount(live))),
                  Expanded(child: OwnerStat(label: 'Turned off', value: formatCount(all.length - live))),
                  Expanded(child: OwnerStat(label: 'Times used', value: formatCount(used))),
                ]),
              ),
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: Alignment.centerLeft,
                child: FilterChip(
                  label: const Text('Show turned-off coupons'),
                  selected: _showInactive,
                  onSelected: (v) => setState(() => _showInactive = v),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (shown.isEmpty)
                const OwnerInlineEmpty(
                    icon: LucideIcons.ticketPercent, message: 'All your coupons are turned off. Show them above.')
              else
                LayoutBuilder(builder: (context, c) {
                  final cols = c.maxWidth >= 640 ? 2 : 1;
                  final w = (c.maxWidth - AppSpacing.md * (cols - 1)) / cols;
                  return Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.md, children: [
                    for (final coupon in shown)
                      SizedBox(
                        width: w,
                        child: _CouponCard(
                          coupon: coupon,
                          state: coupon.stateOn(now),
                          busy: _toggling.contains(coupon.id),
                          onEdit: () => _edit(coupon),
                          onToggle: () => _toggle(coupon),
                        ),
                      ),
                  ]);
                }),
            ]);
          },
        ),
      ],
    );
  }
}

class _CouponCard extends StatelessWidget {
  const _CouponCard({
    required this.coupon,
    required this.state,
    required this.busy,
    required this.onEdit,
    required this.onToggle,
  });

  final Coupon coupon;
  final CouponState state;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = coupon;
    final (label, tone) = switch (state) {
      CouponState.live => ('Live', PillTone.success),
      CouponState.scheduled => ('Starts ${prettyDay(c.validFrom!)}', PillTone.info),
      CouponState.expired => ('Expired', PillTone.warning),
      CouponState.usedUp => ('Used up', PillTone.warning),
      CouponState.inactive => ('Turned off', PillTone.neutral),
    };
    final dim = !c.isActive;
    final validity = c.validFrom == null && c.validUntil == null
        ? 'No end date'
        : '${c.validFrom == null ? 'Now' : prettyDay(c.validFrom!)} – ${c.validUntil == null ? 'no end' : prettyDay(c.validUntil!)}';
    final progress = c.maxRedemptions == null ? null : (c.redemptions / c.maxRedemptions!).clamp(0.0, 1.0);

    return Opacity(
      opacity: dim ? 0.72 : 1,
      child: OwnerPanel(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.xs, AppSpacing.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(LucideIcons.ticketPercent, size: 16, color: p.primaryDark),
                    const SizedBox(width: 6),
                    Text(c.code,
                        style: AppTypography.labelLarge.copyWith(
                            fontFamily: 'monospace', fontWeight: FontWeight.w700, letterSpacing: 0.8, color: p.primaryDark)),
                  ]),
                ),
                IconButton(
                  tooltip: 'Copy ${c.code}',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(LucideIcons.copy, size: 16, color: p.textMuted),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: c.code));
                    showSnack(context, '${c.code} copied');
                  },
                ),
                const Spacer(),
                OwnerPill(label, tone: tone),
                busy
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                    : PopupMenuButton<String>(
                        tooltip: 'Coupon actions',
                        icon: Icon(LucideIcons.ellipsisVertical, size: 20, color: p.textSecondary),
                        onSelected: (v) => switch (v) {
                          'edit' => onEdit(),
                          'uses' => Navigator.of(context)
                              .push(MaterialPageRoute<void>(builder: (_) => CouponUsesView(couponId: c.id, code: c.code))),
                          _ => onToggle(),
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('Edit')),
                          const PopupMenuItem(value: 'uses', child: Text('Who used it')),
                          PopupMenuItem(value: 'toggle', child: Text(c.isActive ? 'Turn off' : 'Turn on again')),
                        ],
                      ),
              ]),
              const SizedBox(height: AppSpacing.sm),
              Text(c.discountLabel, style: AppTypography.headingMedium.copyWith(color: p.text, fontWeight: FontWeight.w700)),
              if ((c.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(c.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
              ],
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: Wrap(spacing: AppSpacing.md, runSpacing: 4, children: [
                  _Meta(icon: LucideIcons.calendarRange, text: validity),
                  _Meta(
                      icon: LucideIcons.users,
                      text: c.maxPerMember == 1 ? 'Once per member' : '${c.maxPerMember}× per member'),
                  if (c.minAmount != null) _Meta(icon: LucideIcons.wallet, text: 'Min ${formatMoney(c.minAmount!)}'),
                  if (c.newMembersOnly) const _Meta(icon: LucideIcons.userPlus, text: 'New members only'),
                ]),
              ),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: Row(children: [
                  Text(
                    c.maxRedemptions == null
                        ? 'Used ${formatCount(c.redemptions)} times'
                        : 'Used ${formatCount(c.redemptions)} of ${formatCount(c.maxRedemptions!)}',
                    style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600),
                  ),
                  if (progress != null) ...[
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: p.surfaceSubtle,
                          color: progress >= 1 ? p.warning : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: p.textMuted),
      const SizedBox(width: 4),
      Text(text, style: AppTypography.caption.copyWith(color: p.textMuted)),
    ]);
  }
}

class _CouponForm extends ConsumerStatefulWidget {
  const _CouponForm({this.coupon});
  final Coupon? coupon;

  @override
  ConsumerState<_CouponForm> createState() => _CouponFormState();
}

class _CouponFormState extends ConsumerState<_CouponForm> {
  final _form = GlobalKey<FormState>();
  late final Coupon? _c = widget.coupon;
  late final _code = TextEditingController(text: _c?.code);
  late final _description = TextEditingController(text: _c?.description);
  late final _value = TextEditingController(text: _c == null ? '10' : _num(_c.discountValue));
  late final _maxDiscount = TextEditingController(text: _c?.maxDiscount == null ? '' : _num(_c!.maxDiscount!));
  late final _maxRedemptions = TextEditingController(text: _c?.maxRedemptions?.toString() ?? '');
  late final _perMember = TextEditingController(text: (_c?.maxPerMember ?? 1).toString());
  late String _type = _c?.discountType ?? 'percent';
  late DateTime? _from = _c?.validFrom;
  late DateTime? _until = _c?.validUntil;
  late bool _newOnly = _c?.newMembersOnly ?? false;
  bool _saving = false;
  String? _error;
  String? _dateError;

  bool get _isEdit => _c != null;

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void dispose() {
    for (final c in [_code, _description, _value, _maxDiscount, _maxRedemptions, _perMember]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _optionalPositive(String? v, {bool integer = false}) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null;
    final n = integer ? int.tryParse(t) : double.tryParse(t);
    if (n == null || n <= 0) return integer ? 'Enter a whole number above zero' : 'Enter an amount above zero';
    return null;
  }

  Future<void> _save() async {
    final valid = _form.currentState!.validate();
    setState(() => _dateError =
        _from != null && _until != null && _until!.isBefore(_from!) ? 'The end date must be on or after the start date.' : null);
    if (!valid || _dateError != null) return;

    double? optD(TextEditingController c) => c.text.trim().isEmpty ? null : double.parse(c.text.trim());
    int? optI(TextEditingController c) => c.text.trim().isEmpty ? null : int.parse(c.text.trim());
    final description = _description.text.trim().isEmpty ? null : _description.text.trim();

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = ref.read(ownerOffersApiProvider);
      final Coupon saved;
      if (_isEdit) {
        final c = _c!;
        // Only send what changed; code, type and value are fixed once a coupon exists.
        final changes = <String, dynamic>{};
        void put(String key, Object? now, Object? before) {
          if (now != before) changes[key] = now;
        }

        put('description', description, c.description);
        if (c.isPercent) put('max_discount', optD(_maxDiscount), c.maxDiscount);
        put('max_redemptions', optI(_maxRedemptions), c.maxRedemptions);
        put('max_per_member', optI(_perMember) ?? 1, c.maxPerMember);
        put('valid_from', _from == null ? null : isoDay(_from!), c.validFrom == null ? null : isoDay(c.validFrom!));
        put('valid_until', _until == null ? null : isoDay(_until!), c.validUntil == null ? null : isoDay(c.validUntil!));
        put('new_members_only', _newOnly, c.newMembersOnly);
        if (changes.isEmpty) {
          if (mounted) Navigator.pop(context);
          return;
        }
        saved = await api.update(c.id, changes);
      } else {
        saved = await api.create({
          'code': _code.text.trim().toUpperCase(),
          if (description != null) 'description': description,
          'discount_type': _type,
          'discount_value': double.parse(_value.text.trim()),
          if (_type == 'percent' && optD(_maxDiscount) != null) 'max_discount': optD(_maxDiscount),
          if (optI(_maxRedemptions) != null) 'max_redemptions': optI(_maxRedemptions),
          'max_per_member': optI(_perMember) ?? 1,
          if (_from != null) 'valid_from': isoDay(_from!),
          if (_until != null) 'valid_until': isoDay(_until!),
          'new_members_only': _newOnly,
        });
      }
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e, 'Could not save the coupon.');
        });
      }
    }
  }

  Widget _pair(BuildContext context, Widget a, Widget b) {
    if (MediaQuery.sizeOf(context).width < 420) {
      return Column(children: [a, const SizedBox(height: AppSpacing.md), b]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: a),
      const SizedBox(width: AppSpacing.md),
      Expanded(child: b),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final numeric = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    final digits = [FilteringTextInputFormatter.digitsOnly];

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (_error != null) SheetError(_error!),
            if (!_isEdit) ...[
              RepsiTextField(
                label: 'Code',
                hintText: 'e.g. DIWALI20',
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_-]')),
                  LengthLimitingTextInputFormatter(40),
                ],
                textInputAction: TextInputAction.next,
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.length < 3) return 'Use at least 3 characters';
                  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(t)) return 'Letters, numbers, - or _ only';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Discount type'),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'percent', label: Text('Percentage'), icon: Icon(LucideIcons.percent, size: 16)),
                  ButtonSegment(value: 'flat', label: Text('Fixed amount'), icon: Icon(LucideIcons.wallet, size: 16)),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: AppSpacing.md),
              _pair(
                context,
                RepsiTextField(
                  label: _type == 'percent' ? 'Percent off' : 'Amount off (${Money.unit})',
                  controller: _value,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: numeric,
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    if (n == null || n <= 0) return 'Enter a value above zero';
                    if (_type == 'percent' && n > 100) return 'Can\'t be more than 100%';
                    return null;
                  },
                ),
                _type == 'percent'
                    ? RepsiTextField(
                        label: 'Maximum discount ${Money.unit} (optional)',
                        controller: _maxDiscount,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: numeric,
                        validator: _optionalPositive,
                      )
                    : const SizedBox.shrink(),
              ),
            ] else ...[
              OwnerPanel(
                child: Row(children: [
                  Icon(LucideIcons.ticketPercent, size: 18, color: p.primaryDark),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text('${_c!.code} · ${_c.discountLabel}',
                        style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                  ),
                ]),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('Code and discount can\'t change once created. Turn this one off and create a new code instead.',
                  style: AppTypography.caption.copyWith(color: p.textMuted)),
              if (_c.isPercent) ...[
                const SizedBox(height: AppSpacing.md),
                RepsiTextField(
                  label: 'Maximum discount ${Money.unit} (optional)',
                  controller: _maxDiscount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: numeric,
                  validator: _optionalPositive,
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.md),
            RepsiTextField(
              label: 'Description (optional)',
              hintText: 'Shown to staff when they apply the code',
              controller: _description,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v ?? '').trim().length > 500 ? 'Keep it under 500 characters' : null,
            ),
            const SizedBox(height: AppSpacing.md),
            _pair(
              context,
              RepsiTextField(
                label: 'Total uses (optional)',
                hintText: 'Unlimited',
                controller: _maxRedemptions,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                validator: (v) => _optionalPositive(v, integer: true),
              ),
              RepsiTextField(
                label: 'Uses per member',
                controller: _perMember,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null || n < 1 || n > 100) return 'Between 1 and 100';
                  return null;
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _pair(
              context,
              DateField(
                label: 'Valid from',
                value: _from,
                clearable: true,
                placeholder: 'Right away',
                onChanged: (d) => setState(() => _from = d),
              ),
              DateField(
                label: 'Valid until',
                value: _until,
                clearable: true,
                placeholder: 'No end date',
                onChanged: (d) => setState(() => _until = d),
              ),
            ),
            if (_dateError != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(_dateError!, style: AppTypography.caption.copyWith(color: p.error)),
              ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _newOnly,
              activeTrackColor: AppColors.primary,
              onChanged: (v) => setState(() => _newOnly = v),
              title: Text('New members only', style: AppTypography.body.copyWith(color: p.text)),
              subtitle: Text('Only for someone taking their first membership',
                  style: AppTypography.caption.copyWith(color: p.textMuted)),
            ),
            const SizedBox(height: AppSpacing.md),
            RepsiButton(
              text: _isEdit ? 'Save changes' : 'Create coupon',
              isFullWidth: true,
              isLoading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ]),
        ),
      ),
    );
  }
}
