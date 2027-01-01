import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../data/personal_repository.dart';
import '../../ai/widgets/ai_age.dart';
import '../../ai/widgets/ai_report.dart';
import '../providers/personal_provider.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../member/presentation/widgets/home_dashboard.dart' show WaterBottle;
import 'water_edit_sheet.dart';
import 'barcode_food_view.dart';
import 'food_amount_sheet.dart';
import 'quick_add_sheet.dart';
import 'meal_plans_view.dart';
import 'nutrition_widgets.dart';
import 'portion_picker.dart';

/// Free MyFitnessPal-style Calorie, Indian-first Food Diary, Custom Meals,
/// Hydration & Mifflin-St Jeor Calculator for independent users.
/// Takes or picks a meal photo, and asks the server what is on it. Replaced in tests.
final mealPhotoPickerProvider =
    Provider<Future<PickedPhoto?> Function(BuildContext, PhotoSource)>((_) => (context, source) => pickFoodPhoto(context, source));
final mealPhotoReaderProvider = Provider<Future<Map<String, dynamic>> Function(PickedPhoto)>((ref) => (photo) async {
      final res = await ref.read(apiClientProvider).post(ApiEndpoints.aiFoodPhoto, data: {
        'image_base64': photo.base64,
        'mime_type': photo.mime,
      });
      return Map<String, dynamic>.from(res.data as Map);
    });

