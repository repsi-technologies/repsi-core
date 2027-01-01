import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_time.dart';
import '../../../core/web/classic_web.dart';
import '../../../core/web/leave_guard.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';
import '../widgets/admin_markdown.dart';
import 'admin_blog_view.dart';

/// Everything typed for one post.
@immutable
class _Draft {
  const _Draft(this.text, {this.cover = '', this.when, this.later = false});
  factory _Draft.of(Json p) => _Draft(
        {
          for (final k in _keys) k: k == 'tags' ? (p['tags'] as List? ?? const []).join(', ') : '${p[k] ?? ''}',
        },
        cover: '${p['cover_url'] ?? ''}',
        later: p['state'] == 'scheduled',
        when: p['state'] == 'scheduled' ? parseApiDateTime(p['published_at']) : null,
      );
  static const _keys = ['title', 'slug', 'summary', 'body', 'category', 'tags', 'author_name', 'seo_title', 'seo_description'];
  static final blank = _Draft({for (final k in _keys) k: '', 'category': 'Gym business', 'author_name': 'Repsi'});

  final Map<String, String> text;
  final String cover;
  final DateTime? when;
  final bool later;

  _Draft copyWith({Map<String, String>? text, String? cover, DateTime? when, bool? later}) =>
      _Draft(text ?? this.text, cover: cover ?? this.cover, when: when ?? this.when, later: later ?? this.later);

  bool same(_Draft o) => mapEquals(text, o.text) && cover == o.cover && later == o.later && (!later || when == o.when);
}

/// Writes one post: the text on the left, when and how it shows on the right.
class AdminPostView extends ConsumerStatefulWidget {
  const AdminPostView(this.id, {super.key});

  /// A post, or `new`.
  final String id;
  @override
  ConsumerState<AdminPostView> createState() => _AdminPostViewState();
}

class _AdminPostViewState extends ConsumerState<AdminPostView> with AdminScreen {
  /// Writing that was not saved before the page was left, kept until the app closes.
  static final _unsaved = <String, _Draft>{};

  late final _posts = query(() async {
    final rows = await api.list('/superadmin/blog');
    _begin(rows);
    return rows;
  });
  Json? _post;
  bool _started = false;
  _Draft _draft = _Draft.blank;
  _Draft _saved = _Draft.blank;
  late final _text = {for (final k in _Draft._keys) k: TextEditingController()};
  final _undo = UndoHistoryController();
  final _bodyFocus = FocusNode();
  bool _preview = false;
  String? _busy;
  bool _uploading = false;
  String? _error;

