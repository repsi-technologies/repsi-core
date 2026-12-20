import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../finance_tools/owner_tools_common.dart';

/// Small building blocks for the record-keeping screens (machines, documents, support, diet plans):
/// one page that loads a list and one form page described by its fields.

typedef Json = Map<String, dynamic>;

List<Json> jsonList(Object? v) => [for (final e in (v as List?) ?? const []) if (e is Map) Json.from(e)];

/// "waiting_on_customer" reads as "Waiting on customer".
String words(Object? v) {
  final s = '${v ?? ''}'.replaceAll(RegExp(r'[_.]'), ' ').trim();
  return s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1);
}

String when(Object? v) {
  final raw = '${v ?? ''}';
  final d = DateTime.tryParse(raw);
  if (d == null) return '';
  if (raw.length == 10) return prettyDay(d);
  // The API stores UTC; a value without an offset is still UTC.
  return prettyDateTime(d.isUtc ? d : DateTime.parse('${raw}Z'));
}

enum FieldKind { text, lines, number, date, choice, toggle }

class FieldSpec {
  const FieldSpec(this.key, this.label, {this.kind = FieldKind.text, this.options = const {}, this.required = false, this.hint});
  final String key;
  final String label;
  final FieldKind kind;
  final Map<String, String> options;
  final bool required;
  final String? hint;
}

/// A form built from [fields]. [onSave] gets every field (empty ones as null); an error from it stays
/// on the form so nothing typed is lost. Pops true after saving.
class RecordForm extends StatefulWidget {
  const RecordForm({super.key, required this.title, required this.fields, required this.onSave, this.initial = const {}, this.saveLabel = 'Save', this.note});
  final String title;
  final List<FieldSpec> fields;
  final Json initial;
  final String saveLabel;
  final String? note;
  final Future<void> Function(Json values) onSave;

  static Future<bool> open(BuildContext context, RecordForm form) async =>
      await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => form)) == true;

  @override
  State<RecordForm> createState() => _RecordFormState();
}

class _RecordFormState extends State<RecordForm> {
  late final Json _values = {for (final f in widget.fields) f.key: widget.initial[f.key] ?? (f.kind == FieldKind.toggle ? false : null)};
  late final Map<String, TextEditingController> _text = {
    for (final f in widget.fields)
      if (f.kind == FieldKind.text || f.kind == FieldKind.lines || f.kind == FieldKind.number)
        f.key: TextEditingController(text: _show(widget.initial[f.key])),
  };
  String? _error;
  bool _busy = false;

  static String _show(Object? v) => v == null ? '' : (v is double && v == v.roundToDouble() ? '${v.toInt()}' : '$v');

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final out = Json.from(_values);
    for (final f in widget.fields) {
      final typed = _text[f.key]?.text.trim();
      if (typed != null) out[f.key] = typed.isEmpty ? null : (f.kind == FieldKind.number ? num.tryParse(typed) : typed);
      if (typed != null && typed.isNotEmpty && out[f.key] == null) return setState(() => _error = '${f.label} must be a number.');
      if (f.required && out[f.key] == null) return setState(() => _error = 'Add: ${f.label.toLowerCase()}.');
    }
    setState(() { _busy = true; _error = null; });
    try {
      await widget.onSave(out);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = errorText(e); });
    }
  }

  Widget _field(FieldSpec f) => switch (f.kind) {
        FieldKind.toggle => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(f.label),
            subtitle: f.hint == null ? null : Text(f.hint!),
            value: _values[f.key] == true,
            onChanged: (v) => setState(() => _values[f.key] = v),
          ),
        FieldKind.date => DateField(
            label: f.label,
            value: parseDay(_values[f.key]),
            clearable: !f.required,
            onChanged: (d) => setState(() => _values[f.key] = d == null ? null : isoDay(d)),
          ),
        FieldKind.choice => DropdownButtonFormField<String>(
            initialValue: f.options.containsKey(_values[f.key]) ? _values[f.key] as String : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: f.label),
            items: [for (final o in f.options.entries) DropdownMenuItem(value: o.key, child: Text(o.value, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _values[f.key] = v),
          ),
        _ => TextField(
            controller: _text[f.key],
            minLines: f.kind == FieldKind.lines ? 3 : 1,
            maxLines: f.kind == FieldKind.lines ? 8 : 1,
            keyboardType: f.kind == FieldKind.number ? const TextInputType.numberWithOptions(decimal: true) : null,
            decoration: InputDecoration(labelText: f.label, hintText: f.hint),
          ),
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text(widget.title, style: AppTypography.heading.copyWith(color: p.text, fontWeight: FontWeight.w700)),
      ),
      body: ListView(padding: ownerPagePadding(context), children: [
        if (widget.note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Text(widget.note!, style: AppTypography.body.copyWith(color: p.textSecondary)),
          ),
        for (final f in widget.fields) Padding(padding: const EdgeInsets.only(bottom: AppSpacing.lg), child: _field(f)),
        if (_error != null) SheetError(_error!),
        RepsiButton(text: widget.saveLabel, isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : _save),
      ]),
    );
  }
}

