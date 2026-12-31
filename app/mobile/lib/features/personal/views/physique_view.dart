import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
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
import '../providers/physique_provider.dart';

String _message(Object e) => e is ApiError ? e.message : 'Something went wrong. Please try again.';
String _kg(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
String _day(String iso, [String pattern = 'd MMM']) => DateFormat(pattern).format(DateTime.parse(iso));
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Six-pack in 12 months": whether it is working, this week, the plan and private photos.
class PhysiqueView extends ConsumerStatefulWidget {
  const PhysiqueView({super.key});

  @override
  ConsumerState<PhysiqueView> createState() => _PhysiqueViewState();
}

class _PhysiqueViewState extends ConsumerState<PhysiqueView> {
  bool _busy = false;

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Runs a change, then reloads everything it could have moved.
  Future<bool> _do(Future<void> Function(PersonalRepository repo) change, {String? done}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await change(ref.read(personalRepositoryProvider));
      ref.invalidate(physiqueProvider);
      if (mounted && done != null) _say(done);
      return true;
    } catch (e) {
      if (mounted) _say(_message(e));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _measure(String metric) async {
    final value = await showDialog<double>(context: context, builder: (_) => _MeasureDialog(metric: metric));
    if (value == null) return;
    await _do(
      (repo) => repo.addMeasurement({'metric': metric, 'value': value, 'unit': metric == 'waist' ? 'cm' : 'kg'}),
      done: metric == 'waist' ? 'Waist saved.' : 'Weight saved.',
    );
  }

  Future<void> _applyCalories(int kcal) async {
    if (await _do((repo) => repo.applyPhysiqueCalories(), done: 'Your daily goal is now $kcal kcal.')) {
      ref.read(personalFitnessProvider.notifier).refreshAll();
    }
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Only you can see these photos. They are never shared or read by AI, and are deleted with your account.',
              style: AppTypography.bodySmall.copyWith(color: ctx.palette.textSecondary),
            ),
          ),
          ListTile(leading: const Icon(LucideIcons.camera), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
          ListTile(leading: const Icon(LucideIcons.image), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return;
    final Uint8List? bytes;
    try {
      bytes = await ref.read(progressPhotoPickerProvider)(source);
    } catch (_) {
      if (mounted) _say('Could not open your camera or photos. Check the permission in your phone settings.');
      return;
    }
    if (bytes == null) return;
    final picked = bytes;
    await _do((repo) => repo.addProgressPhoto(picked), done: 'Photo saved. Only you can see it.');
  }

  Future<void> _openPhoto(Map<String, dynamic> photo) async {
    final delete = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _PhotoPage(photo: photo)));
    if (delete == true) await _do((repo) => repo.deleteProgressPhoto(photo['id'] as String), done: 'Photo deleted.');
  }

  Future<void> _editDay(Map<String, dynamic> data, Map<String, dynamic> day) async {
    final changed = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DaySheet(day: day),
    );
    if (changed == null) return;
    final week = [
      for (final d in (data['week_plan'] as List).cast<Map>())
        if (d['weekday'] == day['weekday']) changed else Map<String, dynamic>.from(d),
    ];
    await _do((repo) => repo.savePhysiqueWeek(week));
  }

  Future<void> _end() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End this goal?'),
        content: const Text('Your weigh-ins, workouts and photos stay. You can start a new goal any time.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep going')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('End goal')),
        ],
      ),
    );
    if (ok == true) await _do((repo) => repo.endPhysiqueGoal());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(physiqueProvider);
    final data = state.valueOrNull;
    final goal = data?['goal'] as Map?;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text('Six-pack goal', style: AppTypography.heading.copyWith(color: p.text)),
        actions: [
          if (goal != null)
            PopupMenuButton<String>(
              tooltip: 'Goal options',
              onSelected: (v) => v == 'end'
                  ? _end()
                  : Navigator.of(context).push(MaterialPageRoute(builder: (_) => _EditGoalPage(data: data!))).then((_) => ref.invalidate(physiqueProvider)),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Change goal')),
                PopupMenuItem(value: 'end', child: Text('End goal')),
              ],
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: data == null
              ? state.hasError
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Padding(padding: const EdgeInsets.all(20), child: Text(_message(state.error!), textAlign: TextAlign.center)),
                        TextButton(onPressed: () => ref.invalidate(physiqueProvider), child: const Text('Try again')),
                      ]),
                    )
                  : const Center(child: CircularProgressIndicator())
              : goal == null
                  ? PhysiqueSetup(data: data)
                  : RefreshIndicator(
                      onRefresh: () => ref.refresh(physiqueProvider.future),
                      child: _content(context, data, Map<String, dynamic>.from(goal)),
                    ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Map<String, dynamic> d, Map<String, dynamic> goal) {
    final p = context.palette;
    final week = Map<String, dynamic>.from(d['week'] as Map);
    final photos = [for (final x in d['photos'] as List) Map<String, dynamic>.from(x as Map)];
    final warnings = (d['week_warnings'] as List).cast<String>();
    final today = DateTime.now().weekday;
    const gap = SizedBox(height: 12);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 4, AppSpacing.pageHorizontalPadding, 32),
      children: [
        DashCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text('${goal['weeks_left']} weeks to go', style: AppTypography.heading.copyWith(color: p.text)),
              ),
              Text(_day(goal['target_date'] as String, 'd MMM yyyy'), style: AppTypography.caption.copyWith(color: p.textSecondary)),
            ]),
            const SizedBox(height: 10),
            DashBar(value: (goal['progress'] as num).toDouble(), height: 8),
          ]),
        ),
        gap,
        _VerdictCard(verdict: Map<String, dynamic>.from(d['verdict'] as Map), busy: _busy, onApply: _applyCalories),
        gap,
        DashCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('This week', style: AppTypography.labelLarge.copyWith(color: p.text)),
            _Count('Runs', (week['runs'] as num).toInt(), (goal['runs_per_week'] as num).toInt()),
            _Count('Lifting', (week['lifts'] as num).toInt(), (goal['lifts_per_week'] as num).toInt()),
            _Count('Days with ${week['protein_target_g']} g protein', (week['protein_days'] as num).toInt(), 7),
          ]),
        ),
        gap,
        TrendCard(data: d, onLog: _busy ? null : _measure),
        const SizedBox(height: 20),
        DashSectionHeader('Weekly plan'),
        const SizedBox(height: 8),
        DashCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            for (final raw in (d['week_plan'] as List).cast<Map>())
              () {
                final day = Map<String, dynamic>.from(raw);
                final isToday = day['weekday'] == today;
                return InkWell(
                  onTap: _busy ? null : () => _editDay(d, day),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(children: [
                      SizedBox(
                        width: 48,
                        child: Text(_weekdays[(day['weekday'] as int) - 1],
                            style: AppTypography.labelMedium.copyWith(color: isToday ? p.primaryDark : p.textSecondary, fontWeight: isToday ? FontWeight.w800 : null)),
                      ),
                      Expanded(
                        child: Text(describeDay(day),
                            style: AppTypography.body.copyWith(
                                color: describeDay(day) == 'Rest day' ? p.textMuted : p.text, fontWeight: isToday ? FontWeight.w700 : null)),
                      ),
                      Icon(LucideIcons.pencil, size: 15, color: p.textMuted, semanticLabel: 'Change'),
                    ]),
                  ),
                );
              }(),
          ]),
        ),
        for (final w in warnings)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(LucideIcons.triangleAlert, size: 16, color: p.warning),
              const SizedBox(width: 8),
              Expanded(child: Text(w, style: AppTypography.bodySmall.copyWith(color: p.text))),
            ]),
          ),
        const SizedBox(height: 20),
        DashSectionHeader('Progress photos', action: 'Add photo', onAction: _busy ? null : _addPhoto),
        const SizedBox(height: 4),
        Text(
          photos.isEmpty
              ? 'Take one a month in the same place and light. Only you can see them.'
              : d['photo_due'] == true
                  ? 'Time for this month\'s photo. Same place, same light.'
                  : 'Only you can see these.',
          style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: 10),
        if (photos.length >= 2) ...[
          Row(children: [
            Expanded(child: _PhotoTile(photo: photos.first, label: 'First', onTap: () => _openPhoto(photos.first))),
            const SizedBox(width: 10),
            Expanded(child: _PhotoTile(photo: photos.last, label: 'Latest', onTap: () => _openPhoto(photos.last))),
          ]),
          if (photos.length > 2) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 126 + MediaQuery.textScalerOf(context).scale(20),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length - 2,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => SizedBox(width: 90, child: _PhotoTile(photo: photos[i + 1], onTap: () => _openPhoto(photos[i + 1]))),
              ),
            ),
          ],
        ] else if (photos.length == 1)
          Align(alignment: Alignment.centerLeft, child: SizedBox(width: 170, child: _PhotoTile(photo: photos.first, label: 'First', onTap: () => _openPhoto(photos.first)))),
        const SizedBox(height: 20),
        Text('This is a guide from your own numbers, not medical advice. How soon abs show is different for everyone.',
            style: AppTypography.caption.copyWith(color: p.textMuted)),
      ],
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.verdict, required this.busy, required this.onApply});
  final Map<String, dynamic> verdict;
  final bool busy;
  final ValueChanged<int> onApply;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icon, color) = switch (verdict['status']) {
      'on_track' || 'reached' => (LucideIcons.circleCheck, p.success),
      'too_fast' || 'too_light' || 'gaining' || 'stalled' => (LucideIcons.triangleAlert, p.warning),
      'slow' => (LucideIcons.hourglass, p.textSecondary),
      _ => (LucideIcons.scale, p.textSecondary),
    };
    final kcal = (verdict['suggested_calories'] as num?)?.toInt();
    return DashCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, color: color, size: 22)),
          const SizedBox(width: 10),
          Expanded(child: Text(verdict['title'] as String, style: AppTypography.heading.copyWith(fontSize: 20, color: p.text))),
        ]),
        const SizedBox(height: 6),
        Text(verdict['detail'] as String, style: AppTypography.body.copyWith(color: p.textSecondary)),
        if (kcal != null) ...[
          const SizedBox(height: 14),
          RepsiButton(
            text: 'Set daily goal to ${NumberFormat.decimalPattern().format(kcal)} kcal',
            isFullWidth: true,
            onPressed: busy ? null : () => onApply(kcal),
          ),
        ],
      ]),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.label, this.done, this.target);
  final String label;
  final int done;
  final int target;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (target <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(label, style: AppTypography.bodySmall.copyWith(color: p.textSecondary))),
          Text('$done of $target', style: AppTypography.labelMedium.copyWith(color: p.text)),
        ]),
        const SizedBox(height: 6),
        DashBar(value: (done / target).clamp(0.0, 1.0), height: 6),
      ]),
    );
  }
}

