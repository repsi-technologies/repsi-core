import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../data/member_sections.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/money.dart';

/// Sections a gym groups members into: built-ins plus the owner's own (e.g. "Day scholar 18-21",
/// "Morning batch"). A no-fee section makes new members in it fee-exempt by default; a monthly fee
/// replaces the plan price when a join request is approved into the section.
class MemberSectionsView extends ConsumerStatefulWidget {
  const MemberSectionsView({super.key});

  @override
  ConsumerState<MemberSectionsView> createState() => _MemberSectionsViewState();
}

class _MemberSectionsViewState extends ConsumerState<MemberSectionsView> {
  late Future<List<MemberSection>> _future = _load();

  Future<List<MemberSection>> _load() => ref.read(memberSectionsApiProvider).list(includeArchived: true);

  void _reload() {
    setState(() => _future = _load());
    ref.invalidate(memberSectionsProvider);
  }

  static String _money(double v) => v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2);

  void _toast(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  String _error(Object e) => e is ApiError && e.message.isNotEmpty ? e.message : 'Something went wrong. Try again.';

  Future<void> _edit([MemberSection? section]) async {
    final result = await showDialog<({String label, bool feeExempt, double? fee})>(
      context: context,
      builder: (_) => _SectionDialog(section: section),
    );
    if (result == null) return;
    try {
      final api = ref.read(memberSectionsApiProvider);
      if (section == null) {
        await api.create(result.label, feeExempt: result.feeExempt, feeAmount: result.fee);
        _toast('Section "${result.label}" added');
      } else if (section.builtin) {
        await api.update(section.key, feeAmount: result.fee, clearFee: result.fee == null);
        _toast(result.fee == null ? '${section.label}: plan price applies' : '${section.label}: ${Money.format(result.fee!)} a month');
      } else {
        await api.update(section.key,
            label: result.label, feeExempt: result.feeExempt, feeAmount: result.fee, clearFee: result.fee == null);
        _toast('Section updated');
      }
      _reload();
    } catch (e) {
      _toast(_error(e));
    }
  }

  Future<void> _setActive(MemberSection section, bool active) async {
    try {
      await ref.read(memberSectionsApiProvider).update(section.key, isActive: active);
      _toast(active ? '"${section.label}" restored' : '"${section.label}" archived. Members in it keep it.');
      _reload();
    } catch (e) {
      _toast(_error(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text('Member sections', style: AppTypography.heading.copyWith(color: p.text, fontWeight: FontWeight.w700)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(LucideIcons.plus),
        label: const Text('Add section'),
      ),
      body: FutureBuilder<List<MemberSection>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error(snap.error!), style: AppTypography.body.copyWith(color: p.textSecondary)),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _reload, child: const Text('Retry')),
              ]),
            );
          }
          final all = snap.data!;
          final active = all.where((s) => s.isActive).toList();
          final archived = all.where((s) => !s.isActive).toList();
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                children: [
                  Text(
                    'Group members by who they are, e.g. "Day scholar 18-21" or "Morning batch". Filter the member list by section and set it when approving a join request. '
                    'A monthly fee replaces the plan price for new members of that section (${Money.format(500)} a month on a 3-month plan = ${Money.format(1500)}).',
                    style: AppTypography.bodySmall.copyWith(color: p.textSecondary, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  for (final s in active) _tile(s),
                  if (archived.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text('ARCHIVED', style: AppTypography.caption.copyWith(color: p.textMuted, letterSpacing: 0.8, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    for (final s in archived) _tile(s),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tile(MemberSection s) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: p.cardBorder),
      child: ListTile(
        leading: Icon(s.builtin ? LucideIcons.lock : LucideIcons.tag, size: 18, color: p.textSecondary),
        title: Text(s.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: s.isActive ? p.text : p.textMuted)),
        subtitle: Text(
          [
            if (s.builtin) 'Built-in',
            if (s.feeExempt) 'No fee',
            if (!s.feeExempt && s.feeAmount != null) '${Money.format(s.feeAmount!)} a month',
            if (!s.feeExempt && s.feeAmount == null) 'Plan price',
          ].join(' · '),
          style: AppTypography.caption.copyWith(color: p.textSecondary),
        ),
        trailing: s.builtin
            ? (s.feeExempt
                ? null
                : IconButton(
                    tooltip: 'Set monthly fee',
                    icon: const Icon(LucideIcons.wallet, size: 18),
                    onPressed: () => _edit(s),
                  ))
            : PopupMenuButton<String>(
                tooltip: 'Section actions',
                onSelected: (v) => v == 'edit' ? _edit(s) : _setActive(s, v == 'restore'),
                itemBuilder: (_) => [
                  if (s.isActive) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: s.isActive ? 'archive' : 'restore', child: Text(s.isActive ? 'Archive' : 'Restore')),
                ],
              ),
      ),
    );
  }
}

class _SectionDialog extends StatefulWidget {
  final MemberSection? section;
  const _SectionDialog({this.section});

  @override
  State<_SectionDialog> createState() => _SectionDialogState();
}

class _SectionDialogState extends State<_SectionDialog> {
  late final _label = TextEditingController(text: widget.section?.label ?? '');
  late bool _feeExempt = widget.section?.feeExempt ?? false;
  late final _fee = TextEditingController(
      text: widget.section?.feeAmount == null ? '' : _MemberSectionsViewState._money(widget.section!.feeAmount!));
  String? _error;
  String? _feeError;

  bool get _builtin => widget.section?.builtin ?? false;

  @override
  void dispose() {
    _label.dispose();
    _fee.dispose();
    super.dispose();
  }

  void _save() {
    final label = _label.text.trim();
    if (label.length < 2) {
      setState(() => _error = 'Enter at least 2 letters.');
      return;
    }
    final raw = _fee.text.trim();
    final fee = raw.isEmpty || _feeExempt ? null : double.tryParse(raw);
    if (raw.isNotEmpty && !_feeExempt && (fee == null || fee < 0)) {
      setState(() => _feeError = 'Enter a number, or leave empty for the plan price.');
      return;
    }
    Navigator.of(context).pop((label: label, feeExempt: _feeExempt, fee: fee));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.section == null ? 'New section' : 'Edit section'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _label,
            autofocus: !_builtin,
            enabled: !_builtin,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Name', hintText: 'e.g. Day scholar 18-21', errorText: _error),
            onSubmitted: (_) => _save(),
          ),
          if (!_builtin)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _feeExempt,
              onChanged: (v) => setState(() => _feeExempt = v),
              title: const Text('No fee'),
              subtitle: const Text('New members in this section are never billed or reminded.'),
            ),
          if (!_feeExempt)
            TextField(
              controller: _fee,
              autofocus: _builtin,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Monthly fee (${Money.unit})',
                hintText: 'Empty = plan price',
                helperText: 'Used instead of the plan price when you approve someone into this section.',
                helperMaxLines: 2,
                errorText: _feeError,
              ),
              onSubmitted: (_) => _save(),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
