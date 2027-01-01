import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_time.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// Money gyms pay Repsi: payments, refunds, renewals and coupons.
class AdminPaymentsView extends ConsumerStatefulWidget {
  const AdminPaymentsView({super.key});
  @override
  ConsumerState<AdminPaymentsView> createState() => _AdminPaymentsViewState();
}

class _AdminPaymentsViewState extends ConsumerState<AdminPaymentsView> with AdminScreen {
  static const _limit = 25;
  static const _root = '/superadmin/commerce';
  String _tab = 'all';
  String _q = '', _status = '', _group = 'active';
  int _offset = 0;

  late final _summary = query(() => api.map('$_root/payments/summary', {'days': 30}));
  late final _payments = query(() => api.page('$_root/payments',
      {'q': _q, 'status': _tab == 'failed' ? 'failed' : _status, 'limit': _limit, 'offset': _offset}));
  late final _refunds = query(() => api.page('$_root/refunds', {'limit': _limit, 'offset': _offset}));
  late final _subs = query(() => api.page('$_root/subscriptions', {'group': _group, 'q': _q, 'limit': _limit, 'offset': _offset}));
  late final _coupons = query(() => api.list('$_root/coupons'));
  late final _sale = query(() async => asList((await api.map('/saas-billing/catalog'))['plans']));

  AdminQuery<AdminPageOf> get _open => switch (_tab) { 'refunds' => _refunds, 'subscriptions' => _subs, _ => _payments };

  void _filter(VoidCallback change) => setState(() {
        change();
        _offset = 0;
        _open.data = null;
        _open.reload();
      });

  void _page(int o) {
    _offset = o;
    _open.reload();
  }

  void _extend(Json s) => ask(
        'Extend ${s['gym_name']}',
        text: 'The paid period moves forward by this many days and the gym is active. This takes no payment.',
        fields: [
          const AdminField('days', 'Days', type: AdminInput.number, initial: 30, required: true, min: 1, max: 3650),
          AdminField.reason(minLength: 5),
        ],
        submit: 'Extend',
        done: 'Subscription extended',
        onSubmit: (v) => api.post('$_root/subscriptions/${s['workspace_id']}/extend', {'days': num.parse('${v['days']}').round(), 'reason': v['reason']}),
      );

  /// A chosen day as the moment it starts or ends here, for the server.
  static String? _moment(Object? day, {bool end = false}) {
    final d = DateTime.tryParse('${day ?? ''}');
    return d == null ? null : DateTime(d.year, d.month, d.day, end ? 23 : 0, end ? 59 : 0, end ? 59 : 0).toUtc().toIso8601String();
  }

