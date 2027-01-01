import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/admin_client.dart';
import '../data/shop_import.dart';
import '../widgets/admin_kit.dart';

const shopMerchants = {'amazon': 'Amazon', 'nutrabay': 'Nutrabay', 'other': 'Other'};

/// Sponsored products members see in the shop.
class AdminShopView extends ConsumerStatefulWidget {
  const AdminShopView({super.key});
  @override
  ConsumerState<AdminShopView> createState() => _AdminShopViewState();
}

class _AdminShopViewState extends ConsumerState<AdminShopView> with AdminScreen {
  static const _root = '/superadmin/commerce/shop';
  String _tab = 'products';
  String _q = '', _category = '';
  late final _offers = query(() => api.list('/shop/admin/offers'));
  late final _pending = query(() => api.list('$_root/pending'));
  late final _categories = query(() => api.list('$_root/categories'));
  late final _partners = query(() => api.list('/superadmin/commerce/affiliates/partners'));
  late final _stats = query(() => api.map('/shop/admin/stats', {'days': 30}));

  void _form([Json? o]) {
    String? given(Object? v) => '${v ?? ''}'.trim().isEmpty ? null : '$v'.trim();
    ask(
      o == null ? 'Add product' : 'Edit product',
      maxWidth: 640,
      fields: [
        AdminField('title', 'Title', initial: o?['title'], required: true),
        AdminField('partner_name', 'Brand', initial: o?['partner_name'], required: true, half: true),
        AdminField('price_label', 'Price shown', initial: o?['price_label'], example: '₹1,299', half: true),
        AdminField('category', 'Category',
            type: AdminInput.select,
            initial: o?['category'] ?? 'supplements',
            half: true,
            options: {
              for (final c in _categories.data ?? const <Json>[]) '${c['name']}': words(c['name']),
              if ((_categories.data ?? const []).isEmpty) 'supplements': 'Supplements',
            }),
        AdminField('merchant', 'Store', type: AdminInput.select, initial: o?['merchant'] ?? 'other', options: shopMerchants, half: true),
        AdminField('destination_url', 'Affiliate link', type: AdminInput.url, initial: o?['destination_url'] ?? 'https://', required: true, minLength: 12),
        AdminField('image_url', 'Picture link', type: AdminInput.url, initial: o?['image_url']),
        AdminField('description', 'Description', type: AdminInput.multiline, lines: 3, initial: o?['description']),
        AdminField('coupon_code', 'Coupon code', initial: o?['coupon_code'], half: true),
        AdminField('partner_id', 'Affiliate partner',
            type: AdminInput.select,
            initial: o?['partner_id'] ?? '',
            options: {'': 'None', for (final p in _partners.data ?? const <Json>[]) '${p['id']}': '${p['name']}'},
            half: true),
        AdminField('goal_tags', 'Goals', initial: (o?['goal_tags'] as List?)?.join(','), hint: 'Separate with commas. Used to suggest products.', half: true),
        AdminField('rank', 'Place in the list', type: AdminInput.number, initial: o?['rank'] ?? 100, required: true, hint: 'Lower shows first.', half: true),
        AdminField('conversions', 'Orders', type: AdminInput.number, initial: o?['conversions'] ?? 0, required: true, hint: "From the partner's dashboard.", half: true),
        AdminField('commission_total', 'Commission earned (₹)', type: AdminInput.number, initial: o?['commission_total'] ?? 0, required: true, half: true),
        AdminField('is_featured', 'Featured', type: AdminInput.toggle, initial: o?['is_featured'] ?? false),
        AdminField('is_active', 'Visible', type: AdminInput.toggle, initial: o?['is_active'] ?? true),
      ],
      submit: 'Save product',
      done: o == null ? 'Product saved' : 'Product updated',
      onSubmit: (v) {
        final body = {
          // Fields the form doesn't show (rating, disclosure) are sent back as they were.
          ...?o,
          ...v,
          for (final k in const ['description', 'image_url', 'price_label', 'coupon_code', 'partner_id', 'goal_tags']) k: given(v[k]),
          'rank': num.parse('${v['rank']}').round(),
          'conversions': num.parse('${v['conversions']}').round(),
          'commission_total': num.parse('${v['commission_total']}'),
        };
        return o == null ? api.post('/shop/admin/offers', body) : api.put('/shop/admin/offers/${o['id']}', body);
      },
    );
  }