  bool get _dirty => _started && !_draft.same(_saved);
  String get _key => '${_post?['id'] ?? 'new'}';
  Object? get _state => _post?['state'];

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_shortcut);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_shortcut);
    guardLeaving(false);
    if (_dirty) _unsaved[_key] = _draft;
    for (final c in _text.values) {
      c.dispose();
    }
    _undo.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  bool _shortcut(KeyEvent e) {
    final keys = HardwareKeyboard.instance;
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.keyS || !(keys.isControlPressed || keys.isMetaPressed)) return false;
    if (_started && _busy == null && ref.read(adminMeProvider).valueOrNull?.can('content.write') == true) _save('${_post?['status'] ?? 'draft'}');
    return true;
  }

  /// Fills the editor once. Reading the list again never touches what is being written.
  void _begin(List<Json> rows) {
    if (_started || !mounted) return;
    if (widget.id != 'new') {
      for (final p in rows) {
        if (p['id'] == widget.id) _post = p;
      }
      if (_post == null) return;
    }
    _saved = _post == null ? _Draft.blank : _Draft.of(_post!);
    final kept = _unsaved.remove(_key);
    _show(kept ?? _saved);
    _started = true;
    if (kept != null) guardLeaving(true);
    if (kept != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? toast('Your unsaved changes are back') : null);
  }

  void _show(_Draft d) {
    _draft = d;
    for (final k in _Draft._keys) {
      if (_text[k]!.text != d.text[k]) _text[k]!.text = d.text[k]!;
    }
  }

  void _change(_Draft d) {
    setState(() => _draft = d);
    guardLeaving(_dirty);
  }

  void _typed(String key, String v) => _change(_draft.copyWith(text: {..._draft.text, key: v}));

  Future<void> _save(String status) async {
    final t = _draft.text;
    if (t['title']!.trim().length < 3) return setState(() => _error = 'Give the post a title first.');
    if (status == 'published' && _draft.later && _draft.when == null) return setState(() => _error = 'Choose the day and time it should go live.');
    final waiting = parseApiDateTime(_post?['published_at'])?.isAfter(DateTime.now()) ?? false;
    final at = _draft.later && _draft.when != null
        ? _draft.when
        : status == 'published' && (waiting || _post?['published_at'] == null)
            ? DateTime.now()
            : null;
    setState(() {
      _busy = status;
      _error = null;
    });
    String? text(String k) => t[k]!.trim().isEmpty ? null : t[k]!.trim();
    try {
      final body = {
        for (final k in const ['title', 'summary', 'body', 'category', 'author_name']) k: t[k],
        'slug': text('slug'),
        'seo_title': text('seo_title'),
        'seo_description': text('seo_description'),
        'tags': t['tags']!.split(','),
        'cover_url': _draft.cover.isEmpty ? null : _draft.cover,
        'status': status,
        'published_at': at?.toUtc().toIso8601String(),
      };
      final sent = _draft;
      final first = _post == null;
      final out = asJson(first ? await api.post('/superadmin/blog', body) : await api.put('/superadmin/blog/${_post!['id']}', body));
      if (!mounted) return;
      setState(() {
        _post = out;
        _saved = _Draft.of(out);
        // Anything typed while it was saving stays, and counts as not saved.
        if (identical(_draft, sent)) _show(_saved);
      });
      guardLeaving(_dirty);
      // The address now names the post, and the editor stays as it is.
      if (first) SystemNavigator.routeInformationUpdated(uri: Uri(path: '/admin/blog/${out['id']}'), replace: true);
      toast(switch (out['state']) {
        'published' => "It's live on repsi.app",
        'scheduled' => 'Goes live ${fmtDateTime(out['published_at'])}',
        _ => 'Draft saved',
      });
    } catch (e) {
      if (mounted) setState(() => _error = adminError(e));
    }
    if (mounted) setState(() => _busy = null);
  }

  Future<void> _takeDown() async {
    final live = _state == 'published';
    final ok = await showAdminForm(context,
        title: live ? 'Take this post down?' : 'Cancel the schedule?',
        description: live ? 'It leaves repsi.app at once and becomes a draft, so you can publish it again.' : 'The post becomes a draft.',
        submit: live ? 'Take down' : 'Cancel schedule',
        onSubmit: (_) async => null);
    if (ok) await _save('draft');
  }

  Future<void> _delete() async {
    final ok = await showAdminForm(context,
        title: 'Delete this draft?',
        description: "This can't be undone.",
        submit: 'Delete',
        danger: true,
        onSubmit: (_) => api.delete('/superadmin/blog/${_post!['id']}'));
    if (!ok || !mounted) return;
    setState(() => _saved = _draft);
    toast('Draft deleted');
    context.go('/admin/blog');
  }

  /// Uploads a picture and gives back its address and a name for it.
  Future<(String url, String name)?> _upload() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return null;
    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) throw const FormatException('The picture must be 5 MB or smaller.');
      final png = bytes.length > 8 && bytes[0] == 0x89, webp = bytes.length > 12 && bytes[8] == 0x57 && bytes[9] == 0x45;
      final mime = png ? 'image/png' : webp ? 'image/webp' : 'image/jpeg';
      final out = asJson(await api.upload('/superadmin/blog/images', bytes, file.name, mime));
      return ('${out['url']}', file.name.replaceFirst(RegExp(r'\.\w+$'), '').replaceAll(RegExp(r'[-_\[\]()]+'), ' ').trim());
    } catch (e) {
      if (mounted) toast(adminError(e), error: true);
      return null;
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // ─── Text tools ──────────────────────────────────────────────────────────

  /// Puts text over the selection and selects the sample part of it. Undo takes it back.
  void _put(String Function(String selected) make, {int from = 0, int Function(String made)? to}) {
    final c = _text['body']!;
    final at = c.selection.isValid ? c.selection : TextSelection.collapsed(offset: c.text.length);
    final made = make(at.textInside(c.text));
    c.value = TextEditingValue(
      text: c.text.replaceRange(at.start, at.end, made),
      selection: TextSelection(baseOffset: at.start + from, extentOffset: at.start + (to?.call(made) ?? made.length)),
    );
    _typed('body', c.text);
    _bodyFocus.requestFocus();
  }

  void _wrap(String mark, String sample) =>
      _put((s) => '$mark${s.isEmpty ? sample : s}$mark', from: mark.length, to: (made) => made.length - mark.length);

  void _lines(String Function(int n) mark, String sample) =>
      _put((s) => [for (final (n, l) in (s.isEmpty ? sample : s).split('\n').indexed) '${mark(n)}$l'].join('\n'));

  List<(String, IconData, VoidCallback)> get _tools => [
        ('Heading', LucideIcons.heading2, () => _lines((_) => '## ', 'Heading')),
        ('Bold', LucideIcons.bold, () => _wrap('**', 'bold text')),
        ('Italic', LucideIcons.italic, () => _wrap('*', 'italic text')),
        ('List', LucideIcons.list, () => _lines((_) => '- ', 'First point')),
        ('Numbered list', LucideIcons.listOrdered, () => _lines((n) => '${n + 1}. ', 'First step')),
        ('Quote', LucideIcons.quote, () => _lines((_) => '> ', 'Quote')),
        ('Link', LucideIcons.link2, () => _put((s) => '[${s.isEmpty ? 'link text' : s}](https://)', from: 1, to: (made) => made.indexOf(']('))),
      ];

  // ─── Page ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return AdminPage(title: 'Post', back: const ('Blog', '/admin/blog'), children: [
        if (_posts.error != null)
          AdminFailed(_posts.error!, onRetry: _posts.reload)
        else if (_posts.data == null)
          const AdminSkeleton(rows: 8)
        else
          const AdminFailed('This post no longer exists.'),
      ]);
    }
    final write = can('content.write'), live = _state == 'published', up = _post?['status'] == 'published';
    return AdminPage(
      title: _post == null ? 'New post' : 'Edit post',
      back: const ('Blog', '/admin/blog'),
      titleExtra: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        postState(_state),
        AdminText(_dirty ? 'Not saved yet' : _post == null ? 'Stays a draft until you publish it' : 'Saved', small: true, muted: true),
      ]),
      actions: [
        if (live) AdminButton('View', icon: LucideIcons.externalLink, onPressed: () => adminOpen('${ClassicWeb.origin}/blog/${_post!['slug']}')),
        if (write && up) ...[
          AdminButton(live ? 'Take down' : 'Cancel schedule', onPressed: _busy != null ? null : _takeDown),
          AdminButton('Save changes', primary: true, busy: _busy == 'published', onPressed: !_dirty || _busy != null ? null : () => _save('published')),
        ] else if (write) ...[
          AdminButton('Save draft', busy: _busy == 'draft', onPressed: !_dirty || _busy != null ? null : () => _save('draft')),
          AdminButton(_draft.later ? 'Schedule' : 'Publish',
              primary: true, busy: _busy == 'published', onPressed: _busy != null ? null : () => _save('published')),
        ],
      ],
      children: [
        if (_error != null) AdminBanner(_error!, error: true),
        AdminSplit(leftFlex: 5, rightFlex: 2, from: 980, left: [_writing(write)], right: [
          _when(write, live),
          _cover(write),
          _about(write),
          _google(write, live),
          if (write && _post != null && _post!['status'] == 'draft')
            SizedBox(width: double.infinity, child: AdminButton('Delete this draft', icon: LucideIcons.trash2, danger: true, onPressed: _delete)),
        ]),
      ],
    );
  }

  Widget _writing(bool write) {
    final p = context.palette;
    final body = _draft.text['body']!;
    final count = RegExp(r'\S+').allMatches(body).length;
    return AdminPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: _text['title'],
          readOnly: !write,
          maxLines: null,
          maxLength: 160,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          onChanged: (v) => _typed('title', v.replaceAll('\n', ' ')),
          style: AppTypography.heading.copyWith(fontSize: 28, color: p.text),
          decoration: const InputDecoration(
              hintText: 'Title', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero),
        ),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
          AdminChoices(value: _preview ? 'preview' : 'write', options: const {'write': 'Write', 'preview': 'Preview'}, onChanged: (v) => setState(() => _preview = v == 'preview')),
          if (!_preview && write)
            Wrap(children: [
              for (final (label, icon, run) in _tools) IconButton(tooltip: label, icon: Icon(icon, size: 18), onPressed: run),
              IconButton(
                tooltip: 'Picture',
                icon: _uploading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(LucideIcons.imagePlus, size: 18),
                onPressed: _uploading
                    ? null
                    : () async {
                        final made = await _upload();
                        if (made != null && mounted) _put((_) => '\n\n![${made.$2}](${made.$1})\n\n');
                      },
              ),
              ValueListenableBuilder(
                valueListenable: _undo,
                builder: (_, u, __) => Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: 'Undo', icon: const Icon(LucideIcons.undo2, size: 18), onPressed: u.canUndo ? _undo.undo : null),
                  IconButton(tooltip: 'Redo', icon: const Icon(LucideIcons.redo2, size: 18), onPressed: u.canRedo ? _undo.redo : null),
                ]),
              ),
            ]),
        ]),
        const SizedBox(height: 10),
        if (_preview)
          Container(
            constraints: const BoxConstraints(minHeight: 360),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: body.trim().isEmpty ? const AdminText('Nothing written yet.', muted: true) : AdminMarkdown(body),
          )
        else
          TextField(
            controller: _text['body'],
            focusNode: _bodyFocus,
            undoController: _undo,
            readOnly: !write,
            minLines: 18,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            onChanged: (v) => _typed('body', v),
            style: AppTypography.body.copyWith(fontSize: 16, height: 1.6, color: p.text),
            decoration: adminInput(context, hint: 'Write here. Leave an empty line between paragraphs.'),
          ),
        AdminNote('${fmtNum(count)} words · ${(count / 200).round().clamp(1, 999)} min read', top: 8),
      ]),
    );
  }

  Widget _when(bool write, bool live) => AdminPanel(
        title: 'When',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const AdminText('Publish later'),
            value: _draft.later,
            onChanged: !write || live ? null : (v) => _change(_draft.copyWith(later: v)),
          ),
          if (_draft.later) ...[
            AdminButton(_draft.when == null ? 'Choose day and time' : fmtDateTime(_draft.when!.toUtc().toIso8601String()),
                icon: LucideIcons.calendarDays,
                onPressed: !write
                    ? null
                    : () async {
                        final at = await pickAdminDate(context, _draft.when, time: true);
                        if (at != null && mounted) _change(_draft.copyWith(when: at));
                      }),
            const AdminNote('In your own time zone.', top: 6),
          ],
          if (live) AdminNote('Live since ${fmtDateTime(_post!['published_at'])} · ${fmtNum(asNum(_post!['views']))} reads', top: 4),
        ]),
      );

  Widget _cover(bool write) => AdminPanel(
        title: 'Cover picture',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AdminCover(url: _draft.cover, title: or(_draft.text['title'], 'Your post')),
          if (write) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              AdminButton(_draft.cover.isEmpty ? 'Upload' : 'Change', icon: LucideIcons.upload, busy: _uploading, onPressed: () async {
                final made = await _upload();
                if (made != null && mounted) _change(_draft.copyWith(cover: made.$1));
              }),
              if (_draft.cover.isNotEmpty) AdminButton('Remove', onPressed: () => _change(_draft.copyWith(cover: ''))),
            ]),
          ],
          const AdminNote('PNG, JPG or WebP, up to 5 MB. Without one, the title is shown on orange.'),
        ]),
      );

  Widget _about(bool write) {
    final topics = {for (final p in _posts.data ?? const <Json>[]) '${p['category']}'}.toList()..sort();
    return AdminPanel(
      title: 'About the post',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _input('summary', 'Summary', write, lines: 3, max: 400, hint: 'Shown in the list and when shared. ${_draft.text['summary']!.length}/400'),
        _input('category', 'Topic', write, max: 60),
        if (write && topics.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in topics.take(8))
                ActionChip(
                    label: Text(t),
                    onPressed: () {
                      _text['category']!.text = t;
                      _typed('category', t);
                    }),
            ]),
          ),
        _input('tags', 'Tags', write, hint: 'Separate with commas.'),
        _input('author_name', 'Written by', write, max: 120),
      ]),
    );
  }

  Widget _google(bool write, bool live) {
    final p = context.palette, t = _draft.text;
    final address = or(t['slug'], or(t['title']!.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), ''), 'your-post'));
    return AdminPanel(
      title: 'On Google',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminText('repsi.app › blog › $address', small: true, muted: true, lines: 1),
            Text(or(t['seo_title'], or(t['title'], 'Your title')),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.body.copyWith(color: p.info, fontWeight: FontWeight.w600)),
            AdminText(or(t['seo_description'], or(t['summary'], 'Your summary')), small: true, lines: 2),
          ]),
        ),
        _input('slug', 'Web address', write,
            max: 120, example: address, hint: live ? 'Changing it breaks links people already shared.' : "Left empty, it's made from the title."),
        _input('seo_title', 'Title on Google (optional)', write, max: 160),
        _input('seo_description', 'Text on Google (optional)', write, lines: 2, max: 320),
      ]),
    );
  }

  Widget _input(String key, String label, bool write, {int lines = 1, int? max, String? hint, String? example}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: _text[key],
          readOnly: !write,
          minLines: lines,
          maxLines: lines == 1 ? 1 : null,
          inputFormatters: [
            if (max != null) LengthLimitingTextInputFormatter(max),
            if (key == 'slug')
              TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toLowerCase().replaceAll(RegExp(r'\s'), '-'))),
          ],
          onChanged: (v) => _typed(key, v),
          style: AppTypography.bodySecondary.copyWith(color: context.palette.text),
          decoration: adminInput(context, label: label, helper: hint, hint: example),
        ),
      );
}