/// Weight or waist since the goal started, with a button to add today's.
class TrendCard extends StatefulWidget {
  const TrendCard({super.key, required this.data, required this.onLog});
  final Map<String, dynamic> data;
  final ValueChanged<String>? onLog;

  @override
  State<TrendCard> createState() => _TrendCardState();
}

class _TrendCardState extends State<TrendCard> {
  bool _waist = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final points = [for (final x in widget.data[_waist ? 'waists' : 'weights'] as List) (DateTime.parse((x as Map)['date'] as String), (x['value'] as num).toDouble())];
    final unit = _waist ? 'cm' : 'kg';
    final change = points.length < 2 ? null : points.last.$2 - points.first.$2;
    return DashCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: false, label: Text('Weight')), ButtonSegment(value: true, label: Text('Waist'))],
          selected: {_waist},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _waist = v.first),
        ),
        const SizedBox(height: 14),
        if (points.isEmpty)
          Text(
            _waist ? 'Measure around your belly button, relaxed, every 2 weeks.' : 'Weigh yourself in the morning before eating, 2 or 3 times a week.',
            style: AppTypography.body.copyWith(color: p.textSecondary),
          )
        else ...[
          Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
            Text('${_kg(points.last.$2)} $unit', style: AppTypography.heading.copyWith(fontSize: 26, color: p.text)),
            if (change != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  change.abs() < 0.05 ? 'no change since ${DateFormat('d MMM').format(points.first.$1)}' : '${change < 0 ? '−' : '+'}${_kg(change.abs())} since ${DateFormat('d MMM').format(points.first.$1)}',
                  style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                ),
              ),
          ]),
          if (points.length >= 2) ...[const SizedBox(height: 12), SizedBox(height: 140, child: _chart(p, points))],
        ],
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: widget.onLog == null ? null : () => widget.onLog!(_waist ? 'waist' : 'weight'),
          icon: const Icon(LucideIcons.plus, size: 18),
          label: Text(_waist ? 'Add waist' : 'Add weight'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ]),
    );
  }

  Widget _chart(RepsiPalette p, List<(DateTime, double)> points) {
    final start = points.first.$1;
    final spots = [for (final (d, v) in points) FlSpot(d.difference(start).inHours / 24, v)];
    final ys = [for (final s in spots) s.y];
    final lo = ys.reduce((a, b) => a < b ? a : b), hi = ys.reduce((a, b) => a > b ? a : b);
    final pad = ((hi - lo) * 0.2).clamp(0.5, 5.0);
    final span = spots.last.x <= 0 ? 1.0 : spots.last.x;
    final label = AppTypography.caption.copyWith(fontSize: 11, color: p.textMuted);
    return Semantics(
      label: '${_waist ? 'Waist' : 'Weight'} from ${_kg(spots.first.y)} to ${_kg(spots.last.y)}',
      excludeSemantics: true,
      child: LineChart(LineChartData(
        minY: lo - pad,
        maxY: hi + pad,
        gridData: FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => FlLine(color: p.borderLight, strokeWidth: 1)),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (v, m) => v == m.min || v == m.max ? const SizedBox.shrink() : Text(_kg((v * 10).round() / 10), style: label),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: span,
              getTitlesWidget: (v, m) => SideTitleWidget(
                meta: m,
                fitInside: SideTitleFitInsideData.fromTitleMeta(m),
                child: Text(DateFormat('d MMM').format(start.add(Duration(hours: (v * 24).round()))), style: label),
              ),
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: AppColors.primary,
            barWidth: 3,
            isCurved: true,
            preventCurveOverShooting: true,
            dotData: FlDotData(show: spots.length <= 12),
          ),
        ],
      )),
    );
  }
}

