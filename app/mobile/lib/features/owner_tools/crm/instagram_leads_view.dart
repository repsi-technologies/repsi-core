import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../settings/owner_tool_ui.dart';
import 'data/crm_api.dart';
import 'widgets/crm_widgets.dart';

/// Picks one leads file. Replaced in tests, where there is no file dialog.
final leadsFilePickerProvider = Provider<Future<({Uint8List bytes, String name})?> Function()>((ref) => () async {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['csv', 'txt']);
      return file == null ? null : (bytes: await file.readAsBytes(), name: file.name);
    });

/// Leads from a gym's Instagram and Facebook lead ads. Owners and admins connect the gym's Facebook
/// Page once and new leads arrive in the CRM by themselves; anyone who works the CRM can also add
/// the leads file downloaded from Meta. The server holds the Page connection, never the app.
class InstagramLeadsView extends ConsumerStatefulWidget {
  const InstagramLeadsView({super.key});

  @override
  ConsumerState<InstagramLeadsView> createState() => _InstagramLeadsViewState();
}

class _InstagramLeadsViewState extends ConsumerState<InstagramLeadsView> with WidgetsBindingObserver {
  String? _busy; // connect | sync | file | a page id
  Uri? _connectLink;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the browser: the Page may be connected now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _connectLink != null) ref.invalidate(crmInstagramProvider);
  }

  Future<void> _run(String key, String failed, Future<void> Function() work) async {
    setState(() => _busy = key);
    try {
      await work();
    } catch (e) {
      if (mounted) showOwnerSnack(context, crmError(e, failed), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _connect() => _run('connect', 'Could not start the connection. Try again.', () async {
        final link = await ref.read(crmApiProvider).instagramConnectLink();
        if (!mounted) return;
        setState(() => _connectLink = link);
        await _openLink(link);
      });

  Future<void> _openLink(Uri link) async {
    final ok = await launchUrl(link, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
    if (!ok && mounted) showOwnerSnack(context, 'Could not open the browser.', error: true);
  }

  Future<void> _sync() => _run('sync', 'Could not get the leads. Try again.', () async {
        final res = await ref.read(crmApiProvider).instagramSync();
        if (!mounted) return;
        invalidateCrm(ref);
        ref.invalidate(crmInstagramProvider);
        if (res.failed.isNotEmpty) {
          showOwnerSnack(context, 'Could not get leads from ${res.failed.join(', ')}. Connect it again.', error: true);
        } else {
          showOwnerSnack(context, res.added == 0 ? 'No new leads' : '${_leads(res.added)} added');
        }
      });

  Future<void> _upload() => _run('file', 'Could not read this file. Try again.', () async {
        final file = await ref.read(leadsFilePickerProvider)();
        if (file == null || !mounted) return;
        final res = await ref.read(crmApiProvider).importLeads(file.bytes, file.name);
        if (!mounted) return;
        invalidateCrm(ref);
        showOwnerSnack(
          context,
          [
            '${_leads(res.added)} added',
            if (res.alreadyAdded > 0) '${res.alreadyAdded} already in your CRM',
            if (res.skipped > 0) '${res.skipped} skipped, no mobile number',
          ].join('. '),
        );
      });

  Future<void> _disconnect(InstagramPage page) async {
    final ok = await confirmOwnerAction(
      context,
      title: 'Disconnect ${page.name}?',
      message: 'New ad leads stop arriving. Leads you already have stay in your CRM.',
      confirmLabel: 'Disconnect',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(page.id, 'Could not disconnect this Page. Try again.', () async {
      await ref.read(crmApiProvider).instagramDisconnect(page.id);
      if (!mounted) return;
      ref.invalidate(crmInstagramProvider);
      showOwnerSnack(context, '${page.name} disconnected');
    });
  }

  static String _leads(int n) => n == 1 ? '1 lead' : '$n leads';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = ref.watch(crmInstagramProvider);
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text('Instagram ad leads', style: AppTypography.heading.copyWith(color: p.text)),
      ),
      body: status.when(
        skipLoadingOnRefresh: true,
        loading: () => const OwnerSkeletonPage(),
        error: (e, _) => RepsiErrorState(
          message: crmError(e, 'Could not load your Instagram connection.'),
          onRetry: () => ref.invalidate(crmInstagramProvider),
        ),
        data: (s) => RefreshIndicator(
          onRefresh: () => ref.refresh(crmInstagramProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              OwnerPageWidth(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _connectionCard(p, s),
                  _fileCard(p),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _connectionCard(RepsiPalette p, InstagramStatus s) => OwnerSectionCard(
        icon: LucideIcons.megaphone,
        title: s.pages.isEmpty ? 'Get leads straight from your ads' : 'Connected',
        subtitle:
            'When someone fills in the form on your Instagram or Facebook ad, they show up in your CRM as a new lead.',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final page in s.pages) _pageRow(p, s, page),
          if (s.pages.isNotEmpty) const SizedBox(height: 14),
          if (!s.canManage)
            Text('Only the gym owner or an admin can connect Instagram.',
                style: AppTypography.bodySmall.copyWith(color: p.textSecondary))
          else if (!s.canConnect && s.pages.isEmpty)
            const OwnerNotice('Connecting Instagram isn’t open yet. Until then, upload your leads file below.')
          else ...[
            if (s.pages.isEmpty) ...[
              Text(
                'You need a Facebook Page linked to your Instagram account, and you must be an admin of that Page.',
                style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: 14),
            ],
            Wrap(spacing: 10, runSpacing: 10, children: [
              if (s.pages.isNotEmpty)
                RepsiButton(
                  text: 'Get leads now',
                  isLoading: _busy == 'sync',
                  onPressed: _busy == null ? _sync : null,
                ),
              if (s.canConnect)
                RepsiButton(
                  text: s.pages.isEmpty ? 'Connect Instagram' : 'Connect another Page',
                  variant: s.pages.isEmpty ? RepsiButtonVariant.primary : RepsiButtonVariant.outline,
                  isLoading: _busy == 'connect',
                  onPressed: _busy == null ? _connect : null,
                ),
            ]),
            if (_connectLink != null) ...[
              const SizedBox(height: 12),
              Text('Finish in the browser, then come back here.',
                  style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
              Wrap(spacing: 8, children: [
                TextButton(onPressed: () => _openLink(_connectLink!), child: const Text('Open the page again')),
                TextButton(
                  onPressed: () => ref.invalidate(crmInstagramProvider),
                  child: const Text('I’ve connected it'),
                ),
              ]),
            ],
          ],
        ]),
      );

  Widget _pageRow(RepsiPalette p, InstagramStatus s, InstagramPage page) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.borderLight))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(page.instagram == null ? page.name : '@${page.instagram}',
                  style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
              Text(
                [
                  if (page.instagram != null) page.name,
                  page.lastLeadAt == null ? 'No leads yet' : 'Last lead ${crmWhen.format(page.lastLeadAt!)}',
                ].join(', '),
                style: AppTypography.caption.copyWith(color: p.textMuted),
              ),
              if (page.needsReconnect)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Facebook ended this connection. Connect the Page again to keep getting leads.',
                      style: AppTypography.caption.copyWith(color: p.errorDark)),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          OwnerPill(page.needsReconnect ? 'Connect again' : 'On',
              tone: page.needsReconnect ? OwnerPillTone.error : OwnerPillTone.success),
          if (s.canManage)
            _busy == page.id
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(
                    tooltip: 'Disconnect ${page.name}',
                    icon: Icon(LucideIcons.unplug, size: 18, color: p.textSecondary),
                    onPressed: _busy == null ? () => _disconnect(page) : null,
                  ),
        ]),
      );

  Widget _fileCard(RepsiPalette p) => OwnerSectionCard(
        icon: LucideIcons.fileUp,
        title: 'Upload a leads file',
        subtitle: 'In Meta Ads Manager or Business Suite, open your lead form, download the leads as CSV and choose '
            'the file here. Leads you already have are not added twice.',
        child: Align(
          alignment: Alignment.centerLeft,
          child: RepsiButton(
            text: 'Choose file',
            variant: RepsiButtonVariant.outline,
            isLoading: _busy == 'file',
            onPressed: _busy == null ? _upload : null,
          ),
        ),
      );
}
