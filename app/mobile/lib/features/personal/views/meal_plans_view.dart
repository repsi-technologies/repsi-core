import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../data/personal_repository.dart';
import '../providers/personal_provider.dart';
import 'nutrition_widgets.dart';

const mealSlots = [
  ('breakfast', 'Breakfast', '🌅'),
  ('lunch', 'Lunch', '☀️'),
  ('dinner', 'Dinner', '🌙'),
  ('snacks', 'Snacks', '🍎'),
];

String slotLabel(String? key) => mealSlots.firstWhere((s) => s.$1 == key, orElse: () => mealSlots.first).$2;

String _fmt(num x) => x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(1);

String _err(Object e) => e is ApiError ? e.message : 'Something went wrong. Try again.';

/// Search the food catalog in a sheet and return the dish picked (null if closed).
Future<Map<String, dynamic>?> pickFoodFromCatalog(BuildContext context, WidgetRef ref, {String title = 'Add an ingredient'}) async {
  final repo = ref.read(personalRepositoryProvider);
  final ctrl = TextEditingController();
  var results = <Map<String, dynamic>>[];
  var seq = 0;
  try {
    results = await repo.searchFoods(limit: 60);
  } catch (_) {}
  if (!context.mounted) return null;
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
      final p = ctx.palette;
      Future<void> run() async {
        final my = ++seq;
        try {
          final list = await repo.searchFoods(search: ctrl.text, limit: 60);
          if (ctx.mounted && my == seq) setSheet(() => results = list);
        } catch (_) {}
      }

      return SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.85,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(ctx).bottom + 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: AppTypography.headingMedium.copyWith(color: p.text)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search idli, chicken, rice, oats…',
                prefixIcon: Icon(LucideIcons.search, size: 18),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => run(),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: results.isEmpty
                  ? Center(child: Text('No dishes found', style: AppTypography.caption.copyWith(color: p.textSecondary)))
                  : ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final f = results[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: FoodThumb.of(f, size: 40),
                          title: Text(f['name']?.toString() ?? '', style: AppTypography.labelLarge.copyWith(color: p.text)),
                          subtitle: Text('${f['serving_label']} · ${_fmt(f['protein_g'] as num? ?? 0)}g protein',
                              style: AppTypography.caption.copyWith(color: p.textSecondary)),
                          trailing: Text('${(f['calories'] as num? ?? 0).round()} kcal',
                              style: AppTypography.labelLarge.copyWith(color: AppColors.primary)),
                          onTap: () => Navigator.pop(ctx, f),
                        );
                      },
                    ),
            ),
          ]),
        ),
      );
    }),
  );
}

/// Saved meals, batch recipes and whole-day plans: browse, log in one tap, or build new ones.
class MealPlansView extends ConsumerStatefulWidget {
  /// The diary day that "Log" adds to (yyyy-MM-dd).
  final String dateIso;
  const MealPlansView({super.key, required this.dateIso});

  @override
  ConsumerState<MealPlansView> createState() => _MealPlansViewState();
}

