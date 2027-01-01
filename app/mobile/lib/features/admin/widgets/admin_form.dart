import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/responsive/responsive.dart';
import '../data/admin_client.dart';
import 'admin_kit.dart';

enum AdminInput { text, multiline, number, email, url, password, select, toggle, date, dateTime }

/// One question in an [AdminForm].
class AdminField {
  const AdminField(
    this.key,
    this.label, {
    this.type = AdminInput.text,
    this.initial,
    this.hint,
    this.example,
    this.options = const {},
    this.required = false,
    this.minLength = 1,
    this.mustBe,
    this.min,
    this.max,
    this.showIf,
    this.half = false,
    this.lines = 4,
  });

  final String key;
  final String label;
  final AdminInput type;

  /// Text, or a bool for a switch, or an ISO date.
  final Object? initial;
  final String? hint;
  final String? example;
  final Map<String, String> options;
  final bool required;
  final int minLength;

  /// The exact words to type before something that can't be undone.
  final String? mustBe;
  final num? min;
  final num? max;
  final bool Function(Json values)? showIf;

  /// Two of these share a line where there is room.
  final bool half;
  final int lines;

  static AdminField reason({bool required = true, String label = 'Reason', int minLength = 3, String? hint}) => AdminField('reason', label,
      type: AdminInput.multiline, required: required, minLength: minLength, lines: 2, hint: hint ?? (required ? 'Kept in the audit log.' : 'Optional. Kept in the audit log.'));
  static const password = AdminField('password', 'Your password', type: AdminInput.password, required: true);

  /// Why this answer isn't good enough yet, or null.
  String? problem(Json values) {
    if (showIf != null && !showIf!(values)) return null;
    final v = values[key];
    if (v is bool) return null;
    final s = '${v ?? ''}'.trim();
    if (mustBe != null) return s.toLowerCase() == mustBe!.trim().toLowerCase() ? null : 'Type it exactly';
    if (s.isEmpty) return required ? 'Needed' : null;
    if (required && s.length < minLength) return 'At least $minLength characters';
    if (type == AdminInput.number) {
      final n = num.tryParse(s);
      if (n == null) return 'Enter a number';
      if (min != null && n < min!) return 'At least $min';
      if (max != null && n > max!) return 'At most $max';
    }
    if (type == AdminInput.email && !s.contains('@')) return 'Enter an email address';
    if (type == AdminInput.url && !s.startsWith('https://')) return 'Start with https://';
    return null;
  }
}

/// A day, and the time on it if [time], on this device's clock.
Future<DateTime?> pickAdminDate(BuildContext context, DateTime? at, {bool time = false}) async {
  final now = DateTime.now();
  final from = at ?? now;
  final day = await showDatePicker(context: context, initialDate: from, firstDate: DateTime(now.year - 2), lastDate: DateTime(now.year + 10));
  if (day == null || !time || !context.mounted) return time ? null : day;
  final clock = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(from));
  return clock == null ? null : DateTime(day.year, day.month, day.day, clock.hour, clock.minute);
}

/// A window for one job: a sheet on phones, a dialog on larger screens.
Future<T?> showAdminModal<T>(BuildContext context, WidgetBuilder builder, {double maxWidth = 480}) {
  final p = context.palette;
  if (context.isMobile) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet))),
      builder: (context) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: builder(context)),
    );
  }
  return showDialog<T>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: p.surface,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusSheet), side: BorderSide(color: p.border)),
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: builder(context)),
    ),
  );
}

/// Title, content that scrolls, and buttons that stay in view.
class AdminModalFrame extends StatelessWidget {
  const AdminModalFrame({super.key, required this.title, required this.child, this.footer = const []});
  final String title;
  final Widget child;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
        child: Row(children: [
          Expanded(child: Semantics(container: true, header: true, child: Text(title, style: AppTypography.sectionHeading.copyWith(color: p.text)))),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.maybePop(context), icon: const Icon(LucideIcons.x, size: 18)),
        ]),
      ),
      Divider(height: 1, color: p.border),
      Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: child)),
      if (footer.isNotEmpty) ...[
        Divider(height: 1, color: p.border),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: footer),
        ),
      ],
    ]);
  }
}

