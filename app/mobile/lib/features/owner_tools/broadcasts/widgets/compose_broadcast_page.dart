import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../shared/widgets/repsi_button.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../../shared/widgets/repsi_text_field.dart';
import '../data/broadcasts_api.dart';
import 'broadcast_widgets.dart';
import '../../../../app/theme/app_spacing.dart';

/// Full-screen composer. Shows the live audience size from POST /broadcasts/preview and asks for
/// confirmation with that count before POST /broadcasts. Pops with the created [Broadcast].
class ComposeBroadcastPage extends ConsumerStatefulWidget {
  const ComposeBroadcastPage({super.key});

  @override
  ConsumerState<ComposeBroadcastPage> createState() => _ComposeBroadcastPageState();
}

class _ComposeBroadcastPageState extends ConsumerState<ComposeBroadcastPage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _message = TextEditingController();
  final _days = TextEditingController(text: '7');
  String _segment = 'all_members';
  final Set<String> _channels = {'in_app'};
  String? _templateId;

  AudiencePreview? _preview;
  String? _previewError;
  bool _previewLoading = false;
  int _previewSeq = 0;
  Timer? _debounce;

  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadPreview);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_title, _message, _days]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _dayValue {
    final n = int.tryParse(_days.text.trim());
    return n != null && n >= 1 && n <= 365 ? n : null;
  }

  Map<String, dynamic> get _audience => {
        'segment': _segment,
        if (daySegments.contains(_segment)) 'days': _dayValue ?? 7,
      };

  void _schedulePreview() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _loadPreview);
  }

  Future<void> _loadPreview() async {
    if (daySegments.contains(_segment) && _dayValue == null) {
      setState(() {
        _preview = null;
        _previewError = 'Enter between 1 and 365 days.';
      });
      return;
    }
    final seq = ++_previewSeq;
    setState(() {
      _previewLoading = true;
      _previewError = null;
    });
    try {
      final p = await ref.read(broadcastsApiProvider).preview(_audience);
      if (!mounted || seq != _previewSeq) return;
      setState(() {
        _preview = p;
        _previewLoading = false;
      });
    } catch (e) {
      if (!mounted || seq != _previewSeq) return;
      setState(() {
        _preview = null;
        _previewLoading = false;
        _previewError = bcError(e, 'Could not count the audience.');
      });
    }
  }

  void _applyTemplate(String? id, List<MessageTemplate> templates) {
    setState(() => _templateId = id);
    final t = templates.where((x) => x.id == id).firstOrNull;
    if (t == null) return;
    _title.text = (t.subject?.trim().isNotEmpty == true ? t.subject! : t.name);
    _message.text = t.body;
    if (t.channel == 'whatsapp') setState(() => _channels.add('whatsapp'));
  }

  bool _whatsappReady(List<MessageTemplate> templates) =>
      !_channels.contains('whatsapp') ||
      templates.any((t) => t.id == _templateId && t.channel == 'whatsapp' && (t.providerTemplateName ?? '').isNotEmpty);

  Future<void> _send(List<MessageTemplate> templates) async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    if (_channels.isEmpty) {
      setState(() => _error = 'Pick at least one channel.');
      return;
    }
    if (!_whatsappReady(templates)) {
      setState(() => _error = 'WhatsApp needs an approved WhatsApp template. Pick one above or turn WhatsApp off.');
      return;
    }
    final preview = _preview;
    if (preview == null || preview.recipientCount == 0) {
      setState(() => _error = _previewError ?? 'No one matches this audience yet.');
      return;
    }

    final channelNames = [for (final (k, l) in broadcastChannels) if (_channels.contains(k)) l];
    final reach = [
      if (_channels.contains('in_app')) '${preview.withAppAccount} have the app',
      if (_channels.contains('email')) '${preview.withEmail} have an email address',
      if (_channels.contains('whatsapp')) '${preview.withPhone} have a phone number',
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Send to ${preview.recipientCount} ${preview.recipientCount == 1 ? 'person' : 'people'}?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('"${_title.text.trim()}" goes to ${segmentLabel(_segment).toLowerCase()} via ${channelNames.join(', ')}.'),
          const SizedBox(height: 10),
          Text('Of them, ${reach.join(', ')}. Anyone without a contact for a channel, or who opted out, is skipped '
              'and shown in the delivery report.'),
          const SizedBox(height: 10),
          const Text('This can\'t be unsent.', style: TextStyle(fontWeight: FontWeight.w600)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send now'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _sending = true);
    try {
      final b = await ref.read(broadcastsApiProvider).send(
            title: _title.text.trim(),
            message: _message.text.trim(),
            channels: [for (final (k, _) in broadcastChannels) if (_channels.contains(k)) k],
            audience: _audience,
            templateId: _templateId,
          );
      if (mounted) Navigator.pop(context, b);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = bcError(e, 'Could not send the broadcast.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final templatesAsync = ref.watch(messageTemplatesProvider(false));
    final templates = templatesAsync.valueOrNull ?? const <MessageTemplate>[];
    final waTemplates = templates.where((t) => t.channel == 'whatsapp').toList();

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(LucideIcons.x),
          onPressed: _sending ? null : () => Navigator.pop(context),
        ),
        title: Text('New broadcast', style: AppTypography.heading.copyWith(color: p.text)),
      ),
      body: BcConstrained(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              const BcSectionLabel('Audience'),
              RepsiCard(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  DropdownButtonFormField<String>(
                    initialValue: _segment,
                    isExpanded: true,
                    decoration: _decoration(context, 'Send to'),
                    items: [
                      for (final (k, l) in broadcastSegments) DropdownMenuItem(value: k, child: Text(l, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _segment = v);
                      _loadPreview();
                    },
                  ),
                  if (daySegments.contains(_segment)) ...[
                    const SizedBox(height: 12),
                    RepsiTextField(
                      label: _segment == 'expiring_soon' ? 'Ending within (days)' : 'Joined within (days)',
                      controller: _days,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                      onChanged: (_) => _schedulePreview(),
                      validator: (_) => _dayValue == null ? '1 to 365 days' : null,
                    ),
                  ],
                  const SizedBox(height: 14),
                  _AudienceSummary(loading: _previewLoading, preview: _preview, error: _previewError, onRetry: _loadPreview),
                ]),
              ),
              const BcSectionLabel('Channels'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (key, label) in broadcastChannels)
                  FilterChip(
                    avatar: Icon(channelIcon(key), size: 16, color: _channels.contains(key) ? AppColors.primary : p.textMuted),
                    label: Text(label),
                    selected: _channels.contains(key),
                    showCheckmark: false,
                    selectedColor: p.primarySoft,
                    side: BorderSide(color: _channels.contains(key) ? AppColors.primary : p.border),
                    onSelected: (v) => setState(() => v ? _channels.add(key) : _channels.remove(key)),
                  ),
              ]),
              if (_channels.contains('whatsapp') && !_whatsappReady(templates)) ...[
                const SizedBox(height: 10),
                BcNotice(
                  kind: 'warning',
                  message: waTemplates.isEmpty
                      ? 'WhatsApp only sends approved templates. Add one with its provider template name in Templates first.'
                      : 'WhatsApp only sends approved templates. Pick a WhatsApp template below.',
                ),
              ],
              const BcSectionLabel('Message'),
              RepsiCard(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (templatesAsync.isLoading)
                    const LinearProgressIndicator()
                  else if (templates.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: _templateId,
                      isExpanded: true,
                      decoration: _decoration(context, 'Start from a template (optional)'),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('No template')),
                        for (final t in templates)
                          DropdownMenuItem<String?>(
                            value: t.id,
                            child: Text('${t.name} · ${channelLabel(t.channel)}', overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (v) => _applyTemplate(v, templates),
                    ),
                    const SizedBox(height: 12),
                  ],
                  RepsiTextField(
                    label: 'Title',
                    hintText: 'e.g. Gym closed on Sunday',
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) {
                      final s = (v ?? '').trim();
                      if (s.length < 2) return 'Add a short title';
                      if (s.length > 200) return 'Keep it under 200 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  RepsiTextField(
                    label: 'Message',
                    hintText: 'Hi {{first_name}}, ...',
                    controller: _message,
                    maxLines: 8,
                    minLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) {
                      final s = (v ?? '').trim();
                      if (s.length < 2) return 'Write the message';
                      if (s.length > 4000) return 'Keep it under 4000 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  Text('Use {{first_name}} and {{gym_name}} to personalise.',
                      style: AppTypography.caption.copyWith(color: p.textMuted)),
                ]),
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[BcNotice(kind: 'error', message: _error!), const SizedBox(height: 12)],
              RepsiButton(
                text: _preview == null || _preview!.recipientCount == 0
                    ? 'Send broadcast'
                    : 'Send to ${_preview!.recipientCount} ${_preview!.recipientCount == 1 ? 'person' : 'people'}',
                isFullWidth: true,
                size: RepsiButtonSize.large,
                isLoading: _sending,
                leadingIcon: const Icon(LucideIcons.send, size: 18, color: Colors.white),
                onPressed: _sending ? null : () => _send(templates),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration _decoration(BuildContext context, String label) => InputDecoration(
      labelText: label,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusInput)),
      enabledBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusInput), borderSide: BorderSide(color: context.palette.border)),
    );

