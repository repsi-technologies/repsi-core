import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_search_field.dart';

/// Title, live search and content for the admin list pages. Search is debounced and sent to the
/// server (`?q=`), so it covers every tenant, not just the rows on screen.
class AdminListScaffold extends StatefulWidget {
  final String title;
  final String subtitle;
  final String searchHint;
  final Widget Function(BuildContext context, String query) builder;

  const AdminListScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.searchHint,
    required this.builder,
  });

  @override
  State<AdminListScaffold> createState() => _AdminListScaffoldState();
}

class _AdminListScaffoldState extends State<AdminListScaffold> {
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final desktop = box.maxWidth >= 900;
          final gutter = desktop ? 32.0 : 16.0;
          final search = SizedBox(
            width: desktop ? 340 : double.infinity,
            child: RepsiSearchField(hintText: widget.searchHint, onChanged: _onChanged, onClear: () => _onChanged('')),
          );
          final heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: AppTypography.heading.copyWith(fontSize: 26, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 2),
              Text(widget.subtitle, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
            ],
          );
          return ListView(
            padding: EdgeInsets.fromLTRB(gutter, desktop ? 28 : 16, gutter, 32),
            children: [
              if (desktop)
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: heading), search])
              else ...[
                heading,
                const SizedBox(height: 14),
                search,
              ],
              const SizedBox(height: 20),
              widget.builder(context, _query),
            ],
          );
        }),
      ),
    );
  }
}