class _MealPlansViewState extends ConsumerState<MealPlansView> {
  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  String? _error;
  bool _logged = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(personalRepositoryProvider).fetchMeals();
      if (mounted) setState(() => _all = list);
    } catch (e) {
      if (mounted) setState(() => _error = _err(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _ofKind(String kind) => _all.where((m) => (m['kind'] ?? 'meal') == kind).toList();

  Future<void> _create(String kind) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => MealBuilderView(initialKind: kind)),
    );
    if (saved == true) await _load();
  }

  Future<void> _delete(Map<String, dynamic> m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove "${m['name']}"?'),
        content: const Text('Food you already logged from it stays in your diary.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(personalRepositoryProvider).deleteMeal(m['id'].toString());
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }

  Future<void> _log(Map<String, dynamic> m) async {
    final kind = (m['kind'] ?? 'meal').toString();
    var slot = (m['meal_slot'] ?? 'breakfast').toString();
    var servings = 1.0;
    final per = m['per_serving'] is Map ? Map<String, dynamic>.from(m['per_serving'] as Map) : <String, dynamic>{};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final p = ctx.palette;
        final kcal = kind == 'day_plan'
            ? (m['total_calories'] as num? ?? 0) * servings
            : (per['calories'] as num? ?? m['total_calories'] as num? ?? 0) * servings;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              FoodThumb.of(m, size: 48),
              const SizedBox(width: 12),
              Expanded(child: Text(m['name'].toString(), style: AppTypography.headingMedium.copyWith(color: p.text))),
            ]),
            const SizedBox(height: 14),
            if (kind != 'day_plan') ...[
              Text('Add to', style: AppTypography.caption.copyWith(color: p.textSecondary)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, children: [
                for (final s in mealSlots)
                  ChoiceChip(label: Text('${s.$3} ${s.$2}'), selected: slot == s.$1, onSelected: (_) => setSheet(() => slot = s.$1)),
              ]),
              const SizedBox(height: 12),
            ] else
              Text('Each item goes into its own meal (breakfast, lunch…).', style: AppTypography.caption.copyWith(color: p.textSecondary)),
            Row(children: [
              Text(kind == 'recipe' ? 'Servings eaten' : 'Portion', style: AppTypography.labelLarge.copyWith(color: p.text)),
              const Spacer(),
              IconButton.outlined(
                tooltip: 'Less',
                onPressed: servings > 0.5 ? () => setSheet(() => servings -= 0.5) : null,
                icon: const Icon(LucideIcons.minus, size: 16),
              ),
              SizedBox(width: 44, child: Center(child: Text('${_fmt(servings)}×', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)))),
              IconButton.outlined(
                tooltip: 'More',
                onPressed: servings < 10 ? () => setSheet(() => servings += 0.5) : null,
                icon: const Icon(LucideIcons.plus, size: 16),
              ),
            ]),
            const SizedBox(height: 12),
            RepsiButton(
              text: 'Log ${kcal.round()} kcal',
              isFullWidth: true,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ]),
        );
      }),
    );
    if (ok != true) return;
    try {
      final logs = await ref.read(personalRepositoryProvider).logMeal(m['id'].toString(), {
        'logged_on': widget.dateIso,
        if (kind != 'day_plan') 'meal_slot': slot,
        'servings': servings,
        'client_ref': 'tpl-${DateTime.now().microsecondsSinceEpoch}',
      });
      HapticFeedback.mediumImpact();
      _logged = true;
      await ref.read(personalFitnessProvider.notifier).refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(kind == 'day_plan' ? 'Logged ${logs.length} items from "${m['name']}"' : 'Logged "${m['name']}" to ${slotLabel(slot)}'),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_logged);
      },
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          backgroundColor: p.background,
          appBar: AppBar(
            backgroundColor: p.background,
            elevation: 0,
            title: Text('Meals & Recipes', style: AppTypography.headingMedium.copyWith(color: p.text)),
            bottom: TabBar(
              labelColor: AppColors.primary,
              indicatorColor: AppColors.primary,
              unselectedLabelColor: p.textSecondary,
              tabs: [
                Tab(text: 'Meals (${_ofKind('meal').length})'),
                Tab(text: 'Recipes (${_ofKind('recipe').length})'),
                Tab(text: 'Day plans (${_ofKind('day_plan').length})'),
              ],
            ),
          ),
          floatingActionButton: Builder(
            builder: (ctx) => FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () => _create(const ['meal', 'recipe', 'day_plan'][DefaultTabController.of(ctx).index]),
              icon: const Icon(LucideIcons.plus),
              label: const Text('Create'),
            ),
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_error!, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                        const SizedBox(height: 10),
                        FilledButton(onPressed: _load, child: const Text('Try again')),
                      ]),
                    )
                  : TabBarView(children: [
                      _list('meal', '🍱', 'Save a plate you eat often', 'e.g. "2 Idli + Sambar + Coffee". Log it again in one tap.'),
                      _list('recipe', '👩‍🍳', 'Save a home recipe', 'Add what goes into the pot and how many servings it makes. We work out each serving.'),
                      _list('day_plan', '📅', 'Plan a whole day', 'Breakfast to dinner in one plan. Log the full day in one tap.'),
                    ]),
        ),
      ),
    );
  }

  Widget _list(String kind, String emoji, String title, String hint) {
    final p = context.palette;
    final items = _ofKind(kind);
    if (items.isEmpty) {
      return ListView(padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 40),
        Center(child: Text(emoji, style: const TextStyle(fontSize: 56))),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: AppTypography.headingSmall.copyWith(color: p.text)),
        const SizedBox(height: 6),
        Text(hint, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textSecondary)),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.icon(
            onPressed: () => _create(kind),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(kind == 'day_plan' ? 'Create a day plan' : kind == 'recipe' ? 'Create a recipe' : 'Create a meal'),
          ),
        ),
      ]);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 14, AppSpacing.pageHorizontalPadding, 96),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _MealCard(meal: items[i], onLog: () => _log(items[i]), onDelete: () => _delete(items[i])),
      ),
    );
  }
}

