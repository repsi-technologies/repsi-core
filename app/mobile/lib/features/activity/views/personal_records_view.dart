import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../providers/activity_providers.dart';
import '../widgets/activity_format.dart';
import '../widgets/activity_stats.dart';
import 'activity_detail_view.dart';

String recordValue(Map<String, dynamic> r) =>
    r['unit'] == 'meters' ? '${formatKm(r['value'] as num)} km' : formatClock(r['value'] as num);

String recordLabel(String key) => key == 'longest' ? 'Longest' : effortLabel(key);

/// Best times and longest distances per sport, from GPS-recorded activities only.
class PersonalRecordsView extends ConsumerWidget {
  const PersonalRecordsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final records = ref.watch(personalRecordsProvider);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text('Personal records', style: AppTypography.heading.copyWith(color: palette.text)),
      ),
      body: records.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: TextButton(onPressed: () => ref.invalidate(personalRecordsProvider), child: const Text('Could not load records. Try again')),
        ),
        data: (sports) {
          if (sports.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(LucideIcons.medal, size: 44, color: palette.textMuted),
                const SizedBox(height: 12),
                Text('No records yet', style: AppTypography.sectionHeading.copyWith(color: palette.text)),
                const SizedBox(height: 6),
                Text('Record a run, ride or walk with GPS. Your fastest 1 km, 5 km and more appear here automatically.',
                    textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: palette.textSecondary)),
              ]),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              for (final sport in const ['running', 'cycling', 'walking', 'hiking'])
                if (sports[sport] != null) ...[
                  SectionTitle(switch (sport) { 'running' => 'Running', 'cycling' => 'Cycling', 'walking' => 'Walking', _ => 'Hiking' }),
                  for (final r in (sports[sport] as List).cast<Map>()) _RecordRow(record: Map<String, dynamic>.from(r)),
                ],
              const SizedBox(height: 16),
              Text('Only activities recorded with GPS count. Indoor and typed-in activities never set records.',
                  style: AppTypography.caption.copyWith(color: palette.textMuted)),
            ],
          );
        },
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.record});
  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final r = record;
    final when = DateTime.tryParse(r['achieved_at']?.toString() ?? '')?.toLocal();
    final improvements = (r['history'] as List).length - 1;
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ActivityDetailLoader(activityId: r['activity_id'].toString()))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          SizedBox(
            width: 110,
            child: Text(recordLabel(r['key'] as String), style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: palette.text)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(recordValue(r),
                  style: AppTypography.body.copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.primary, fontFeatures: const [FontFeature.tabularFigures()])),
              Text(
                [
                  if (when != null) MaterialLocalizations.of(context).formatMediumDate(when),
                  if (improvements > 0) 'improved $improvements×',
                ].join(' · '),
                style: AppTypography.caption.copyWith(color: palette.textMuted),
              ),
            ]),
          ),
          Icon(Icons.chevron_right, color: palette.textMuted),
        ]),
      ),
    );
  }
}

/// Opens an activity by id (records and notifications only know the id).
class ActivityDetailLoader extends ConsumerWidget {
  const ActivityDetailLoader({super.key, required this.activityId});
  final String activityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(activityByIdProvider(activityId));
    return a.when(
      data: (data) => ActivityDetailView(activity: data),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('This activity is no longer available.', style: AppTypography.body)),
      ),
    );
  }
}
