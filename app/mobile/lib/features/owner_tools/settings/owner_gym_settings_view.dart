import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app_version.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../auth/providers/auth_provider.dart';
import 'owner_settings_api.dart';
import 'owner_tool_ui.dart';
import '../../../app/theme/app_spacing.dart';

final _date = DateFormat('d MMM yyyy');

/// Gym settings & billing for owners: business profile (with the 30-day rename rule), the REPSI
/// subscription and usage, and closing the gym. Plan payments open REPSI's payment page, already signed in.
class OwnerGymSettingsView extends ConsumerStatefulWidget {
  const OwnerGymSettingsView({super.key});

  @override
  ConsumerState<OwnerGymSettingsView> createState() => _OwnerGymSettingsViewState();
}

class _OwnerGymSettingsViewState extends ConsumerState<OwnerGymSettingsView> {
  String? get _slug => ref.read(authProvider).activeWorkspaceSlug;

  Future<void> _refresh() async {
    final slug = _slug;
    if (slug != null) ref.invalidate(ownerGymProfileProvider(slug));
    ref.invalidate(ownerRenameEligibilityProvider);
    ref.invalidate(ownerBillingProvider);
    ref.invalidate(ownerCheckoutEnabledProvider);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final slug = ref.watch(authProvider.select((s) => s.activeWorkspaceSlug));

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text('Gym settings', style: AppTypography.heading.copyWith(color: p.text)),
      ),
      body: slug == null || slug.isEmpty
          ? const RepsiErrorState(
              title: 'No gym selected',
              message: 'Switch to your gym workspace to manage its settings.',
            )
          : _Body(slug: slug, onRefresh: _refresh),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.slug, required this.onRefresh});
  final String slug;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(authProvider.select((s) => s.user?.isOwner ?? false));
    final profile = ref.watch(ownerGymProfileProvider(slug));
    return profile.when(
      loading: () => const OwnerSkeletonPage(),
      error: (e, _) => RepsiErrorState(
        message: ownerErrorText(e, 'Could not load your gym settings.'),
        onRetry: () => ref.invalidate(ownerGymProfileProvider(slug)),
      ),
      data: (gym) => RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            OwnerPageWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _GymHeader(gym: gym),
                const SizedBox(height: 16),
                _ProfileCard(key: ValueKey('profile-${gym.id}-${gym.name}'), gym: gym, slug: slug),
                const _BillingCard(),
                if (isOwner) _CloseGymCard(gymName: gym.name),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _GymHeader extends StatelessWidget {
  const _GymHeader({required this.gym});
  final GymProfile gym;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final initials = gym.name.trim().isEmpty
        ? 'G'
        : gym.name.trim().split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join();
    final place = [gym.city, gym.country].whereType<String>().join(', ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        gradient: LinearGradient(
          colors: [AppColors.primary.withValues(alpha: 0.16), p.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: p.border),
      ),
      child: Row(children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
          child:
              Text(initials, style: AppTypography.heading.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(gym.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.heading.copyWith(color: p.text, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text('repsi.app/${gym.slug}${place.isEmpty ? '' : '  ·  $place'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: p.textMuted)),
          ]),
        ),
      ]),
    );
  }
}

// ─── Business profile ──────────────────────────────────────────────────

enum _NameState { current, checking, available, unavailable }

class _ProfileCard extends ConsumerStatefulWidget {
  const _ProfileCard({super.key, required this.gym, required this.slug});
  final GymProfile gym;
  final String slug;

