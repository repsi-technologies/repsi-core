import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../app/theme/app_spacing.dart';

/// Pieces of the nutrition tab: dish pictures, the photo source picker, the BMI speedometer,
/// the calorie ring and the macro coach.

/// A dish picture: the person's own photo when there is one, otherwise the dish's emoji on a
/// warm tile (the API picks the emoji from the dish name).
class FoodThumb extends StatelessWidget {
  final String? emoji;
  final String? imageData;
  final String? imageUrl;
  final double size;
  const FoodThumb({super.key, this.emoji, this.imageData, this.imageUrl, this.size = 44});

  factory FoodThumb.of(Map<dynamic, dynamic> food, {double size = 44}) => FoodThumb(
        emoji: food['emoji']?.toString(),
        imageData: food['image_data']?.toString(),
        imageUrl: food['image_url']?.toString(),
        size: size,
      );

  static Uint8List? _decode(String? dataUrl) {
    if (dataUrl == null || !dataUrl.startsWith('data:image/')) return null;
    final comma = dataUrl.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(dataUrl.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  /// Wikimedia keeps ready-made sizes; lists only need the small one.
  static String small(String url) => url.contains('.wikimedia.org/') ? url.replaceFirst('/500px-', '/250px-') : url;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bytes = _decode(imageData);
    final radius = BorderRadius.circular(size * 0.28);
    if (bytes != null) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.memory(bytes, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _emojiTile(p, radius)),
      );
    }
    if (imageUrl != null && imageUrl!.startsWith('https://')) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.network(small(imageUrl!), width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true,
            frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : _emojiTile(p, radius),
            errorBuilder: (_, __, ___) => _emojiTile(p, radius)),
      );
    }
    return _emojiTile(p, radius);
  }

  Widget _emojiTile(RepsiPalette p, BorderRadius radius) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: p.surfaceSubtle,
        ),
        child: Text(emoji == null || emoji!.isEmpty ? '🍽️' : emoji!, style: TextStyle(fontSize: size * 0.52, height: 1.1)),
      );
}

/// The real dish, large, with the photographer's name: the licences ask for it.
class FoodPhoto extends StatelessWidget {
  const FoodPhoto({super.key, required this.url, required this.credit, this.source});
  final String url;
  final String credit;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Image.network(
      url,
      semanticLabel: '',
      // No photo, no empty box: the sheet works the same without it.
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      frameBuilder: (_, child, frame, sync) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          child: SizedBox(
            height: 170,
            child: frame == null && !sync ? ColoredBox(color: p.surfaceSubtle) : FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: child),
          ),
        ),
        InkWell(
          onTap: source == null ? null : () => launchUrl(Uri.parse(source!), mode: LaunchMode.externalApplication),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('Photo: $credit', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
          ),
        ),
      ]),
    );
  }
}

/// A picked photo, ready to send: raw bytes plus its type.
class PickedPhoto {
  final Uint8List bytes;
  final String mime;
  const PickedPhoto(this.bytes, this.mime);

  String get dataUrl => 'data:$mime;base64,${base64Encode(bytes)}';
  String get base64 => base64Encode(bytes);
}

enum PhotoSource { backCamera, frontCamera, upload }

/// Asks where the photo comes from: back camera (the plate in front of you), front camera, or an
/// upload from the gallery. Returns null when the person backs out.
Future<PhotoSource?> askPhotoSource(BuildContext context, {String title = 'Scan your meal'}) {
  return showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final p = ctx.palette;
      Widget tile(PhotoSource s, IconData icon, String label, String hint) => ListTile(
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            title: Text(label, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
            subtitle: Text(hint, style: AppTypography.caption.copyWith(color: p.textSecondary)),
            onTap: () => Navigator.pop(ctx, s),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(title, style: AppTypography.headingMedium.copyWith(color: p.text)),
            ),
            tile(PhotoSource.backCamera, LucideIcons.camera, 'Back camera', 'Point at your plate from above'),
            tile(PhotoSource.frontCamera, LucideIcons.switchCamera, 'Front camera', 'Selfie camera, if that is easier'),
            tile(PhotoSource.upload, LucideIcons.imageUp, 'Upload a photo', 'Pick a food photo from your gallery'),
          ]),
        ),
      );
    },
  );
}

