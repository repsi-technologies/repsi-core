import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/personal_provider.dart';
import 'join_gym_sheet.dart';

/// Personalized fitness profile setup for independent users (editable from Profile).
/// Optional fields can be skipped; body stats are private by default.
class PersonalOnboardingView extends ConsumerStatefulWidget {
  final bool editMode;

  const PersonalOnboardingView({super.key, this.editMode = false});

  @override
  ConsumerState<PersonalOnboardingView> createState() => _PersonalOnboardingViewState();
}

class _PersonalOnboardingViewState extends ConsumerState<PersonalOnboardingView> {
  static const _goals = [
    ('fat_loss', 'Fat Loss'),
    ('muscle_gain', 'Muscle Gain'),
    ('strength', 'Strength'),
    ('general_fitness', 'General Fitness'),
    ('endurance', 'Endurance'),
    ('weight_maintenance', 'Weight Maintenance'),
    ('flexibility', 'Flexibility'),
    ('healthy_lifestyle', 'Healthy Lifestyle'),
  ];

  static const _experiences = [
    ('beginner', 'Beginner'),
    ('intermediate', 'Intermediate'),
    ('advanced', 'Advanced'),
  ];

  static const _activityLevels = [
    ('sedentary', 'Sedentary'),
    ('lightly_active', 'Lightly Active'),
    ('moderately_active', 'Moderately Active'),
    ('very_active', 'Very Active'),
    ('extra_active', 'Athlete'),
  ];

  static const _genders = [
    ('male', 'Male'),
    ('female', 'Female'),
    ('other', 'Other'),
    ('prefer_not_to_say', 'Prefer not to say'),
  ];

  static const _activities = [
    ('strength', 'Gym / Strength'),
    ('walking', 'Walking'),
    ('running', 'Running'),
    ('cycling', 'Cycling'),
    ('yoga', 'Yoga'),
    ('hiit', 'HIIT'),
    ('swimming', 'Swimming'),
    ('sports', 'Sports'),
  ];

  static const _equipmentList = [
    ('bodyweight', 'Bodyweight'),
    ('dumbbells', 'Dumbbells'),
    ('barbell', 'Barbell'),
    ('kettlebell', 'Kettlebell'),
    ('resistance_bands', 'Bands'),
    ('pull_up_bar', 'Pull-up Bar'),
    ('full_gym', 'Full Gym'),
  ];

  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String _goal = 'general_fitness';
  String _experience = 'beginner';
  String _activityLevel = 'moderately_active';
  String? _gender;
  final Set<String> _selectedActivities = {'strength', 'walking'};
  final Set<String> _selectedEquipment = {'bodyweight'};
  final Set<int> _preferredDays = {0, 2, 4};
  int _durationMinutes = 45;
  int _stepGoal = 10000;
  int _waterGoalMl = 2500;
  bool _measurementsPrivate = true;
  bool _saving = false;

  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    final existing = ref.read(personalFitnessProvider).profile;
    _nameCtrl.text = (existing?['display_name']?.toString().isNotEmpty == true)
        ? existing!['display_name'].toString()
        : (user?.fullName ?? '');

    if (existing != null && existing.isNotEmpty) {
      _goal = existing['goal']?.toString() ?? _goal;
      _experience = existing['experience']?.toString() ?? _experience;
      _activityLevel = existing['activity_level']?.toString() ?? _activityLevel;
      _gender = existing['gender']?.toString();
      if (existing['age'] != null) _ageCtrl.text = '${existing['age']}';
      final acts = List<String>.from(existing['preferred_activities'] as List? ?? const []);
      if (acts.isNotEmpty) {
        _selectedActivities
          ..clear()
          ..addAll(acts);
      }
      final eq = List<String>.from(existing['available_equipment'] as List? ?? const []);
      if (eq.isNotEmpty) {
        _selectedEquipment
          ..clear()
          ..addAll(eq);
      }
      final days = (existing['preferred_days'] as List? ?? const [0, 2, 4]).map((e) => (e as num).toInt()).toSet();
      if (days.isNotEmpty) {
        _preferredDays
          ..clear()
          ..addAll(days);
      }
      _durationMinutes = (existing['workout_duration_minutes'] as num?)?.toInt() ?? 45;
      _stepGoal = (existing['daily_step_goal'] as num?)?.toInt() ?? 10000;
      _waterGoalMl = (existing['daily_water_goal_ml'] as num?)?.toInt() ?? 2500;
      _measurementsPrivate = existing['measurements_private'] != false;
      if (existing['weight_kg'] != null) _weightCtrl.text = '${existing['weight_kg']}';
      if (existing['height_cm'] != null) _heightCtrl.text = '${existing['height_cm']}';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    super.dispose();
  }

