import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../data/personal_repository.dart';

/// Scan the barcode on a pack (or type its digits). Pops with the food to log. A product nobody
/// knows can be copied from its label once; after that the same pack is found straight away.
class BarcodeFoodView extends ConsumerStatefulWidget {
  const BarcodeFoodView({super.key, this.cameraBuilder});

  /// Replaces the camera in tests.
  final Widget Function(ValueChanged<String> onCode)? cameraBuilder;

  @override
  ConsumerState<BarcodeFoodView> createState() => _BarcodeFoodViewState();
}

class _BarcodeFoodViewState extends ConsumerState<BarcodeFoodView> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _message;
  String? _unknown; // a valid code nobody has values for yet: show the label form

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _lookup(String raw) async {
    final code = raw.trim();
    if (_busy || code.isEmpty || code == _unknown) return;
    setState(() {
      _busy = true;
      _message = null;
      _unknown = null;
      _code.text = code;
    });
    try {
      final food = await ref.read(personalRepositoryProvider).lookupBarcode(code);
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, food);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e.message;
        if (e.statusCode == 404) _unknown = code;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text('Scan a barcode', style: AppTypography.heading.copyWith(color: p.text, fontSize: 20)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                if (_unknown == null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                    child: SizedBox(
                      height: 260,
                      child: Stack(fit: StackFit.expand, children: [
                        widget.cameraBuilder?.call(_lookup) ?? _Camera(onCode: _lookup),
                        if (_busy)
                          const ColoredBox(color: Colors.black54, child: Center(child: CircularProgressIndicator())),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: TextField(
                      key: const Key('barcode-digits'),
                      controller: _code,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.search,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(14)],
                      decoration: const InputDecoration(labelText: 'Or type the digits under the bars', border: OutlineInputBorder()),
                      onSubmitted: _lookup,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Find this product',
                    style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
                    onPressed: _busy ? null : () => _lookup(_code.text),
                    icon: const Icon(LucideIcons.search, size: 18),
                  ),
                ]),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_message!, style: AppTypography.bodySmall.copyWith(color: _unknown == null ? p.error : p.text)),
                  ),
                if (_unknown != null) ...[
                  const SizedBox(height: 14),
                  LabelForm(
                    key: ValueKey(_unknown),
                    barcode: _unknown!,
                    onSaved: (food) => Navigator.pop(context, food),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _unknown = null;
                      _message = null;
                      _code.clear();
                    }),
                    icon: const Icon(LucideIcons.scanBarcode, size: 16),
                    label: const Text('Scan another product'),
                  ),
                ],
                const SizedBox(height: 18),
                Text('Product values come from Open Food Facts, a free public database. Check them against the label.',
                    style: AppTypography.caption.copyWith(color: p.textMuted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Camera extends StatefulWidget {
  const _Camera({required this.onCode});
  final ValueChanged<String> onCode;

  @override
  State<_Camera> createState() => _CameraState();
}

class _CameraState extends State<_Camera> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.itf14],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(fit: StackFit.expand, children: [
      MobileScanner(
        controller: _controller,
        onDetect: (capture) {
          final value = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
          if (value != null) widget.onCode(value);
        },
        errorBuilder: (context, error) => Container(
          color: p.surfaceSecondary,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(24),
          child: Text(
            error.errorCode == MobileScannerErrorCode.permissionDenied
                ? 'Camera access is off. Allow it in Settings, or type the digits below.'
                : 'The camera didn\'t start. Type the digits below instead.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
          ),
        ),
      ),
      IgnorePointer(
        child: Center(
          child: Container(
            width: 260,
            height: 120,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
              border: Border.all(color: Colors.white, width: 3),
            ),
          ),
        ),
      ),
      Positioned(
        right: 8,
        top: 8,
        child: IconButton.filledTonal(
          tooltip: 'Flashlight',
          onPressed: _controller.toggleTorch,
          icon: const Icon(LucideIcons.flashlight, size: 18),
        ),
      ),
    ]);
  }
}

/// Copy a pack's label: values per 100 g (as printed) or per serving. Saved with the barcode.
class LabelForm extends ConsumerStatefulWidget {
  const LabelForm({super.key, required this.barcode, required this.onSaved});
  final String barcode;
  final ValueChanged<Map<String, dynamic>> onSaved;

  @override
  ConsumerState<LabelForm> createState() => _LabelFormState();
}

class _LabelFormState extends ConsumerState<LabelForm> {
  final _name = TextEditingController();
  final _serving = TextEditingController(text: '30');
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  bool _per100 = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _serving, _kcal, _protein, _carbs, _fat]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  Future<void> _save() async {
    final grams = _num(_serving), kcal = _num(_kcal);
    if (_name.text.trim().isEmpty || grams <= 0 || kcal <= 0) {
      setState(() => _error = 'Fill in the name, serving size and calories.');
      return;
    }
    if (_per100 && kcal > 950) {
      setState(() => _error = 'No food has more than about 900 kcal in 100 g. Did you type kJ?');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final k = _per100 ? grams / 100 : 1.0;
    try {
      final food = await ref.read(personalRepositoryProvider).createCustomFood({
        'name': _name.text.trim(),
        'category': 'packaged',
        'serving_label': '${grams == grams.roundToDouble() ? grams.round() : grams} g',
        'serving_grams': grams,
        'calories': kcal * k,
        'protein_g': _num(_protein) * k,
        'carbs_g': _num(_carbs) * k,
        'fat_g': _num(_fat) * k,
        'barcode': widget.barcode,
      });
      if (mounted) widget.onSaved(food);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is ApiError ? e.message : 'Could not save it. Check your connection and try again.';
        });
      }
    }
  }

  Widget _field(TextEditingController c, String label, String unit, {Key? key}) => TextField(
        key: key,
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(6)],
        decoration: InputDecoration(labelText: label, suffixText: unit, border: const OutlineInputBorder()),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('label-name'),
        controller: _name,
        maxLength: 120,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Product name', counterText: '', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 10),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, label: Text('Values per 100 g')),
          ButtonSegment(value: false, label: Text('Per serving')),
        ],
        selected: {_per100},
        showSelectedIcon: false,
        onSelectionChanged: (s) => setState(() => _per100 = s.first),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _field(_kcal, 'Calories', 'kcal', key: const Key('label-kcal'))),
        const SizedBox(width: 8),
        Expanded(child: _field(_protein, 'Protein', 'g', key: const Key('label-protein'))),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _field(_carbs, 'Carbs', 'g')),
        const SizedBox(width: 8),
        Expanded(child: _field(_fat, 'Fat', 'g')),
      ]),
      const SizedBox(height: 10),
      _field(_serving, 'One serving', 'g', key: const Key('label-serving')),
      if (_error != null)
        Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: AppTypography.caption.copyWith(color: p.error))),
      const SizedBox(height: 14),
      RepsiButton(text: 'Save this product', isFullWidth: true, isLoading: _saving, onPressed: _saving ? null : _save),
    ]);
  }
}