  @override
  ConsumerState<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends ConsumerState<_ProfileCard> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.gym.name);
  late final _phone = TextEditingController(text: widget.gym.phone ?? '');
  late final _email = TextEditingController(text: widget.gym.email ?? '');
  late final _address = TextEditingController(text: widget.gym.address ?? '');
  late final _city = TextEditingController(text: widget.gym.city ?? '');
  late String _savedName = widget.gym.name;

  Timer? _debounce;
  _NameState _nameState = _NameState.current;
  String? _nameMessage;
  bool _saving = false;
  String? _saveError;

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_name, _phone, _email, _address, _city]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _nameChanged => _name.text.trim().toLowerCase() != _savedName.trim().toLowerCase();

  void _onNameChanged(String value) {
    _debounce?.cancel();
    setState(() => _saveError = null);
    final trimmed = value.trim();
    if (trimmed.isEmpty || !_nameChanged) {
      setState(() {
        _nameState = _NameState.current;
        _nameMessage = null;
      });
      return;
    }
    setState(() {
      _nameState = _NameState.checking;
      _nameMessage = 'Checking availability…';
    });
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      try {
        final res = await ref.read(ownerSettingsApiProvider).checkName(trimmed);
        if (!mounted || _name.text.trim() != trimmed) return;
        setState(() {
          _nameState = res.available ? _NameState.available : _NameState.unavailable;
          _nameMessage = res.message.isEmpty ? (res.available ? 'Available' : 'Not available') : res.message;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _nameState = _NameState.unavailable;
          _nameMessage = ownerErrorText(e, 'Could not check this name.');
        });
      }
    });
  }

  Future<void> _save(RenameEligibility? eligibility) async {
    setState(() => _saveError = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    final api = ref.read(ownerSettingsApiProvider);
    final messenger = context;
    setState(() => _saving = true);
    try {
      if (_nameChanged) {
        if (eligibility != null && !eligibility.canRename) {
          throw StateError(
              eligibility.message.isEmpty ? 'Gym name changes are on a 30-day cooldown.' : eligibility.message);
        }
        if (_nameState == _NameState.checking) throw StateError('Wait for the name check to finish.');
        if (_nameState == _NameState.unavailable) throw StateError(_nameMessage ?? 'This gym name is not available.');
        final ok = await confirmOwnerAction(
          context,
          title: 'Rename your gym?',
          message:
              'Members will see "${_name.text.trim()}" everywhere. You can change the name again only after 30 days. '
              'Your gym link (repsi.app/${widget.slug}) stays the same.',
          confirmLabel: 'Rename',
        );
        if (!ok) {
          setState(() => _saving = false);
          return;
        }
        final res = await api.rename(_name.text.trim());
        _savedName = res.name;
        _name.text = res.name;
        _nameState = _NameState.current;
        _nameMessage = null;
      }
      await api.updateProfile(
        widget.slug,
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        address: _address.text.trim(),
        city: _city.text.trim(),
      );
      if (!mounted) return;
      setState(() => _saving = false);
      ref.invalidate(ownerRenameEligibilityProvider);
      ref.invalidate(ownerGymProfileProvider(widget.slug));
      if (messenger.mounted) showOwnerSnack(messenger, 'Gym profile saved');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError =
            e is StateError ? e.message : ownerErrorText(e, 'Could not save. Check the details and try again.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final eligibility = ref.watch(ownerRenameEligibilityProvider).valueOrNull;
    final canRename = eligibility?.canRename ?? true;

    Widget? nameSuffix;
    Color? nameColor;
    switch (_nameState) {
      case _NameState.checking:
        nameSuffix = const Padding(
            padding: EdgeInsets.all(14),
            child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)));
      case _NameState.available:
        nameSuffix = Icon(LucideIcons.circleCheck, size: 18, color: p.success);
        nameColor = p.successDark;
      case _NameState.unavailable:
        nameSuffix = Icon(LucideIcons.circleAlert, size: 18, color: p.error);
        nameColor = p.errorDark;
      case _NameState.current:
        break;
    }

    return OwnerSectionCard(
      icon: LucideIcons.building2,
      title: 'Business profile',
      subtitle: 'Shown to members, on receipts and on your website.',
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RepsiTextField(
            controller: _name,
            label: 'Gym name',
            enabled: canRename || _nameChanged,
            prefixIcon: const Icon(LucideIcons.building2, size: 18),
            suffixIcon: nameSuffix,
            textCapitalization: TextCapitalization.words,
            onChanged: _onNameChanged,
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.length < 2) return 'Enter your gym name';
              if (t.length > 80) return 'Keep it under 80 characters';
              return null;
            },
          ),
          const SizedBox(height: 6),
          if (_nameMessage != null)
            Text(_nameMessage!, style: AppTypography.caption.copyWith(color: nameColor ?? p.textMuted))
          else if (eligibility != null)
            Text(
              eligibility.canRename
                  ? 'You can rename your gym once every 30 days.'
                  : (eligibility.message.isNotEmpty
                      ? eligibility.message
                      : 'Next rename available ${eligibility.nextAvailableAt == null ? 'soon' : _date.format(eligibility.nextAvailableAt!.toLocal())}.'),
              style: AppTypography.caption.copyWith(color: eligibility.canRename ? p.textMuted : p.warningDark),
            ),
          const SizedBox(height: 14),
          _TwoUp(
            left: RepsiTextField(
              controller: _phone,
              label: 'Phone',
              keyboardType: TextInputType.phone,
              prefixIcon: const Icon(LucideIcons.phone, size: 18),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null;
                final digits = t.replaceAll(RegExp(r'\D'), '');
                if (digits.length < 7 || digits.length > 15) return 'Enter a valid phone number';
                return null;
              },
            ),
            right: RepsiTextField(
              controller: _email,
              label: 'Email',
              keyboardType: TextInputType.emailAddress,
              prefixIcon: const Icon(LucideIcons.mail, size: 18),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null;
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t) ? null : 'Enter a valid email';
              },
            ),
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _address,
            label: 'Address',
            prefixIcon: const Icon(LucideIcons.mapPin, size: 18),
            maxLines: 2,
            minLines: 1,
            validator: (v) => (v ?? '').trim().length > 300 ? 'Keep it under 300 characters' : null,
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _city,
            label: 'City',
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v ?? '').trim().length > 100 ? 'Keep it under 100 characters' : null,
          ),
          if (_saveError != null) ...[
            const SizedBox(height: 14),
            OwnerNotice(_saveError!, tone: OwnerPillTone.error),
          ],
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: RepsiButton(
              text: 'Save changes',
              isLoading: _saving,
              onPressed: _saving ? null : () => _save(eligibility),
              leadingIcon: const Icon(LucideIcons.check, size: 18, color: Colors.white),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Two fields side by side on wide screens, stacked on phones.
class _TwoUp extends StatelessWidget {
  const _TwoUp({required this.left, required this.right});
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 520) {
          return Column(children: [left, const SizedBox(height: 14), right]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ]);
      });
}

