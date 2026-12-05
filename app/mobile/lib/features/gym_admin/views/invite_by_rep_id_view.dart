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
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_text_field.dart';

/// Owners don't create accounts for people. Everyone signs up as an individual and either joins
/// with the gym code / trainer code, or the gym invites them by their REP ID and they accept.
class InviteByRepIdView extends ConsumerStatefulWidget {
  const InviteByRepIdView({super.key, this.role = 'member'});
  final String role; // member | trainer

  @override
  ConsumerState<InviteByRepIdView> createState() => _InviteByRepIdViewState();
}

class _InviteByRepIdViewState extends ConsumerState<InviteByRepIdView> {
  final _repId = TextEditingController();
  final _message = TextEditingController();
  late String _role = widget.role;
  bool _sending = false;
  String? _error;

  /// Scans the QR on the person's profile (repsi:rep:REPXXXX) or any QR that contains a REP ID.
  Future<void> _scan() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        var done = false;
        return SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.7,
          child: Column(children: [
            const Padding(padding: EdgeInsets.all(16), child: Text('Scan their REP ID QR')),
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
      setState(() => _error = 'Enter the REP ID from their profile (e.g. REP7K2M9Q).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).post('/invitations/invite-by-rep-id', data: {
        'rep_id': id,
        'role': _role,
        if (_message.text.trim().isNotEmpty) 'message': _message.text.trim(),
      });
      if (!mounted) return;
      final name = (res.data is Map ? res.data['user_name'] : null) ?? 'They';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Invitation sent. $name will join as a $_role after accepting.')));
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
                Text(
                  'Ask them for the REP ID on their REPSI profile. They get a notification and join your gym '
                  'as a $_role only after they accept.',
                  style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                ),
                const SizedBox(height: 16),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: RepsiTextField(label: 'REP ID', hintText: 'REP7K2M9Q', controller: _repId)),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: IconButton.filledTonal(
                      tooltip: 'Scan REP ID QR',
                      onPressed: _scan,
                      icon: const Icon(LucideIcons.scanLine),
                      style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                RepsiTextField(label: 'Message (optional)', hintText: 'Welcome to the gym!', controller: _message),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: AppTypography.caption.copyWith(color: p.error)),
                ],
                const SizedBox(height: 20),
                RepsiButton(text: 'Send invitation', isFullWidth: true, isLoading: _sending, onPressed: _sending ? null : _send),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.primarySoft.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(children: [
                    const Icon(LucideIcons.qrCode, color: AppColors.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Or share your gym code (members) or trainer code (TR-…) so they can ask to join.',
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
