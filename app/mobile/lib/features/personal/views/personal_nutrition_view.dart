import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import 'package:image_picker/image_picker.dart';
import '../data/personal_repository.dart';
import '../providers/personal_provider.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../member/presentation/widgets/home_dashboard.dart' show WaterBottle;
import 'water_edit_sheet.dart';

/// Free MyFitnessPal-style Calorie, Indian-first Food Diary, Custom Meals,
/// Hydration & Mifflin-St Jeor Calculator for independent users.
class PersonalNutritionView extends ConsumerStatefulWidget {
  final bool embedded;
  const PersonalNutritionView({super.key, this.embedded = false});

  @override
  ConsumerState<PersonalNutritionView> createState() => _PersonalNutritionViewState();
}

class _PersonalNutritionViewState extends ConsumerState<PersonalNutritionView> {
  DateTime _selectedDate = DateTime.now();
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _dayData;
  Map<String, dynamic>? _trendsData;
  List<Map<String, dynamic>> _meals = [];

  static const _slots = [
    ('breakfast', 'Breakfast', LucideIcons.sunrise),
    ('lunch', 'Lunch', LucideIcons.sun),
    ('dinner', 'Dinner', LucideIcons.moon),
    ('snacks', 'Snacks', LucideIcons.apple),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  String get _dateIso => DateFormat('yyyy-MM-dd').format(_selectedDate);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(personalRepositoryProvider);
      final results = await Future.wait([
        repo.fetchNutritionDay(onDate: _dateIso),
        repo.fetchNutritionTrends(days: 14),
        repo.fetchMeals(),
      ]);
      if (!mounted) return;
      setState(() {
        _dayData = results[0] as Map<String, dynamic>;
        _trendsData = results[1] as Map<String, dynamic>;
        _meals = results[2] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiError ? e.message : 'Check your connection and try again.';
        _loading = false;
      });
    }
  }

  Future<void> _addWater(int ml) async {
    await ref.read(personalRepositoryProvider).logWater({
      'logged_on': _dateIso,
      'amount_ml': ml,
      'client_ref': 'water-${DateTime.now().microsecondsSinceEpoch}',
    });
    await _load();
    await ref.read(personalFitnessProvider.notifier).refreshAll();
  }

  Future<void> _showFoodSearchSheet(String slot) async {
    final searchCtrl = TextEditingController();
    String? regionFilter;
    var searchSeq = 0;
    List<Map<String, dynamic>> results = await ref.read(personalRepositoryProvider).searchFoods();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> runSearch() async {
            final seq = ++searchSeq;
            final list = await ref.read(personalRepositoryProvider).searchFoods(
                  search: searchCtrl.text,
                  region: regionFilter == 'custom' ? null : regionFilter,
                  customOnly: regionFilter == 'custom',
                );
            if (ctx.mounted && seq == searchSeq) setSheet(() => results = list); // ignore stale answers
          }

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.88,
            minChildSize: 0.5,
            maxChildSize: 0.96,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Add Food to ${slot[0].toUpperCase()}${slot.substring(1)}',
                          style: AppTypography.headingMedium,
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Snap your meal',
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _snapMeal(slot);
                        },
                        icon: const Icon(LucideIcons.camera, size: 18),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _showCreateCustomFoodSheet(slot);
                        },
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Custom'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search Pongal, Dosa, Biryani, Pizza…',
                      prefixIcon: const Icon(LucideIcons.search, size: 18),
                      border: const OutlineInputBorder(),
                      suffixIcon: searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(LucideIcons.x, size: 16),
                              onPressed: () {
                                searchCtrl.clear();
                                runSearch();
                              },
                            )
                          : null,
                    ),
                    onChanged: (_) => runSearch(),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final r in [
                          (null, 'All'),
                          ('tamil_nadu', 'Tamil Nadu'),
                          ('kerala', 'Kerala'),
                          ('south_indian', 'South Indian'),
                          ('north_indian', 'North Indian'),
                          ('international', 'International'),
                          ('chinese', 'Chinese'),
                          ('italian', 'Italian'),
                          ('custom', 'My Foods'),
                        ]) ...[
                          ChoiceChip(
                            label: Text(r.$2),
                            selected: regionFilter == r.$1,
                            onSelected: (_) {
                              regionFilter = r.$1;
                              runSearch();
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final item = results[idx];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(vertical: 4),
                          title: Text(item['name']?.toString() ?? '', style: AppTypography.labelLarge),
                          subtitle: Text(
                            '${item['serving_label']} • ${item['protein_g']}g P · ${item['carbs_g']}g C · ${item['fat_g']}g F'
                            '${item['is_estimated'] == true ? ' · Est.' : ''}',
                            style: AppTypography.caption,
                          ),
                          trailing: Text(
                            '${(item['calories'] as num).round()} kcal',
                            style: AppTypography.labelLarge.copyWith(color: AppColors.primary),
                          ),
                          onTap: () async {
                            Navigator.pop(ctx);
                            await _showPortionConfirmSheet(slot, item);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showPortionConfirmSheet(String slot, Map<String, dynamic> food) async {
    // Amount is either servings of the catalog portion ("1 cup (200g)") or grams; macros follow.
    final servingGrams = ((food['serving_grams'] as num?)?.toDouble() ?? 100).clamp(1, 5000).toDouble();
    bool byGrams = false;
    double servings = 1.0;
    final gramsCtrl = TextEditingController(text: servingGrams.round().toString());

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final p = ctx.palette;
          final factor = byGrams ? ((double.tryParse(gramsCtrl.text) ?? 0) / servingGrams) : servings;
          double v(String k) => (food[k] as num? ?? 0).toDouble() * factor;
          final cal = v('calories'), pro = v('protein_g'), carb = v('carbs_g'), fat = v('fat_g');
          String fmt(double x) => x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(1);
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(food['name']?.toString() ?? '', style: AppTypography.headingMedium.copyWith(color: p.text)),
                Text('1 serving = ${food['serving_label']}', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                const SizedBox(height: 14),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Servings'), icon: Icon(LucideIcons.utensils, size: 16)),
                    ButtonSegment(value: true, label: Text('Grams'), icon: Icon(LucideIcons.scale, size: 16)),
                  ],
                  selected: {byGrams},
                  onSelectionChanged: (sel) => setSheet(() {
                    byGrams = sel.first;
                    gramsCtrl.text = (servings * servingGrams).round().toString();
                  }),
                ),
                const SizedBox(height: 12),
                if (!byGrams)
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final q in const [0.5, 1.0, 1.5, 2.0, 3.0])
                      ChoiceChip(
                        label: Text('${fmt(q)} ×'),
                        selected: servings == q,
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        labelStyle: AppTypography.labelLarge.copyWith(
                            color: servings == q ? Colors.white : p.text, fontWeight: FontWeight.w700),
                        onSelected: (_) => setSheet(() => servings = q),
                      ),
                    IconButton.outlined(
                      tooltip: 'Less',
                      onPressed: servings > 0.25 ? () => setSheet(() => servings = (servings - 0.25).clamp(0.25, 20)) : null,
                      icon: const Icon(LucideIcons.minus, size: 16),
                    ),
                    IconButton.outlined(
                      tooltip: 'More',
                      onPressed: () => setSheet(() => servings = (servings + 0.25).clamp(0.25, 20)),
                      icon: const Icon(LucideIcons.plus, size: 16),
                    ),
                  ])
                else
                  TextField(
                    controller: gramsCtrl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'How many grams?', suffixText: 'g', border: OutlineInputBorder()),
                    onChanged: (_) => setSheet(() {}),
                  ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Text('${cal.round()} kcal', style: AppTypography.headingSmall.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    Text('${pro.toStringAsFixed(1)}g P · ${carb.toStringAsFixed(1)}g C · ${fat.toStringAsFixed(1)}g F',
                        style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                  ]),
                ),
                const SizedBox(height: 14),
                RepsiButton(
                  text: 'Add to ${slot[0].toUpperCase()}${slot.substring(1)}',
                  isFullWidth: true,
                  onPressed: factor <= 0
                      ? null
                      : () async {
                          await ref.read(personalRepositoryProvider).logFood({
                            'logged_on': _dateIso,
                            'meal_slot': slot,
                            'food_item_id': food['id'],
                            'food_name': food['name'],
                            'quantity': byGrams ? (double.tryParse(gramsCtrl.text) ?? 0) : servings,
                            'unit': byGrams ? 'g' : 'serving',
                            'calories': cal,
                            'protein_g': pro,
                            'carbs_g': carb,
                            'fat_g': fat,
                            'is_estimated': food['is_estimated'] ?? true,
                            'client_ref': 'food-${DateTime.now().microsecondsSinceEpoch}',
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _load();
                          await ref.read(personalFitnessProvider.notifier).refreshAll();
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Snap a meal: the AI names each dish and estimates grams; the person checks and adds them.
  Future<void> _snapMeal(String slot) async {
    final picker = ImagePicker();
    XFile? shot;
    try {
      shot = await picker.pickImage(source: ImageSource.camera, maxWidth: 1024, maxHeight: 1024, imageQuality: 70);
    } catch (_) {
      shot = null;
    }
    shot ??= await picker.pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024, imageQuality: 70);
    if (shot == null || !mounted) return;
    final bytes = await shot.readAsBytes();
    final mime = shot.name.toLowerCase().endsWith('.png')
        ? 'image/png'
        : shot.name.toLowerCase().endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(children: [
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 16),
          Expanded(child: Text('Looking at your plate…')),
        ]),
      ),
    );
    Map<String, dynamic> result;
    try {
      final res = await ref.read(apiClientProvider).post(ApiEndpoints.aiFoodPhoto, data: {
        'image_base64': base64Encode(bytes),
        'mime_type': mime,
      });
      result = Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not read the photo: ${e is ApiError ? e.message : e}')));
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    final items = [
      for (final it in (result['items'] as List? ?? const []))
        if (it is Map && it['food'] is Map) Map<String, dynamic>.from(it)
    ];
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result['notice']?.toString() ?? 'Couldn\'t recognise a dish. Search for it instead.'),
      ));
      return;
    }
    await _showPhotoResults(slot, items, result['notice']?.toString());
  }

  Future<void> _showPhotoResults(String slot, List<Map<String, dynamic>> items, String? notice) async {
    final keep = List<bool>.filled(items.length, true);
    final grams = [for (final it in items) (it['grams'] as num?)?.toDouble() ?? 100];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final p = ctx.palette;
        double macro(int i, String k) {
          final f = Map<String, dynamic>.from(items[i]['food'] as Map);
          final sg = ((f['serving_grams'] as num?)?.toDouble() ?? 100).clamp(1, 5000);
          return (f[k] as num? ?? 0).toDouble() * grams[i] / sg;
        }

        final total = [for (var i = 0; i < items.length; i++) if (keep[i]) macro(i, 'calories')].fold<double>(0, (a, b) => a + b);
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('On your plate', style: AppTypography.headingMedium.copyWith(color: p.text)),
            Text('Check the dishes and amounts, then add them.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
            if (notice != null) Text(notice, style: AppTypography.caption.copyWith(color: AppColors.warning)),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (var i = 0; i < items.length; i++)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: keep[i],
                    activeColor: AppColors.primary,
                    onChanged: (v) => setSheet(() => keep[i] = v ?? false),
                    title: Text((items[i]['food'] as Map)['name'].toString(), style: AppTypography.labelLarge.copyWith(color: p.text)),
                    subtitle: Row(children: [
                      IconButton(
                        tooltip: 'Less',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(LucideIcons.minus, size: 16),
                        onPressed: grams[i] > 20 ? () => setSheet(() => grams[i] = (grams[i] - 25).clamp(10, 2000)) : null,
                      ),
                      Text('${grams[i].round()} g', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                      IconButton(
                        tooltip: 'More',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(LucideIcons.plus, size: 16),
                        onPressed: () => setSheet(() => grams[i] = (grams[i] + 25).clamp(10, 2000)),
                      ),
                      const Spacer(),
                      Text('${macro(i, 'calories').round()} kcal', style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            RepsiButton(
              text: 'Add ${keep.where((k) => k).length} · ${total.round()} kcal',
              isFullWidth: true,
              onPressed: keep.every((k) => !k)
                  ? null
                  : () async {
                      final repo = ref.read(personalRepositoryProvider);
                      for (var i = 0; i < items.length; i++) {
                        if (!keep[i]) continue;
                        final f = Map<String, dynamic>.from(items[i]['food'] as Map);
                        await repo.logFood({
                          'logged_on': _dateIso,
                          'meal_slot': slot,
                          'food_item_id': f['id'],
                          'food_name': f['name'],
                          'quantity': grams[i].roundToDouble(),
                          'unit': 'g',
                          'calories': macro(i, 'calories'),
                          'protein_g': macro(i, 'protein_g'),
                          'carbs_g': macro(i, 'carbs_g'),
                          'fat_g': macro(i, 'fat_g'),
                          'is_estimated': true,
                          'notes': 'From photo',
                          'client_ref': 'photo-${DateTime.now().microsecondsSinceEpoch}-$i',
                        });
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _load();
                      await ref.read(personalFitnessProvider.notifier).refreshAll();
                    },
            ),
          ]),
        );
      }),
    );
  }

  Future<void> _showCreateCustomFoodSheet(String slot) async {
    final nameCtrl = TextEditingController();
    final servingCtrl = TextEditingController(text: '1 serving');
    final calCtrl = TextEditingController();
    final proCtrl = TextEditingController(text: '0');
    final carbCtrl = TextEditingController(text: '0');
    final fatCtrl = TextEditingController(text: '0');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Create Custom Food', style: AppTypography.headingMedium),
              const SizedBox(height: 12),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Food Name', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: servingCtrl, decoration: const InputDecoration(labelText: 'Serving Size (e.g. 1 bowl)', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: calCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calories (kcal)', border: OutlineInputBorder()))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: proCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Protein (g)', border: OutlineInputBorder()))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: carbCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Carbs (g)', border: OutlineInputBorder()))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: fatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fat (g)', border: OutlineInputBorder()))),
                ],
              ),
              const SizedBox(height: 16),
              RepsiButton(
                text: 'Save & Log Food',
                isFullWidth: true,
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  final cal = double.tryParse(calCtrl.text.trim());
                  if (name.isEmpty || cal == null) return;
                  final created = await ref.read(personalRepositoryProvider).createCustomFood({
                    'name': name,
                    'serving_label': servingCtrl.text.trim().isEmpty ? '1 serving' : servingCtrl.text.trim(),
                    'calories': cal,
                    'protein_g': double.tryParse(proCtrl.text.trim()) ?? 0,
                    'carbs_g': double.tryParse(carbCtrl.text.trim()) ?? 0,
                    'fat_g': double.tryParse(fatCtrl.text.trim()) ?? 0,
                  });
                  await ref.read(personalRepositoryProvider).logFood({
                    'logged_on': _dateIso,
                    'meal_slot': slot,
                    'food_item_id': created['id'],
                    'food_name': created['name'],
                    'quantity': 1,
                    'unit': 'serving',
                    'calories': created['calories'],
                    'protein_g': created['protein_g'],
                    'carbs_g': created['carbs_g'],
                    'fat_g': created['fat_g'],
                    'is_estimated': false,
                    'client_ref': 'food-${DateTime.now().microsecondsSinceEpoch}',
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _load();
                  await ref.read(personalFitnessProvider.notifier).refreshAll();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCreateMealSheet() async {
    final nameCtrl = TextEditingController();
    final foods = await ref.read(personalRepositoryProvider).searchFoods();
    final selected = <Map<String, dynamic>>[];
    String slot = 'breakfast';
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
          child: SizedBox(
            height: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Create Reusable Meal / Recipe', style: AppTypography.headingMedium),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Meal Name (e.g. 2 Idlis + Sambar + Coffee)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: slot,
                  decoration: const InputDecoration(labelText: 'Default Meal Slot', border: OutlineInputBorder()),
                  items: [for (final s in _slots) DropdownMenuItem(value: s.$1, child: Text(s.$2))],
                  onChanged: (v) => setSheet(() => slot = v ?? 'breakfast'),
                ),
                const SizedBox(height: 8),
                Text('Tap foods to include (${selected.length} selected):', style: AppTypography.caption),
                const SizedBox(height: 4),
                Expanded(
                  child: ListView.builder(
                    itemCount: foods.length,
                    itemBuilder: (_, idx) {
                      final f = foods[idx];
                      final picked = selected.any((s) => s['id'] == f['id']);
                      return CheckboxListTile(
                        dense: true,
                        value: picked,
                        title: Text(f['name']?.toString() ?? ''),
                        subtitle: Text('${(f['calories'] as num).round()} kcal • ${f['serving_label']}'),
                        onChanged: (v) => setSheet(() {
                          if (v == true) {
                            selected.add(f);
                          } else {
                            selected.removeWhere((s) => s['id'] == f['id']);
                          }
                        }),
                      );
                    },
                  ),
                ),
                RepsiButton(
                  text: 'Save Meal Recipe',
                  isFullWidth: true,
                  onPressed: selected.isEmpty || nameCtrl.text.trim().isEmpty
                      ? null
                      : () async {
                          await ref.read(personalRepositoryProvider).createMeal({
                            'name': nameCtrl.text.trim(),
                            'meal_slot': slot,
                            'items': [
                              for (final s in selected)
                                {
                                  'food_item_id': s['id'],
                                  'food_name': s['name'],
                                  'quantity': 1,
                                  'unit': s['unit_type'] ?? 'serving',
                                  'calories': s['calories'],
                                  'protein_g': s['protein_g'],
                                  'carbs_g': s['carbs_g'],
                                  'fat_g': s['fat_g'],
                                }
                            ],
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _load();
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCalorieCalculator() async {
    final prof = ref.read(personalFitnessProvider).profile;
    final ageCtrl = TextEditingController(text: '${prof?['age'] ?? 26}');
    final weightCtrl = TextEditingController(text: '${prof?['weight_kg'] ?? 70}');
    final heightCtrl = TextEditingController(text: '${prof?['height_cm'] ?? 172}');
    String gender = prof?['gender']?.toString() ?? 'male';
    String activityLevel = prof?['activity_level']?.toString() ?? 'moderately_active';
    String goal = prof?['goal']?.toString() ?? 'general_fitness';
    Map<String, dynamic>? result;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Calorie & Macro Calculator', style: AppTypography.headingMedium),
                Text('Uses Mifflin-St Jeor equation. Estimates only, not medical advice.', style: AppTypography.caption),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: TextField(controller: ageCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: weightCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (kg)', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: heightCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Height (cm)', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: gender,
                  decoration: const InputDecoration(labelText: 'Gender', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'male', child: Text('Male')),
                    DropdownMenuItem(value: 'female', child: Text('Female')),
                    DropdownMenuItem(value: 'other', child: Text('Other / Prefer not to say')),
                  ],
                  onChanged: (v) => setSheet(() => gender = v ?? 'male'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: activityLevel,
                  decoration: const InputDecoration(labelText: 'Activity Level', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'sedentary', child: Text('Sedentary')),
                    DropdownMenuItem(value: 'lightly_active', child: Text('Lightly Active')),
                    DropdownMenuItem(value: 'moderately_active', child: Text('Moderately Active')),
                    DropdownMenuItem(value: 'very_active', child: Text('Very Active')),
                    DropdownMenuItem(value: 'extra_active', child: Text('Extra Active')),
                  ],
                  onChanged: (v) => setSheet(() => activityLevel = v ?? 'moderately_active'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: goal,
                  decoration: const InputDecoration(labelText: 'Goal', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'fat_loss', child: Text('Fat Loss')),
                    DropdownMenuItem(value: 'muscle_gain', child: Text('Muscle Gain')),
                    DropdownMenuItem(value: 'strength', child: Text('Strength')),
                    DropdownMenuItem(value: 'general_fitness', child: Text('General Fitness / Maintain')),
                    DropdownMenuItem(value: 'endurance', child: Text('Endurance')),
                  ],
                  onChanged: (v) => setSheet(() => goal = v ?? 'general_fitness'),
                ),
                const SizedBox(height: 14),
                if (result != null) ...[
                  RepsiCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('BMR: ${result!['bmr_kcal']} kcal • TDEE: ${result!['tdee_kcal']} kcal', style: AppTypography.caption),
                        const SizedBox(height: 4),
                        Text('Daily Target: ${result!['daily_calorie_target']} kcal', style: AppTypography.headingSmall.copyWith(color: AppColors.primary)),
                        Text(
                          'Protein ${result!['protein_target_g']}g · Carbs ${result!['carbs_target_g']}g · Fat ${result!['fat_target_g']}g',
                          style: AppTypography.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final res = await ref.read(personalRepositoryProvider).calculateCalorieTargets({
                            'age': int.tryParse(ageCtrl.text.trim()) ?? 26,
                            'gender': gender,
                            'weight_kg': double.tryParse(weightCtrl.text.trim()) ?? 70,
                            'height_cm': double.tryParse(heightCtrl.text.trim()) ?? 172,
                            'activity_level': activityLevel,
                            'goal': goal,
                            'save_to_profile': false,
                          });
                          setSheet(() => result = res);
                        },
                        child: const Text('Calculate'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          await ref.read(personalRepositoryProvider).calculateCalorieTargets({
                            'age': int.tryParse(ageCtrl.text.trim()) ?? 26,
                            'gender': gender,
                            'weight_kg': double.tryParse(weightCtrl.text.trim()) ?? 70,
                            'height_cm': double.tryParse(heightCtrl.text.trim()) ?? 172,
                            'activity_level': activityLevel,
                            'goal': goal,
                            'save_to_profile': true,
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          await ref.read(personalFitnessProvider.notifier).refreshAll();
                          await _load();
                        },
                        child: const Text('Apply Target'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final day = _dayData;
    final calGoal = (day?['calorie_goal'] as num?)?.toInt() ?? 2000;
    final calConsumed = (day?['calories_consumed'] as num?)?.toInt() ?? 0;
    final calRemaining = calGoal - calConsumed;
    final macros = day?['macros'] is Map ? Map<String, dynamic>.from(day!['macros'] as Map) : const <String, dynamic>{};
    final water = day?['water'] is Map ? Map<String, dynamic>.from(day!['water'] as Map) : const <String, dynamic>{};
    final waterMl = (water['consumed_ml'] as num?)?.toInt() ?? 0;
    final waterGoal = (water['goal_ml'] as num?)?.toInt() ?? 2500;
    final mealsMap = day?['meals'] is Map ? Map<String, dynamic>.from(day!['meals'] as Map) : const <String, dynamic>{};
    final series = (_trendsData?['daily_series'] as List? ?? const []).whereType<Map>().toList();

    return Scaffold(
      backgroundColor: p.background,
      appBar: widget.embedded ? null : AppBar(backgroundColor: p.background, elevation: 0),
      body: SafeArea(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.pageHorizontalPadding),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const DashIconBox(icon: LucideIcons.cloudOff),
                        const SizedBox(height: 14),
                        Text("Couldn't load your nutrition", style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(_error!, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _load,
                          icon: const Icon(LucideIcons.refreshCw, size: 16),
                          label: const Text('Try again'),
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size(160, 46), shape: const StadiumBorder()),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 12, AppSpacing.pageHorizontalPadding, 28),
                    children: [
                      DashPageHeader('Nutrition & Calories', actions: [
                        DashHeaderAction(icon: LucideIcons.calculator, tooltip: 'Calorie Calculator', onTap: _showCalorieCalculator),
                        DashHeaderAction(icon: LucideIcons.utensils, tooltip: 'Create Custom Meal', onTap: _showCreateMealSheet),
                      ]),
                      // Date switcher
                      Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: () {
                              setState(() => _selectedDate = _selectedDate.subtract(const Duration(days: 1)));
                              _load();
                            },
                            icon: const Icon(LucideIcons.chevronLeft),
                          ),
                          Text(
                            DateFormat('EEE, MMM d').format(_selectedDate),
                            style: AppTypography.labelLarge.copyWith(color: p.text),
                          ),
                          IconButton(
                            // No logging for future days: stop at today.
                            onPressed: DateUtils.isSameDay(_selectedDate, DateTime.now()) ||
                                    _selectedDate.isAfter(DateTime.now())
                                ? null
                                : () {
                                    setState(() => _selectedDate = _selectedDate.add(const Duration(days: 1)));
                                    _load();
                                  },
                            icon: const Icon(LucideIcons.chevronRight),
                          ),
                        ],
                      )),
                      const SizedBox(height: 12),
                      // Daily Calorie Summary Card
                      DashCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _CalStat(label: 'Goal', value: '$calGoal'),
                                _CalStat(label: 'Consumed', value: '$calConsumed', highlight: true),
                                _CalStat(
                                  label: calRemaining >= 0 ? 'Remaining' : 'Over',
                                  value: '${calRemaining.abs()}',
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            DashBar(value: calConsumed / (calGoal <= 0 ? 1 : calGoal), height: 10),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _MacroBar(
                                    label: 'Protein',
                                    value: (macros['protein_g'] as num?)?.toDouble() ?? 0,
                                    target: (macros['protein_target_g'] as num?)?.toDouble() ?? 120,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _MacroBar(
                                    label: 'Carbs',
                                    value: (macros['carbs_g'] as num?)?.toDouble() ?? 0,
                                    target: (macros['carbs_target_g'] as num?)?.toDouble() ?? 220,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _MacroBar(
                                    label: 'Fat',
                                    value: (macros['fat_g'] as num?)?.toDouble() ?? 0,
                                    target: (macros['fat_target_g'] as num?)?.toDouble() ?? 60,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Water Tracker
                      DashCard(
                        child: Row(
                          children: [
                            WaterBottle(fill: waterMl / (waterGoal <= 0 ? 1 : waterGoal), width: 40, height: 76),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text('Hydration',
                                            style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                                      ),
                                      // Same editor as Home: remove a wrong glass, custom amount, change the goal.
                                      TextButton.icon(
                                        onPressed: () async {
                                          await showWaterEditSheet(context);
                                          if (!mounted) return;
                                          await _load();
                                        },
                                        icon: const Icon(LucideIcons.pencil, size: 14),
                                        label: const Text('Edit'),
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppColors.primary,
                                          minimumSize: const Size(0, 32),
                                          padding: const EdgeInsets.symmetric(horizontal: 8),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  AnimatedCount(
                                    value: waterMl,
                                    format: (v) => '$v / $waterGoal ml',
                                    style: AppTypography.bodySmall.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      for (final ml in [150, 250, 500]) ...[
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: () {
                                              HapticFeedback.lightImpact();
                                              _addWater(ml);
                                            },
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppColors.primary,
                                              side: const BorderSide(color: AppColors.primary),
                                              minimumSize: const Size(0, 36),
                                              padding: EdgeInsets.zero,
                                              shape: const StadiumBorder(),
                                            ),
                                            child: Text('+${ml}ml', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                          ),
                                        ),
                                        if (ml != 500) const SizedBox(width: 6),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_meals.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text('My Saved Meals (1-Tap Log)', style: AppTypography.headingSmall.copyWith(color: p.text)),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final m in _meals) ...[
                                ActionChip(
                                  avatar: const Icon(LucideIcons.zap, size: 14, color: AppColors.primary),
                                  label: Text('${m['name']} (${(m['total_calories'] as num).round()} kcal)'),
                                  onPressed: () async {
                                    await ref.read(personalRepositoryProvider).logFood({
                                      'logged_on': _dateIso,
                                      'meal_slot': m['meal_slot'] ?? 'breakfast',
                                      'food_name': m['name'],
                                      'quantity': 1,
                                      'unit': 'meal',
                                      'calories': m['total_calories'],
                                      'protein_g': m['total_protein_g'],
                                      'carbs_g': m['total_carbs_g'],
                                      'fat_g': m['total_fat_g'],
                                      'client_ref': 'meal-${DateTime.now().microsecondsSinceEpoch}',
                                    });
                                    await _load();
                                    await ref.read(personalFitnessProvider.notifier).refreshAll();
                                  },
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      // Meal Slots (Breakfast, Lunch, Dinner, Snacks)
                      for (final slot in _slots) ...[
                        _MealSlotCard(
                          slotKey: slot.$1,
                          label: slot.$2,
                          icon: slot.$3,
                          entries: (mealsMap[slot.$1] as List? ?? const []).whereType<Map>().toList(),
                          onAdd: () => _showFoodSearchSheet(slot.$1),
                          onDelete: (id) async {
                            await ref.read(personalRepositoryProvider).deleteFoodLog(id);
                            await _load();
                            await ref.read(personalFitnessProvider.notifier).refreshAll();
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      // 14-day Calorie Trend Chart
                      if (series.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        DashCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('14-Day Calorie Trend', style: AppTypography.headingSmall.copyWith(color: p.text)),
                              const SizedBox(height: 4),
                              Text(
                                'Avg: ${_trendsData?['avg_calories'] ?? 0} kcal · Avg Protein: ${_trendsData?['avg_protein_g'] ?? 0}g',
                                style: AppTypography.caption.copyWith(color: p.textSecondary),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 150,
                                child: BarChart(
                                  BarChartData(
                                    gridData: const FlGridData(show: false),
                                    borderData: FlBorderData(show: false),
                                    titlesData: const FlTitlesData(
                                      topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                      rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                      bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    ),
                                    barGroups: [
                                      for (var i = 0; i < series.length; i++)
                                        BarChartGroupData(
                                          x: i,
                                          barRods: [
                                            BarChartRodData(
                                              toY: (series[i]['calories'] as num?)?.toDouble() ?? 0,
                                              color: AppColors.primary,
                                              width: 10,
                                              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                )),
    );
  }
}

class _CalStat extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _CalStat({required this.label, required this.value, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTypography.headingMedium.copyWith(
            color: highlight ? AppColors.primary : p.text,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(label, style: AppTypography.caption.copyWith(color: p.textSecondary)),
      ],
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double value;
  final double target;
  final Color color;

  const _MacroBar({required this.label, required this.value, required this.target, required this.color});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label ${value.round()}/${target.round()}g', style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (value / (target <= 0 ? 1 : target)).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: p.surfaceSubtle,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

class _MealSlotCard extends StatelessWidget {
  final String slotKey;
  final String label;
  final IconData icon;
  final List<Map> entries;
  final VoidCallback onAdd;
  final ValueChanged<String> onDelete;

  const _MealSlotCard({
    required this.slotKey,
    required this.label,
    required this.icon,
    required this.entries,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final slotCals = entries.fold<double>(0, (sum, e) => sum + ((e['calories'] as num?)?.toDouble() ?? 0));

    return DashCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DashIconBox(icon: icon),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700))),
              if (slotCals > 0)
                Text('${slotCals.round()} kcal', style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              IconButton.filled(
                visualDensity: VisualDensity.compact,
                tooltip: 'Add to $label',
                onPressed: onAdd,
                style: IconButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                icon: const Icon(LucideIcons.plus, size: 18),
              ),
            ],
          ),
          if (entries.isEmpty)
            Text('Tap + to log $label', style: AppTypography.caption.copyWith(color: p.textMuted))
          else
            for (final entry in entries)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry['food_name']?.toString() ?? '', style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                          Text(
                            '${entry['quantity']} ${entry['unit']} • ${entry['protein_g']}g P · ${entry['carbs_g']}g C · ${entry['fat_g']}g F',
                            style: AppTypography.caption.copyWith(color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Text('${(entry['calories'] as num?)?.round() ?? 0} kcal', style: AppTypography.caption.copyWith(fontWeight: FontWeight.w700)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onDelete(entry['id'].toString()),
                      icon: Icon(LucideIcons.trash2, size: 15, color: p.textMuted),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