/// Opens the chosen source and returns the photo, shrunk to [maxSide] px. Shows a message and
/// returns null when the camera can't open, offering an upload instead.
Future<PickedPhoto?> pickFoodPhoto(BuildContext context, PhotoSource source, {double maxSide = 1024, int quality = 75}) async {
  final picker = ImagePicker();
  XFile? file;
  try {
    file = source == PhotoSource.upload
        ? await picker.pickImage(source: ImageSource.gallery, maxWidth: maxSide, maxHeight: maxSide, imageQuality: quality)
        : await picker.pickImage(
            source: ImageSource.camera,
            preferredCameraDevice: source == PhotoSource.frontCamera ? CameraDevice.front : CameraDevice.rear,
            maxWidth: maxSide,
            maxHeight: maxSide,
            imageQuality: quality,
          );
  } catch (e) {
    if (!context.mounted) return null;
    if (source == PhotoSource.upload) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Couldn\'t open your photos. Allow photo access in Settings.'),
      ));
      return null;
    }
    // No camera (or access denied): say so and let them pick a photo instead.
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Couldn\'t open the camera. Allow camera access in Settings. Pick a photo instead.'),
    ));
    try {
      file = await picker.pickImage(source: ImageSource.gallery, maxWidth: maxSide, maxHeight: maxSide, imageQuality: quality);
    } catch (_) {
      return null;
    }
  }
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) return null;
  return PickedPhoto(bytes, _mimeOf(file, bytes));
}

String _mimeOf(XFile f, Uint8List b) {
  if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50) return 'image/png';
  if (b.length > 11 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) return 'image/webp';
  final m = f.mimeType ?? '';
  if (m == 'image/png' || m == 'image/webp') return m;
  return 'image/jpeg';
}

// ── BMI speedometer ─────────────────────────────────────────────────────────

class BmiBand {
  final String label;
  final Color color;
  final String advice;
  const BmiBand(this.label, this.color, this.advice);
}

BmiBand bmiBand(double bmi) {
  if (bmi < 18.5) return const BmiBand('Underweight', AppColors.water, 'Eat a little above your maintenance calories and lift to gain healthy weight.');
  if (bmi < 25) return const BmiBand('Healthy weight', AppColors.success, 'You are in the healthy range. Keep protein up and stay active.');
  if (bmi < 30) return const BmiBand('Overweight', AppColors.accentAmber, 'A small calorie deficit and daily walks bring this down steadily.');
  return const BmiBand('Obese', AppColors.error, 'Start with a gentle deficit, daily walks and a check-in with a doctor.');
}

double? computeBmi(double? weightKg, double? heightCm) {
  if (weightKg == null || heightCm == null || weightKg <= 0 || heightCm < 50) return null;
  final m = heightCm / 100;
  return double.parse((weightKg / (m * m)).toStringAsFixed(1));
}

/// Half-circle speedometer from BMI 12 to 40 with coloured bands and a needle that swings to the
/// value. Rebuilding with a new [bmi] animates the needle from where it was.
class BmiGauge extends StatelessWidget {
  final double bmi;
  final double? heightCm;
  final double size;
  const BmiGauge({super.key, required this.bmi, this.heightCm, this.size = 240});