/// 5 g of oil or ghee.
const _teaspoonFatKcal = 45.0;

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
  List<Map<String, dynamic>> _proteinFoods = [];
  // 'diary' or 'search' (the food search tab).
  String _tab = 'diary';
  final _searchCtrl = TextEditingController();
  String? _searchCategory;
  List<Map<String, dynamic>> _searchResults = [];
  bool _searching = false;
  int _searchSeq = 0;

  static const _slots = [
    ('breakfast', 'Breakfast', LucideIcons.sunrise),
    ('lunch', 'Lunch', LucideIcons.sun),
    ('dinner', 'Dinner', LucideIcons.moon),
    ('snacks', 'Snacks', LucideIcons.apple),
  ];

  List<Map<String, dynamic>> _recent = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  String get _dateIso => DateFormat('yyyy-MM-dd').format(_selectedDate);

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final seq = ++_searchSeq;
    setState(() => _searching = true);
    try {
      final list = await ref.read(personalRepositoryProvider).searchFoods(
            search: _searchCtrl.text,
            category: _searchCategory == 'custom' || _searchCategory == 'protein_rich' ? null : _searchCategory,
            customOnly: _searchCategory == 'custom',
            sort: _searchCategory == 'protein_rich' ? 'protein' : null,
            limit: 80,
          );
      if (mounted && seq == _searchSeq) setState(() => _searchResults = list);
    } catch (_) {
      // Keep the last results; the field stays usable.
    } finally {
      if (mounted && seq == _searchSeq) setState(() => _searching = false);
    }
  }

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
        repo.fetchRecentFoods(),
      ]);
      if (!mounted) return;
      setState(() {
        _dayData = results[0] as Map<String, dynamic>;
        _trendsData = results[1] as Map<String, dynamic>;
        _meals = results[2] as List<Map<String, dynamic>>;
        _recent = results[3] as List<Map<String, dynamic>>;
        _loading = false;
      });
      if (_proteinFoods.isEmpty) {
        ref.read(personalRepositoryProvider).searchFoods(sort: 'protein', limit: 8).then((list) {
          if (mounted) setState(() => _proteinFoods = list);
        }).catchError((_) {});
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiError ? e.message : 'Check your connection and try again.';
        _loading = false;
      });
    }
  }

  /// Change or remove an entry ([addOn] null), or log a recent food again after asking how much.
  Future<void> _foodAmount(Map<String, dynamic> entry, {String? slot, String? addOn}) async {
    final said = await showFoodAmountSheet(context, entry, slot: slot, addOn: addOn);
    if (said == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(said)));
    await _load();
    if (mounted) await ref.read(personalFitnessProvider.notifier).refreshAll();
  }

  /// Foods eaten lately, at the top of "Add food" until the person searches.
  List<Widget> _recentRows(RepsiPalette p, String slot, {VoidCallback? before}) => [
        if (_recent.isNotEmpty) ...[
          DashSectionHeader(context.l10n.foodRecent),
          for (final f in _recent.take(5))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: FoodThumb(emoji: f['emoji']?.toString(), size: 36),
              title: Text(f['food_name']?.toString() ?? '', style: AppTypography.labelLarge.copyWith(color: p.text)),
              subtitle: Text('${amountText(f['quantity'])} ${f['unit']} · ${(f['calories'] as num? ?? 0).round()} kcal',
                  style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
              trailing: const Icon(LucideIcons.circlePlus, color: AppColors.primary),
              onTap: () {
                before?.call();
                _foodAmount(f, slot: slot, addOn: _dateIso);
              },
            ),
          const SizedBox(height: 8),
          const DashSectionHeader('All foods'),
        ],
      ];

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
                          'Add to ${slot[0].toUpperCase()}${slot.substring(1)}',
                          style: AppTypography.headingMedium,
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Scan your meal with the camera',
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _snapMeal(slot);
                        },
                        icon: const Icon(LucideIcons.camera, size: 18),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Scan a barcode',
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _scanBarcode(slot);
                        },
                        icon: const Icon(LucideIcons.scanBarcode, size: 18),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _showCreateCustomFoodSheet(slot);
                        },
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('My own'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search idli, dosa, biryani, egg…',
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
                      itemCount: results.length + 1,
                      separatorBuilder: (_, i) => i == 0 ? const SizedBox.shrink() : const Divider(height: 1),
                      itemBuilder: (_, i) {
                        if (i == 0) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: searchCtrl.text.trim().isEmpty && regionFilter == null
                                ? _recentRows(ctx.palette, slot, before: () => Navigator.pop(ctx))
                                : const [],
                          );
                        }
                        final item = results[i - 1];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(vertical: 4),
                          leading: FoodThumb.of(item, size: 44),
                          title: Text(item['name']?.toString() ?? '', style: AppTypography.labelLarge),
                          subtitle: Text(
                            '${item['serving_label']} • ${item['protein_g']}g P · ${item['carbs_g']}g C · ${item['fat_g']}g F'
                            '${item['is_estimated'] == true ? ' · Est.' : ''}',
                            style: AppTypography.caption,
                          ),
                          trailing: Text(
                            '${(item['calories'] as num).round()} kcal',
                            style: AppTypography.labelLarge.copyWith(color: context.palette.primaryDark),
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

  Future<void> _showPortionConfirmSheet(String initialSlot, Map<String, dynamic> food, {bool chooseSlot = false}) async {
    var slot = initialSlot;
    // Amount is either servings of the catalog portion ("1 cup (200g)") or grams; macros follow.
    final servingGrams = ((food['serving_grams'] as num?)?.toDouble() ?? 100).clamp(1, 5000).toDouble();
    bool byGrams = false;
    final portions = PortionPicker.of(food);
    // Start from what this person had last time; a first-timer gets the catalogue serving.
    final usual = food['usual'] is Map ? food['usual'] as Map : null;
    final last = (usual?['servings'] as num?)?.toDouble();
    double servings = last != null && last > 0 && last <= 20 ? last : 1.0;
    if (last == null && portions.isNotEmpty && !portions.any((p) => ((p['servings'] as num) - 1).abs() < 0.005)) {
      final middle = portions[portions.length ~/ 2];
      servings = (middle['servings'] as num).toDouble();
    }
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
          final portion = byGrams ? null : portions.where((p) => ((p['servings'] as num) - servings).abs() < 0.005).firstOrNull;
          final photo = food['image_url']?.toString();
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (photo != null && food['image_credit'] != null) ...[
                  FoodPhoto(url: photo, credit: food['image_credit'].toString(), source: food['image_source']?.toString()),
                  const SizedBox(height: 12),
                ],
                Row(children: [
                  if (photo == null || food['image_credit'] == null) ...[FoodThumb.of(food, size: 56), const SizedBox(width: 12)],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(food['name']?.toString() ?? '', style: AppTypography.headingMedium.copyWith(color: p.text)),
                      Text(
                        usual != null ? 'Last time: ${fmt((usual['quantity'] as num).toDouble())} ${usual['unit']}' : '1 serving = ${food['serving_label']}',
                        style: AppTypography.caption.copyWith(color: p.textSecondary),
                      ),
                    ]),
                  ),
                ]),
                if (chooseSlot) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final s in mealSlots)
                      ChoiceChip(
                        label: Text('${s.$3} ${s.$2}'),
                        selected: slot == s.$1,
                        onSelected: (_) => setSheet(() => slot = s.$1),
                      ),
                  ]),
                ],
                const SizedBox(height: 14),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Portion'), icon: Icon(LucideIcons.utensils, size: 16)),
                    ButtonSegment(value: true, label: Text('Grams'), icon: Icon(LucideIcons.scale, size: 16)),
                  ],
                  selected: {byGrams},
                  onSelectionChanged: (sel) => setSheet(() {
                    byGrams = sel.first;
                    gramsCtrl.text = (servings * servingGrams).round().toString();
                  }),
                ),
                const SizedBox(height: 12),
                if (!byGrams && portions.isNotEmpty) ...[
                  PortionPicker(food: food, servings: servings, onChanged: (p) => setSheet(() => servings = (p['servings'] as num).toDouble())),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: Text('${(servings * servingGrams).round()} ${portions.first['liquid'] == true ? 'ml' : 'g'}',
                          style: AppTypography.labelLarge.copyWith(color: p.text)),
                    ),
                    IconButton.outlined(
                      tooltip: 'Less',
                      onPressed: servings > 0.25 ? () => setSheet(() => servings = (servings - 0.25).clamp(0.1, 40)) : null,
                      icon: const Icon(LucideIcons.minus, size: 16),
                    ),
                    IconButton.outlined(
                      tooltip: 'More',
                      onPressed: () => setSheet(() => servings = (servings + 0.25).clamp(0.1, 40)),
                      icon: const Icon(LucideIcons.plus, size: 16),
                    ),
                  ]),
                ] else if (!byGrams)
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final q in const [0.5, 1.0, 1.5, 2.0, 3.0])
                      ChoiceChip(
                        label: Text('${fmt(q)} ×'),
                        selected: servings == q,
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        labelStyle: AppTypography.labelLarge.copyWith(
                            color: servings == q ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w700),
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
                  decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                  child: Row(children: [
                    Text('${cal.round()} kcal', style: AppTypography.headingSmall.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w800)),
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
                            // The diary says what was picked: "2 idlis", "1 medium katori".
                            'quantity': byGrams ? (double.tryParse(gramsCtrl.text) ?? 0) : portion?['count'] ?? servings,
                            'unit': byGrams ? 'g' : portion?['unit'] ?? 'serving',
                            'calories': cal,
                            'protein_g': pro,
                            'carbs_g': carb,
                            'fat_g': fat,
                            'is_estimated': food['is_estimated'] ?? true,
                            'client_ref': 'food-${DateTime.now().microsecondsSinceEpoch}',
                          });
                          HapticFeedback.mediumImpact();
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text('${food['emoji'] ?? '🍽️'} Added ${food['name']} to ${slotLabel(slot)} · ${cal.round()} kcal'),
                            ));
                          }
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

  Future<void> _quickAdd(String slot) async {
    final saved = await showQuickAddSheet(context, dateIso: _dateIso, slot: slot);
    if (saved == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Added ${(saved['calories'] as num).round()} kcal to ${slotLabel(saved['meal_slot']?.toString())}'),
    ));
    await _load();
    if (mounted) await ref.read(personalFitnessProvider.notifier).refreshAll();
  }

  Future<void> _scanBarcode(String slot) async {
    final food = await Navigator.of(context)
        .push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => const BarcodeFoodView()));
    if (food != null && mounted) await _showPortionConfirmSheet(slot, food, chooseSlot: true);
  }

  /// Scan a meal: back camera, front camera or an uploaded photo. The AI names each dish and
  /// estimates grams, each is matched to the catalog, and the person checks before anything is logged.
  Future<void> _snapMeal(String slot, {PhotoSource? source}) async {
    final access = await askAiAge(context, ref);
    if (!mounted || access == AiAccess.unanswered) return;
    if (access == AiAccess.under18) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.aiAdultsOnly),
        action: SnackBarAction(label: 'Search', onPressed: () => _showFoodSearchSheet(slot)),
      ));
      return;
    }
    source ??= await askPhotoSource(context);
    if (source == null || !mounted) return;
    final photo = await ref.read(mealPhotoPickerProvider)(context, source);
    if (photo == null || !mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dctx) => AlertDialog(
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            child: Image.memory(photo.bytes, height: 160, width: double.infinity, fit: BoxFit.cover),
          ),
          const SizedBox(height: 14),
          const Row(children: [
            SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 16),
            Expanded(child: Text('Looking at your plate…')),
          ]),
        ]),
      ),
    );
    Map<String, dynamic> result;
    try {
      result = await ref.read(mealPhotoReaderProvider)(photo);
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not read the photo: ${e is ApiError ? e.message : 'check your connection'}')));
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
        action: SnackBarAction(label: 'Search', onPressed: () => _showFoodSearchSheet(slot)),
      ));
      return;
    }
    await _showPhotoResults(slot, items, result['notice']?.toString(), photo);
  }

  Future<void> _showPhotoResults(String initialSlot, List<Map<String, dynamic>> items, String? notice, PickedPhoto photo) async {
    var slot = initialSlot;
    final keep = List<bool>.filled(items.length, true);
    final grams = [for (final it in items) (it['grams'] as num?)?.toDouble() ?? 100];
    // The catalog dish each item is logged as; starts at the best match, can be swapped.
    final chosen = [for (final it in items) Map<String, dynamic>.from(it['food'] as Map)];
    // A photo can't show oil or ghee, and it is often the biggest miss, so ask. Null: not answered.
    int? fatSpoons;
    var ghee = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final p = ctx.palette;
        double macro(int i, String k) {
          final f = chosen[i];
          final sg = ((f['serving_grams'] as num?)?.toDouble() ?? 100).clamp(1, 5000);
          return (f[k] as num? ?? 0).toDouble() * grams[i] / sg;
        }

        Future<void> swap(int i) async {
          final alts = [
            for (final a in (items[i]['alternatives'] as List? ?? const []))
              if (a is Map) Map<String, dynamic>.from(a)
          ];
          final picked = await showModalBottomSheet<Map<String, dynamic>>(
            context: ctx,
            showDragHandle: true,
            builder: (sctx) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text('We saw "${items[i]['name']}"', style: AppTypography.headingSmall.copyWith(color: sctx.palette.text)),
                ),
                for (final a in [chosen[i], ...alts.where((a) => a['id'] != chosen[i]['id'])])
                  ListTile(
                    leading: FoodThumb.of(a, size: 40),
                    title: Text(a['name'].toString()),
                    subtitle: Text('${a['serving_label']} · ${(a['calories'] as num).round()} kcal'),
                    trailing: a['id'] == chosen[i]['id'] ? const Icon(LucideIcons.check, color: AppColors.primary) : null,
                    onTap: () => Navigator.pop(sctx, a),
                  ),
                ListTile(
                  leading: const Icon(LucideIcons.search),
                  title: const Text('Search for the right dish'),
                  onTap: () async {
                    final f = await pickFoodFromCatalog(sctx, ref, title: 'What is it?');
                    if (sctx.mounted) Navigator.pop(sctx, f);
                  },
                ),
              ]),
            ),
          );
          if (picked != null) setSheet(() => chosen[i] = picked);
        }

        final total = [for (var i = 0; i < items.length; i++) if (keep[i]) macro(i, 'calories')].fold<double>((fatSpoons ?? 0) * _teaspoonFatKcal, (a, b) => a + b);
        final cooked = [for (var i = 0; i < items.length; i++) if (keep[i] && chosen[i]['cooking_fat'] == true) i].isNotEmpty;
        final totalP = [for (var i = 0; i < items.length; i++) if (keep[i]) macro(i, 'protein_g')].fold<double>(0, (a, b) => a + b);
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                child: Image.memory(photo.bytes, width: 72, height: 72, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('On your plate', style: AppTypography.headingMedium.copyWith(color: p.text)),
                  Text('Check each dish and amount. Tap a dish to change it.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                ]),
              ),
            ]),
            if (notice != null) Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(notice, style: AppTypography.caption.copyWith(color: AppColors.warning)),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              for (final s in mealSlots)
                ChoiceChip(label: Text('${s.$3} ${s.$2}'), selected: slot == s.$1, onSelected: (_) => setSheet(() => slot = s.$1)),
            ]),
            const SizedBox(height: 6),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (var i = 0; i < items.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Checkbox(value: keep[i], activeColor: AppColors.primary, onChanged: (v) => setSheet(() => keep[i] = v ?? false)),
                      Expanded(
                        child: InkWell(
                          onTap: () => swap(i),
                          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                          child: Row(children: [
                            FoodThumb.of(chosen[i], size: 42),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  Flexible(
                                    child: Text(chosen[i]['name'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelLarge.copyWith(color: p.text)),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(LucideIcons.chevronsUpDown, size: 14, color: p.textMuted),
                                ]),
                                Text(
                                  '${macro(i, 'calories').round()} kcal · ${macro(i, 'protein_g').toStringAsFixed(1)}g P'
                                  '${items[i]['confidence'] == 'low' ? ' · not sure' : ''}',
                                  style: AppTypography.caption.copyWith(
                                      color: items[i]['confidence'] == 'low' ? AppColors.warning : AppColors.primary, fontWeight: FontWeight.w700),
                                ),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Less',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(LucideIcons.minus, size: 16),
                        onPressed: grams[i] > 20 ? () => setSheet(() => grams[i] = (grams[i] - 25).clamp(10, 2000)) : null,
                      ),
                      Text('${grams[i].round()}g', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                      IconButton(
                        tooltip: 'More',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(LucideIcons.plus, size: 16),
                        onPressed: () => setSheet(() => grams[i] = (grams[i] + 25).clamp(10, 2000)),
                      ),
                    ]),
                  ),
                if (cooked) ...[
                  const SizedBox(height: 10),
                  Text('Extra oil or ghee on top?', style: AppTypography.labelLarge.copyWith(color: p.text)),
                  Text('A photo can\'t show it. Normal cooking oil is already counted.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final (n, label) in const [(0, 'None'), (1, '1 tsp'), (2, '2 tsp'), (3, '1 tbsp')])
                      ChoiceChip(
                        label: Text(n == 0 ? label : '$label · ${(n * _teaspoonFatKcal).round()} kcal'),
                        selected: fatSpoons == n,
                        onSelected: (_) => setSheet(() => fatSpoons = n),
                      ),
                  ]),
                  if ((fatSpoons ?? 0) > 0)
                    Wrap(spacing: 6, children: [
                      for (final (g, label) in const [(false, 'Oil'), (true, 'Ghee')])
                        ChoiceChip(label: Text(label), selected: ghee == g, onSelected: (_) => setSheet(() => ghee = g)),
                    ]),
                ],
              ]),
            ),
            AiReportButton(
              feature: 'meal_photo',
              answer: [for (final it in items) '- ${it['name']}, ${it['grams']} g (matched to ${(it['food'] as Map)['name']})'].join('\n'),
            ),
            const SizedBox(height: 4),
            RepsiButton(
              text: 'Add ${keep.where((k) => k).length} · ${total.round()} kcal · ${totalP.round()}g protein',
              isFullWidth: true,
              onPressed: keep.every((k) => !k)
                  ? null
                  : () async {
                      final repo = ref.read(personalRepositoryProvider);
                      final stamp = DateTime.now().microsecondsSinceEpoch;
                      for (var i = 0; i < items.length; i++) {
                        if (!keep[i]) continue;
                        final f = chosen[i];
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
                          'client_ref': 'photo-$stamp-$i',
                        });
                      }
                      if (cooked && (fatSpoons ?? 0) > 0) {
                        final spoons = fatSpoons!;
                        await repo.logFood({
                          'logged_on': _dateIso,
                          'meal_slot': slot,
                          'food_name': ghee ? 'Ghee' : 'Cooking Oil',
                          'quantity': spoons == 3 ? 1 : spoons,
                          'unit': spoons == 3 ? 'tbsp' : 'tsp',
                          'calories': spoons * _teaspoonFatKcal,
                          'protein_g': 0,
                          'carbs_g': 0,
                          'fat_g': spoons * 5,
                          'is_estimated': true,
                          'notes': 'Added to a photo meal',
                          'client_ref': 'photo-$stamp-fat',
                        });
                      }
                      HapticFeedback.mediumImpact();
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
    PickedPhoto? photo;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Create Custom Food', style: AppTypography.headingMedium),
              const SizedBox(height: 12),
              Row(children: [
                InkWell(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  onTap: () async {
                    final src = await askPhotoSource(ctx, title: 'Add a photo of the dish');
                    if (src == null || !ctx.mounted) return;
                    final picked = await pickFoodPhoto(ctx, src, maxSide: 320, quality: 70);
                    if (picked != null) setSheet(() => photo = picked);
                  },
                  child: photo != null
                      ? FoodThumb(imageData: photo!.dataUrl, size: 64)
                      : Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(color: ctx.palette.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                          child: const Icon(LucideIcons.imagePlus, color: AppColors.primary),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Food Name', border: OutlineInputBorder()))),
              ]),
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
                    if (photo != null) 'image_data': photo!.dataUrl,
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
      )),
    );
  }

  Future<void> _openMealPlans() async {
    final logged = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => MealPlansView(dateIso: _dateIso)),
    );
    if (!mounted) return;
    await _load();
    if (logged == true) await ref.read(personalFitnessProvider.notifier).refreshAll();
  }

  Future<void> _showCalorieCalculator() async {
    final prof = ref.read(personalFitnessProvider).profile;
    final ageCtrl = TextEditingController(text: '${prof?['age'] ?? 26}');
    final weightCtrl = TextEditingController(text: '${prof?['weight_kg'] ?? 70}');
    final heightCtrl = TextEditingController(text: '${prof?['height_cm'] ?? 172}');
    String gender = prof?['gender']?.toString() ?? 'male';
    String activityLevel = prof?['activity_level']?.toString() ?? 'moderately_active';
    String goal = prof?['goal']?.toString() ?? 'general_fitness';
    bool byTrainingDay = prof?['training_day_targets'] == true;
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
                Text('Work out my calories', style: AppTypography.headingMedium),
                Text('Mifflin-St Jeor for calories, WHO bands for BMI. Estimates only, not medical advice.', style: AppTypography.caption),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: TextField(controller: ageCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: weightCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setSheet(() {}), decoration: const InputDecoration(labelText: 'Weight (kg)', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: heightCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setSheet(() {}), decoration: const InputDecoration(labelText: 'Height (cm)', border: OutlineInputBorder()))),
                  ],
                ),
                Builder(builder: (_) {
                  final h = double.tryParse(heightCtrl.text.trim());
                  final bmi = computeBmi(double.tryParse(weightCtrl.text.trim()), h);
                  if (bmi == null) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text('Enter weight and height to see your BMI.', style: AppTypography.caption),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Center(child: BmiGauge(bmi: bmi, heightCm: h, size: 250)),
                  );
                }),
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
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: byTrainingDay,
                  title: const Text('Eat more on training days'),
                  subtitle: const Text('Goes up after a run or workout and down on rest days. The week stays the same. Starts once you have two weeks of sessions.'),
                  onChanged: (v) async {
                    setSheet(() => byTrainingDay = v);
                    final ok = await ref.read(personalFitnessProvider.notifier).saveProfile({'training_day_targets': v});
                    if (!ok && ctx.mounted) setSheet(() => byTrainingDay = !v);
                    if (ok && mounted) await _load();
                  },
                ),
                const SizedBox(height: 10),
                if (result != null) ...[
                  RepsiCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('BMR: ${result!['bmr_kcal']} kcal • TDEE: ${result!['tdee_kcal']} kcal', style: AppTypography.caption),
                        const SizedBox(height: 4),
                        Text('Daily Target: ${result!['daily_calorie_target']} kcal', style: AppTypography.headingSmall.copyWith(color: context.palette.primaryDark)),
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

  /// The meal people are most likely logging right now.
  String _suggestedSlot() {
    final h = DateTime.now().hour;
    if (h < 11) return 'breakfast';
    if (h < 16) return 'lunch';
    if (h < 18) return 'snacks';
    return 'dinner';
  }

  /// One tap on a saved meal: logs it (a meal or recipe to its own slot, a day plan to every slot).
  Future<void> _quickLogMeal(Map<String, dynamic> m) async {
    final kind = (m['kind'] ?? 'meal').toString();
    try {
      final logs = await ref.read(personalRepositoryProvider).logMeal(m['id'].toString(), {
        'logged_on': _dateIso,
        if (kind != 'day_plan') 'meal_slot': m['meal_slot'] ?? _suggestedSlot(),
        'servings': 1,
        'client_ref': 'tpl-${DateTime.now().microsecondsSinceEpoch}',
      });
      HapticFeedback.mediumImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(kind == 'day_plan' ? 'Logged ${logs.length} items from "${m['name']}"' : 'Logged "${m['name']}"'),
        ));
      }
      await _load();
      await ref.read(personalFitnessProvider.notifier).refreshAll();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiError ? e.message : 'Could not log it. Try again.')));
    }
  }

  static const _searchCategories = [
    (null, 'All', '🍽️'),
    ('protein_rich', 'High protein', '💪'),
    ('breakfast', 'Breakfast', '🥞'),
    ('rice', 'Rice', '🍚'),
    ('curry', 'Curries', '🍲'),
    ('bread', 'Breads', '🫓'),
    ('protein', 'Eggs & meat', '🍗'),
    ('snack', 'Snacks', '🥨'),
    ('sweet', 'Sweets', '🍬'),
    ('fruit', 'Fruit', '🍎'),
    ('vegetable', 'Veg', '🥦'),
    ('beverage', 'Drinks', '☕'),
    ('custom', 'My foods', '⭐'),
  ];

  /// The Search tab: find any dish, see its picture and macros, add it to a meal.
  List<Widget> _searchChildren(RepsiPalette p) => [
        TextField(
          controller: _searchCtrl,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search 400+ dishes: idli, chicken, dosa…',
            prefixIcon: const Icon(LucideIcons.search, size: 18),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusInput)),
            suffixIcon: _searchCtrl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(LucideIcons.x, size: 16),
                    onPressed: () {
                      _searchCtrl.clear();
                      _runSearch();
                    },
                  ),
          ),
          onChanged: (_) => _runSearch(),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _searchCategories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final c = _searchCategories[i];
              return ChoiceChip(
                label: Text('${c.$3} ${c.$2}'),
                selected: _searchCategory == c.$1,
                onSelected: (_) {
                  setState(() => _searchCategory = c.$1);
                  _runSearch();
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        if (_searchCtrl.text.trim().isEmpty && _searchCategory == null) ..._recentRows(p, _suggestedSlot()),
        Row(children: [
          Expanded(
            child: Text(
              _searching ? 'Searching…' : '${_searchResults.length} dishes',
              style: AppTypography.caption.copyWith(color: p.textSecondary),
            ),
          ),
          TextButton.icon(
            onPressed: () => _showCreateCustomFoodSheet(_suggestedSlot()),
            icon: const Icon(LucideIcons.plus, size: 16),
            label: const Text('My own food'),
          ),
        ]),
        if (!_searching && _searchResults.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 30),
            child: Column(children: [
              const Text('🔍', style: TextStyle(fontSize: 40)),
              const SizedBox(height: 8),
              Text('No dish found. Add it as your own food, or scan it.', textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(color: p.textSecondary)),
            ]),
          ),
        for (final f in _searchResults)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DashCard(
              padding: const EdgeInsets.all(10),
              onTap: () => _showPortionConfirmSheet(_suggestedSlot(), f, chooseSlot: true),
              child: Row(children: [
                FoodThumb.of(f, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f['name']?.toString() ?? '', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                    Text(f['serving_label']?.toString() ?? '', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                    const SizedBox(height: 4),
                    Wrap(spacing: 6, children: [
                      _MacroPill('P', f['protein_g'], AppColors.primary),
                      _MacroPill('C', f['carbs_g'], AppColors.water),
                      _MacroPill('F', f['fat_g'], AppColors.accentAmber),
                    ]),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${(f['calories'] as num? ?? 0).round()}', style: AppTypography.headingSmall.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w800)),
                  Text('kcal', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                ]),
                const SizedBox(width: 4),
                const Icon(LucideIcons.circlePlus, color: AppColors.primary),
              ]),
            ),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final day = _dayData;
    final calGoal = (day?['calorie_goal'] as num?)?.toInt() ?? 2000;
    final calConsumed = (day?['calories_consumed'] as num?)?.toInt() ?? 0;
    final macros = day?['macros'] is Map ? Map<String, dynamic>.from(day!['macros'] as Map) : const <String, dynamic>{};
    final water = day?['water'] is Map ? Map<String, dynamic>.from(day!['water'] as Map) : const <String, dynamic>{};
    final waterMl = (water['consumed_ml'] as num?)?.toInt() ?? 0;
    final waterGoal = (water['goal_ml'] as num?)?.toInt() ?? 2500;
    final mealsMap = day?['meals'] is Map ? Map<String, dynamic>.from(day!['meals'] as Map) : const <String, dynamic>{};
    final series = (_trendsData?['daily_series'] as List? ?? const []).whereType<Map>().toList();
    final activity = day?['activity'] is Map ? Map<String, dynamic>.from(day!['activity'] as Map) : const <String, dynamic>{};
    final steps = (activity['steps'] as num?)?.toInt() ?? 0;
    final walkKm = (activity['walk_km'] as num?)?.toDouble() ?? 0;
    final burned = (activity['calories_burned'] as num?)?.toInt() ?? 0;
    final dayType = day?['day_type']?.toString();
    final adjustment = (day?['training_adjustment'] as num?)?.toInt() ?? 0;
    final protein = (macros['protein_g'] as num?)?.toDouble() ?? 0;
    final proteinTarget = (macros['protein_target_g'] as num?)?.toDouble() ?? 120;
    final fat = (macros['fat_g'] as num?)?.toDouble() ?? 0;
    final fatTarget = (macros['fat_target_g'] as num?)?.toDouble() ?? 60;
    final tip = nutritionTipFor(
      now: DateTime.now(),
      isToday: DateUtils.isSameDay(_selectedDate, DateTime.now()),
      calories: calConsumed,
      calorieGoal: calGoal,
      protein: protein,
      proteinTarget: proteinTarget,
      fat: fat,
      fatTarget: fatTarget,
      waterMl: waterMl,
      waterGoal: waterGoal,
      proteinIdeas: (day?['protein_ideas'] as List? ?? const []).whereType<Map>().toList(),
    );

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
                        Text("Couldn't load your food", style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(_error!, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _load,
                          icon: const Icon(LucideIcons.refreshCw, size: 16),
                          label: const Text('Try again'),
                          style: FilledButton.styleFrom(minimumSize: const Size(160, 46), shape: AppSpacing.buttonShape),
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
                      DashPageHeader('Food', subtitle: 'What you eat and drink', actions: [
                        DashHeaderAction(icon: LucideIcons.calculator, tooltip: 'Work out my calories', onTap: _showCalorieCalculator),
                        DashHeaderAction(icon: LucideIcons.chefHat, tooltip: 'Meals, recipes & day plans', onTap: _openMealPlans),
                      ]),
                      // Date switcher
                      Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        ),
                        child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: () {
                              setState(() => _selectedDate = _selectedDate.subtract(const Duration(days: 1)));
                              _load();
                            },
                            tooltip: 'Previous day',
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
                            tooltip: 'Next day',
                            icon: const Icon(LucideIcons.chevronRight),
                          ),
                        ],
                      )),
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'diary', label: Text('Diary'), icon: Icon(LucideIcons.notebookPen, size: 16)),
                          ButtonSegment(value: 'search', label: Text('Find food'), icon: Icon(LucideIcons.search, size: 16)),
                        ],
                        selected: {_tab},
                        onSelectionChanged: (sel) {
                          setState(() => _tab = sel.first);
                          if (_tab == 'search' && _searchResults.isEmpty) _runSearch();
                        },
                      ),
                      const SizedBox(height: 12),
                      if (_tab == 'search') ..._searchChildren(p) else ...[
                      // Daily calorie ring, macro meters and today's tip
                      DashCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(children: [
                              CalorieRing(consumed: calConsumed, goal: calGoal, size: 122),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  _CalStat(label: 'Eaten', value: '$calConsumed kcal', highlight: true),
                                  const SizedBox(height: 6),
                                  _CalStat(label: 'Daily goal', value: '$calGoal kcal'),
                                  if (dayType != null) ...[
                                    const SizedBox(height: 8),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: DashPill(
                                        dayType == 'training' ? 'Training day +$adjustment' : 'Rest day −${adjustment.abs()}',
                                        icon: dayType == 'training' ? LucideIcons.dumbbell : LucideIcons.moon,
                                        active: dayType == 'training',
                                      ),
                                    ),
                                  ],
                                ]),
                              ),
                            ]),
                            const SizedBox(height: 16),
                            Row(children: [
                              Expanded(child: MacroMeter(label: 'Protein', value: protein, target: proteinTarget, overIsBad: false)),
                              const SizedBox(width: 10),
                              Expanded(child: MacroMeter(label: 'Carbs', value: (macros['carbs_g'] as num?)?.toDouble() ?? 0, target: (macros['carbs_target_g'] as num?)?.toDouble() ?? 220)),
                              const SizedBox(width: 10),
                              Expanded(child: MacroMeter(label: 'Fat', value: fat, target: fatTarget)),
                            ]),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Scan / upload / search shortcuts
                      Row(children: [
                        Expanded(
                          child: _QuickAction(
                            icon: LucideIcons.scanLine,
                            label: 'Scan meal',
                            filled: true,
                            onTap: () => _snapMeal(_suggestedSlot()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickAction(
                            icon: LucideIcons.scanBarcode,
                            label: 'Barcode',
                            onTap: () => _scanBarcode(_suggestedSlot()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickAction(
                            icon: LucideIcons.zap,
                            label: 'Quick add',
                            onTap: () => _quickAdd(_suggestedSlot()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickAction(
                            icon: LucideIcons.search,
                            label: 'Search',
                            onTap: () {
                              setState(() => _tab = 'search');
                              if (_searchResults.isEmpty) _runSearch();
                            },
                          ),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      const SizedBox(height: 14),
                      // Meal Slots (Breakfast, Lunch, Dinner, Snacks)
                      for (final slot in _slots) ...[
                        _MealSlotCard(
                          slotKey: slot.$1,
                          label: slot.$2,
                          icon: slot.$3,
                          entries: (mealsMap[slot.$1] as List? ?? const []).whereType<Map>().toList(),
                          onAdd: () => _showFoodSearchSheet(slot.$1),
                          onEdit: _foodAmount,
                          onDelete: (id) async {
                            await ref.read(personalRepositoryProvider).deleteFoodLog(id);
                            await _load();
                            await ref.read(personalFitnessProvider.notifier).refreshAll();
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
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
                                        child: Text('Water',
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
                                          foregroundColor: p.primaryDark,
                                          minimumSize: const Size(0, 40),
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
                                              foregroundColor: p.text,
                                              backgroundColor: AppColors.tealSoft.withValues(alpha: context.isDarkMode ? 0.12 : 1),
                                              side: BorderSide.none,
                                              minimumSize: const Size(0, 44),
                                              padding: EdgeInsets.zero,
                                              shape: AppSpacing.buttonShape,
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
                      if (tip != null) ...[
                        const SizedBox(height: 12),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 400),
                          child: NutritionTipCard(
                            key: ValueKey(tip.title),
                            tip: tip,
                            proteinFoods: _proteinFoods,
                            onPickFood: (f) => _showPortionConfirmSheet(_suggestedSlot(), f, chooseSlot: true),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      // Walks and activity on this day. The goal already allows for usual activity, so
                      // burned calories are shown but never handed back as extra food.
                      DashCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          const DashIconBox(icon: LucideIcons.footprints),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('Steps and activity', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              AnimatedCount(
                                value: steps,
                                format: (v) => steps == 0 && walkKm == 0 && burned == 0
                                    ? 'No walks synced yet. Track a walk from Activity.'
                                    : '$v steps · ${walkKm.toStringAsFixed(1)} km · $burned kcal burned',
                                style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600),
                              ),
                              if (burned > 0)
                                Text(dayType == null ? 'Your daily goal already includes this.' : 'Today\'s goal has been adjusted for this.',
                                    style: AppTypography.caption.copyWith(color: p.textMuted)),
                            ]),
                          ),
                        ]),
                      ),
                      if (_meals.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        DashSectionHeader('My meals & recipes', action: 'See all', onAction: _openMealPlans),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 112,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _meals.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 10),
                            itemBuilder: (_, i) {
                              final m = _meals[i];
                              final kind = (m['kind'] ?? 'meal').toString();
                              final per = m['per_serving'] is Map ? Map<String, dynamic>.from(m['per_serving'] as Map) : const <String, dynamic>{};
                              final kcal = ((kind == 'recipe' ? per['calories'] : m['total_calories']) as num? ?? 0).round();
                              return SizedBox(
                                width: 150,
                                child: DashCard(
                                  padding: const EdgeInsets.all(10),
                                  onTap: () => _quickLogMeal(m),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      FoodThumb.of(m, size: 36),
                                      const Spacer(),
                                      const Icon(LucideIcons.zap, size: 16, color: AppColors.primary),
                                    ]),
                                    const SizedBox(height: 6),
                                    Text(m['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                                    Text(kind == 'day_plan' ? 'Day plan · $kcal kcal' : kind == 'recipe' ? '1 serving · $kcal kcal' : '$kcal kcal',
                                        style: AppTypography.caption.copyWith(color: p.textSecondary)),
                                  ]),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      // 14-day Calorie Trend Chart
                      if (series.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        DashCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Last 14 days', style: AppTypography.headingSmall.copyWith(color: p.text)),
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

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  const _QuickAction({required this.icon, required this.label, required this.onTap, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: filled ? AppColors.primary : p.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: filled ? null : Border.all(color: p.border),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 20, color: filled ? AppColors.onPrimary : AppColors.primary),
            const SizedBox(height: 4),
            Text(label, style: AppTypography.caption.copyWith(color: filled ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  final String letter;
  final Object? grams;
  final Color color;
  const _MacroPill(this.letter, this.grams, this.color);

  @override
  Widget build(BuildContext context) {
    final g = (grams as num?)?.toDouble() ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      child: Text('$letter ${g == g.roundToDouble() ? g.toStringAsFixed(0) : g.toStringAsFixed(1)}g',
          style: AppTypography.caption.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: 11)),
    );
  }
}

class _MealSlotCard extends StatelessWidget {
  final String slotKey;
  final String label;
  final IconData icon;
  final List<Map> entries;
  final VoidCallback onAdd;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<String> onDelete;

  const _MealSlotCard({
    required this.slotKey,
    required this.label,
    required this.icon,
    required this.entries,
    required this.onAdd,
    required this.onEdit,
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
                style: IconButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: AppColors.onPrimary),
                icon: const Icon(LucideIcons.plus, size: 18),
              ),
            ],
          ),
          if (entries.isEmpty)
            Text('Nothing yet. Tap + to add.', style: AppTypography.caption.copyWith(color: p.textMuted))
          else
            for (final entry in entries)
              InkWell(
                onTap: () => onEdit(Map<String, dynamic>.from(entry)),
                child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    FoodThumb(emoji: entry['emoji']?.toString(), size: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry['food_name']?.toString() ?? '', style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                          Text(
                            entry['unit'] == quickAddUnit
                                ? 'Typed in • ${entry['protein_g']}g P'
                                : '${amountText(entry['quantity'])} ${entry['unit']} • ${entry['protein_g']}g P · ${entry['carbs_g']}g C · ${entry['fat_g']}g F',
                            style: AppTypography.caption.copyWith(color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Text('${(entry['calories'] as num?)?.round() ?? 0} kcal', style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Remove ${entry['food_name']}',
                      onPressed: () => onDelete(entry['id'].toString()),
                      icon: Icon(LucideIcons.trash2, size: 15, color: p.textMuted),
                    ),
                  ],
                ),
                ),
              ),
        ],
      ),
    );
  }
}