class _MealCard extends StatelessWidget {
  final Map<String, dynamic> meal;
  final VoidCallback onLog;
  final VoidCallback onDelete;
  const _MealCard({required this.meal, required this.onLog, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final kind = (meal['kind'] ?? 'meal').toString();
    final per = meal['per_serving'] is Map ? Map<String, dynamic>.from(meal['per_serving'] as Map) : <String, dynamic>{};
    final kcal = kind == 'recipe' ? per['calories'] : meal['total_calories'];
    final protein = kind == 'recipe' ? per['protein_g'] : meal['total_protein_g'];
    final items = (meal['items'] as List? ?? const []).whereType<Map>().toList();
    final subtitle = switch (kind) {
      'recipe' => 'Per serving · makes ${_fmt(meal['servings'] as num? ?? 1)}',
      'day_plan' => 'Whole day · ${items.length} items',
      _ => slotLabel(meal['meal_slot']?.toString()),
    };
    return DashCard(
      padding: const EdgeInsets.all(14),
      onTap: onLog,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          FoodThumb.of(meal, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(meal['name'].toString(), style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
              Text(subtitle, style: AppTypography.caption.copyWith(color: p.textSecondary)),
              const SizedBox(height: 4),
              Text('${(kcal as num? ?? 0).round()} kcal · ${_fmt(protein as num? ?? 0)}g protein',
                  style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
            ]),
          ),
          IconButton(tooltip: 'Remove', onPressed: onDelete, icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final it in items.take(8))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(99)),
              child: Text(
                '${it['emoji'] ?? '🍽️'} ${_fmt(it['quantity'] as num? ?? 1)}× ${it['food_name']}'
                '${kind == 'day_plan' && it['meal_slot'] != null ? ' · ${slotLabel(it['meal_slot'].toString())}' : ''}',
                style: AppTypography.caption.copyWith(color: p.text),
              ),
            ),
        ]),
        if ((meal['notes']?.toString() ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(meal['notes'].toString(), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textSecondary)),
        ],
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: onLog,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, shape: const StadiumBorder()),
            icon: const Icon(LucideIcons.zap, size: 16),
            label: Text(kind == 'day_plan' ? 'Log whole day' : 'Log it'),
          ),
        ),
      ]),
    );
  }
}

/// Build a meal, recipe or day plan from catalog dishes, with an optional photo and steps.
class MealBuilderView extends ConsumerStatefulWidget {
  final String initialKind;
  const MealBuilderView({super.key, this.initialKind = 'meal'});

  @override
  ConsumerState<MealBuilderView> createState() => _MealBuilderViewState();
}

class _MealBuilderViewState extends ConsumerState<MealBuilderView> {
  late String _kind = widget.initialKind;
  final _name = TextEditingController();
  final _notes = TextEditingController();
  String _slot = 'breakfast';
  double _servings = 4;
  PickedPhoto? _photo;
  bool _saving = false;
  final List<Map<String, dynamic>> _items = [];

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  double _sum(String k) => _items.fold(0.0, (a, it) => a + (it[k] as num? ?? 0) * (it['quantity'] as num? ?? 1));

  Future<void> _addItem([String? forSlot]) async {
    final f = await pickFoodFromCatalog(context, ref);
    if (f == null) return;
    setState(() => _items.add({
          'food_item_id': f['id'],
          'food_name': f['name'],
          'emoji': f['emoji'],
          'quantity': 1.0,
          'unit': f['serving_label'] ?? 'serving',
          'calories': f['calories'],
          'protein_g': f['protein_g'],
          'carbs_g': f['carbs_g'],
          'fat_g': f['fat_g'],
          'meal_slot': forSlot ?? 'breakfast',
        }));
  }