// ─── Subscription & billing ────────────────────────────────────────────

class _BillingCard extends ConsumerWidget {
  const _BillingCard();

  static String _statusLabel(String s) => switch (s.toLowerCase()) {
        'trialing' || 'trial' => 'Trial',
        'active' => 'Active',
        'past_due' || 'grace' => 'Payment due',
        'cancelled' || 'canceled' => 'Cancelled',
        'read_only' => 'Read-only',
        'suspended' => 'Suspended',
        _ => s.isEmpty ? 'Unknown' : s[0].toUpperCase() + s.substring(1).replaceAll('_', ' '),
      };

  static OwnerPillTone _statusTone(String s) => switch (s.toLowerCase()) {
        'active' => OwnerPillTone.success,
        'trialing' || 'trial' => OwnerPillTone.info,
        'past_due' || 'grace' || 'read_only' => OwnerPillTone.warning,
        'suspended' || 'cancelled' || 'canceled' => OwnerPillTone.error,
        _ => OwnerPillTone.neutral,
      };

  Future<void> _manage(BuildContext context, WidgetRef ref) async {
    bool enabled;
    try {
      enabled = await ref.refresh(ownerCheckoutEnabledProvider.future);
    } catch (_) {
      enabled = false;
    }
    if (!context.mounted) return;
    if (!enabled) {
      showOwnerSnack(context,
          'Online plan payments are not open yet. Your gym keeps full access meanwhile. Contact billing@repsi.app.');
      return;
    }
    // The card details are entered on Cashfree's own page, reached through a one-time signed-in link.
    // On the web it replaces this tab: a new tab opened after a request is blocked by some browsers.
    try {
      final link = await ref.read(ownerSettingsApiProvider).checkoutLink();
      final opened = await launchUrl(link,
          mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication, webOnlyWindowName: '_self');
      if (!opened && context.mounted) showOwnerSnack(context, 'Could not open the payment page.', error: true);
    } catch (e) {
      if (context.mounted) {
        showOwnerSnack(context, ownerErrorText(e, 'Could not open the payment page. Try again.'), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final billing = ref.watch(ownerBillingProvider);

    return OwnerSectionCard(
      icon: LucideIcons.creditCard,
      title: 'Subscription & billing',
      subtitle: 'Your REPSI plan, usage and invoices.',
      child: billing.when(
        loading: () => Column(children: [
          RepsiSkeleton(height: 72, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
          const SizedBox(height: 12),
          RepsiSkeleton(height: 120, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
        ]),
        error: (e, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OwnerNotice(ownerErrorText(e, 'Could not load your subscription.'), tone: OwnerPillTone.error),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => ref.invalidate(ownerBillingProvider),
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: const Text('Try again'),
            ),
          ),
        ]),
        data: (b) {
          final price = b.isComplimentary
              ? 'Complimentary'
              : b.price == null
                  ? null
                  : '${NumberFormat.currency(locale: 'en_IN', symbol: b.currency == 'INR' ? '₹' : '${b.currency} ', decimalDigits: 0).format(b.price)} / ${b.interval}';
          final renew = b.status.toLowerCase().startsWith('trial') && b.trialEndsAt != null
              ? 'Trial ends ${_date.format(b.trialEndsAt!.toLocal())}'
              : b.nextBillingDate != null
                  ? '${b.cancelAtPeriodEnd ? 'Ends' : 'Renews'} ${_date.format(b.nextBillingDate!)}'
                  : null;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(b.planName,
                          style: AppTypography.sectionHeading.copyWith(color: p.text, fontWeight: FontWeight.w800)),
                      OwnerPill(_statusLabel(b.status), tone: _statusTone(b.status)),
                    ]),
                    if (price != null) ...[
                      const SizedBox(height: 4),
                      Text(price, style: AppTypography.body.copyWith(color: p.textSecondary)),
                    ],
                    if (renew != null) ...[
                      const SizedBox(height: 2),
                      Text(renew, style: AppTypography.caption.copyWith(color: p.textMuted)),
                    ],
                  ]),
                ),
              ]),
            ),
            if (b.cancelAtPeriodEnd) ...[
              const SizedBox(height: 10),
              const OwnerNotice('Your plan is set to cancel at the end of this period.', tone: OwnerPillTone.warning),
            ],
            const SizedBox(height: 16),
            Text('Usage', style: AppTypography.labelLarge.copyWith(color: p.text)),
            const SizedBox(height: 8),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 560 ? 2 : 1;
              final w = (c.maxWidth - (cols - 1) * 12) / cols;
              const labels = {'members': 'Members', 'trainers': 'Trainers', 'staff': 'Staff', 'branches': 'Branches'};
              return Wrap(spacing: 12, runSpacing: 12, children: [
                for (final e in labels.entries)
                  if (b.usage[e.key] != null) SizedBox(width: w, child: _Meter(label: e.value, meter: b.usage[e.key]!)),
              ]);
            }),
            if (b.invoices.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text('Recent invoices', style: AppTypography.labelLarge.copyWith(color: p.text)),
              const SizedBox(height: 4),
              for (final inv in b.invoices.take(5))
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.borderLight))),
                  child: Row(children: [
                    Icon(LucideIcons.receipt, size: 16, color: p.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(inv.id, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                        if (inv.date != null)
                          Text(inv.date!, style: AppTypography.caption.copyWith(color: p.textMuted)),
                      ]),
                    ),
                    Text(inv.amount, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                    OwnerPill(inv.status.isEmpty ? '—' : inv.status,
                        tone: inv.status.toLowerCase() == 'paid' ? OwnerPillTone.success : OwnerPillTone.neutral),
                  ]),
                ),
            ],
            if (!isPlayStoreBuild) ...[
              const SizedBox(height: 16),
              Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.end, children: [
                RepsiButton(
                  text: 'Change plan or pay',
                  variant: RepsiButtonVariant.outline,
                  onPressed: () => _manage(context, ref),
                ),
              ]),
              const SizedBox(height: 6),
              Text('You pay on a secure page by UPI, card or net banking.',
                  textAlign: TextAlign.end, style: AppTypography.caption.copyWith(color: p.textMuted)),
            ],
          ]);
        },
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.meter});
  final String label;
  final UsageMeter meter;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = meter.reached ? p.error : (meter.warning ? p.warning : AppColors.primary);
    final value = meter.unlimited ? 0.0 : (meter.percentage / 100).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: p.borderLight), borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: AppTypography.bodySmall.copyWith(color: p.textSecondary))),
          Text(
            meter.unlimited ? '${meter.current} · Unlimited' : '${meter.current} / ${meter.limit}',
            style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700),
          ),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          child: LinearProgressIndicator(
            value: value.toDouble(),
            minHeight: 6,
            backgroundColor: p.surfaceSubtle,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        if (meter.reached) ...[
          const SizedBox(height: 6),
          Text('Limit reached', style: AppTypography.caption.copyWith(color: p.errorDark, fontWeight: FontWeight.w600)),
        ],
      ]),
    );
  }
}