class _AudienceSummary extends StatelessWidget {
  const _AudienceSummary({required this.loading, required this.preview, required this.error, required this.onRetry});
  final bool loading;
  final AudiencePreview? preview;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (error != null) {
      return BcNotice(
        kind: 'error',
        message: error!,
        action: TextButton(onPressed: onRetry, child: const Text('Retry')),
      );
    }
    if (preview == null) {
      return const SizedBox(height: 56, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    final pr = preview!;
    Widget stat(IconData icon, String label, int n) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: p.textMuted),
          const SizedBox(width: 4),
          Text('$n $label', style: AppTypography.caption.copyWith(color: p.textSecondary)),
        ]);
    return AnimatedOpacity(
      opacity: loading ? 0.5 : 1,
      duration: const Duration(milliseconds: 150),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${pr.recipientCount}', style: AppTypography.display.copyWith(color: p.text, fontSize: 28, height: 1)),
            const SizedBox(width: 6),
            Text(pr.recipientCount == 1 ? 'recipient' : 'recipients', style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 14, runSpacing: 6, children: [
            stat(LucideIcons.smartphone, 'with app', pr.withAppAccount),
            stat(LucideIcons.mail, 'with email', pr.withEmail),
            stat(LucideIcons.phone, 'with phone', pr.withPhone),
          ]),
          if (pr.sample.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('e.g. ${pr.sample.join(', ')}',
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
          ],
        ]),
      ),
    );
  }
}