class _MeasureDialog extends StatefulWidget {
  const _MeasureDialog({required this.metric});
  final String metric;

  @override
  State<_MeasureDialog> createState() => _MeasureDialogState();
}

class _MeasureDialogState extends State<_MeasureDialog> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final waist = widget.metric == 'waist';
    final v = double.tryParse(_ctrl.text.trim().replaceAll(',', '.'));
    final (lo, hi) = waist ? (40.0, 200.0) : (30.0, 300.0);
    if (v == null || v < lo || v > hi) {
      setState(() => _error = 'Enter a number from ${lo.round()} to ${hi.round()}');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.metric == 'waist' ? 'Waist today' : 'Weight today'),
        content: TextField(
          key: const Key('measure-value'),
          controller: _ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')), LengthLimitingTextInputFormatter(6)],
          decoration: InputDecoration(suffixText: widget.metric == 'waist' ? 'cm' : 'kg', errorText: _error),
          onSubmitted: (_) => _save(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      );
}

class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.day});
  final Map<String, dynamic> day;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late String? _run = widget.day['run'] as String?;
  late String? _lift = widget.day['lift'] as String?;
  late bool _core = widget.day['core'] == true;

  Widget _chips(Map<String, String> options, String? value, ValueChanged<String?> set) => Wrap(spacing: 8, runSpacing: 4, children: [
        for (final e in <String?, String>{null: 'None', ...options}.entries)
          ChoiceChip(
            label: Text(e.value),
            selected: value == e.key,
            showCheckmark: false,
            selectedColor: context.palette.primarySoft,
            side: BorderSide(color: value == e.key ? AppColors.primary : context.palette.border),
            onSelected: (_) => setState(() => set(e.key)),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final head = AppTypography.labelLarge.copyWith(color: p.text);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat('EEEE').format(DateTime(2024, 1, widget.day['weekday'] as int)), style: AppTypography.heading.copyWith(color: p.text)),
          const SizedBox(height: 14),
          Text('Run', style: head),
          const SizedBox(height: 6),
          _chips(runLabels, _run, (v) => _run = v),
          const SizedBox(height: 14),
          Text('Lifting', style: head),
          const SizedBox(height: 6),
          _chips(liftLabels, _lift, (v) => _lift = v),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _core,
            activeTrackColor: AppColors.primary,
            onChanged: (v) => setState(() => _core = v),
            title: const Text('Core work'),
          ),
          const SizedBox(height: 8),
          RepsiButton(
            text: 'Save day',
            isFullWidth: true,
            onPressed: () => Navigator.pop(context, <String, dynamic>{'weekday': widget.day['weekday'], 'run': _run, 'lift': _lift, 'core': _core}),
          ),
        ]),
      ),
    );
  }
}