// ─── Close this gym ────────────────────────────────────────────────────

class _CloseGymCard extends ConsumerWidget {
  const _CloseGymCard({required this.gymName});
  final String gymName;

  Future<void> _close(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final auth = ref.read(authProvider.notifier);
    final closed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CloseGymDialog(gymName: gymName),
    );
    if (closed != true) return;
    messenger.showSnackBar(SnackBar(content: Text('$gymName is closed. You have been signed out.')));
    // The session still points at the closed gym, so start again from sign-in.
    await auth.logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return OwnerSectionCard(
      icon: LucideIcons.triangleAlert,
      title: 'Close this gym',
      tone: p.error,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          'Staff and members can no longer open $gymName, and its REPSI plan is cancelled.',
          style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: RepsiButton(
            text: 'Close this gym',
            variant: RepsiButtonVariant.outline,
            onPressed: () => _close(context, ref),
          ),
        ),
      ]),
    );
  }
}

class _CloseGymDialog extends ConsumerStatefulWidget {
  const _CloseGymDialog({required this.gymName});
  final String gymName;

  @override
  ConsumerState<_CloseGymDialog> createState() => _CloseGymDialogState();
}

class _CloseGymDialogState extends ConsumerState<_CloseGymDialog> {
  final _typed = TextEditingController();
  final _reason = TextEditingController();
  bool _closing = false;
  String? _error;

  bool get _matches => _typed.text.trim().toLowerCase() == widget.gymName.trim().toLowerCase();

  @override
  void dispose() {
    _typed.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _closing = true;
      _error = null;
    });
    try {
      await ref.read(ownerSettingsApiProvider).closeGym(typedName: _typed.text.trim(), reason: _reason.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _closing = false;
          _error = ownerErrorText(e, 'Could not close the gym. Try again.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: Text('Close ${widget.gymName}?'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              'Everyone loses access straight away and the plan is cancelled. Only REPSI support can open the gym again.',
              style: AppTypography.body.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: 16),
            RepsiTextField(
              controller: _typed,
              label: 'Type ${widget.gymName} to confirm',
              enabled: !_closing,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            RepsiTextField(controller: _reason, label: 'Why are you closing? (optional)', enabled: !_closing),
            if (_error != null) ...[
              const SizedBox(height: 12),
              OwnerNotice(_error!, tone: OwnerPillTone.error),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _closing ? null : () => Navigator.pop(context, false), child: const Text('Keep it open')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: _matches && !_closing ? _submit : null,
          child: Text(_closing ? 'Closing…' : 'Close gym'),
        ),
      ],
    );
  }
}