/// Asks, then does it. Stays open with the reason when the server refuses. True once it is done.
Future<bool> showAdminForm(
  BuildContext context, {
  required String title,
  String? description,
  List<AdminField> fields = const [],
  required String submit,
  bool danger = false,
  double maxWidth = 480,
  Widget Function(Json values)? extra,
  String? Function(Json values)? check,
  required Future<Object?> Function(Json values) onSubmit,
}) async =>
    await showAdminModal<bool>(
      context,
      maxWidth: maxWidth,
      (_) => AdminForm(
          title: title, description: description, fields: fields, submit: submit, danger: danger, extra: extra, check: check, onSubmit: onSubmit),
    ) ??
    false;

class AdminForm extends StatefulWidget {
  const AdminForm({
    super.key,
    required this.title,
    this.description,
    required this.fields,
    required this.submit,
    required this.onSubmit,
    this.danger = false,
    this.extra,
    this.check,
  });
  final String title;
  final String? description;
  final List<AdminField> fields;
  final String submit;
  final bool danger;

  /// Shown under the fields, from what has been typed so far.
  final Widget Function(Json values)? extra;

  /// A rule across fields. Returns what is wrong.
  final String? Function(Json values)? check;

  /// Gets every visible answer: text is trimmed, switches are bools.
  final Future<Object?> Function(Json values) onSubmit;

  @override
  State<AdminForm> createState() => _AdminFormState();
}

class _AdminFormState extends State<AdminForm> {
  late final Json _values = {
    for (final f in widget.fields) f.key: f.type == AdminInput.toggle ? f.initial == true : '${f.initial ?? (f.type == AdminInput.select ? f.options.keys.first : '')}',
  };
  late final _text = {
    for (final f in widget.fields)
      if (f.type != AdminInput.toggle && f.type != AdminInput.select) f.key: TextEditingController(text: _shown(f, '${_values[f.key]}')),
  };
  final _touched = <String>{};
  bool _busy = false;
  String? _error;

  String _shown(AdminField f, String v) => switch (f.type) {
        AdminInput.date => v.isEmpty ? '' : fmtDate(v),
        AdminInput.dateTime => v.isEmpty ? '' : fmtDateTime(v),
        _ => v,
      };

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Iterable<AdminField> get _visible => widget.fields.where((f) => f.showIf == null || f.showIf!(_values));
  Json get _answers => {
        for (final f in _visible) f.key: _values[f.key] is String && f.type != AdminInput.password ? (_values[f.key] as String).trim() : _values[f.key],
      };
  bool get _ready => _visible.every((f) => f.problem(_values) == null);

  void _set(AdminField f, Object value) => setState(() {
        _values[f.key] = value;
        _touched.add(f.key);
        _error = null;
      });