  static const min = 12.0, max = 40.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final band = bmiBand(bmi);
    String? range;
    if (heightCm != null && heightCm! > 50) {
      final m = heightCm! / 100;
      range = 'Healthy weight for your height: ${(18.5 * m * m).toStringAsFixed(0)}–${(24.9 * m * m).toStringAsFixed(0)} kg';
    }
    return Semantics(
      label: 'BMI ${bmi.toStringAsFixed(1)}, ${band.label}',
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: min, end: bmi.clamp(min, max)),
          duration: const Duration(milliseconds: 1400),
          curve: Curves.elasticOut,
          builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: size,
              height: size * 0.56,
              child: CustomPaint(painter: _GaugePainter(value: v, track: p.surfaceSubtle, needle: p.text)),
            ),
            // Shows the real value once the needle's spring settles (it overshoots on the way).
            Text(bmi.toStringAsFixed(1),
                style: AppTypography.heading.copyWith(fontSize: size * 0.13, fontWeight: FontWeight.w800, color: p.text)),
          ]),
        ),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: band.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
          child: Text(band.label, style: AppTypography.labelLarge.copyWith(color: band.color, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 6),
        Text(band.advice, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textSecondary)),
        if (range != null) ...[
          const SizedBox(height: 2),
          Text(range, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w600)),
        ],
      ]),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double value;
  final Color track;
  final Color needle;
  _GaugePainter({required this.value, required this.track, required this.needle});

  static const _bands = [
    (12.0, 18.5, AppColors.water),
    (18.5, 25.0, AppColors.success),
    (25.0, 30.0, AppColors.accentAmber),
    (30.0, 40.0, AppColors.error),
  ];

  double _angle(double v) => math.pi + (v - BmiGauge.min) / (BmiGauge.max - BmiGauge.min) * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.075;
    final center = Offset(size.width / 2, size.width / 2);
    final radius = size.width / 2 - stroke;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, math.pi, math.pi, false,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke + 6
          ..strokeCap = StrokeCap.round);
    for (final (from, to, color) in _bands) {
      final a = _angle(from), b = _angle(to);
      canvas.drawArc(rect, a + 0.012, b - a - 0.024, false,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke);
    }
    // Tick labels at the band edges.
    for (final t in const [18.5, 25.0, 30.0]) {
      final a = _angle(t);
      final pos = center + Offset(math.cos(a), math.sin(a)) * (radius - stroke * 1.4);
      final tp = TextPainter(
        text: TextSpan(text: t % 1 == 0 ? t.toStringAsFixed(0) : t.toString(), style: TextStyle(color: needle.withValues(alpha: 0.6), fontSize: size.width * 0.045)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }
    // Needle.
    final a = _angle(value.clamp(BmiGauge.min, BmiGauge.max));
    final tip = center + Offset(math.cos(a), math.sin(a)) * (radius - stroke * 0.2);
    canvas.drawLine(center, tip,
        Paint()
          ..color = needle
          ..strokeWidth = size.width * 0.018
          ..strokeCap = StrokeCap.round);
    canvas.drawCircle(center, size.width * 0.035, Paint()..color = needle);
    canvas.drawCircle(center, size.width * 0.016, Paint()..color = AppColors.primary);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value || old.track != track || old.needle != needle;
}

// ── Calorie ring ────────────────────────────────────────────────────────────

/// Ring that fills to consumed / goal, turning red with a gentle pulse when over the goal.
class CalorieRing extends StatefulWidget {
  final int consumed;
  final int goal;
  final double size;
  const CalorieRing({super.key, required this.consumed, required this.goal, this.size = 128});

  @override
  State<CalorieRing> createState() => _CalorieRingState();
}

class _CalorieRingState extends State<CalorieRing> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  bool get _over => widget.goal > 0 && widget.consumed > widget.goal;

  @override
  void initState() {
    super.initState();
    if (_over) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(CalorieRing old) {
    super.didUpdateWidget(old);
    if (_over && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!_over && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final goal = widget.goal <= 0 ? 1 : widget.goal;
    final left = widget.goal - widget.consumed;
    final color = _over ? AppColors.error : AppColors.primary;
    return Semantics(
      label: '${widget.consumed} of ${widget.goal} calories',
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (_, child) => Transform.scale(scale: 1 + _pulse.value * 0.035, child: child),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.consumed / goal),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: v.clamp(0.0, 1.0),
                  strokeWidth: widget.size * 0.09,
                  strokeCap: StrokeCap.round,
                  backgroundColor: p.surfaceSubtle,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${left.abs()}',
                    style: AppTypography.heading.copyWith(fontSize: widget.size * 0.2, fontWeight: FontWeight.w800, color: _over ? AppColors.error : p.text)),
                Text(left >= 0 ? 'kcal left' : 'kcal over', style: AppTypography.caption.copyWith(color: p.textSecondary)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Macro bar that fills smoothly and changes colour: low (amber), on track (orange), hit (green),
/// way over (red, fat and carbs only).
class MacroMeter extends StatelessWidget {
  final String label;
  final double value;
  final double target;
  final bool overIsBad;
  const MacroMeter({super.key, required this.label, required this.value, required this.target, this.overIsBad = true});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ratio = value / (target <= 0 ? 1 : target);
    final Color color;
    if (ratio >= 1.15 && overIsBad) {
      color = AppColors.error;
    } else if (ratio >= 0.95) {
      color = AppColors.success;
    } else {
      color = AppColors.primary;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(label, style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600))),
        if (ratio >= 0.95 && !(ratio >= 1.15 && overIsBad)) const Icon(LucideIcons.circleCheck, size: 12, color: AppColors.success),
      ]),
      const SizedBox(height: 2),
      Text('${value.round()} / ${target.round()} g', style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: ratio.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1100),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: color),
            duration: const Duration(milliseconds: 500),
            builder: (_, c, __) => LinearProgressIndicator(
              value: v,
              minHeight: 7,
              backgroundColor: p.surfaceSubtle,
              valueColor: AlwaysStoppedAnimation(c ?? color),
            ),
          ),
        ),
      ),
    ]);
  }
}

// ── Coach tip ───────────────────────────────────────────────────────────────

/// One tip about today's eating, worked out from the numbers, most important first.
class NutritionTip {
  final String emoji;
  final String title;
  final String body;
  final Color color;
  /// Set when the fix is "eat more protein": the app then offers protein-rich foods.
  final bool suggestProtein;
  const NutritionTip(this.emoji, this.title, this.body, this.color, {this.suggestProtein = false});
}