  int? _previewCalories() {
    final age = int.tryParse(_ageCtrl.text.trim());
    final weight = double.tryParse(_weightCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    if (age == null || weight == null || height == null) return null;
    if (age < 13 || weight < 20 || height < 80) return null;
    final base = (10 * weight) + (6.25 * height) - (5 * age);
    final bmr = _gender == 'male' ? base + 5 : (_gender == 'female' ? base - 161 : base - 78);
    final mult = switch (_activityLevel) {
      'sedentary' => 1.2,
      'lightly_active' => 1.375,
      'very_active' => 1.725,
      'extra_active' => 1.9,
      _ => 1.55,
    };
    final delta = switch (_goal) {
      'fat_loss' => -450,
      'muscle_gain' || 'muscle_building' => 250,
      'strength' || 'endurance' => 150,
      _ => 0,
    };
    return (bmr * mult + delta).round().clamp(1200, 5000);
  }

  Future<void> _ensureIndependentActivated() async {
    final user = ref.read(authProvider).user;
    // Anyone without a gym who isn't in personal mode yet (a fresh account picking "Individual").
    if (user != null &&
        user.fitnessMode != 'independent' &&
        (user.workspaceId ?? '').isEmpty &&
        !user.isSuperadmin) {
      await ref.read(authProvider.notifier).activateIndependentMode();
    }
  }

  Future<void> _save({bool skipToHome = false}) async {
    setState(() => _saving = true);
    await _ensureIndependentActivated();
    if (skipToHome && !widget.editMode) {
      await ref.read(personalFitnessProvider.notifier).saveProfile({
        'display_name': _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : null,
        'goal': _goal,
        'experience': _experience,
        'activity_level': _activityLevel,
        'preferred_activities': _selectedActivities.toList(),
        'available_equipment': _selectedEquipment.toList(),
        'preferred_days': _preferredDays.toList()..sort(),
        'workout_days_per_week': (_preferredDays.isEmpty ? 3 : _preferredDays.length).clamp(1, 7),
        'workout_duration_minutes': _durationMinutes,
        'daily_step_goal': _stepGoal,
        'daily_water_goal_ml': _waterGoalMl,
        'onboarding_completed': true,
        'measurements_private': _measurementsPrivate,
      });
      if (!mounted) return;
      setState(() => _saving = false);
      context.go(RouteNames.userDashboard);
      return;
    }

    final age = int.tryParse(_ageCtrl.text.trim());
    final weight = double.tryParse(_weightCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    final previewCal = _previewCalories();
    final daysCount = _preferredDays.isEmpty ? 3 : _preferredDays.length;

    final ok = await ref.read(personalFitnessProvider.notifier).saveProfile({
      if (_nameCtrl.text.trim().isNotEmpty) 'display_name': _nameCtrl.text.trim(),
      if (age != null && age >= 13 && age <= 110) 'age': age,
      if (_gender != null) 'gender': _gender,
      'activity_level': _activityLevel,
      'goal': _goal,
      'experience': _experience,
      'preferred_activities': _selectedActivities.isEmpty ? ['strength'] : _selectedActivities.toList(),
      'available_equipment': _selectedEquipment.isEmpty ? ['bodyweight'] : _selectedEquipment.toList(),
      'preferred_days': _preferredDays.toList()..sort(),
      'workout_days_per_week': daysCount.clamp(1, 7),
      'workout_duration_minutes': _durationMinutes,
      if (weight != null && weight >= 20 && weight <= 350) 'weight_kg': weight,
      if (height != null && height >= 80 && height <= 260) 'height_cm': height,
      'daily_step_goal': _stepGoal,
      'daily_water_goal_ml': _waterGoalMl,
      if (previewCal != null) 'daily_calorie_goal': previewCal,
      'onboarding_completed': true,
      'measurements_private': _measurementsPrivate,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save profile right now. Try again.')),
      );
      return;
    }
    if (widget.editMode) {
      Navigator.of(context).pop(true);
    } else {
      context.go(RouteNames.userDashboard);
    }
  }

  /// First-run setup is split into short steps; editing later shows everything on one page.
  int _stepIndex = 0;
  static const _stepTitles = ['About you', 'Your goal', 'Experience', 'Preferences'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final previewCal = _previewCalories();

    final aboutYou = <Widget>[
            const _StepImage(asset: 'assets/images/goals/general_fitness.jpg', caption: 'Built around you'),
            const SizedBox(height: 18),
            RepsiTextField(
              label: 'Display Name (Optional)',
              hintText: 'How should we greet you?',
              controller: _nameCtrl,
              prefixIcon: Icon(LucideIcons.user, size: 18, color: p.textMuted),
            ),
            const SizedBox(height: 18),
            RepsiCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.lock, size: 16, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Body Metrics (Optional & Private)',
                          style: AppTypography.labelLarge.copyWith(color: p.text),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Used to estimate daily calories (Mifflin-St Jeor), track your progress and check your age before AI is used.',
                    style: AppTypography.caption.copyWith(color: p.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: RepsiTextField(
                          label: 'Age',
                          hintText: 'e.g. 26',
                          controller: _ageCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Same label-above layout as the text fields beside it.
                            Text('Gender', style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600)),
                            const SizedBox(height: AppSpacing.sm),
                            DropdownButtonFormField<String>(
                              initialValue: _gender,
                              isExpanded: true,
                              hint: Text('Select', style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
                              decoration: InputDecoration(fillColor: p.surface),
                              items: [for (final g in _genders) DropdownMenuItem(value: g.$1, child: Text(g.$2))],
                              onChanged: (v) => setState(() => _gender = v),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: RepsiTextField(
                          label: 'Weight (kg)',
                          hintText: 'e.g. 70',
                          controller: _weightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: RepsiTextField(
                          label: 'Height (cm)',
                          hintText: 'e.g. 172',
                          controller: _heightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  if (previewCal != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.flame, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Estimated daily target: $previewCal kcal/day (general fitness estimate, not medical advice)',
                              style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  // Not a SwitchListTile: its ink would paint under this card's background.
                  MergeSemantics(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('Keep body measurements private', style: AppTypography.bodySmall.copyWith(color: p.text)),
                        ),
                        Switch.adaptive(
                          value: _measurementsPrivate,
                          onChanged: (v) => setState(() => _measurementsPrivate = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    ];
    final goal = <Widget>[
            _StepImage(asset: _goalImage(_goal), caption: _goals.firstWhere((g) => g.$1 == _goal, orElse: () => _goals.first).$2),
            const SizedBox(height: 18),
            Text('Primary Fitness Goal', style: AppTypography.labelLarge.copyWith(color: p.text)),
            const SizedBox(height: 10),
            LayoutBuilder(builder: (context, c) {
              final w = (c.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final g in _goals)
                    SizedBox(
                      width: w,
                      child: _OptionTile(
                        icon: _goalIcon(g.$1),
                        title: g.$2,
                        selected: _goal == g.$1,
                        onTap: () => setState(() => _goal = g.$1),
                      ),
                    ),
                ],
              );
            }),
            const SizedBox(height: 22),
            Text('Activity Level', style: AppTypography.labelLarge.copyWith(color: p.text)),
            const SizedBox(height: 10),
            for (final lvl in _activityLevels) ...[
              _OptionTile(
                icon: _activityIcon(lvl.$1),
                title: lvl.$2,
                subtitle: _activityHint(lvl.$1),
                selected: _activityLevel == lvl.$1,
                onTap: () => setState(() => _activityLevel = lvl.$1),
              ),
              const SizedBox(height: 8),
            ],
    ];
    final experience = <Widget>[
            const _StepImage(asset: 'assets/images/goals/strength.jpg', caption: 'Train at your level'),
            const SizedBox(height: 18),
            Text('Experience Level', style: AppTypography.labelLarge.copyWith(color: p.text)),
            const SizedBox(height: 10),
            for (final e in _experiences) ...[
              _OptionTile(
                icon: switch (e.$1) {
                  'beginner' => LucideIcons.sprout,
                  'intermediate' => LucideIcons.dumbbell,
                  _ => LucideIcons.trophy,
                },
                title: e.$2,
                subtitle: switch (e.$1) {
                  'beginner' => 'New to training or coming back after a break',
                  'intermediate' => 'Training regularly for 6+ months',
                  _ => 'Years of consistent, structured training',
                },
                selected: _experience == e.$1,
                onTap: () => setState(() => _experience = e.$1),
              ),
              const SizedBox(height: 8),
            ],
    ];
    final preferences = <Widget>[
            const _StepImage(asset: 'assets/images/goals/endurance.jpg', caption: 'Workouts you enjoy'),
            const SizedBox(height: 18),
            Text('Preferred Workouts & Activities', style: AppTypography.labelLarge.copyWith(color: p.text)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in _activities)
                  FilterChip(
                    label: Text(a.$2),
                    selected: _selectedActivities.contains(a.$1),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _selectedActivities.add(a.$1);
                      } else if (_selectedActivities.length > 1) {
                        _selectedActivities.remove(a.$1);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Available Equipment', style: AppTypography.labelLarge.copyWith(color: p.text)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final eq in _equipmentList)
                  FilterChip(
                    label: Text(eq.$2),
                    selected: _selectedEquipment.contains(eq.$1),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _selectedEquipment.add(eq.$1);
                      } else if (_selectedEquipment.length > 1) {
                        _selectedEquipment.remove(eq.$1);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Preferred Workout Days', style: AppTypography.labelLarge.copyWith(color: p.text)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (var idx = 0; idx < _dayLabels.length; idx++)
                  FilterChip(
                    label: Text(_dayLabels[idx]),
                    selected: _preferredDays.contains(idx),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _preferredDays.add(idx);
                      } else if (_preferredDays.length > 1) {
                        _preferredDays.remove(idx);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Daily Step Goal: $_stepGoal steps', style: AppTypography.labelLarge.copyWith(color: p.text)),
            Slider(
              value: _stepGoal.toDouble(),
              min: 3000,
              max: 20000,
              divisions: 17,
              label: '$_stepGoal steps',
              onChanged: (v) => setState(() => _stepGoal = (v / 1000).round() * 1000),
            ),
            Text('Session Duration: $_durationMinutes min', style: AppTypography.labelLarge.copyWith(color: p.text)),
            Slider(
              value: _durationMinutes.toDouble(),
              min: 15,
              max: 120,
              divisions: 7,
              label: '$_durationMinutes min',
              onChanged: (v) => setState(() => _durationMinutes = v.round()),
            ),
    ];

    if (widget.editMode) {
      return Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          backgroundColor: p.background,
          elevation: 0,
          title: Text('Fitness Profile', style: AppTypography.headingMedium.copyWith(color: p.text)),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 32),
                children: [
                  ...aboutYou,
                  const SizedBox(height: 18),
                  ...goal,
                  const SizedBox(height: 18),
                  ...experience,
                  const SizedBox(height: 18),
                  ...preferences,
                  const SizedBox(height: 22),
                  RepsiButton(
                    text: 'Save Profile',
                    isLoading: _saving,
                    isFullWidth: true,
                    size: RepsiButtonSize.large,
                    onPressed: _saving ? null : () => _save(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final steps = [aboutYou, goal, experience, preferences];
    final subtitles = [
      'Optional. Used to estimate your daily calories, track your progress and check your age before AI is used.',
      'What do you want Repsi to help you with?',
      'So workouts start at the right level.',
      'At home, at a gym or both: pick what you enjoy and what you have.',
    ];
    final last = _stepIndex == steps.length - 1;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return PopScope(
      canPop: _stepIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _stepIndex--);
      },
      child: Scaffold(
        backgroundColor: p.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 12, 8, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Step ${_stepIndex + 1} of ${steps.length} · ${_stepTitles[_stepIndex]}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(color: p.textSecondary),
                          ),
                        ),
                        TextButton(
                          onPressed: _saving ? null : () => _save(skipToHome: true),
                          child: const Text('Skip for now'),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontalPadding),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: (_stepIndex + 1) / steps.length),
                        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
                        builder: (context, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 4,
                          backgroundColor: p.border,
                          valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
                      child: ListView(
                        key: ValueKey(_stepIndex),
                        padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 24, AppSpacing.pageHorizontalPadding, 24),
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              _stepIndex == 0 ? 'Let\'s personalise Repsi' : _stepTitles[_stepIndex],
                              style: AppTypography.display.copyWith(fontSize: 28, letterSpacing: -0.6, color: p.text),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(subtitles[_stepIndex], style: AppTypography.body.copyWith(color: p.textSecondary)),
                          const SizedBox(height: 24),
                          ...steps[_stepIndex],
                          if (_stepIndex == 0) ...[
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const JoinGymView())),
                              child: const Text('Have an invite code? Join your gym or studio instead'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 16),
                    child: Row(
                      children: [
                        if (_stepIndex > 0) ...[
                          RepsiButton(
                            text: 'Back',
                            variant: RepsiButtonVariant.outline,
                            size: RepsiButtonSize.large,
                            onPressed: _saving ? null : () => setState(() => _stepIndex--),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: RepsiButton(
                            text: last ? 'Save & start training' : 'Continue',
                            isLoading: _saving,
                            isFullWidth: true,
                            size: RepsiButtonSize.large,
                            onPressed: _saving ? null : (last ? () => _save() : () => setState(() => _stepIndex++)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


String _goalImage(String goal) => switch (goal) {
      'fat_loss' => 'assets/images/goals/fat_loss.jpg',
      'muscle_gain' => 'assets/images/goals/muscle_gain.jpg',
      'strength' => 'assets/images/goals/strength.jpg',
      'endurance' => 'assets/images/goals/endurance.jpg',
      'flexibility' => 'assets/images/goals/mobility.jpg',
      _ => 'assets/images/goals/general_fitness.jpg',
    };

IconData _goalIcon(String goal) => switch (goal) {
      'fat_loss' => LucideIcons.flame,
      'muscle_gain' => LucideIcons.dumbbell,
      'strength' => LucideIcons.weight,
      'endurance' => LucideIcons.footprints,
      'weight_maintenance' => LucideIcons.scale,
      'flexibility' => LucideIcons.personStanding,
      'healthy_lifestyle' => LucideIcons.heartPulse,
      _ => LucideIcons.activity,
    };

IconData _activityIcon(String level) => switch (level) {
      'sedentary' => LucideIcons.armchair,
      'lightly_active' => LucideIcons.footprints,
      'moderately_active' => LucideIcons.bike,
      'very_active' => LucideIcons.zap,
      _ => LucideIcons.trophy,
    };

String _activityHint(String level) => switch (level) {
      'sedentary' => 'Mostly sitting, little exercise',
      'lightly_active' => 'Light exercise 1-3 days a week',
      'moderately_active' => 'Exercise 3-5 days a week',
      'very_active' => 'Hard exercise 6-7 days a week',
      _ => 'Training twice a day or a physical job',
    };

/// Photo banner at the top of an onboarding step, darkened at the bottom for the caption.
class _StepImage extends StatelessWidget {
  final String asset;
  final String caption;
  const _StepImage({required this.asset, required this.caption});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: SizedBox(
        height: 132,
        child: Stack(fit: StackFit.expand, children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            // The default switcher layout centres its child at natural size; fill the banner.
            layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
            child: Image.asset(asset,
                width: double.infinity,
                height: double.infinity,
                key: ValueKey(asset),
                fit: BoxFit.cover,
                cacheWidth: 900,
                errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.ink)),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withValues(alpha: 0.05), Colors.black.withValues(alpha: 0.75)],
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 12,
            right: 16,
            child: Row(children: [
              Container(width: 4, height: 18, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              Expanded(
                child: Text(caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLarge.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A selectable card: orange icon, title, optional hint; orange border and check when selected.
class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _OptionTile({required this.icon, required this.title, required this.selected, required this.onTap, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.primarySoft : p.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: selected ? AppColors.primary : p.border, width: selected ? 1.6 : 1),
            ),
            child: Row(children: [
              Icon(icon, size: 20, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                  if (subtitle != null)
                    Text(subtitle!, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                ]),
              ),
              if (selected) ...[
                const SizedBox(width: 6),
                const Icon(LucideIcons.circleCheck, size: 18, color: AppColors.primary),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