  Future<void> _submit() async {
    final wrong = widget.check?.call(_answers);
    if (wrong != null) return setState(() => _error = wrong);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_answers);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = adminError(e);
        });
      }
    }
  }

  Future<void> _pickDate(AdminField f) async {
    final picked = await pickAdminDate(context, DateTime.tryParse('${_values[f.key]}')?.toLocal(), time: f.type == AdminInput.dateTime);
    if (picked == null || !mounted) return;
    final value = f.type == AdminInput.dateTime ? picked.toUtc().toIso8601String() : DateFormat('yyyy-MM-dd').format(picked);
    _text[f.key]!.text = _shown(f, value);
    _set(f, value);
  }

  Widget _field(AdminField f) {
    final p = context.palette;
    if (f.type == AdminInput.toggle) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(f.label, style: AppTypography.bodySecondary.copyWith(color: p.text, fontWeight: FontWeight.w600)),
        subtitle: f.hint == null ? null : Text(f.hint!, style: AppTypography.caption.copyWith(color: p.textMuted)),
        value: _values[f.key] == true,
        onChanged: _busy ? null : (v) => _set(f, v),
      );
    }
    final name = f.mustBe != null ? 'Type "${f.mustBe}" to confirm' : (f.required || f.type == AdminInput.select ? f.label : '${f.label} (optional)');
    final problem = _touched.contains(f.key) && '${_values[f.key]}'.isNotEmpty ? f.problem(_values) : null;
    final Widget input;
    if (f.type == AdminInput.select) {
      input = DropdownButtonFormField<String>(
        initialValue: f.options.containsKey(_values[f.key]) ? _values[f.key] as String : f.options.keys.first,
        isExpanded: true,
        decoration: adminInput(context),
        style: AppTypography.bodySecondary.copyWith(color: p.text),
        items: [for (final e in f.options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
        onChanged: _busy ? null : (v) => _set(f, v!),
      );
    } else {
      final picks = f.type == AdminInput.date || f.type == AdminInput.dateTime;
      input = TextField(
        key: ValueKey('admin-field-${f.key}'),
        controller: _text[f.key],
        enabled: !_busy,
        readOnly: picks,
        onTap: picks ? () => _pickDate(f) : null,
        obscureText: f.type == AdminInput.password,
        autofillHints: f.type == AdminInput.password ? const [AutofillHints.password] : null,
        maxLines: f.type == AdminInput.multiline ? null : 1,
        minLines: f.type == AdminInput.multiline ? f.lines : 1,
        keyboardType: switch (f.type) {
          AdminInput.number => const TextInputType.numberWithOptions(decimal: true),
          AdminInput.email => TextInputType.emailAddress,
          AdminInput.url => TextInputType.url,
          AdminInput.multiline => TextInputType.multiline,
          _ => TextInputType.text,
        },
        inputFormatters: f.type == AdminInput.number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))] : null,
        style: AppTypography.bodySecondary.copyWith(color: p.text),
        onChanged: picks ? null : (v) => _set(f, v),
        decoration: adminInput(
          context,
          hint: f.example,
          suffix: !picks
              ? null
              : '${_values[f.key]}'.isNotEmpty && !f.required
                  ? IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(LucideIcons.x, size: 16),
                      onPressed: () {
                        _text[f.key]!.clear();
                        _set(f, '');
                      })
                  : const Icon(LucideIcons.calendarDays, size: 18),
        ).copyWith(errorText: problem),
      );
    }
    return Semantics(
      label: name,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(child: Text(name, style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600))),
        const SizedBox(height: 6),
        input,
        if (f.hint != null)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(f.hint!, style: AppTypography.caption.copyWith(color: p.textMuted))),
      ]),
    );
  }

  List<Widget> _layout(double width) {
    final out = <Widget>[];
    final fields = _visible.toList();
    for (var i = 0; i < fields.length; i++) {
      Widget row = _field(fields[i]);
      if (width >= 380 && fields[i].half && i + 1 < fields.length && fields[i + 1].half) {
        row = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: row),
          const SizedBox(width: 12),
          Expanded(child: _field(fields[++i])),
        ]);
      }
      out.add(Padding(padding: const EdgeInsets.only(bottom: 16), child: row));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AdminModalFrame(
      title: widget.title,
      footer: [
        AdminButton('Cancel', onPressed: _busy ? null : () => Navigator.pop(context, false)),
        AdminButton(widget.submit, primary: !widget.danger, danger: widget.danger, busy: _busy, onPressed: _ready && !_busy ? _submit : null),
      ],
      child: LayoutBuilder(
        builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.description != null)
            Padding(
                padding: EdgeInsets.only(bottom: widget.fields.isEmpty ? 0 : 16),
                child: Text(widget.description!, style: AppTypography.bodySecondary.copyWith(color: p.textSecondary))),
          ..._layout(box.maxWidth),
          if (widget.extra != null) widget.extra!(_answers),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: p.errorSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
                child: Text(_error!, style: AppTypography.caption.copyWith(color: p.error)),
              ),
            ),
        ]),
      ),
    );
  }
}
