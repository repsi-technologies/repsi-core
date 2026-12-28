import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/models/workout_models.dart';
import '../../../../shared/widgets/repsi_button.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../../l10n/l10n.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../app/theme/app_spacing.dart';

class WorkoutCompletionView extends StatefulWidget {
  final int durationSeconds;
  final int exercisesCount;
  final int totalSetsCount;
  final double totalVolumeKg;

  const WorkoutCompletionView({
    super.key,
    required this.durationSeconds,
    required this.exercisesCount,
    required this.totalSetsCount,
    required this.totalVolumeKg,
  });

  @override
  State<WorkoutCompletionView> createState() => _WorkoutCompletionViewState();
}

class _WorkoutCompletionViewState extends State<WorkoutCompletionView> {
  WorkoutDifficulty _selectedRating = WorkoutDifficulty.good;
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(context.l10n.workoutSummary, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: context.palette.text)),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12),
        child: Column(
          children: [
            // Success Trophy Icon
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: context.palette.primarySoft,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary, width: 2),
              ),
              child: Icon(Icons.emoji_events_rounded, color: context.palette.primaryDark, size: 40),
            ),
            const SizedBox(height: 14),
            Text(
              context.l10n.workoutComplete,
              style: AppTypography.heading.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: context.palette.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.workoutRecorded,
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(color: context.palette.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 20),

            // Streak Extended Banner: 🔥 +1 workout streak (Streak extended to 5 days!)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.palette.warningSoft,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: Border.all(color: context.palette.warningSoft),
              ),
              child: Row(
                children: [
                  const Text('🔥', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.streakPlusOne,
                          style: TextStyle(
                            color: context.palette.warning,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          context.l10n.streakFive,
                          style: TextStyle(color: context.palette.warning, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 4 Stats Grid: 412 kcal · 47 min · 6 exercises · 4,250 kg
            Row(
              children: [
                _buildStatBox(context.l10n.activeBurn, '🔥 412 kcal', Icons.local_fire_department_rounded, context.palette.error),
                const SizedBox(width: 12),
                _buildStatBox(context.l10n.duration, '⏱ 47 min', Icons.timer_outlined, context.palette.info),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildStatBox(context.l10n.exercises, '🏋️ 6 done', Icons.fitness_center_rounded, context.palette.primaryDark),
                const SizedBox(width: 12),
                _buildStatBox(context.l10n.totalVolume, '4,250 kg', Icons.bar_chart_rounded, AppColors.accentViolet),
              ],
            ),
            const SizedBox(height: 16),

            // New PR Card
            RepsiCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: context.palette.warningSoft,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                    ),
                    child: Icon(Icons.workspace_premium_rounded, color: context.palette.warning, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.newPersonalRecord,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: context.palette.warning),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Bench Press: 60 kg × 10 reps (Set 4)',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: context.palette.text),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Effort / Difficulty Selection
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                context.l10n.howDidItFeel,
                style: AppTypography.caption.copyWith(fontWeight: FontWeight.w700, fontSize: 13, color: context.palette.text),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: WorkoutDifficulty.values.map((rating) {
                final isSelected = _selectedRating == rating;
                return ChoiceChip(
                  label: Text(rating.name.toUpperCase()),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedRating = rating),
                  selectedColor: AppColors.primary,
                  backgroundColor: context.palette.surfaceSubtle,
                  labelStyle: TextStyle(
                    color: isSelected ? AppColors.onPrimary : context.palette.textSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            // Save Workout Button
            RepsiButton(
              text: context.l10n.saveAndReturn,
              leadingIcon: const Icon(Icons.check_circle_outline_rounded, size: 20),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(context.l10n.workoutSavedSynced),
                  ),
                );
                Navigator.pop(context);
              },
              isFullWidth: true,
              size: RepsiButtonSize.large,
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBox(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: RepsiCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 16),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: context.palette.textSecondary, fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: context.palette.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