class _PhotoTile extends ConsumerWidget {
  const _PhotoTile({required this.photo, required this.onTap, this.label});
  final Map<String, dynamic> photo;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final id = photo['id'] as String;
    final bytes = ref.watch(progressPhotoProvider(id));
    final date = _day(photo['taken_on'] as String, 'd MMM yyyy');
    final weight = photo['weight_kg'] as num?;
    return Semantics(
      button: true,
      label: 'Progress photo from $date',
      child: InkWell(
        onTap: bytes.hasError ? () => ref.invalidate(progressPhotoProvider(id)) : onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (label != null) Text(label!, style: AppTypography.labelMedium.copyWith(color: p.text)),
          if (label != null) const SizedBox(height: 4),
          ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: ColoredBox(
                  color: p.surfaceSubtle,
                  child: bytes.when(
                    data: (b) => Image.memory(b, fit: BoxFit.cover, cacheWidth: 600, gaplessPlayback: true, excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) => Icon(LucideIcons.imageOff, color: p.textMuted)),
                    loading: () => const Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                    error: (_, __) => Icon(LucideIcons.refreshCw, color: p.textMuted, semanticLabel: 'Could not load. Tap to try again.'),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 4),
          Text(label == null || weight == null ? _day(photo['taken_on'] as String) : '$date · ${_kg(weight)} kg',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textSecondary)),
        ]),
      ),
    );
  }
}