NutritionTip? nutritionTipFor({
  required DateTime now,
  required bool isToday,
  required int calories,
  required int calorieGoal,
  required double protein,
  required double proteinTarget,
  required double fat,
  required double fatTarget,
  required int waterMl,
  required int waterGoal,
  List<Map> proteinIdeas = const [],
}) {
  if (calories == 0) {
    return const NutritionTip('🍽️', 'Nothing logged yet', 'Snap your plate or search a dish to start today\'s diary.', AppColors.primary);
  }
  // How far through the eating day we are (7am to 9pm), so a low number at breakfast isn't nagged.
  final dayShare = isToday ? ((now.hour + now.minute / 60 - 7) / 14).clamp(0.25, 1.0) : 1.0;
  final proteinLeft = (proteinTarget - protein).round();
  if (calorieGoal > 0 && calories > calorieGoal) {
    return NutritionTip('⚠️', '${calories - calorieGoal} kcal over today',
        'Go lighter at the next meal, or take a 30-minute walk to burn about 150 kcal.', AppColors.error);
  }
  if (proteinTarget > 0 && protein >= proteinTarget) {
    return const NutritionTip('💪', 'Protein goal hit!', 'Great work. Your muscles have what they need to recover today.', AppColors.success);
  }
  if (proteinTarget > 0 && protein < proteinTarget * dayShare * 0.7) {
    return NutritionTip('🥚', 'Protein: $proteinLeft g left',
        proteinIdeasText(proteinIdeas) ?? 'You\'re behind on protein. Add eggs, paneer, dal, chicken or curd to your next meal.', AppColors.accentAmber,
        suggestProtein: true);
  }
  if (fatTarget > 0 && fat > fatTarget * 1.2) {
    return const NutritionTip('🧈', 'Fat is running high', 'Fried food and extra ghee add up fast. Try steamed or grilled next.', AppColors.accentAmber);
  }
  if (isToday && waterGoal > 0 && waterMl < waterGoal * dayShare * 0.6) {
    return const NutritionTip('💧', 'Drink some water', 'You\'re behind on water today. A glass now helps.', AppColors.water);
  }
  return NutritionTip('✅', 'On track', 'Calories and protein are where they should be. $proteinLeft g protein left today.', AppColors.success);
}

/// "4 eggs (25 g), or 100 g chicken breast (31 g)" from the API's ideas; null when there are none.
String? proteinIdeasText(List<Map> ideas) {
  if (ideas.isEmpty) return null;
  final parts = [for (final i in ideas.take(3)) '${i['name']}, ${i['amount']} (${i['protein_g']} g)'];
  return 'Any of these gets you there or close: ${parts.join(' · ')}.';
}

/// Card for a [NutritionTip]: slides in, and its emoji bounces to catch the eye.
class NutritionTipCard extends StatefulWidget {
  final NutritionTip tip;
  final List<Map<String, dynamic>> proteinFoods;
  final ValueChanged<Map<String, dynamic>>? onPickFood;
  const NutritionTipCard({super.key, required this.tip, this.proteinFoods = const [], this.onPickFood});

  @override
  State<NutritionTipCard> createState() => _NutritionTipCardState();
}

class _NutritionTipCardState extends State<NutritionTipCard> with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tip = widget.tip;
    return TweenAnimationBuilder<double>(
      key: ValueKey(tip.title),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: child),
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: tip.color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(color: tip.color.withValues(alpha: 0.35)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AnimatedBuilder(
              animation: _bounce,
              builder: (_, child) => Transform.translate(
                offset: Offset(0, -4 * Curves.easeInOut.transform(_bounce.value)),
                child: child,
              ),
              child: Text(tip.emoji, style: const TextStyle(fontSize: 26)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tip.title, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(tip.body, style: AppTypography.caption.copyWith(color: p.textSecondary)),
              ]),
            ),
          ]),
          if (tip.suggestProtein && widget.proteinFoods.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.proteinFoods.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final f = widget.proteinFoods[i];
                  return ActionChip(
                    avatar: Text(f['emoji']?.toString() ?? '🍗'),
                    label: Text('${_short(f['name'])} · ${(f['protein_g'] as num?)?.round() ?? 0}g'),
                    onPressed: widget.onPickFood == null ? null : () => widget.onPickFood!(f),
                  );
                },
              ),
            ),
          ],
        ]),
      ),
    );
  }

  static String _short(Object? name) {
    final s = (name ?? '').toString();
    final cut = s.indexOf(' (');
    return cut > 0 ? s.substring(0, cut) : s;
  }
}
