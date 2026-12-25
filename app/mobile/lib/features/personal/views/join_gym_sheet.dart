import '../../../core/providers/smooth_cache.dart';
import 'package:flutter/material.dart';
import '../../../core/providers/api_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/personal_provider.dart';

/// Allows independent or multi-gym users to join a gym via invite code / QR scan,
/// view pending join requests, and switch between Personal Fitness and linked gyms.
class JoinGymView extends ConsumerStatefulWidget {
  const JoinGymView({super.key, this.initialCode});

  /// From a gym's join link / QR (`my.repsi.app/join/<code>`): pre-filled, the user confirms.
  final String? initialCode;

  @override
  ConsumerState<JoinGymView> createState() => _JoinGymViewState();
}

class _JoinGymViewState extends ConsumerState<JoinGymView> {
  final _codeCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _scanning = false;
  bool _submitting = false;
  bool _loadingLists = true;
  String? _statusMessage;
  String? _errorMessage;
  List<Map<String, dynamic>> _workspaces = const [];
  List<Map<String, dynamic>> _requests = const [];

  @override
  void initState() {
    super.initState();
    final code = widget.initialCode?.trim();
    if (code != null && code.isNotEmpty) _codeCtrl.text = code;
    Future.microtask(_loadContextData);
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadContextData() async {
    setState(() => _loadingLists = true);
    try {
      final authSvc = ref.read(authServiceProvider);
      final results = await Future.wait([
        authSvc.getMyWorkspaces(),
        authSvc.getMyJoinRequests(),
      ]);
      if (!mounted) return;
      setState(() {
        _workspaces = results[0];
        _requests = results[1];
        _loadingLists = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingLists = false);
    }
  }

  Future<void> _submitJoin([String? scanned]) async {
    final code = (scanned ?? _codeCtrl.text).trim();
    if (code.length < 2) {
      setState(() => _errorMessage = 'Enter a gym code or invitation token.');
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final res = await ref.read(authProvider.notifier).joinGymByCode(code, message: _noteCtrl.text);
      if (!mounted) return;
      final status = res?['status']?.toString();
      final gymName = res?['gym_name']?.toString() ?? 'Gym';
      if (status == 'joined' || status == 'already_member') {
        await ref.read(personalFitnessProvider.notifier).refreshAll();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Connected to $gymName!')));
        context.go(RouteNames.roleDashboard(ref.read(authProvider).user?.role));
        return;
      }
      setState(() {
        _submitting = false;
        _scanning = false;
        _statusMessage = 'Request sent to $gymName. You will gain gym access once approved.';
      });
      await _loadContextData();
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorMessage = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _switchContext(String? workspaceId) async {
    setState(() => _submitting = true);
    final ok = await ref.read(authProvider.notifier).switchWorkspace(workspaceId);
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      await ref.read(personalFitnessProvider.notifier).refreshAll();
      if (!mounted) return;
      context.go(RouteNames.roleDashboard(ref.read(authProvider).user?.role));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final auth = ref.watch(authProvider);
    final activeWsId = auth.activeWorkspaceId;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        elevation: 0,
        title: const Text('Join or Switch Gym'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadContextData,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageHorizontalPadding),
          children: [
            Text(
              'Enter a gym code, paste an invitation token, or scan your gym\'s QR code. Your personal workouts and history always stay with your account.',
              style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            RepsiCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Join with Code or QR', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
                      TextButton.icon(
                        onPressed: () => setState(() => _scanning = !_scanning),
                        icon: Icon(_scanning ? LucideIcons.x : LucideIcons.qrCode, size: 16),
                        label: Text(_scanning ? 'Close Scanner' : 'Scan QR'),
                      ),
                    ],
                  ),
                  if (_scanning) ...[
                    const SizedBox(height: AppSpacing.sm),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      child: SizedBox(
                        height: 200,
                        child: MobileScanner(
                          onDetect: (capture) {
                            final raw = capture.barcodes.firstOrNull?.rawValue;
                            if (raw != null && raw.trim().isNotEmpty && !_submitting) {
                              _codeCtrl.text = raw.trim();
                              _submitJoin(raw.trim());
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  RepsiTextField(
                    label: 'Gym code, trainer code or invitation',
                    hintText: 'e.g. iron-paradise (member) or TR-iron-paradise (trainer)',
                    controller: _codeCtrl,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RepsiTextField(
                    label: 'Note to Gym (Optional)',
                    hintText: 'Member name or batch preference',
                    controller: _noteCtrl,
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(_errorMessage!, style: AppTypography.caption.copyWith(color: p.error)),
                  ],
                  if (_statusMessage != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(_statusMessage!, style: AppTypography.caption.copyWith(color: AppColors.success)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  RepsiButton(
                    text: 'Submit Code',
                    isLoading: _submitting,
                    isFullWidth: true,
                    onPressed: _submitting ? null : () => _submitJoin(),
                  ),
                ],
              ),
            ),
            const MyGymInvites(),
            const SizedBox(height: AppSpacing.xl),
            Text('Account Context', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            RepsiCard(
              onTap: (activeWsId == null || activeWsId.isEmpty) ? null : () => _switchContext(null),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                    child: const Icon(LucideIcons.flame, color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Personal Fitness Mode', style: AppTypography.labelLarge.copyWith(color: p.textPrimary)),
                        Text('Track solo workouts without gym clutter',
                            style: AppTypography.caption.copyWith(color: p.textSecondary)),
                      ],
                    ),
                  ),
                  if (activeWsId == null || activeWsId.isEmpty)
                    const Chip(label: Text('Active'))
                  else
                    const Icon(LucideIcons.arrowRight, size: 18),
                ],
              ),
            ),
            if (!_loadingLists && _workspaces.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              for (final ws in _workspaces) ...[
                RepsiCard(
                  onTap: ws['workspace_id'] == activeWsId ? null : () => _switchContext(ws['workspace_id']?.toString()),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                        child: Icon(LucideIcons.building2, color: p.textPrimary, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((ws['name'] ?? ws['gym_name'])?.toString() ?? 'Gym',
                                style: AppTypography.labelLarge.copyWith(color: p.textPrimary)),
                            Text('${ws['workspace_slug'] ?? ws['gym_slug'] ?? ''} • ${_roleLabel(ws['role'])}',
                                style: AppTypography.caption.copyWith(color: p.textSecondary)),
                          ],
                        ),
                      ),
                      if (ws['workspace_id'] == activeWsId)
                        const Chip(label: Text('Active'))
                      else
                        const Icon(LucideIcons.arrowRight, size: 18),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
            if (_requests.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Recent Join Requests', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
              const SizedBox(height: AppSpacing.sm),
              for (final req in _requests)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RepsiCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(req['gym_name']?.toString() ?? 'Gym',
                                  style: AppTypography.labelMedium.copyWith(color: p.textPrimary)),
                              Text(req['gym_slug']?.toString() ?? '',
                                  style: AppTypography.caption.copyWith(color: p.textSecondary)),
                            ],
                          ),
                        ),
                        Chip(label: Text((req['status']?.toString() ?? 'pending').toUpperCase())),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

String _roleLabel(Object? role) {
  final r = (role ?? '').toString().toLowerCase();
  if (r.isEmpty) return 'Member';
  return r == 'user' ? 'Member' : r[0].toUpperCase() + r.substring(1);
}

final myGymInvitesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get('/invitations/my-invites');
  final items = (res.data is Map ? res.data['items'] : null) as List? ?? const [];
  return items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
});

/// Gyms that invited this person by REPSI ID. Nothing happens until they accept.
class MyGymInvites extends ConsumerStatefulWidget {
  const MyGymInvites({super.key});

  @override
  ConsumerState<MyGymInvites> createState() => _MyGymInvitesState();
}

class _MyGymInvitesState extends ConsumerState<MyGymInvites> {
  String? _busy;

  Future<void> _act(Map<String, dynamic> inv, bool accept) async {
    setState(() => _busy = inv['id'].toString());
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(apiClientProvider).post('/invitations/my-invites/${inv['id']}/${accept ? 'accept' : 'decline'}');
      messenger.showSnackBar(SnackBar(
          content: Text(accept ? 'You joined ${inv['gym_name']}. Switch to it below.' : 'Invitation declined.')));
      ref.invalidate(myGymInvitesProvider);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Something went wrong. Try again.')));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final invites = ref.watch(myGymInvitesProvider).valueOrNull ?? const [];
    if (invites.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Invitations', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
        const SizedBox(height: AppSpacing.sm),
        for (final inv in invites)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(inv['gym_name']?.toString() ?? 'Gym',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge.copyWith(color: p.textPrimary)),
                  Text('Invites you as ${inv['role'] == 'trainer' ? 'a trainer' : 'a member'}',
                      style: AppTypography.caption.copyWith(color: p.textSecondary)),
                ]),
              ),
              if (_busy == inv['id'].toString())
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              else ...[
                TextButton(onPressed: () => _act(inv, false), child: const Text('Decline')),
                FilledButton(onPressed: () => _act(inv, true), child: const Text('Accept')),
              ],
            ]),
          ),
      ]),
    );
  }
}
