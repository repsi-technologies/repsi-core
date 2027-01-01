import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/web/classic_web.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';
import '../widgets/admin_markdown.dart';

AdminBadge postState(Object? state) => switch (state) {
      'published' => const AdminBadge('Live', tone: RepsiBadgeVariant.success),
      'scheduled' => const AdminBadge('Scheduled', tone: RepsiBadgeVariant.info),
      _ => const AdminBadge('Draft', tone: RepsiBadgeVariant.warning),
    };

/// Posts on repsi.app/blog.
class AdminBlogView extends ConsumerStatefulWidget {
  const AdminBlogView({super.key});
  @override
  ConsumerState<AdminBlogView> createState() => _AdminBlogViewState();
}

class _AdminBlogViewState extends ConsumerState<AdminBlogView> with AdminScreen {
  late final _posts = query(() => api.list('/superadmin/blog'));
  String _tab = 'all';
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final all = _posts.data ?? const <Json>[];
    int count(String s) => all.where((p) => p['state'] == s).length;
    final words = _q.toLowerCase();
    final rows = [
      for (final p in all)
        if ((_tab == 'all' || p['state'] == _tab) &&
            '${p['title']} ${p['category']} ${(p['tags'] as List? ?? const []).join(' ')}'.toLowerCase().contains(words))
          p,
    ];
    return AdminPage(
      title: 'Blog',
      description: 'Posts you publish here show on repsi.app/blog straight away.',
      onRefresh: _posts.reload,
      actions: [
        AdminButton('Open the blog', icon: LucideIcons.externalLink, onPressed: () => adminOpen('${ClassicWeb.origin}/blog')),
        if (can('content.write')) AdminButton('Write a post', icon: LucideIcons.plus, primary: true, onPressed: () => context.go('/admin/blog/new')),
      ],
      children: [
        AdminTabs(
          tabs: [
            ('all', 'All', all.length),
            ('published', 'Live', count('published')),
            ('scheduled', 'Scheduled', count('scheduled')),
            ('draft', 'Drafts', count('draft')),
          ],
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        AdminFilters([AdminSearchBox(hint: 'Search posts', onChanged: (v) => setState(() => _q = v))]),
        AdminTable(
          rows: _posts.data == null ? null : rows,
          loading: _posts.loading,
          error: _posts.error,
          onRetry: _posts.reload,
          empty: all.isEmpty ? 'No posts yet' : 'No posts match',
          emptyDetail: all.isEmpty ? 'Write the first one. It stays a draft until you publish it.' : null,
          onTap: (p) => context.go('/admin/blog/${p['id']}'),
          columns: [
            AdminColumn(
                'Post',
                (p) => Row(children: [
                      SizedBox(width: 64, child: AdminCover(url: p['cover_url'] as String?, title: '${p['title']}', small: true)),
                      const SizedBox(width: 12),
                      Expanded(child: AdminTwoLines('${p['title']}', '${p['category']}')),
                    ]),
                flex: 4,
                kind: AdminCell.title),
            AdminColumn('Goes live', (p) => p['state'] == 'draft' ? null : fmtDateTime(p['published_at']), from: 760),
            AdminColumn('Reads', (p) => fmtNum(asNum(p['views'])), width: 90, numeric: true),
            AdminColumn('Edited', (p) => timeAgo(p['updated_at']), from: 900),
            AdminColumn('Status', (p) => postState(p['state']), width: 120, kind: AdminCell.status),
          ],
        ),
      ],
    );
  }
}