class _PhotoPage extends ConsumerWidget {
  const _PhotoPage({required this.photo});
  final Map<String, dynamic> photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(progressPhotoProvider(photo['id'] as String));
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_day(photo['taken_on'] as String, 'd MMM yyyy'), style: AppTypography.heading.copyWith(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Delete photo',
            icon: const Icon(LucideIcons.trash2),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete this photo?'),
                  content: const Text('It is deleted for good.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    FilledButton(style: FilledButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white), onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                  ],
                ),
              );
              if (ok == true && context.mounted) Navigator.pop(context, true);
            },
          ),
        ],
      ),
      body: Center(child: bytes.hasValue ? InteractiveViewer(child: Image.memory(bytes.value!)) : const CircularProgressIndicator()),
    );
  }
}

class _EditGoalPage extends StatelessWidget {
  const _EditGoalPage({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(backgroundColor: context.palette.background, title: Text('Change goal', style: AppTypography.heading.copyWith(color: context.palette.text))),
        body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: PhysiqueSetup(data: data, onSaved: () => Navigator.of(context).pop()))),
      );
}

/// Start or change the goal: date, runs, lifting days and an optional target weight.
class PhysiqueSetup extends ConsumerStatefulWidget {
  const PhysiqueSetup({super.key, required this.data, this.onSaved});
  final Map<String, dynamic> data;
  final VoidCallback? onSaved;

  @override
  ConsumerState<PhysiqueSetup> createState() => _PhysiqueSetupState();
}

class _PhysiqueSetupState extends ConsumerState<PhysiqueSetup> {
  late final Map? _goal = widget.data['goal'] as Map?;
  late int _runs = (_goal?['runs_per_week'] as num?)?.toInt() ?? 4;
  late int _lifts = (_goal?['lifts_per_week'] as num?)?.toInt() ?? 4;
  late DateTime _date = _goal == null ? _months(12) : DateTime.parse(_goal['target_date'] as String);
  final _age = TextEditingController();
  late final _weight = TextEditingController(text: _goal == null && widget.data['weight_kg'] != null ? _kg(widget.data['weight_kg'] as num) : '');
  late final _target = TextEditingController(text: _goal?['target_weight_kg'] == null ? '' : _kg(_goal!['target_weight_kg'] as num));
  bool _saving = false;
  String? _error;

  static DateTime _months(int n) {
    final now = DateTime.now();
    final last = DateTime(now.year, now.month + n + 1, 0).day;
    return DateTime(now.year, now.month + n, now.day > last ? last : now.day);
  }

  bool get _needsAge => widget.data['eligibility'] == 'age_missing';

