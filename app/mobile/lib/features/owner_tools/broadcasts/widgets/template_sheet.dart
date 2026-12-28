import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../../shared/widgets/repsi_button.dart';
import '../../../../shared/widgets/repsi_text_field.dart';
import '../data/broadcasts_api.dart';
import 'broadcast_widgets.dart';
import '../../../../app/theme/app_spacing.dart';

/// Create or edit a message template. Channel and category are fixed once created (TemplateUpdate).
Future<bool?> showTemplateSheet(BuildContext context, {MessageTemplate? template}) => RepsiBottomSheet.show<bool>(
      context: context,
      title: template == null ? 'New template' : 'Edit template',
      child: _TemplateForm(template: template),
    );

class _TemplateForm extends ConsumerStatefulWidget {
  const _TemplateForm({this.template});
  final MessageTemplate? template;

  @override
  ConsumerState<_TemplateForm> createState() => _TemplateFormState();
}

class _TemplateFormState extends ConsumerState<_TemplateForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.template?.name);
  late final _subject = TextEditingController(text: widget.template?.subject);
  late final _body = TextEditingController(text: widget.template?.body);
  late final _provider = TextEditingController(text: widget.template?.providerTemplateName);
  late String _channel = widget.template?.channel ?? 'in_app';
  late String _category = widget.template?.category ?? 'announcement';
  late String _language = widget.template?.language ?? 'en';
  bool _saving = false;
  String? _error;

  bool get _editing => widget.template != null;

  @override
  void dispose() {
    for (final c in [_name, _subject, _body, _provider]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'subject': opt(_subject),
      'body': _body.text.trim(),
      'provider_template_name': _channel == 'whatsapp' ? opt(_provider) : null,
      'language': _language,
    };
    try {
      final api = ref.read(broadcastsApiProvider);
      if (_editing) {
        await api.updateTemplate(widget.template!.id, body);
      } else {
        await api.createTemplate({...body, 'channel': _channel, 'category': _category});
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = bcError(e, 'Could not save the template.');
        });
      }
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusInput)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusInput), borderSide: BorderSide(color: context.palette.border)),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mq = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: (mq.size.height - mq.viewInsets.bottom) * 0.78),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) ...[BcNotice(kind: 'error', message: _error!), const SizedBox(height: 12)],
            RepsiTextField(
              label: 'Name',
              hintText: 'e.g. Holiday closure',
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) {
                final s = (v ?? '').trim();
                if (s.length < 2) return 'Give the template a name';
                if (s.length > 120) return 'Keep it under 120 characters';
                return null;
              },
            ),
            const SizedBox(height: 14),
            if (!_editing) ...[
              Text('Channel', style: AppTypography.labelMedium.copyWith(color: p.textSecondary)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (key, label) in broadcastChannels)
                  ChoiceChip(
                    avatar: Icon(channelIcon(key), size: 16, color: _channel == key ? AppColors.primary : p.textMuted),
                    label: Text(label),
                    selected: _channel == key,
                    showCheckmark: false,
                    selectedColor: p.primarySoft,
                    side: BorderSide(color: _channel == key ? AppColors.primary : p.border),
                    onSelected: (_) => setState(() => _channel = key),
                  ),
              ]),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: _decoration('Category'),
                items: [
                  for (final c in templateCategories)
                    DropdownMenuItem(value: c, child: Text('${c[0].toUpperCase()}${c.substring(1)}')),
                ],
                onChanged: (v) => setState(() => _category = v ?? _category),
              ),
              const SizedBox(height: 12),
            ] else
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('${channelLabel(_channel)} · ${_category[0].toUpperCase()}${_category.substring(1)}',
                    style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
              ),
            DropdownButtonFormField<String>(
              initialValue: templateLanguages.any((l) => l.$1 == _language) ? _language : 'en',
              decoration: _decoration('Language'),
              items: [for (final (k, l) in templateLanguages) DropdownMenuItem(value: k, child: Text(l))],
              onChanged: (v) => setState(() => _language = v ?? _language),
            ),
            const SizedBox(height: 12),
            if (_channel == 'whatsapp') ...[
              RepsiTextField(
                label: 'Approved provider template name',
                hintText: 'e.g. gym_announcement_v1',
                controller: _provider,
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'WhatsApp needs the approved template name';
                  if (s.length > 150) return 'Too long';
                  if (!RegExp(r'^[A-Za-z0-9_\-\s]+$').hasMatch(s)) return 'Letters, numbers, spaces, _ and - only';
                  return null;
                },
              ),
              const SizedBox(height: 6),
              Text('Exactly as approved with your WhatsApp provider. Messages only go to members who opted in.',
                  style: AppTypography.caption.copyWith(color: p.textMuted)),
              const SizedBox(height: 12),
            ],
            RepsiTextField(
              label: _channel == 'email' ? 'Subject' : 'Title (optional)',
              controller: _subject,
              validator: (v) => (v ?? '').trim().length > 255 ? 'Keep it under 255 characters' : null,
            ),
            const SizedBox(height: 12),
            RepsiTextField(
              label: 'Message',
              hintText: 'Hi {{first_name}}, ...',
              controller: _body,
              maxLines: 6,
              minLines: 4,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) {
                final s = (v ?? '').trim();
                if (s.length < 2) return 'Write the message';
                if (s.length > 4000) return 'Keep it under 4000 characters';
                return null;
              },
            ),
            const SizedBox(height: 6),
            Text('Placeholders: {{first_name}}, {{gym_name}}', style: AppTypography.caption.copyWith(color: p.textMuted)),
            const SizedBox(height: 18),
            RepsiButton(text: 'Save template', isFullWidth: true, isLoading: _saving, onPressed: _saving ? null : _save),
          ]),
        ),
      ),
    );
  }
}
