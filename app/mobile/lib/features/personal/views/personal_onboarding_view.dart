import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../providers/personal_provider.dart';

/// Fitness profile setup for independent users (and editable from Profile).
/// Body weight and height are optional and marked private by default.
class PersonalOnboardingView extends ConsumerStatefulWidget {
  final bool editMode;

  const PersonalOnboardingView({super.key, this.editMode = false});

  @override
  ConsumerState<PersonalOnboardingView> createState() => _PersonalOnboardingViewState();
}

class _PersonalOnboardingViewState extends ConsumerState<PersonalOnboardingView> {
  static const _goals = [
    ('fat_loss', 'Fat Loss'),
    ('muscle_building', 'Muscle Building'),
    ('strength', 'Strength'),
    ('general_fitness', 'General Fitness'),
    ('endurance', 'Endurance'),
    ('flexibility', 'Flexibility'),
    ('maintaining_fitness', 'Maintaining Fitness'),
  ];

  static const _experiences = [
    ('beginner', 'Beginner'),
    ('intermediate', 'Intermediate'),
    ('advanced', 'Advanced'),
  ];

  static const _activities = [
    ('strength', 'Strength'),
    ('running', 'Running'),
    ('walking', 'Walking'),
    ('cycling', 'Cycling'),
    ('swimming', 'Swimming'),
    ('yoga', 'Yoga'),
    ('hiit', 'HIIT'),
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
  final Set<String> _selectedActivities = {'strength'};
  final Set<String> _selectedEquipment = {'bodyweight'};
  final Set<int> _preferredDays = {0, 2, 4};
  int _durationMinutes = 45;
  bool _measurementsPrivate = true;
  bool _saving = false;

  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final existing = ref.read(personalFitnessProvider).profile;
    if (existing != null) {
      _goal = existing['goal']?.toString() ?? _goal;
      _experience = existing['experience']?.toString() ?? _experience;
      final acts = List<String>.from(existing['preferred_activities'] as List? ?? const ['strength']);
      if (acts.isNotEmpty) {
        _selectedActivities
          ..clear()
          ..addAll(acts);
      }
      final eq = List<String>.from(existing['available_equipment'] as List? ?? const ['bodyweight']);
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
      _measurementsPrivate = existing['measurements_private'] != false;
      if (existing['weight_kg'] != null) _weightCtrl.text = '${existing['weight_kg']}';
      if (existing['height_cm'] != null) _heightCtrl.text = '${existing['height_cm']}';
    }
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    super.dispose();
  }

  Future<void> _save({bool skipToHome = false}) async {
    if (skipToHome && !widget.editMode) {
      context.go(RouteNames.userDashboard);
      return;
    }
    setState(() => _saving = true);
    final weight = double.tryParse(_weightCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    final daysCount = _preferredDays.isEmpty ? 3 : _preferredDays.length;
    final ok = await ref.read(personalFitnessProvider.notifier).saveProfile({
      'goal': _goal,
      'experience': _experience,
      'preferred_activities': _selectedActivities.isEmpty ? ['strength'] : _selectedActivities.toList(),
      'available_equipment': _selectedEquipment.isEmpty ? ['bodyweight'] : _selectedEquipment.toList(),
      'preferred_days': _preferredDays.toList()..sort(),
      'workout_days_per_week': daysCount.clamp(1, 7),
      'workout_duration_minutes': _durationMinutes,
      if (weight != null && weight >= 20 && weight <= 350) 'weight_kg': weight,
      if (height != null && height >= 80 && height <= 260) 'height_cm': height,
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        elevation: 0,
        title: Text(widget.editMode ? 'Fitness Profile' : 'Personalize Your Training'),
        actions: [
          if (!widget.editMode)
            TextButton(
              onPressed: _saving ? null : () => _save(skipToHome: true),
              child: const Text('Skip'),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageHorizontalPadding),
          children: [
            Text(
              'Tailor workouts, goals, and AI recommendations to your routine. You can change this anytime.',
              style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Primary Goal', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (key, label) in _goals)
                  ChoiceChip(
                    label: Text(label),
                    selected: _goal == key,
                    selectedColor: AppColors.primary.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _goal = key),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Training Experience', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                for (final (key, label) in _experiences)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Center(child: Text(label, overflow: TextOverflow.ellipsis)),
                        selected: _experience == key,
                        onSelected: (_) => setState(() => _experience = key),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Preferred Activities', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (key, label) in _activities)
                  FilterChip(
                    label: Text(label),
                    selected: _selectedActivities.contains(key),
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedActivities.add(key);
                      } else if (_selectedActivities.length > 1) {
                        _selectedActivities.remove(key);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Available Equipment', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (key, label) in _equipmentList)
                  FilterChip(
                    label: Text(label),
                    selected: _selectedEquipment.contains(key),
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedEquipment.add(key);
                      } else if (_selectedEquipment.length > 1) {
                        _selectedEquipment.remove(key);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Preferred Workout Days', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 6,
              children: [
                for (var i = 0; i < _dayLabels.length; i++)
                  FilterChip(
                    label: Text(_dayLabels[i]),
                    selected: _preferredDays.contains(i),
                    onSelected: (v) => setState(() {
                      if (v) {
                        _preferredDays.add(i);
                      } else if (_preferredDays.length > 1) {
                        _preferredDays.remove(i);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Session Duration', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
                Text('$_durationMinutes min', style: AppTypography.headingSmall.copyWith(color: AppColors.primary)),
              ],
            ),
            Slider(
              value: _durationMinutes.toDouble(),
              min: 15,
              max: 120,
              divisions: 21,
              label: '$_durationMinutes min',
              onChanged: (v) => setState(() => _durationMinutes = v.round()),
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.lock, size: 16, color: p.textSecondary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Optional Body Metrics (Private by Default)',
                          style: AppTypography.labelMedium.copyWith(color: p.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: RepsiTextField(
                          label: 'Weight (kg)',
                          hintText: 'Optional',
                          controller: _weightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: RepsiTextField(
                          label: 'Height (cm)',
                          hintText: 'Optional',
                          controller: _heightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _measurementsPrivate,
                    title: const Text('Keep body measurements private'),
                    subtitle: const Text('Hidden from gym trainers and community views'),
                    onChanged: (v) => setState(() => _measurementsPrivate = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            RepsiButton(
              text: widget.editMode ? 'Save Profile' : 'Start Training',
              isFullWidth: true,
              size: RepsiButtonSize.large,
              isLoading: _saving,
              onPressed: _saving ? null : () => _save(),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
