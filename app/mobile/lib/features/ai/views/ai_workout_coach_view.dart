import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_error.dart';
import '../../auth/providers/auth_provider.dart';
import '../../nutrition/data/coaching_repository.dart';
import '../../personal/data/personal_repository.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/animations/repsi_press.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../coaching/data/coaching_models.dart';
import '../../coaching/views/workout_runner_view.dart';
import '../../workouts/routine_library.dart';
import '../models/workout_plan_model.dart';
import '../providers/ai_coach_provider.dart';
import '../widgets/ai_age.dart';
import '../widgets/ai_report.dart';
import 'ai_connection_view.dart';

class AiWorkoutCoachView extends ConsumerStatefulWidget {
  final bool embedded;

  const AiWorkoutCoachView({super.key, this.embedded = false});

  @override
  ConsumerState<AiWorkoutCoachView> createState() => _AiWorkoutCoachViewState();
}

class _AiWorkoutCoachViewState extends ConsumerState<AiWorkoutCoachView> {
  String _activeTab = 'ask'; // 'ask', 'workout', or 'diet'
  String? _asked; // the option the person tapped, shown above the answer

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(aiCoachProvider.notifier).loadQuotaStatus());
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _personaliseWorkout() async {
    final access = await askAiAge(context, ref);
    if (!mounted || access == AiAccess.unanswered) return;
    if (access == AiAccess.under18) showAiAdultsOnly(context);
    await ref.read(aiCoachProvider.notifier).generatePlan(useAi: access == AiAccess.allowed);
  }

  Future<void> _personaliseDiet() async {
    if (await askAiAge(context, ref) == AiAccess.unanswered || !mounted) return;
    await ref.read(aiCoachProvider.notifier).generateDietPlan(useAi: true); // under 18: the server says why
  }

  final Map<String, String> _muscleFocusLabels = const {
    'chest': '⚡ Chest & Triceps Hypertrophy',
    'back': 'Back & Biceps Pull',
    'legs': 'Legs & Core Strength',
    'shoulders': 'Shoulders & Arms',
    'full_body': 'Full Body Balance',
  };

  Map<String, String> get _goalLabels => {
        'hypertrophy': context.l10n.goalMuscleGain,
        'fat_loss': context.l10n.goalFatLoss,
        'strength': context.l10n.goalStrength,
        'endurance': context.l10n.goalEndurance,
        'general_fitness': context.l10n.goalWellness,
      };

  Map<String, String> get _expLabels => {
        'beginner': context.l10n.expBeginner,
        'intermediate': context.l10n.expIntermediate,
        'advanced': context.l10n.expAdvanced,
      };

  Map<String, String> get _equipLabels => {
        'full_gym': context.l10n.equipFullGym,
        'dumbbells': context.l10n.equipDumbbells,
        'bodyweight': context.l10n.equipBodyweight,
      };

  // Keys are the answers the server accepts (DIET_QUESTIONS in the API); it refuses anything else.
  Map<String, String> get _dietTypeLabels => {
        'non_vegetarian': context.l10n.dietTypeNonVeg,
        'vegetarian': context.l10n.dietTypeVegetarian,
        'eggetarian': context.l10n.dietTypeEggetarian,
        'vegan': context.l10n.dietTypeVegan,
      };

  Map<String, String> get _dietGoalLabels => {
        'muscle_gain': context.l10n.goalMuscleGain,
        'fat_loss': context.l10n.goalFatLoss,
        'general_fitness': context.l10n.goalWellness,
      };

  AiDietPlan? _savedDiet; // the plan already saved, so it can't be saved twice
  bool _savingDiet = false;

  /// Gym members start following the plan at their gym; without a gym it joins their own day plans.
  Future<void> _saveDiet(AiDietPlan plan, {required bool inGym}) async {
    HapticFeedback.mediumImpact();
    setState(() => _savingDiet = true);
    String? problem;
    try {
      if (inGym) {
        await ref.read(coachingRepositoryProvider).chooseMyDietPlan(plan.raw);
        ref.invalidate(nutritionDayProvider(null));
      } else {
        await ref.read(personalRepositoryProvider).createMeal(plan.toDayPlan());
      }
    } catch (e) {
      problem = e is ApiError ? e.message : L10n.current.errorGeneric;
    }
    if (!mounted) return;
    setState(() {
      _savingDiet = false;
      if (problem == null) _savedDiet = plan;
    });
    if (problem != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiCoachProvider);
    final notifier = ref.read(aiCoachProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : context.palette.background,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkPrimarySoft : context.palette.primarySoft,
                borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
              ),
              child: const Icon(LucideIcons.brainCircuit, size: 18, color: AppColors.primary),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'AI Coach & Nutrition',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headingSmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.darkText : context.palette.text,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Connect your own AI',
            icon: const Icon(LucideIcons.plugZap, size: 20),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiConnectionView())),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontalPadding,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Dual Mode Segment Switcher
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : context.palette.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : context.palette.border,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSegmentButton(
                        label: 'Coach',
                        icon: LucideIcons.sparkles,
                        isSelected: _activeTab == 'ask',
                        onTap: () => setState(() => _activeTab = 'ask'),
                        isDark: isDark,
                      ),
                    ),
                    Expanded(
                      child: _buildSegmentButton(
                        label: 'Plan',
                        icon: LucideIcons.dumbbell,
                        isSelected: _activeTab == 'workout',
                        onTap: () => setState(() => _activeTab = 'workout'),
                        isDark: isDark,
                      ),
                    ),
                    Expanded(
                      child: _buildSegmentButton(
                        label: 'Diet',
                        icon: LucideIcons.utensils,
                        isSelected: _activeTab == 'diet',
                        onTap: () => setState(() => _activeTab = 'diet'),
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 2. Active Tab Content
              if (_activeTab == 'ask') ...[
                _buildAskCoachTab(context, state, notifier, isDark),
              ] else if (_activeTab == 'workout') ...[
                _buildWorkoutCoachTab(context, state, notifier, isDark),
              ] else ...[
                _buildDietCoachTab(context, state, notifier, isDark),
              ],

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return RepsiPress(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? AppColors.onPrimary : (isDark ? AppColors.darkTextSecondary : context.palette.textSecondary),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? AppColors.onPrimary : (isDark ? AppColors.darkText : context.palette.text),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── WORKOUT COACH SECTION ────────────────────────────────────────────────

  Widget _buildWorkoutCoachTab(
    BuildContext context,
    AiCoachState state,
    AiCoachNotifier notifier,
    bool isDark,
  ) {
    final selectedMuscle = state.answers['muscle_focus']?.toString() ?? 'chest';
    final selectedGoal = state.answers['goal']?.toString() ?? 'hypertrophy';
    final selectedExp = state.answers['experience']?.toString() ?? 'intermediate';
    final selectedDays = (state.answers['days_per_week'] as num?)?.toInt() ?? 4;
    final selectedEquip = state.answers['equipment']?.toString() ?? 'full_gym';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Questionnaire Card
        RepsiCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Muscle Target Focus
              _buildSectionHeader('Target Muscle / Specialization'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _muscleFocusLabels.entries.map((entry) {
                  final isSelected = selectedMuscle == entry.key;
                  return _buildFilterChip(
                    label: entry.value,
                    isSelected: isSelected,
                    onTap: () => notifier.updateAnswer('muscle_focus', entry.key),
                    highlight: entry.key == 'chest',
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Primary Goal
              _buildSectionHeader(context.l10n.aiQ1),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _goalLabels.entries.map((entry) {
                  final isSelected = selectedGoal == entry.key;
                  return _buildFilterChip(
                    label: entry.value,
                    isSelected: isSelected,
                    onTap: () => notifier.updateAnswer('goal', entry.key),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Experience Level
              _buildSectionHeader(context.l10n.aiQ2),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _expLabels.entries.map((entry) {
                  final isSelected = selectedExp == entry.key;
                  return _buildFilterChip(
                    label: entry.value,
                    isSelected: isSelected,
                    onTap: () => notifier.updateAnswer('experience', entry.key),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Weekly Frequency
              _buildSectionHeader(context.l10n.aiQ3),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [2, 3, 4, 5, 6].map((day) {
                  final isSelected = selectedDays == day;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          notifier.updateAnswer('days_per_week', day);
                        },
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : (isDark ? AppColors.darkSurfaceElevated : context.palette.surfaceSubtle),
                            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : (isDark ? AppColors.darkBorder : context.palette.border),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$day d',
                            style: TextStyle(
                              color: isSelected ? AppColors.onPrimary : (isDark ? AppColors.darkText : context.palette.text),
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Equipment
              _buildSectionHeader(context.l10n.aiQ4),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _equipLabels.entries.map((entry) {
                  final isSelected = selectedEquip == entry.key;
                  return _buildFilterChip(
                    label: entry.value,
                    isSelected: isSelected,
                    onTap: () => notifier.updateAnswer('equipment', entry.key),
                  );
                }).toList(),
              ),

              const SizedBox(height: 22),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: RepsiButton(
                      text: context.l10n.generateRoutine,
                      isLoading: state.isLoading,
                      leadingIcon: const Icon(LucideIcons.dumbbell, size: 18),
                      onPressed: () => notifier.generatePlan(useAi: false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RepsiButton(
                      text: context.l10n.personalizeAi,
                      variant: RepsiButtonVariant.outline,
                      isLoading: state.isPersonalizingAi,
                      leadingIcon: const Icon(LucideIcons.brainCircuit, size: 18, color: AppColors.primary),
                      onPressed: _personaliseWorkout,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Generated Plan Results
        if (state.suggestion != null) _buildRoutineResult(context, state.suggestion!, isDark),
      ],
    );
  }

  // ─── DIET & NUTRITION COACH SECTION ───────────────────────────────────────

  Widget _buildDietCoachTab(
    BuildContext context,
    AiCoachState state,
    AiCoachNotifier notifier,
    bool isDark,
  ) {
    final selectedDietType = state.dietAnswers['diet_type']?.toString() ?? 'non_vegetarian';
    final selectedDietGoal = state.dietAnswers['goal']?.toString() ?? 'muscle_gain';
    final selectedWeight = (state.dietAnswers['weight_kg'] as num?)?.toInt() ?? 70;
    final selectedMeals = (state.dietAnswers['meals_per_day'] as num?)?.toInt() ?? 4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepsiCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionHeader('Dietary Style & Food Preferences'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _dietTypeLabels.entries.map((entry) {
                  final isSelected = selectedDietType == entry.key;
                  return _buildFilterChip(
                    label: entry.value,
                    isSelected: isSelected,
                    onTap: () => notifier.updateDietAnswer('diet_type', entry.key),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              _buildSectionHeader('Nutrition Goal'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _dietGoalLabels.entries.map((entry) {
                  final isSelected = selectedDietGoal == entry.key;
                  return _buildFilterChip(
                    label: entry.value,
                    isSelected: isSelected,
                    onTap: () => notifier.updateDietAnswer('goal', entry.key),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              _buildSectionHeader('Current Body Weight (kg)'),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [55, 65, 70, 75, 80, 90].map((w) {
                  final isSelected = selectedWeight == w;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          notifier.updateDietAnswer('weight_kg', w);
                        },
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : (isDark ? AppColors.darkSurfaceElevated : context.palette.surfaceSubtle),
                            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : (isDark ? AppColors.darkBorder : context.palette.border),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$w kg',
                            style: TextStyle(
                              color: isSelected ? AppColors.onPrimary : (isDark ? AppColors.darkText : context.palette.text),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              _buildSectionHeader('Daily Meal Frequency'),
              const SizedBox(height: 10),
              Row(
                children: [3, 4, 5].map((m) {
                  final isSelected = selectedMeals == m;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          notifier.updateDietAnswer('meals_per_day', m);
                        },
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : (isDark ? AppColors.darkSurfaceElevated : context.palette.surfaceSubtle),
                            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : (isDark ? AppColors.darkBorder : context.palette.border),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$m Meals / Day',
                            style: TextStyle(
                              color: isSelected ? AppColors.onPrimary : (isDark ? AppColors.darkText : context.palette.text),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              // One under the other: side by side the words are cut off on a phone.
              RepsiButton(
                text: context.l10n.dietSuggest,
                isLoading: state.isDietLoading,
                leadingIcon: const Icon(LucideIcons.salad, size: 18),
                onPressed: () => notifier.generateDietPlan(useAi: false),
              ),
              const SizedBox(height: 10),
              RepsiButton(
                text: context.l10n.dietPersonaliseAi,
                variant: RepsiButtonVariant.outline,
                isLoading: state.isDietLoading,
                leadingIcon: const Icon(LucideIcons.brainCircuit, size: 18, color: AppColors.primary),
                onPressed: _personaliseDiet,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        for (final (text, isError) in [
          (state.diet.error, true),
          (state.diet.safetyMessage, false),
          (state.diet.notice, false),
        ])
          if (text != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: RepsiCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(isError ? LucideIcons.alertTriangle : LucideIcons.info, size: 18,
                        color: isError ? context.palette.errorDark : context.palette.info),
                    const SizedBox(width: 10),
                    Expanded(child: Text(text, style: AppTypography.bodySmall.copyWith(color: context.palette.text))),
                  ],
                ),
              ),
            ),
        if (state.diet.plan case final plan?) _buildDietPlanResult(context, plan, state.diet.madeByAi, isDark),
      ],
    );
  }

  Widget _buildDietPlanResult(BuildContext context, AiDietPlan plan, bool madeByAi, bool isDark) {
    final inGym = ref.watch(authProvider).user?.hasGym ?? false;
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        RepsiCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      plan.name,
                      style: AppTypography.heading.copyWith(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.darkText : context.palette.text,
                      ),
                    ),
                  ),
                  if (madeByAi) ...[
                    const SizedBox(width: 8),
                    RepsiBadge(label: l.aiTailored, variant: RepsiBadgeVariant.active),
                  ],
                ],
              ),
              if (plan.notes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  plan.notes,
                  style: AppTypography.bodySmall.copyWith(
                    color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Macro Dash Grid
              Row(
                children: [
                  _buildMacroTile('Calories', '${plan.calories}', 'kcal', AppColors.primary, isDark),
                  const SizedBox(width: 8),
                  _buildMacroTile('Protein', '${plan.protein}g', 'Target', context.palette.info, isDark),
                  const SizedBox(width: 8),
                  _buildMacroTile('Carbs', '${plan.carbs}g', 'Fuel', AppColors.accentAmber, isDark),
                  const SizedBox(width: 8),
                  _buildMacroTile('Fats', '${plan.fat}g', 'Healthy', context.palette.success, isDark),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: context.palette.info.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.droplets, color: context.palette.info, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Hydration Target: ${(plan.waterMl / 1000).toStringAsFixed(1)} Litres water daily',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.palette.info,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Meals Breakdown
        Text(
          'DAILY MEAL BREAKDOWN',
          style: AppTypography.headingSmall.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
          ),
        ),
        const SizedBox(height: 10),

        ...plan.meals.map((meal) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RepsiCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(
                        meal.title,
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.darkText : context.palette.text,
                        ),
                      )),
                      if (meal.calories > 0)
                        Text(
                          '~${meal.calories} kcal',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace',
                            color: context.palette.primaryDark,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  ...meal.items.map((item) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 5),
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${item.food}${item.portion != null ? ' (${item.portion})' : ''}',
                              style: AppTypography.bodySmall.copyWith(
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.darkText : context.palette.text,
                              ),
                            ),
                          ),
                          if (item.protein != null)
                            Text(
                              '${item.protein}g P',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: context.palette.info,
                              ),
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        }),

        AiReportButton(feature: 'diet', answer: dietPlanText(plan.raw)),
        const SizedBox(height: 8),

        if (identical(_savedDiet, plan))
          Row(
            children: [
              Icon(LucideIcons.checkCheck, size: 18, color: context.palette.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  inGym ? l.dietNowFollowing : l.dietSavedDayPlan,
                  style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w700, color: context.palette.text),
                ),
              ),
            ],
          )
        else
          RepsiButton(
            text: inGym ? l.dietUseThisPlan : l.dietSaveDayPlan,
            isLoading: _savingDiet,
            leadingIcon: const Icon(LucideIcons.checkCheck, size: 18),
            onPressed: () => _saveDiet(plan, inGym: inGym),
          ),
      ],
    );
  }

  Widget _buildMacroTile(String label, String value, String sub, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            Text(
              sub,
              style: TextStyle(
                fontSize: 9,
                color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── WORKOUT RESULT ───────────────────────────────────────────────────────

  Widget _buildRoutineResult(BuildContext context, dynamic suggestion, bool isDark) {
    final plan = suggestion.plan;
    if (plan == null) {
      return RepsiCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(LucideIcons.alertTriangle, color: context.palette.warning, size: 36),
            const SizedBox(height: 10),
            Text(suggestion.safetyMessage ?? context.l10n.noPlanForCriteria),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                plan.title,
                style: AppTypography.heading.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: isDark ? AppColors.darkText : context.palette.text,
                ),
              ),
            ),
            const SizedBox(width: 8),
            RepsiBadge(
              label: suggestion.source == 'ai' ? context.l10n.aiTailored : context.l10n.verifiedSplit,
              variant: suggestion.source == 'ai' ? RepsiBadgeVariant.active : RepsiBadgeVariant.info,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          plan.overview,
          style: AppTypography.bodySecondary.copyWith(
            color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(height: 16),

        // Days List
        ...plan.days.asMap().entries.map((entry) {
          final dayIndex = entry.key;
          final day = entry.value;

          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: RepsiCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: context.palette.primarySoft,
                              borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${dayIndex + 1}',
                              style: TextStyle(
                                color: context.palette.primaryDark,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              day.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.headingSmall.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: isDark ? AppColors.darkText : context.palette.text,
                              ),
                            ),
                          ),
                        ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(LucideIcons.playCircle, color: AppColors.primary, size: 24),
                        tooltip: 'Start this workout',
                        onPressed: () {
                          // Convert day exercises to PlannedExercise and launch WorkoutRunnerView
                          final plannedExercises = (day.exercises as List<dynamic>).asMap().entries.map((e) {
                            final idx = e.key;
                            final ex = e.value as AiExercise;
                            final isSuperset = ex.note?.contains('Superset') ?? false;
                            return PlannedExercise(
                              exerciseId: ex.exerciseId.isNotEmpty ? ex.exerciseId : 'ai_$idx',
                              name: ex.name,
                              category: 'strength',
                              sets: ex.sets,
                              reps: ex.reps,
                              restSeconds: ex.restSeconds ?? 60,
                              primaryMuscles: const ['chest', 'arms'],
                              equipment: const ['gym'],
                              instructions: const ['Perform with controlled form and full range of motion.'],
                              notes: ex.note,
                              groupType: isSuperset ? 'superset' : null,
                              groupLabel: ex.note?.contains('Superset A') == true ? 'A' : null,
                            );
                          }).toList();

                          final plannedDay = PlannedDay(
                            index: dayIndex,
                            name: day.name,
                            focus: 'chest',
                            estimatedMinutes: 45,
                            exercises: plannedExercises,
                          );

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WorkoutRunnerView(day: plannedDay),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 10),

                  // Exercises list
                  ...day.exercises.map<Widget>((ex) {
                    final isSuperset = ex.note?.contains('Superset') ?? false;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: isSuperset ? AppColors.accentAmber : AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  ex.name,
                                  style: AppTypography.body.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: isDark ? AppColors.darkText : context.palette.text,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.32),
                                child: Text(
                                '${ex.sets} × ${ex.reps}',
                                textAlign: TextAlign.end,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                                ),
                              ),
                              ),
                            ],
                          ),
                          if (ex.note != null && ex.note!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(left: 14, top: 2),
                              child: Text(
                                ex.note!,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isSuperset
                                      ? AppColors.accentAmber
                                      : (isDark ? AppColors.darkTextSecondary : context.palette.textSecondary),
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        }),
        AiReportButton(
          feature: 'workout',
          answer: [
            plan.title,
            plan.overview,
            for (final day in plan.days as List<AiWorkoutDay>) ...[
              day.name,
              for (final ex in day.exercises)
                '- ${ex.name}: ${ex.sets} × ${ex.reps}${ex.note?.isNotEmpty == true ? ' (${ex.note})' : ''}',
            ],
            for (final t in plan.tips as List<String>) '- $t',
          ].join('\n'),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: AppTypography.headingSmall.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    bool highlight = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RepsiPress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7.5),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? AppColors.darkPrimarySoft : context.palette.primarySoft)
              : (isDark ? AppColors.darkSurfaceElevated : context.palette.surface),
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : highlight
                    ? AppColors.primary.withValues(alpha: 0.5)
                    : (isDark ? AppColors.darkBorder : context.palette.border),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            color: isSelected ? context.palette.primaryDark : (isDark ? AppColors.darkText : context.palette.text),
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildAskCoachTab(
    BuildContext context,
    AiCoachState state,
    AiCoachNotifier notifier,
    bool isDark,
  ) {
    final p = context.palette;
    final quota = state.quotaStatus;
    final res = state.coachResponse;
    final alts = (res?['alternatives'] as List? ?? const []).map((e) => e.toString()).toList();
    final tips = (res?['tips'] as List? ?? const []).map((e) => e.toString()).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (quota != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RepsiCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: _AiCreditsSummary(quota: quota),
            ),
          ),
        _CoachOptions(
          busy: state.isAskingCoach,
          asked: _asked,
          onAsk: (label, mode, {question, exercise}) async {
            HapticFeedback.selectionClick();
            // Whatever the answer, the coach replies: with AI, or with Repsi's own advice.
            await askAiAge(context, ref);
            if (!mounted) return;
            setState(() => _asked = label);
            notifier.askCoach(mode: mode, question: question, exerciseName: exercise, days: 30);
          },
        ),
        if (res != null) ...[
          const SizedBox(height: 14),
          RepsiCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.bot, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_asked ?? 'Coach answer',
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.headingSmall.copyWith(color: p.text)),
                    ),
                    const Spacer(),
                    Chip(label: Text((res['source']?.toString() ?? 'ai').toUpperCase())),
                  ],
                ),
                const SizedBox(height: 10),
                Text(res['answer']?.toString() ?? '', style: AppTypography.bodyMedium.copyWith(color: p.text)),
                if (alts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Recommended Alternatives', style: AppTypography.labelMedium.copyWith(color: p.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [for (final a in alts) Chip(label: Text(a))],
                  ),
                ],
                if (tips.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (final tip in tips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(LucideIcons.check, size: 14, color: AppColors.success),
                          const SizedBox(width: 6),
                          Expanded(child: Text(tip, style: AppTypography.caption.copyWith(color: p.textSecondary))),
                        ],
                      ),
                    ),
                ],
                if (res['notice'] != null) ...[
                  const SizedBox(height: 8),
                  Text(res['notice'].toString(), style: AppTypography.caption.copyWith(color: AppColors.warning)),
                  // Their own key follows the same age rule, so it's no way around it.
                  if (res['source'] == 'fallback' && !const {'minor', 'unknown'}.contains(ref.watch(aiAgeProvider).valueOrNull)) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const AiConnectionView())),
                      icon: const Icon(LucideIcons.plugZap, size: 18),
                      label: const Text('Get real AI answers: connect a free key'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        minimumSize: const Size.fromHeight(44),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 4),
                AiReportButton(
                  feature: 'coach',
                  answer: [
                    if (_asked != null) 'Asked: $_asked',
                    res['answer']?.toString() ?? '',
                    for (final t in [...alts, ...tips]) '- $t',
                  ].join('\n'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// This month's free AI credits ("AI coach questions: 8 of 10 left"), or "unlimited" with your own key.
class _AiCreditsSummary extends StatelessWidget {
  final Map<String, dynamic> quota;
  const _AiCreditsSummary({required this.quota});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final own = (quota['own_connection'] as Map?)?['connected'] == true;
    final credits = (quota['credits'] as List? ?? const []).whereType<Map>().toList();
    final style = AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600);
    if (own || credits.isEmpty) {
      return Row(children: [
        const Icon(LucideIcons.sparkles, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            own
                ? 'Using your own AI key: unlimited answers.'
                : 'AI today: ${quota['person_used'] ?? 0} of ${quota['person_limit'] ?? 5} used',
            style: style,
          ),
        ),
      ]);
    }
    final reset = DateTime.tryParse(quota['credits_reset_at']?.toString() ?? '')?.toLocal();
    final left = credits.fold<num>(0, (a, c) => a + (c['remaining'] as num? ?? 0));
    final total = credits.fold<num>(0, (a, c) => a + (c['limit'] as num? ?? 0));
    // Compact by default: one line with the total left; expand for the per-feature grid.
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        dense: true,
        leading: const Icon(LucideIcons.sparkles, size: 18, color: AppColors.primary),
        title: Text('Your AI allowance', style: style.copyWith(color: p.text, fontSize: 13)),
        subtitle: Text('$left of $total left${reset == null ? '' : ' · resets ${reset.day}/${reset.month}'}',
            style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
        children: [
          LayoutBuilder(builder: (context, box) {
            final w = (box.maxWidth - 10) / 2;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final c in credits)
                SizedBox(
                  width: w,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                    decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${c['label']}', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
                      const SizedBox(height: 2),
                      Text('${c['remaining']} / ${c['limit']}',
                          style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 4,
                          value: ((c['limit'] as num? ?? 0) <= 0)
                              ? 0
                              : ((c['remaining'] as num? ?? 0) / (c['limit'] as num)).clamp(0, 1).toDouble(),
                          backgroundColor: p.border,
                          color: AppColors.primary,
                        ),
                      ),
                    ]),
                  ),
                ),
            ]);
          }),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Questions about your own numbers and repeated questions are free.',
                style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}


typedef _Ask = void Function(String label, String mode, {String? question, String? exercise});

/// Tap-to-ask coaching: no typing, no chat. Each option sends a fixed, well-formed question, so
/// answers stay on topic and cheap (answers about the person's own numbers come from their log).
class _CoachOptions extends StatefulWidget {
  const _CoachOptions({required this.busy, required this.asked, required this.onAsk});
  final bool busy;
  final String? asked;
  final _Ask onAsk;

  @override
  State<_CoachOptions> createState() => _CoachOptionsState();
}

class _CoachOptionsState extends State<_CoachOptions> {
  static const _topics = <(String, IconData, List<String>)>[
    ('Training', LucideIcons.dumbbell, [
      'How do I add weight safely each week?',
      'I am stuck on the same weights. What should I change?',
      'How long should I rest between sets?',
      'How do I warm up before lifting?',
      'How many sets per muscle per week?',
    ]),
    ('Fat loss', LucideIcons.flame, [
      'How do I lose fat without losing muscle?',
      'Is cardio or weights better for fat loss?',
      'How many steps a day should I aim for?',
    ]),
    ('Muscle gain', LucideIcons.bicepsFlexed, [
      'How much protein do I need a day?',
      'What should I eat after a workout?',
      'How do I build bigger arms?',
    ]),
    ('Recovery', LucideIcons.bedDouble, [
      'My muscles are sore. Should I train or rest?',
      'How much sleep do I need to recover?',
      'I missed a week. How do I get back on track?',
    ]),
  ];

  int _topic = 0;
  String? _swap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (_, _, questions) = _topics[_topic];
    final allExercises = {for (final l in exerciseLibrary.values) ...l}.toList()..sort();

    Widget option(String label, VoidCallback onTap, {IconData icon = LucideIcons.messageCircleQuestion}) {
      final active = widget.asked == label;
      return Material(
        color: active ? p.primarySoft : p.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          onTap: widget.busy ? null : onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: active ? AppColors.primary : p.border),
            ),
            child: Row(children: [
              Icon(icon, size: 16, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: AppTypography.bodyMedium.copyWith(color: p.text, fontWeight: FontWeight.w600))),
              if (widget.busy && active)
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              else
                Icon(LucideIcons.chevronRight, size: 16, color: p.textMuted),
            ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RepsiCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Ask your coach', style: AppTypography.headingSmall.copyWith(color: p.text)),
          const SizedBox(height: 4),
          Text('Pick a question. Answers use your goal, equipment and logged workouts.',
              style: AppTypography.caption.copyWith(color: p.textSecondary)),
          const SizedBox(height: 12),
          option('How am I doing this month?', () => widget.onAsk('How am I doing this month?', 'progress_summary'),
              icon: LucideIcons.trendingUp),
          const SizedBox(height: 14),
          SizedBox(
            height: 38,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final (i, (name, icon, _)) in _topics.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(icon, size: 15, color: i == _topic ? AppColors.onPrimary : p.textSecondary),
                    label: Text(name),
                    selected: i == _topic,
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    labelStyle: AppTypography.caption.copyWith(color: i == _topic ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w700),
                    onSelected: (_) => setState(() => _topic = i),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          for (final q in questions) ...[
            option(q, () => widget.onAsk(q, 'general', question: q)),
            const SizedBox(height: 8),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      RepsiCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Swap an exercise', style: AppTypography.headingSmall.copyWith(color: p.text)),
          const SizedBox(height: 4),
          Text('Machine taken or something hurts? Pick the exercise and get safe alternatives.',
              style: AppTypography.caption.copyWith(color: p.textSecondary)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _swap,
                hint: const Text('Choose exercise'),
                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                items: [for (final e in allExercises) DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => _swap = v),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: widget.busy || _swap == null
                  ? null
                  : () => widget.onAsk('Alternatives to $_swap', 'substitution', exercise: _swap),
              child: const Text('Swap'),
            ),
          ]),
        ]),
      ),
    ]);
  }
}
