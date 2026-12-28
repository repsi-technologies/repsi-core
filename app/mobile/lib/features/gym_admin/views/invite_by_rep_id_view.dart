import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../../app/theme/app_spacing.dart';

/// Invites someone who already uses Repsi, by the ID on their profile. They join after accepting.
/// People who are new to Repsi are added with a name and mobile number instead (Add member / Add trainer).
class InviteByRepIdView extends StatefulWidget {
  const InviteByRepIdView({super.key, this.role = 'member'});
  final String role; // member | trainer

  @override
  State<InviteByRepIdView> createState() => _InviteByRepIdViewState();
}

class _InviteByRepIdViewState extends State<InviteByRepIdView> {
  late String _role = widget.role;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: Text(_role == 'trainer' ? 'Invite a trainer' : 'Invite a member')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'member', label: Text('Member'), icon: Icon(LucideIcons.user, size: 16)),
                    ButtonSegment(value: 'trainer', label: Text('Trainer'), icon: Icon(LucideIcons.dumbbell, size: 16)),
                  ],
                  selected: {_role},
                  onSelectionChanged: (s) => setState(() => _role = s.first),
                ),
                const SizedBox(height: 16),
                RepsiIdInviteForm(role: _role),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.primarySoft.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  ),
                  child: Row(children: [
                    const Icon(LucideIcons.qrCode, color: AppColors.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Or share your join code (members) or trainer code (TR-…) so they can ask to join.',
                          style: AppTypography.caption.copyWith(color: p.text)),
                    ),
                    TextButton(onPressed: () => context.push(RouteNames.gymJoin), child: const Text('Codes')),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Do they have a Repsi ID?": the first question on Add member and Add trainer.
class RepsiIdQuestion extends StatelessWidget {
  const RepsiIdQuestion({super.key, required this.hasId, required this.onChanged});
  final bool hasId;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget option(bool value, String title, String hint) {
      final selected = hasId == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            onTap: () => onChanged(value),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: selected ? p.primarySoft : p.surface,
                border: Border.all(color: selected ? AppColors.primary : p.borderStrong, width: selected ? 2 : 1),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppTypography.labelLarge.copyWith(color: p.text)),
                const SizedBox(height: 2),
                Text(hint, style: AppTypography.caption.copyWith(color: p.textSecondary)),
              ]),
            ),
          ),
        ),
      );
    }

    final l = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.repsiIdQuestion, style: AppTypography.headingSmall.copyWith(color: p.text)),
      const SizedBox(height: 12),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          option(false, l.repsiIdNo, l.repsiIdNoHint),
          const SizedBox(width: 8),
          option(true, l.repsiIdYes, l.repsiIdYesHint),
        ]),
      ),
    ]);
  }
}

class RepsiIdInviteForm extends ConsumerStatefulWidget {
  const RepsiIdInviteForm({super.key, required this.role});
  final String role; // member | trainer

  @override
  ConsumerState<RepsiIdInviteForm> createState() => _RepsiIdInviteFormState();
}

class _RepsiIdInviteFormState extends ConsumerState<RepsiIdInviteForm> {
  final _repId = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;
  String? _error;

  /// Scans the QR on the person's profile (repsi:rep:REPXXXX) or any QR that contains a Repsi ID.
  Future<void> _scan() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        var done = false;
        return SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.7,
          child: Column(children: [
            const Padding(padding: EdgeInsets.all(16), child: Text('Scan their Repsi ID QR')),
            Expanded(
              child: MobileScanner(onDetect: (capture) {
                if (done) return;
                for (final b in capture.barcodes) {
                  final m = RegExp(r'REP[A-Z0-9]{4,}', caseSensitive: false).firstMatch(b.rawValue ?? '');
                  if (m != null) {
                    done = true;
                    Navigator.pop(ctx, m.group(0)!.toUpperCase());
                    return;
                  }
                }
              }),
            ),
          ]),
        );
      },
    );
    if (code != null && mounted) setState(() => _repId.text = code);
  }

  @override
  void dispose() {
    _repId.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final id = _repId.text.trim();
    if (id.length < 3) {
      setState(() => _error = 'Enter the Repsi ID from their profile (e.g. REP7K2M9Q).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).post('/invitations/invite-by-rep-id', data: {
        'rep_id': id,
        'role': widget.role,
        if (_message.text.trim().isNotEmpty) 'message': _message.text.trim(),
      });
      if (!mounted) return;
      final name = (res.data is Map ? res.data['user_name'] : null) ?? 'They';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Invitation sent. $name will join as a $widget.role after accepting.')));
      _repId.clear();
      _message.clear();
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not send the invitation. Try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        'Ask them for the Repsi ID on their Repsi profile. They get a notification and join your business '
        'as a ${widget.role} only after they accept.',
        style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
      ),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: RepsiTextField(label: 'Repsi ID', hintText: 'REP7K2M9Q', controller: _repId)),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: IconButton.filledTonal(
            tooltip: 'Scan Repsi ID QR',
            onPressed: _scan,
            icon: const Icon(LucideIcons.scanLine),
            style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      RepsiTextField(label: 'Message (optional)', hintText: 'Welcome! Good to have you with us.', controller: _message),
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, style: AppTypography.caption.copyWith(color: p.error)),
      ],
      const SizedBox(height: 20),
      RepsiButton(text: 'Send invitation', isFullWidth: true, isLoading: _sending, onPressed: _sending ? null : _send),
    ]);
  }
}