  @override
  void dispose() {
    _age.dispose();
    _weight.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    double? read(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));
    final age = int.tryParse(_age.text.trim());
    final weight = read(_weight), target = read(_target);
    String? problem;
    if (_needsAge && (age == null || age < 13 || age > 100)) problem = 'Enter your age.';
    if (_goal == null && (weight == null || weight < 30 || weight > 300)) problem ??= 'Enter your weight in kg.';
    if (_target.text.trim().isNotEmpty && target == null) problem ??= 'Check your target weight, or leave it empty.';
    if (problem != null) return setState(() => _error = problem);
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(personalRepositoryProvider);
    try {
      if (_needsAge) await repo.updateProfile({'age': age});
      if (_goal == null && weight != widget.data['weight_kg']) await repo.addMeasurement({'metric': 'weight', 'value': weight, 'unit': 'kg'});
      await repo.savePhysiqueGoal({
        'target_date': DateFormat('yyyy-MM-dd').format(_date),
        'runs_per_week': _runs,
        'lifts_per_week': _lifts,
        if (target != null) 'target_weight_kg': target,
      });
      ref.invalidate(physiqueProvider);
      ref.read(personalFitnessProvider.notifier).refreshAll();
      widget.onSaved?.call();
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _stepper(String label, int value, int max, ValueChanged<int> set) {
    final p = context.palette;
    return Row(children: [
      Expanded(child: Text(label, style: AppTypography.body.copyWith(color: p.text))),
      IconButton.outlined(tooltip: 'Fewer', onPressed: value > 0 ? () => setState(() => set(value - 1)) : null, icon: const Icon(LucideIcons.minus, size: 18)),
      SizedBox(width: 40, child: Text('$value', textAlign: TextAlign.center, style: AppTypography.heading.copyWith(color: p.text))),
      IconButton.outlined(tooltip: 'More', onPressed: value < max ? () => setState(() => set(value + 1)) : null, icon: const Icon(LucideIcons.plus, size: 18)),
    ]);
  }

  Widget _number(String label, TextEditingController c, {String? suffix, String? hint, Key? key}) => TextField(
        key: key,
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')), LengthLimitingTextInputFormatter(6)],
        decoration: InputDecoration(labelText: label, suffixText: suffix, helperText: hint, helperMaxLines: 2, border: const OutlineInputBorder()),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (widget.data['eligibility'] == 'under_18') {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(LucideIcons.dumbbell, size: 36, color: p.textMuted),
          const SizedBox(height: 14),
          Text('This goal is for people aged 18 and over', textAlign: TextAlign.center, style: AppTypography.heading.copyWith(color: p.text)),
          const SizedBox(height: 8),
          Text('You are still growing, so eat enough and don\'t cut calories. You can log runs, workouts and meals as usual.',
              textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: p.textSecondary)),
        ]),
      );
    }
    final head = AppTypography.labelLarge.copyWith(color: p.text);
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 4, AppSpacing.pageHorizontalPadding, 32),
      children: [
        if (_goal == null) ...[
          Text('Abs show when body fat is low enough and there is muscle underneath. Repsi checks your weight, waist, protein, runs and lifting each week and tells you what to change.',
              style: AppTypography.body.copyWith(color: p.textSecondary)),
          const SizedBox(height: 20),
        ],
        Text('Goal date', style: head),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final m in const [6, 9, 12, 18])
            ChoiceChip(
              label: Text('$m months'),
              selected: DateUtils.isSameDay(_date, _months(m)),
              showCheckmark: false,
              selectedColor: p.primarySoft,
              side: BorderSide(color: DateUtils.isSameDay(_date, _months(m)) ? AppColors.primary : p.border),
              onSelected: (_) => setState(() => _date = _months(m)),
            ),
        ]),
        const SizedBox(height: 6),
        Text(DateFormat('d MMMM yyyy').format(_date), style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
        const SizedBox(height: 20),
        Text('Each week', style: head),
        const SizedBox(height: 8),
        _stepper('Runs', _runs, 7, (v) => _runs = v),
        const SizedBox(height: 8),
        _stepper('Lifting days', _lifts, 6, (v) => _lifts = v),
        if (_goal != null) ...[
          const SizedBox(height: 6),
          Text('Changing these makes a new weekly plan.', style: AppTypography.caption.copyWith(color: p.textMuted)),
        ],
        const SizedBox(height: 22),
        if (_needsAge) ...[_number('Your age', _age, key: const Key('physique-age')), const SizedBox(height: 14)],
        if (_goal == null) ...[_number('Weight today', _weight, suffix: 'kg', key: const Key('physique-weight')), const SizedBox(height: 14)],
        _number('Target weight (optional)', _target, suffix: 'kg', hint: 'Leave it empty if you don\'t know. Your waist matters more.', key: const Key('physique-target')),
        if (_goal == null) ...[
          const SizedBox(height: 14),
          Text('Starting this sets your fitness goal to fat loss, with 1.8 g of protein per kg of body weight.', style: AppTypography.caption.copyWith(color: p.textMuted)),
        ],
        if (_error != null)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: AppTypography.bodySmall.copyWith(color: p.error))),
        const SizedBox(height: 18),
        RepsiButton(text: _goal == null ? 'Start my goal' : 'Save changes', isFullWidth: true, isLoading: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}
