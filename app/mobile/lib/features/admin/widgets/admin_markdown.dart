import 'package:flutter/material.dart';

import '../../../app/config/app_config.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import 'admin_kit.dart';

/// A post as readers see it. Follows the same small part of Markdown as repsi.app/blog: headings,
/// lists, quotes, pictures, links, bold, italic.
class AdminMarkdown extends StatelessWidget {
  const AdminMarkdown(this.text, {super.key});
  final String text;

  static final _inline = RegExp(
      r'!\[([^\]]*)\]\(([^\s)]+)\)|\[([^\]]+)\]\(([^\s)]+)\)|\*\*(.+?)\*\*|\*([^\s*](?:[^*]*[^\s*])?)\*|(?<!\w)_([^\s_](?:[^_]*[^\s_])?)_(?!\w)|`([^`]+)`');
  static final _start = RegExp(r'^(#{1,4}\s|>\s?|[-*+]\s|\d+[.)]\s|(-{3,}|\*{3,})$)');
  static final _bullet = RegExp(r'^[-*+]\s+');
  static final _number = RegExp(r'^\d+[.)]\s+');
  static final _heading = RegExp(r'^(#{1,4})\s+(.*)$');
  static final _line = RegExp(r'^(-{3,}|\*{3,})$');
  static final _safeLink = RegExp(r'^(https?://|mailto:|tel:)', caseSensitive: false);
  static final _safeImage = RegExp(r'^(https://|/api/v1/blog/images/)', caseSensitive: false);

  List<InlineSpan> _spans(BuildContext context, String s) {
    final p = context.palette;
    final out = <InlineSpan>[];
    var last = 0;
    for (final m in _inline.allMatches(s)) {
      if (m.start > last) out.add(TextSpan(text: s.substring(last, m.start)));
      last = m.end;
      if (m[2] != null) {
        out.add(_safeImage.hasMatch(m[2]!) ? WidgetSpan(child: AdminPicture(m[2]!, label: m[1])) : TextSpan(text: m[0]));
      } else if (m[4] != null) {
        out.add(_safeLink.hasMatch(m[4]!)
            ? WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: InkWell(
                  onTap: () => adminOpen(m[4]!),
                  child: Text(m[3]!,
                      style: AppTypography.body
                          .copyWith(fontSize: 17, color: p.primaryDark, fontWeight: FontWeight.w600, decoration: TextDecoration.underline)),
                ))
            : TextSpan(text: m[0]));
      } else if (m[5] != null) {
        out.add(TextSpan(style: TextStyle(fontWeight: FontWeight.w700, color: p.text), children: _spans(context, m[5]!)));
      } else if (m[8] != null) {
        out.add(TextSpan(text: m[8], style: TextStyle(fontFamily: 'monospace', backgroundColor: p.surfaceSecondary)));
      } else {
        out.add(TextSpan(style: const TextStyle(fontStyle: FontStyle.italic), children: _spans(context, (m[6] ?? m[7])!)));
      }
    }
    if (last < s.length) out.add(TextSpan(text: s.substring(last)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final body = AppTypography.body.copyWith(fontSize: 17, height: 1.6, color: p.textSecondary);
    Text rich(String s, [TextStyle? style]) => Text.rich(TextSpan(children: _spans(context, s)), style: style ?? body);
    final lines = [for (final l in text.replaceAll(RegExp(r'\r\n?'), '\n').split('\n')) l.trim()];
    final blocks = <Widget>[];
    var i = 0;
    List<String> take(bool Function(String) test) {
      final got = <String>[];
      while (i < lines.length && lines[i].isNotEmpty && test(lines[i])) {
        got.add(lines[i++]);
      }
      return got;
    }

    Widget item(String mark, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 28, child: Text(mark, style: body)),
            Expanded(child: rich(s)),
          ]),
        );

    while (i < lines.length) {
      final line = lines[i];
      if (line.isEmpty) {
        i++;
        continue;
      }
      final heading = _heading.firstMatch(line);
      if (heading != null) {
        i++;
        final big = heading[1]!.length <= 2;
        blocks.add(Padding(
            padding: const EdgeInsets.only(top: 10), child: rich(heading[2]!, AppTypography.heading.copyWith(fontSize: big ? 26 : 20, color: p.text))));
      } else if (_line.hasMatch(line)) {
        i++;
        blocks.add(Divider(color: p.border));
      } else if (line.startsWith('>')) {
        final quote = take((l) => l.startsWith('>')).map((l) => l.replaceFirst(RegExp(r'^>\s?'), '')).join(' ');
        blocks.add(Container(
          padding: const EdgeInsets.only(left: 16),
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: AppColors.primary, width: 4))),
          child: rich(quote, body.copyWith(color: p.text, fontSize: 18)),
        ));
      } else if (_bullet.hasMatch(line)) {
        blocks.add(Column(children: [for (final l in take(_bullet.hasMatch)) item('•', l.replaceFirst(_bullet, ''))]));
      } else if (_number.hasMatch(line)) {
        final start = int.parse(RegExp(r'^\d+').stringMatch(line)!);
        blocks.add(Column(children: [for (final (n, l) in take(_number.hasMatch).indexed) item('${start + n}.', l.replaceFirst(_number, ''))]));
      } else {
        i++;
        blocks.add(rich([line, ...take((l) => !_start.hasMatch(l))].join('\n')));
      }
    }
    return SelectionArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (n, b) in blocks.indexed) Padding(padding: EdgeInsets.only(top: n == 0 ? 0 : 16), child: b),
      ]),
    );
  }
}

/// A picture from the server or the web, with a plain box where it can't be shown.
class AdminPicture extends StatelessWidget {
  const AdminPicture(this.url, {super.key, this.label, this.fit = BoxFit.contain});
  final String url;
  final String? label;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
        child: Image.network(
          AppConfig.resolveMediaUrl(url) ?? url,
          fit: fit,
          semanticLabel: label,
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (context, _, __) => Container(
              padding: const EdgeInsets.all(12),
              color: context.palette.surfaceSecondary,
              alignment: Alignment.center,
              child: const AdminText("This picture can't be shown", small: true, muted: true)),
        ),
      );
}

/// A post's picture, or its title on the brand orange when it has none.
class AdminCover extends StatelessWidget {
  const AdminCover({super.key, this.url, required this.title, this.small = false});
  final String? url;
  final String title;
  final bool small;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: (url ?? '').isNotEmpty
              ? AdminPicture(url!, fit: BoxFit.cover)
              : ColoredBox(
                  color: AppColors.primary,
                  child: small
                      ? null
                      : Padding(
                          padding: const EdgeInsets.all(14),
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Text(title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.heading.copyWith(fontSize: 20, height: 1.15, color: AppColors.ink)),
                          ),
                        ),
                ),
        ),
      );
}