/// Loads a list with [load] and shows one row per item. [reload] runs again after an action.
class RecordPage extends ConsumerStatefulWidget {
  const RecordPage({super.key, required this.title, required this.load, required this.row, required this.empty, this.onAdd, this.addLabel = 'Add', this.header, this.actions});
  final String title;
  final Future<List<Json>> Function(ApiClient api) load;
  final Widget Function(BuildContext context, Json item, RecordActions run) row;
  final String empty;
  final String addLabel;
  final Future<void> Function(BuildContext context, RecordActions run)? onAdd;
  final Widget Function(BuildContext context, List<Json> items, RecordActions run)? header;
  final List<Widget> Function(BuildContext context, RecordActions run)? actions;

  @override
  ConsumerState<RecordPage> createState() => _RecordPageState();
}

/// What a row can do: call the API, then refresh the list and say what happened.
class RecordActions {
  RecordActions(this.api, this._run, this.reload);
  final ApiClient api;
  final Future<void> Function(Future<void> Function() work, String? done) _run;
  final Future<void> Function() reload;
  Future<void> call(Future<void> Function() work, [String? done]) => _run(work, done);
}

class _RecordPageState extends ConsumerState<RecordPage> {
  List<Json>? _items;
  Object? _error;
  late final _actions = RecordActions(ref.read(apiClientProvider), _run, _load);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.load(_actions.api);
      if (mounted) setState(() { _items = items; _error = null; });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _run(Future<void> Function() work, String? done) async {
    try {
      await work();
      if (mounted && done != null) showSnack(context, done);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return OwnerToolScaffold(
      title: widget.title,
      onRefresh: _load,
      actions: widget.actions?.call(context, _actions),
      floatingActionButton: widget.onAdd == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => widget.onAdd!(context, _actions),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(widget.addLabel),
            ),
      children: [
        if (_error != null) OwnerInlineError(message: errorText(_error!), onRetry: _load),
        if (items == null && _error == null) const OwnerListSkeleton(),
        if (items != null) ...[
          if (widget.header != null) widget.header!(context, items, _actions),
          if (items.isEmpty)
            OwnerInlineEmpty(icon: LucideIcons.inbox, message: widget.empty)
          else
            OwnerListPanel(children: [for (final i in items) widget.row(context, i, _actions)]),
        ],
      ],
    );
  }
}

/// One line of a list: title, details, status and an optional menu of actions.
class RecordRow extends StatelessWidget {
  const RecordRow({super.key, required this.title, this.details = '', this.status, this.tone = PillTone.neutral, this.onTap, this.menu = const {}});
  final String title;
  final String details;
  final String? status;
  final PillTone tone;
  final VoidCallback? onTap;
  final Map<String, VoidCallback> menu;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: Colors.transparent,
      child: ListTile(
        onTap: onTap,
        title: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(title, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
          if (status != null && status!.isNotEmpty) OwnerPill(status!, tone: tone),
        ]),
        subtitle: details.isEmpty ? null : Text(details, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
        trailing: menu.isEmpty
            ? null
            : PopupMenuButton<String>(
                tooltip: 'Options for $title',
                onSelected: (k) => menu[k]!(),
                itemBuilder: (_) => [for (final k in menu.keys) PopupMenuItem(value: k, child: Text(k))],
              ),
      ),
    );
  }
}

/// Lets the user choose a file and wraps it for upload. Null when they close the picker.
Future<MultipartFile?> pickUpload({List<String> extensions = const ['jpg', 'jpeg', 'png', 'webp']}) async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: extensions);
  if (file == null) return null;
  final ext = file.name.split('.').last.toLowerCase();
  final mime = switch (ext) { 'pdf' => 'application/pdf', 'csv' => 'text/csv', 'jpg' => 'image/jpeg', _ => 'image/$ext' };
  return MultipartFile.fromBytes(await file.readAsBytes(), filename: file.name, contentType: DioMediaType.parse(mime));
}

Future<void> downloadCsv(BuildContext context, ApiClient api, String path, String name, {Json? query}) async {
  try {
    final Uint8List bytes = await fetchBytes(api, path, query: query);
    if (context.mounted) await saveAndAnnounce(context, bytes, fileName: name, mimeType: 'text/csv');
  } catch (e) {
    if (context.mounted) showSnack(context, errorText(e), error: true);
  }
}