  void _addCoupon() {
    final plans = _sale.data ?? const <Json>[];
    ask(
      'New coupon',
      text: "Owners type the code when they pay for Repsi. It takes money off that one payment, once per gym. Prices themselves don't change.",
      fields: [
        const AdminField('code', 'Code', required: true, minLength: 3, example: 'WELCOME20', hint: 'Letters, numbers, dashes.', half: true),
        const AdminField('max_redemptions', 'How many gyms can use it', type: AdminInput.number, min: 1, hint: 'Empty means no limit.', half: true),
        const AdminField('kind', 'Discount', type: AdminInput.select, options: {'percent': 'Percent', 'amount': 'Rupees'}, half: true),
        const AdminField('value', 'How much', type: AdminInput.number, required: true, min: 0.01, max: 1000000, half: true),
        if (plans.isNotEmpty)
          AdminField('plan', 'For', type: AdminInput.select, options: {'': 'Every plan', for (final p in plans) '${p['code']}': 'Only ${p['name']}'}),
        const AdminField('valid_from', 'Starts', type: AdminInput.date, half: true),
        const AdminField('valid_until', 'Ends', type: AdminInput.date, half: true),
        const AdminField('description', 'Note for yourself'),
      ],
      check: (v) {
        if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch('${v['code']}')) return 'The code can only have letters, numbers and dashes.';
        if (v['kind'] == 'percent' && num.parse('${v['value']}') > 100) return 'The most is 100 percent.';
        final a = '${v['valid_from']}', b = '${v['valid_until']}';
        return a.isNotEmpty && b.isNotEmpty && b.compareTo(a) < 0 ? 'The end date must be after the start date.' : null;
      },
      submit: 'Create coupon',
      done: 'Coupon created',
      onSubmit: (v) => api.post('$_root/coupons', {
        'code': '${v['code']}'.toUpperCase(),
        'description': or(v['description'], '').isEmpty ? null : v['description'],
        'max_redemptions': num.tryParse('${v['max_redemptions']}')?.round(),
        'plan_codes': or(v['plan'], '').isEmpty ? null : [v['plan']],
        'valid_from': _moment(v['valid_from']),
        'valid_until': _moment(v['valid_until'], end: true),
        v['kind'] == 'percent' ? 'percent_off' : 'amount_off_inr': num.parse('${v['value']}'),
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary.data;
    final by = asJson(s?['by_status']);
    String? count(String k) => s == null ? null : fmtNum(asNum(asJson(by[k])['count']));
    return AdminPage(
      title: 'Payments',
      description: 'What gyms pay for Repsi. Payments from members to their gym are not here.',
      onRefresh: () => Future.wait([_summary.reload(), _open.reload(), _coupons.reload()]),
      actions: [if (_tab == 'coupons' && can('billing.write')) AdminButton('New coupon', icon: LucideIcons.plus, primary: true, onPressed: _addCoupon)],
      children: [
        AdminStats([
          AdminStat('Received (30 days)', s == null ? null : fmtMoney(s['collected']), icon: LucideIcons.banknote),
          AdminStat('Successful', count('success')),
          AdminStat('Failed', count('failed'), warn: asNum(asJson(by['failed'])['count']) > 0),
          AdminStat('Share that fails', s == null ? null : '${asNum(s['failure_rate_pct'])}%'),
        ]),
        const SizedBox(height: 16),
        AdminTabs(
          tabs: const [
            ('all', 'All payments', null),
            ('failed', 'Failed', null),
            ('refunds', 'Refunds', null),
            ('subscriptions', 'Renewals', null),
            ('coupons', 'Coupons', null),
          ],
          value: _tab,
          onChanged: (v) => _filter(() {
            _tab = v;
            _q = '';
          }),
        ),
        ...switch (_tab) {
          'refunds' => [_refundList()],
          'subscriptions' => _subList(),
          'coupons' => [_couponList()],
          _ => _paymentList(),
        },
      ],
    );
  }

  List<Widget> _paymentList() => [
        AdminFilters([
          AdminSearchBox(key: ValueKey('pay$_tab'), hint: 'Gym or order number', onChanged: (v) => _filter(() => _q = v)),
          if (_tab == 'all')
            AdminSelect(
                label: 'Status',
                value: _status,
                options: const {'': 'Any status', 'success': 'Successful', 'failed': 'Failed', 'pending': 'Pending', 'refunded': 'Refunded'},
                onChanged: (v) => _filter(() => _status = v)),
        ]),
        AdminTable.paged(
          _payments,
          limit: _limit,
          offset: _offset,
          onOffset: _page,
          empty: _tab == 'failed' ? 'No failed payments' : 'No payments yet',
          onTap: (p) => context.go('/admin/gyms/${p['workspace_id']}'),
          columns: [
            AdminColumn('Gym', (p) => AdminTwoLines(or(p['gym_name']), p['order_ref'] as String?), flex: 3, kind: AdminCell.title),
            AdminColumn('Amount', (p) => AdminText(fmtMoney(p['amount'], or(p['currency'], 'INR')), bold: true)),
            AdminColumn('How', (p) => '${words(p['method'])} · ${p['gateway']}', from: 820),
            if (_tab == 'failed') AdminColumn('Why it failed', (p) => p['failure_reason'], flex: 3),
            AdminColumn('Date', (p) => fmtDateTime(p['created_at'])),
            AdminColumn('Status', (p) => AdminBadge.status(p['status']), width: 120, kind: AdminCell.status),
          ],
        ),
      ];

  Widget _refundList() => AdminTable.paged(
        _refunds,
        limit: _limit,
        offset: _offset,
        onOffset: _page,
        empty: 'No refunds',
        emptyDetail: 'Refunds appear here after the payment gateway confirms them.',
        columns: [
          AdminColumn('Gym', (r) => AdminText(or(r['gym_name']), bold: true), flex: 3, kind: AdminCell.title),
          AdminColumn('Amount', (r) => fmtMoney(r['amount'], or(r['currency'], 'INR'))),
          AdminColumn('Through', (r) => words(r['provider'])),
          AdminColumn('Date', (r) => fmtDateTime(r['created_at'])),
          AdminColumn('Status', (r) => AdminBadge.status(r['status']), width: 120, kind: AdminCell.status),
        ],
      );

  List<Widget> _subList() {
    final counts = _subs.data?.counts ?? const {};
    return [
      AdminChoices(
        value: _group,
        options: {
          for (final (id, name) in const [('active', 'Active'), ('trial', 'Trial'), ('expired', 'Expired'), ('cancelled', 'Cancelled')])
            id: counts[id] == null ? name : '$name (${fmtNum(counts[id])})',
        },
        onChanged: (v) => _filter(() => _group = v),
      ),
      const SizedBox(height: 12),
      AdminFilters([AdminSearchBox(key: const ValueKey('subs'), hint: 'Gym name', onChanged: (v) => _filter(() => _q = v))]),
      AdminTable.paged(
        _subs,
        idKey: 'workspace_id',
        limit: _limit,
        offset: _offset,
        onOffset: _page,
        empty: 'No gyms here',
        onTap: (s) => context.go('/admin/gyms/${s['workspace_id']}'),
        columns: [
          AdminColumn('Gym', (s) => AdminText(or(s['gym_name']), bold: true), flex: 3, kind: AdminCell.title),
          AdminColumn('Plan', (s) => '${or(s['plan'])}${s['complimentary'] == true ? ' (free)' : ''}'),
          AdminColumn('Worth a month', (s) => fmtMoney(s['mrr']), from: 760),
          AdminColumn('Ends', (s) => fmtDate(s['period_end'] ?? s['trial_ends_at'])),
          AdminColumn('Status', (s) => AdminBadge.status(s['status']), width: 120, kind: AdminCell.status),
          AdminColumn('', (s) => can('billing.write') ? AdminButton('Extend', onPressed: () => _extend(s)) : null, width: 110, kind: AdminCell.actions),
        ],
      ),
    ];
  }

  Widget _couponList() {
    final names = {for (final p in _sale.data ?? const <Json>[]) p['code']: p['name']};
    return AdminTable.of(
      _coupons,
      empty: 'No coupons yet',
      emptyDetail: 'Owners type the code when they pay for Repsi. It takes money off that one payment, once per gym.',
      columns: [
        AdminColumn('Code', (c) => AdminTwoLines('${c['code']}', c['description'] as String?), flex: 2, kind: AdminCell.title),
        AdminColumn('Discount', (c) => c['percent_off'] != null ? '${asNum(c['percent_off'])}%' : fmtMoney(c['amount_off_inr']), width: 100),
        AdminColumn(
            'For',
            (c) => (c['plan_codes'] as List?)?.isNotEmpty == true ? (c['plan_codes'] as List).map((p) => names[p] ?? p).join(', ') : 'Every plan',
            from: 760),
        AdminColumn(
            'Used',
            (c) {
              final text = '${fmtNum(asNum(c['redeemed_count']))}${c['max_redemptions'] == null ? '' : ' of ${fmtNum(c['max_redemptions'])}'}';
              return asNum(c['redeemed_count']) > 0
                  ? AdminLink(text, onTap: () => showAdminModal<void>(context, (_) => _CouponUses(c)))
                  : text;
            },
            width: 120),
        AdminColumn('Dates', (c) {
          if (c['valid_from'] == null && c['valid_until'] == null) return 'Any time';
          final over = parseApiDateTime(c['valid_until'])?.isBefore(DateTime.now()) ?? false;
          return '${c['valid_from'] == null ? 'Now' : fmtDate(c['valid_from'])} to ${c['valid_until'] == null ? 'no end' : fmtDate(c['valid_until'])}${over ? ' (over)' : ''}';
        }, from: 860),
        AdminColumn(
            'Works',
            (c) => can('billing.write')
                ? Switch(
                    value: c['is_active'] == true,
                    onChanged: (v) => attempt(() => api.patch('$_root/coupons/${c['id']}', {'is_active': v}), v ? 'Coupon is on' : 'Coupon is off'))
                : AdminBadge.status(c['is_active'] == true ? 'active' : 'off'),
            width: 90,
            kind: AdminCell.status),
      ],
    );
  }
}

class _CouponUses extends ConsumerStatefulWidget {
  const _CouponUses(this.coupon);
  final Json coupon;
  @override
  ConsumerState<_CouponUses> createState() => _CouponUsesState();
}

class _CouponUsesState extends ConsumerState<_CouponUses> with AdminScreen {
  late final _uses = query(() => api.list('/superadmin/commerce/coupons/${widget.coupon['id']}/uses'));
  @override
  Widget build(BuildContext context) => AdminModalFrame(
        title: 'Who used ${widget.coupon['code']}',
        child: AdminResult(
          _uses,
          (rows) => rows.isEmpty
              ? const AdminEmpty('Nobody yet')
              : AdminRows([for (final u in rows) (or(u['gym_name']), '${fmtMinor(u['discount_minor'], 'INR')} off · ${fmtDate(u['redeemed_at'])}')]),
        ),
      );
}