  Future<void> _pickPhoto() async {
    final src = await askPhotoSource(context, title: 'Add a photo of the dish');
    if (src == null || !mounted) return;
    final photo = await pickFoodPhoto(context, src, maxSide: 320, quality: 70);
    if (photo != null && mounted) setState(() => _photo = photo);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Give it a name and add at least one dish.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(personalRepositoryProvider).createMeal({
        'name': name,
        'kind': _kind,
        'meal_slot': _slot,
        if (_kind == 'recipe') 'servings': _servings,
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
        if (_photo != null) 'image_data': _photo!.dataUrl,
        'items': [
          for (final it in _items)
            {
              'food_item_id': it['food_item_id'],
              'food_name': it['food_name'],
              'quantity': it['quantity'],
              'unit': (it['unit'] ?? 'serving').toString().length > 32 ? 'serving' : it['unit'],
              'calories': it['calories'],
              'protein_g': it['protein_g'],
              'carbs_g': it['carbs_g'],
              'fat_g': it['fat_g'],
              if (_kind == 'day_plan') 'meal_slot': it['meal_slot'],
            }
        ],
      });
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_err(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _itemRow(int i) {
    final p = context.palette;
    final it = _items[i];
    final q = (it['quantity'] as num).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        FoodThumb(emoji: it['emoji']?.toString(), size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(it['food_name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
            Text('${((it['calories'] as num) * q).round()} kcal · ${it['unit']}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: p.textSecondary)),
          ]),
        ),
        IconButton(
          tooltip: 'Less',
          visualDensity: VisualDensity.compact,
          onPressed: q > 0.5 ? () => setState(() => it['quantity'] = q - 0.5) : () => setState(() => _items.removeAt(i)),
          icon: Icon(q > 0.5 ? LucideIcons.minus : LucideIcons.trash2, size: 16),
        ),
        Text('${_fmt(q)}×', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
        IconButton(
          tooltip: 'More',
          visualDensity: VisualDensity.compact,
          onPressed: q < 40 ? () => setState(() => it['quantity'] = q + 0.5) : null,
          icon: const Icon(LucideIcons.plus, size: 16),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final div = _kind == 'recipe' ? _servings : 1.0;
    final kcal = _sum('calories') / div, pro = _sum('protein_g') / div, carb = _sum('carbs_g') / div, fat = _sum('fat_g') / div;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        elevation: 0,
        title: Text(_kind == 'recipe' ? 'New recipe' : _kind == 'day_plan' ? 'New day plan' : 'New meal',
            style: AppTypography.headingMedium.copyWith(color: p.text)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              '${_kind == 'recipe' ? 'Per serving: ' : 'Total: '}${kcal.round()} kcal · ${pro.toStringAsFixed(0)}g P · ${carb.toStringAsFixed(0)}g C · ${fat.toStringAsFixed(0)}g F',
              style: AppTypography.labelLarge.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            RepsiButton(text: 'Save', isFullWidth: true, isLoading: _saving, onPressed: _saving ? null : _save),
          ]),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 24),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'meal', label: Text('Meal'), icon: Icon(LucideIcons.utensils, size: 16)),
              ButtonSegment(value: 'recipe', label: Text('Recipe'), icon: Icon(LucideIcons.chefHat, size: 16)),
              ButtonSegment(value: 'day_plan', label: Text('Day plan'), icon: Icon(LucideIcons.calendarDays, size: 16)),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 14),
          Row(children: [
            InkWell(
              onTap: _pickPhoto,
              borderRadius: BorderRadius.circular(18),
              child: _photo != null
                  ? FoodThumb(imageData: _photo!.dataUrl, size: 72)
                  : Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
                      ),
                      child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(LucideIcons.imagePlus, color: AppColors.primary),
                        SizedBox(height: 2),
                        Text('Photo', style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w700)),
                      ]),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _kind == 'recipe' ? 'Recipe name' : _kind == 'day_plan' ? 'Plan name' : 'Meal name',
                  hintText: _kind == 'recipe' ? 'Mom\'s chicken curry' : _kind == 'day_plan' ? 'High-protein cutting day' : '2 Idli + Sambar + Coffee',
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          if (_kind == 'meal')
            Wrap(spacing: 8, children: [
              for (final s in mealSlots)
                ChoiceChip(label: Text('${s.$3} ${s.$2}'), selected: _slot == s.$1, onSelected: (_) => setState(() => _slot = s.$1)),
            ]),
          if (_kind == 'recipe')
            Row(children: [
              Expanded(child: Text('The whole pot makes', style: AppTypography.labelLarge.copyWith(color: p.text))),
              IconButton.outlined(
                tooltip: 'Fewer servings',
                onPressed: _servings > 1 ? () => setState(() => _servings -= 1) : null,
                icon: const Icon(LucideIcons.minus, size: 16),
              ),
              SizedBox(
                width: 84,
                child: Center(child: Text('${_fmt(_servings)} servings', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800))),
              ),
              IconButton.outlined(
                tooltip: 'More servings',
                onPressed: _servings < 50 ? () => setState(() => _servings += 1) : null,
                icon: const Icon(LucideIcons.plus, size: 16),
              ),
            ]),
          const SizedBox(height: 14),
          if (_kind == 'day_plan')
            for (final s in mealSlots) ...[
              DashCard(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Text('${s.$3} ${s.$2}', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    TextButton.icon(onPressed: () => _addItem(s.$1), icon: const Icon(LucideIcons.plus, size: 16), label: const Text('Add')),
                  ]),
                  for (var i = 0; i < _items.length; i++)
                    if (_items[i]['meal_slot'] == s.$1) _itemRow(i),
                ]),
              ),
              const SizedBox(height: 10),
            ]
          else
            DashCard(
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Text(_kind == 'recipe' ? 'Ingredients' : 'Dishes', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  TextButton.icon(onPressed: _addItem, icon: const Icon(LucideIcons.plus, size: 16), label: const Text('Add')),
                ]),
                if (_items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Tap Add to search dishes', style: AppTypography.caption.copyWith(color: p.textMuted)),
                  ),
                for (var i = 0; i < _items.length; i++) _itemRow(i),
              ]),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            minLines: 2,
            maxLines: 6,
            maxLength: 2000,
            decoration: InputDecoration(
              labelText: _kind == 'recipe' ? 'Steps (optional)' : 'Notes (optional)',
              hintText: _kind == 'recipe' ? '1. Heat oil… 2. Add onions…' : null,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