  Future<void> _many() async {
    var added = 0, there = 0;
    final ok = await ask(
      'Add many products',
      maxWidth: 640,
      fields: [
        const AdminField('merchant', 'Store', type: AdminInput.select, initial: 'nutrabay', options: shopMerchants),
        const AdminField('text', 'Products',
            type: AdminInput.multiline,
            lines: 8,
            required: true,
            example: 'title\tbrand\tcategory\tprice\tlink\timage',
            hint: 'Copy the rows from your sheet, with the heading row. Needed: title, link. Optional: brand, category, price, image, description, '
                'coupon, rating, goals. Use your own affiliate links, or no commission is counted.'),
      ],
      extra: (v) {
        final r = parseProducts('${v['text']}', '${v['merchant']}');
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (r.items.isNotEmpty) AdminText('${r.items.length} ${r.items.length == 1 ? 'product' : 'products'} ready to add', bold: true),
          for (final p in r.problems.take(8)) AdminText(p, small: true),
          if (r.problems.length > 8) AdminText('and ${r.problems.length - 8} more', small: true),
        ]);
      },
      check: (v) {
        final r = parseProducts('${v['text']}', '${v['merchant']}');
        return r.problems.isNotEmpty ? 'Fix the rows listed above first.' : r.items.isEmpty ? 'There are no products in these rows.' : null;
      },
      submit: 'Add products',
      onSubmit: (v) async {
        final items = parseProducts('${v['text']}', '${v['merchant']}').items;
        for (var i = added + there; i < items.length; i += 200) {
          final out = asJson(await api.post('/shop/admin/offers/bulk', {'items': items.skip(i).take(200).toList()}));
          added += asNum(out['added']).toInt();
          there += asNum(out['already_there']).toInt();
        }
        return null;
      },
    );
    if (ok && mounted) toast('$added added${there > 0 ? ', $there already in the shop' : ''}');
  }

  Future<bool> _show(Json o, Json change, String done) => attempt(() => api.patch('$_root/offers/${o['id']}/merchandising', change), done);

  void _reject(Json p) => ask(
        'Reject ${p['title']}?',
        fields: [AdminField.reason()],
        submit: 'Reject product',
        danger: true,
        done: 'Product rejected',
        onSubmit: (v) => api.post('$_root/offers/${p['id']}/review', {'decision': 'reject', 'reason': v['reason']}),
      );

  void _addCategory() => ask(
        'Add a category',
        fields: const [AdminField('name', 'Name', required: true, minLength: 2, hint: 'Letters, numbers and underscores.')],
        submit: 'Add category',
        done: 'Category added',
        onSubmit: (v) => api.post('$_root/categories', {'name': '${v['name']}'.toLowerCase().replaceAll(' ', '_')}),
      );

  @override
  Widget build(BuildContext context) {
    final s = _stats.data;
    final write = can('shop.write');
    return AdminPage(
      title: 'Shop',
      description: 'Sponsored products shown to members. Products from admins without approval rights wait for a review before they go live.',
      onRefresh: () => Future.wait([_offers.reload(), _pending.reload(), _categories.reload(), _stats.reload()]),
      actions: [
        if (write && _tab == 'categories')
          AdminButton('Add category', icon: LucideIcons.plus, primary: true, onPressed: _addCategory)
        else if (write) ...[
          AdminButton('Add many', icon: LucideIcons.listPlus, onPressed: _many),
          AdminButton('Add product', icon: LucideIcons.plus, primary: true, onPressed: _form),
        ],
      ],
      children: [
        if (_stats.error == null) ...[
          AdminStats([
            AdminStat('Products', _offers.data == null ? null : fmtNum(_offers.data!.length)),
            AdminStat('Clicks (30 days)', s == null ? null : fmtNum(asNum(s['clicks']))),
            AdminStat('Orders', s == null ? null : fmtNum(asNum(s['conversions']))),
            AdminStat('Commission', s == null ? null : fmtMoney(asNum(s['commission_total']))),
          ]),
          const SizedBox(height: 16),
        ],
        AdminTabs(
          tabs: [
            ('products', 'Products', _offers.data?.length),
            ('approvals', 'To approve', _pending.data?.length),
            ('categories', 'Categories', null),
          ],
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        ...switch (_tab) { 'approvals' => [_approvals()], 'categories' => [_categoryList(write)], _ => _products(write) },
      ],
    );
  }

  List<Widget> _products(bool write) {
    final find = _q.toLowerCase();
    final rows = [
      for (final o in _offers.data ?? const <Json>[])
        if ((_category.isEmpty || o['category'] == _category) && '${o['title']} ${o['partner_name']}'.toLowerCase().contains(find)) o,
    ];
    return [
      AdminFilters([
        AdminSearchBox(hint: 'Product or brand', onChanged: (v) => setState(() => _q = v)),
        AdminSelect(
            label: 'Category',
            value: _category,
            options: {'': 'All categories', for (final c in _categories.data ?? const <Json>[]) '${c['name']}': words(c['name'])},
            onChanged: (v) => setState(() => _category = v)),
      ]),
      AdminTable(
        rows: _offers.data == null ? null : rows,
        loading: _offers.loading,
        error: _offers.error,
        onRetry: _offers.reload,
        empty: (_offers.data ?? const []).isEmpty ? 'No products yet' : 'No products match',
        columns: [
          AdminColumn('Product', (o) => AdminTwoLines('${o['title']}', '${o['partner_name']} · ${words(o['category'])}'), flex: 4, kind: AdminCell.title),
          AdminColumn('Store', (o) => shopMerchants[o['merchant']] ?? words(o['merchant']), from: 820),
          AdminColumn('Price', (o) => o['price_label'], from: 980),
          AdminColumn('Clicks', (o) => fmtNum(asNum(o['clicks'])), width: 80, numeric: true, from: 760),
          AdminColumn(
              'Live',
              (o) => write
                  ? Switch(
                      value: o['is_active'] == true,
                      onChanged: o['approval_status'] != 'approved' ? null : (v) => _show(o, {'is_active': v}, v ? 'Product is live' : 'Product hidden'))
                  : o['is_active'] == true
                      ? 'Yes'
                      : 'No',
              width: 90),
          AdminColumn(
              'Featured',
              (o) => write
                  ? Switch(value: o['is_featured'] == true, onChanged: (v) => _show(o, {'is_featured': v}, v ? 'Featured' : 'Not featured now'))
                  : o['is_featured'] == true
                      ? 'Yes'
                      : 'No',
              width: 100,
              from: 900),
          AdminColumn('Approval', (o) => AdminBadge.status(o['approval_status']), width: 120, kind: AdminCell.status),
          AdminColumn('', (o) => write ? AdminButton('Edit', onPressed: () => _form(o)) : null, width: 90, kind: AdminCell.actions),
        ],
      ),
    ];
  }

  Widget _approvals() => AdminTable.of(
        _pending,
        empty: 'Nothing waiting for approval',
        columns: [
          AdminColumn('Product', (p) => AdminTwoLines('${p['title']}', '${p['partner_name']} · ${words(p['category'])}'), flex: 4, kind: AdminCell.title),
          AdminColumn('From', (p) => or(p['submitted_by'])),
          AdminColumn('Sent', (p) => timeAgo(p['created_at']), from: 820),
          AdminColumn('Link', (p) => AdminLink('Open', external: true, onTap: () => adminOpen('${p['destination_url']}')), width: 100),
          AdminColumn(
              '',
              (p) => can('shop.approve')
                  ? Wrap(spacing: 8, children: [
                      AdminTaskButton('Approve',
                          primary: true, onPressed: () => attempt(() => api.post('$_root/offers/${p['id']}/review', {'decision': 'approve'}), 'Product approved')),
                      AdminButton('Reject', onPressed: () => _reject(p)),
                    ])
                  : const AdminText('Needs approval rights', small: true, muted: true),
              width: 200,
              kind: AdminCell.actions),
        ],
      );

  Widget _categoryList(bool write) => AdminTable.of(
        _categories,
        idKey: 'name',
        columns: [
          AdminColumn('Category', (c) => AdminText(words(c['name']), bold: true), flex: 3, kind: AdminCell.title),
          AdminColumn('Products', (c) => fmtNum(asNum(c['products']))),
          AdminColumn(
              '',
              (c) => c['builtin'] == true
                  ? const AdminBadge('Built in')
                  : write
                      ? AdminTaskButton('Remove', onPressed: () => attempt(() => api.delete('$_root/categories/${c['name']}'), 'Category removed'))
                      : null,
              width: 120,
              kind: AdminCell.actions),
        ],
      );
}
