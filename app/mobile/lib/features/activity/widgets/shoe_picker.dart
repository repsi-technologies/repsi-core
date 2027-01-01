import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../personal/data/personal_repository.dart';
import '../providers/shoes_provider.dart';

/// "Shoes: Daily trainers". Tapping opens the list. (null, null) means no shoes chosen.
class ShoeRow extends StatelessWidget {
  const ShoeRow({super.key, required this.shoeId, required this.shoeName, required this.onChanged});
  final String? shoeId;
  final String? shoeName;
  final void Function(String? id, String? name) onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surfaceSubtle,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        onTap: () async {
          final picked = await showModalBottomSheet<(String?, String?)>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (_) => _ShoeSheet(selected: shoeId),
          );
          if (picked != null) onChanged(picked.$1, picked.$2);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            Icon(LucideIcons.footprints, size: 18, color: p.textSecondary),
            const SizedBox(width: 10),
            Text('Shoes', style: AppTypography.body.copyWith(fontSize: 14, color: p.text)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(shoeName ?? 'Choose',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: shoeName == null ? p.textSecondary : p.text)),
            ),
            const SizedBox(width: 6),
            Icon(LucideIcons.chevronRight, size: 16, color: p.textMuted),
          ]),
        ),
      ),
    );
  }
}

class _ShoeSheet extends ConsumerStatefulWidget {
  const _ShoeSheet({required this.selected});
  final String? selected;

  @override
  ConsumerState<_ShoeSheet> createState() => _ShoeSheetState();
}

class _ShoeSheetState extends ConsumerState<_ShoeSheet> {
  bool _busy = false;

  Future<Map<String, dynamic>?> _send(Future<Map<String, dynamic>> Function(PersonalRepository) call) async {
    setState(() => _busy = true);
    try {
      final saved = await call(ref.read(personalRepositoryProvider));
      ref.invalidate(shoesProvider);
      return saved;
    } catch (_) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: const Text('Could not save your shoes. Check your internet and try again.'),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
          ),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final entry = await showDialog<(String, double)>(context: context, builder: (_) => const _AddShoesDialog());
    if (entry == null) return;
    final saved = await _send((r) => r.addShoe({
          'name': entry.$1,
          'start_km': entry.$2,
          'client_ref': 'shoe-${DateTime.now().microsecondsSinceEpoch}',
        }));
    if (saved != null && mounted) Navigator.pop(context, (saved['id'].toString(), saved['name'].toString()));
  }

  Future<void> _retire(Shoe s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Retire ${s.name}?'),
        content: const Text('They leave this list. Your runs in them stay as they are.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Retire')),
        ],
      ),
    );
    if (ok != true) return;
    final done = await _send((r) => r.updateShoe(s.id, {'is_archived': true}));
    if (done != null && s.id == widget.selected && mounted) Navigator.pop(context, (null, null));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shoes = ref.watch(shoesProvider);
    final list = [for (final s in shoes.valueOrNull ?? const <Shoe>[]) if (!s.archived) s];

    Widget row({required bool selected, required String title, String? subtitle, required VoidCallback onTap, Widget? trailing}) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(selected ? LucideIcons.circleCheck : LucideIcons.circle, color: selected ? AppColors.primary : p.textMuted),
          title: Text(title, style: AppTypography.labelLarge.copyWith(color: p.text)),
          subtitle: subtitle == null ? null : Text(subtitle, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
          trailing: trailing,
          onTap: _busy ? null : onTap,
        );

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
          Text('Which shoes?', style: AppTypography.headingMedium.copyWith(color: p.text)),
          const SizedBox(height: 4),
          Text('Each pair keeps its own distance, so you know when to change them.', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
          const SizedBox(height: 8),
          if (shoes.isLoading && list.isEmpty)
            const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
          else if (shoes.hasError && list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Your shoes need internet to load. You can still run and pick them later.', style: AppTypography.body.copyWith(color: p.textSecondary)),
            ),
          for (final s in list)
            row(
              selected: s.id == widget.selected,
              title: s.name,
              subtitle: '${s.totalKm.round()} km${s.worn ? ' · time to think about a new pair' : ''}',
              onTap: () => Navigator.pop(context, (s.id, s.name)),
              trailing: TextButton(onPressed: _busy ? null : () => _retire(s), child: const Text('Retire')),
            ),
          if (list.isNotEmpty || widget.selected != null)
            row(selected: widget.selected == null, title: 'No shoes', onTap: () => Navigator.pop(context, (null, null))),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _add,
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('Add shoes'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), shape: AppSpacing.buttonShape),
          ),
        ]),
      ),
    );
  }
}

class _AddShoesDialog extends StatefulWidget {
  const _AddShoesDialog();

  @override
  State<_AddShoesDialog> createState() => _AddShoesDialogState();
}

class _AddShoesDialogState extends State<_AddShoesDialog> {
  final _name = TextEditingController();
  final _km = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _km.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add shoes'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name', hintText: 'Blue trainers'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _km,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Km already run in them (optional)'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: _name.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, (
                      _name.text.trim(),
                      (double.tryParse(_km.text.trim().replaceAll(',', '.')) ?? 0).clamp(0, 20000).toDouble(),
                    )),
            child: const Text('Add'),
          ),
        ],
      );
}
