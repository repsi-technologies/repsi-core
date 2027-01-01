import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';
import 'admin_shop_view.dart';

/// What partner shops bring in, and who the partners are.
class AdminAffiliatesView extends ConsumerStatefulWidget {
  const AdminAffiliatesView({super.key});
  @override
  ConsumerState<AdminAffiliatesView> createState() => _AdminAffiliatesViewState();
}

class _AdminAffiliatesViewState extends ConsumerState<AdminAffiliatesView> with AdminScreen {
  static const _root = '/superadmin/commerce/affiliates';
  String _tab = 'performance';
  String _start = isoDaysAgo(29), _end = isoDaysAgo(0);
  late final _numbers = query(() => api.map('$_root/performance', {'start': _start, 'end': _end}));
  late final _partners = query(() => api.list('$_root/partners'));

  void _form([Json? p]) => ask(
        p == null ? 'Add partner' : 'Edit partner',
        maxWidth: 560,
        fields: [
          AdminField('name', 'Name', initial: p?['name'], required: true, half: true),
          AdminField('merchant', 'Store', type: AdminInput.select, initial: p?['merchant'] ?? 'other', options: shopMerchants, half: true),
          AdminField('website_url', 'Website', type: AdminInput.url, initial: p?['website_url']),
          AdminField('tracking_tag', 'Tracking tag', initial: p?['tracking_tag'], half: true),
          AdminField('commission_rate_pct', 'Commission %', type: AdminInput.number, initial: p?['commission_rate_pct'], min: 0, max: 100, half: true),
          AdminField('contact_email', 'Contact email', type: AdminInput.email, initial: p?['contact_email']),
          AdminField('notes', 'Notes', type: AdminInput.multiline, lines: 2, initial: p?['notes']),
          AdminField('is_active', 'Active', type: AdminInput.toggle, initial: p?['is_active'] ?? true),
        ],
        submit: 'Save partner',
        done: 'Partner saved',
        onSubmit: (v) {
          final body = {
            for (final e in v.entries) e.key: e.value == '' ? null : e.value,
            'commission_rate_pct': num.tryParse('${v['commission_rate_pct']}'),
          };
          return p == null ? api.post('$_root/partners', body) : api.put('$_root/partners/${p['id']}', body);
        },
      );

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Affiliates',
        description: "Repsi counts the clicks. Orders and commission come from the partners' own dashboards and are typed in on each product.",
        onRefresh: () => Future.wait([_numbers.reload(), _partners.reload()]),
        actions: [
          if (_tab == 'performance')
            AdminDateRange(
                start: _start,
                end: _end,
                onChanged: (s, e) => setState(() {
                      _start = s;
                      _end = e;
                      _numbers.reload();
                    }))
          else if (can('shop.write'))
            AdminButton('Add partner', icon: LucideIcons.plus, primary: true, onPressed: _form),
        ],
        children: [
          AdminTabs(
            tabs: [('performance', 'Results', null), ('partners', 'Partners', _partners.data?.length)],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          if (_tab == 'performance') AdminResult(_numbers, rows: 8, _results) else _partnerList(),
        ],
      );

  Widget _results(Json d) {
    final products = asList(d['products']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AdminStats([
        AdminStat('Clicks', fmtNum(asNum(d['clicks']))),
        for (final m in asList(d['by_merchant']).take(3))
          AdminStat('${shopMerchants[m['merchant']] ?? words(m['merchant'])} clicks', fmtNum(asNum(m['clicks'])),
              hint: '${fmtNum(asNum(m['conversions']))} orders · ${fmtMoney(asNum(m['commission']))}'),
      ]),
      const SizedBox(height: 16),
      AdminSplit(left: [
        AdminPanel(title: 'Clicks per day', child: AdminTrend(asList(d['series']), name: 'Clicks')),
      ], right: [
        AdminPanel(title: 'Most clicked products', child: AdminBars(products.take(8).toList(), x: 'title', y: 'clicks')),
      ]),
      const SizedBox(height: 16),
      AdminTable(
        rows: products,
        empty: 'No products yet',
        columns: [
          AdminColumn('Product', (p) => AdminText('${p['title']}', bold: true, lines: 2), flex: 4, kind: AdminCell.title),
          AdminColumn('Store', (p) => shopMerchants[p['merchant']] ?? words(p['merchant'])),
          AdminColumn('Clicks', (p) => fmtNum(asNum(p['clicks'])), numeric: true),
          AdminColumn('Orders', (p) => fmtNum(asNum(p['conversions'])), numeric: true),
          AdminColumn('Order rate', (p) => p['conversion_rate_pct'] == null ? null : '${p['conversion_rate_pct']}%', numeric: true, from: 760),
          AdminColumn('Commission', (p) => fmtMoney(asNum(p['commission'])), numeric: true),
        ],
      ),
      if (or(d['note'], '').isNotEmpty) AdminNote('${d['note']}'),
    ]);
  }

  Widget _partnerList() => AdminTable.of(
        _partners,
        empty: 'No affiliate partners',
        emptyDetail: 'Add Amazon Associates, Nutrabay or another partner.',
        columns: [
          AdminColumn('Partner', (p) => AdminTwoLines('${p['name']}', p['website_url'] as String?), flex: 3, kind: AdminCell.title),
          AdminColumn('Store', (p) => shopMerchants[p['merchant']] ?? words(p['merchant'])),
          AdminColumn('Commission', (p) => p['commission_rate_pct'] == null ? null : '${p['commission_rate_pct']}%'),
          AdminColumn('Products', (p) => fmtNum(asNum(p['products']))),
          AdminColumn('Tracking tag', (p) => p['tracking_tag'], from: 900),
          AdminColumn('Status', (p) => AdminBadge.status(p['is_active'] == true ? 'active' : 'inactive'), width: 110, kind: AdminCell.status),
          AdminColumn('', (p) => can('shop.write') ? AdminButton('Edit', onPressed: () => _form(p)) : null, width: 90, kind: AdminCell.actions),
        ],
      );
}
