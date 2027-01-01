import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../admin_nav.dart';
import '../data/admin_client.dart';
import 'admin_kit.dart';

bool _open = false;

/// Finds a page, something to do, or a gym, member or trainer by name.
Future<void> showAdminSearch(BuildContext context) async {
  if (_open) return Navigator.of(context, rootNavigator: true).pop();
  _open = true;
  try {
    final path = await showAdminModal<String>(context, maxWidth: 640, (_) => const _AdminSearch());
    if (path != null && context.mounted) context.go(path);
  } finally {
    _open = false;
  }
}

class _AdminSearch extends ConsumerStatefulWidget {
  const _AdminSearch();
  @override
  ConsumerState<_AdminSearch> createState() => _AdminSearchState();
}

class _AdminSearchState extends ConsumerState<_AdminSearch> {
  final _text = TextEditingController();
  Timer? _wait;
  List<Json> _found = const [];
  bool _searching = false;
  String? _error;
  int _run = 0;

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _typed(String v) {
    final q = v.trim();
    final run = ++_run;
    _wait?.cancel();
    setState(() {
      _searching = q.length >= 2;
      _error = null;
      if (q.length < 2) _found = const [];
    });
    if (q.length < 2) return;
    _wait = Timer(const Duration(milliseconds: 250), () async {
      try {
        final found = await ref.read(adminClientProvider).list('/superadmin/search', {'q': q});
        if (mounted && run == _run) setState(() => _found = found);
      } catch (e) {
        if (mounted && run == _run) setState(() => _error = adminError(e));
      }
      if (mounted && run == _run) setState(() => _searching = false);
    });
  }

  static String _pathOf(Json r) {
    String q(Object? v) => Uri.encodeQueryComponent('${v ?? ''}');
    return switch (r['category']) {
      'gym' => '/admin/gyms/${r['id']}',
      'member' => '/admin/members?q=${q(r['title'])}',
      'trainer' => '/admin/trainers?q=${q(r['title'])}',
      _ => '/admin/users?q=${q(r['title'])}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final me = ref.watch(adminMeProvider).valueOrNull;
    final typed = _text.text.trim().toLowerCase();
    bool matches(String s) => typed.split(RegExp(r'\s+')).every(s.toLowerCase().contains);
    final jumps = <(IconData, String, String)>[
      for (final (label, path, icon, permission, more) in adminActions)
        if ((me?.can(permission) ?? false) && matches('$label $more')) (icon, label, path),
      for (final s in adminSections)
        if ((me?.can(s.permission) ?? false) && matches('${s.name} ${s.words}')) (s.icon, s.name, s.path),
    ].take(typed.isEmpty ? 8 : 6).toList();

    Widget row(IconData icon, String title, String? subtitle, String path, {Widget? trailing}) => ListTile(
          leading: Icon(icon, size: 18, color: p.textSecondary),
          title: Text(title, style: AppTypography.bodySecondary.copyWith(color: p.text, fontWeight: FontWeight.w600)),
          subtitle: subtitle == null || subtitle.isEmpty ? null : Text(subtitle, style: AppTypography.caption.copyWith(color: p.textMuted)),
          trailing: trailing ?? Icon(LucideIcons.chevronRight, size: 16, color: p.textMuted),
          dense: true,
          onTap: () => Navigator.pop(context, path),
        );

    return SizedBox(
      height: 520,
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _text,
              autofocus: true,
              onChanged: _typed,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) {
                if (typed.isEmpty) return;
                if (jumps.isNotEmpty) {
                  Navigator.pop(context, jumps.first.$3);
                } else if (_found.isNotEmpty) {
                  Navigator.pop(context, _pathOf(_found.first));
                }
              },
              decoration: adminInput(context,
                  hint: 'Find a gym, person or page',
                  prefix: const Icon(LucideIcons.search, size: 18),
                  suffix: IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(LucideIcons.x, size: 16))),
            ),
          ),
          Expanded(
            child: ListView(children: [
              for (final (icon, label, path) in jumps) row(icon, label, null, path),
              if (jumps.isNotEmpty) Divider(height: 12, color: p.border),
              if (_searching)
                const AdminEmpty('Searching gyms and people…', icon: LucideIcons.search)
              else if (_error != null)
                AdminEmpty(_error!, icon: LucideIcons.triangleAlert)
              else if (typed.length < 2)
                const AdminEmpty('Type a name to find a gym, member or trainer', icon: LucideIcons.search)
              else if (_found.isEmpty)
                const AdminEmpty('No gyms or people match')
              else
                for (final r in _found)
                  row(
                      switch (r['category']) { 'gym' => LucideIcons.building2, 'trainer' => LucideIcons.dumbbell, _ => LucideIcons.userRound },
                      '${r['title']}',
                      '${r['subtitle'] ?? ''}',
                      _pathOf(r),
                      trailing: r['badge'] == null ? null : AdminBadge('${r['badge']}')),
            ]),
          ),
        ]),
      ),
    );
  }
}
