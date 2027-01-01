import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_time.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

String _limitOf(Object? n) => asNum(n) < 0 ? 'Unlimited' : fmtNum(n);

/// Adds months, staying inside the month it lands in (31 January + 1 = 28 February).
DateTime addMonths(DateTime d, int months) {
  final last = DateTime(d.year, d.month + months + 1, 0).day;
  return DateTime(d.year, d.month + months, d.day > last ? last : d.day, d.hour, d.minute);
}

/// What every gym pays Repsi, and the plans on sale.
class AdminSubscriptionsView extends ConsumerStatefulWidget {
  const AdminSubscriptionsView({super.key});
  @override
  ConsumerState<AdminSubscriptionsView> createState() => _AdminSubscriptionsViewState();
}

class _AdminSubscriptionsViewState extends ConsumerState<AdminSubscriptionsView> with AdminScreen {
  String _tab = 'gyms';
  String _q = '', _kind = '', _status = '', _plan = '';
  late final _stats = query(() => api.map('/superadmin/subscriptions/trial-analytics'));
  late final _gyms = query(() async => [
        for (final g in await api.list('/superadmin/subscriptions/gyms', {'query': _q, 'status_filter': _status, 'plan_filter': _plan, 'filter_type': _kind}))
          _flat(g),
      ]);
  late final _plans = query(() => api.list('/superadmin/subscriptions/plans'));

  /// The plans on sale, with prices and limits.
  late final _sale = query(() async => asList((await api.map('/saas-billing/catalog'))['plans']));

  static Json _flat(Json g) {
    final s = asJson(g['subscription']);
    final free = s['is_complimentary'] == true;
    return {
      ...s,
      'id': g['workspace_id'],
      'name': g['gym_name'],
      'owner_name': g['owner_name'],
      'owner_email': g['owner_email'],
      'usage': g['usage'],
      'ends': free
          ? s['complimentary_until']
          : s['status'] == 'trialing'
              ? s['trial_end']
              : s['current_period_end'] ?? s['trial_end'],
    };
  }

  void _filter(VoidCallback change) => setState(() {
        change();
        _gyms.reload();
      });

  static String _billing(Json g) {
    if (g['status'] == 'trialing') return 'Free trial';
    if (g['is_complimentary'] == true) return 'Not charged';
    return switch (g['billing_cycle']) {
      'annual' => 'Paid yearly',
      'monthly' => 'Paid monthly',
      null || '' => 'Never paid',
      _ => 'Older billing',
    };
  }

  static String _used(Json g, String key) {
    final u = asJson(asJson(g['usage'])[key]);
    return '${fmtNum(asNum(u['current']))} of ${u['unlimited'] == true ? 'unlimited' : fmtNum(u['limit'])}';
  }

  DateTime? _paidUntil(Json g) {
    final end = parseApiDateTime(g['ends']);
    return g['status'] == 'active' && g['is_complimentary'] != true && end != null && end.isAfter(DateTime.now()) ? end : null;
  }

  Future<void> _checkTrials() async {
    Json out = {};
    final ok = await attempt(() async => out = asJson(await api.post('/billing/reconcile-trials')));
    if (!ok || !mounted) return;
    final ended = asNum(asJson(out['reconciliation'])['expired_count']), told = asNum(asJson(out['reminders'])['reminders_sent']);
    toast('${fmtNum(ended)} ended trials updated, ${fmtNum(told)} reminders sent');
  }

  void _extend(Json g) => ask(
        'Extend the trial of ${g['name']}',
        fields: [
          const AdminField('days', 'Extra days',
              type: AdminInput.select, initial: '14', options: {'7': '7 days', '14': '14 days', '30': '30 days', '60': '60 days'}),
          AdminField.reason(),
        ],
        submit: 'Extend trial',
        done: 'Trial extended',
        onSubmit: (v) => api.post('/superadmin/subscriptions/gyms/${g['id']}/extend-trial', {'days': int.parse('${v['days']}'), 'reason': v['reason']}),
      );

  Future<void> _changePlan(Json g) async {
    final paid = _paidUntil(g);
    final plans = _sale.data ?? const <Json>[];
    if (plans.isEmpty) return toast(_sale.error ?? 'The plans are still loading. Try again.', error: true);
    String price(Json p, String cycle) => fmtMinor(asJson(asJson(p['prices'])['INR'])[cycle], 'INR');
    Json done = {};
    bool newTime(Json v) => paid == null || v['add_period'] == true;
    final ok = await ask(
      'Change plan',
      text: '${g['name']} is on ${g['status'] == 'trialing' ? 'the free trial' : or(g['plan_name'], 'no plan')}'
          '${paid != null ? ', paid until ${fmtDate(paid.toUtc().toIso8601String())}' : g['status'] == 'expired' ? ', which has ended' : ''}.',
      fields: [
        AdminField('plan_code', 'New plan',
            type: AdminInput.select,
            initial: plans.any((p) => p['code'] == g['plan_code']) ? g['plan_code'] : plans[plans.length > 1 ? 1 : 0]['code'],
            options: {for (final p in plans) '${p['code']}': '${p['name']}, ${price(p, 'monthly')} a month or ${price(p, 'annual')} a year'}),
        if (paid != null) AdminField('add_period', 'Add more paid time after ${fmtDate(paid.toUtc().toIso8601String())}', type: AdminInput.toggle),
        AdminField('billing_cycle', 'Paid for',
            type: AdminInput.select, initial: 'monthly', options: const {'monthly': 'One month', 'annual': 'One year'}, showIf: newTime),
        AdminField.reason(),
      ],
      extra: (v) {
        final p = plans.firstWhere((p) => p['code'] == v['plan_code'], orElse: () => plans.first);
        final limits = asJson(p['limits']);
        final end = newTime(v) ? addMonths(paid ?? DateTime.now(), v['billing_cycle'] == 'annual' ? 12 : 1) : paid!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AdminText(
              '${p['name']} allows ${_limitOf(limits['members']).toLowerCase()} members, ${_limitOf(limits['trainers']).toLowerCase()} trainers and '
              '${_limitOf(limits['staff']).toLowerCase()} staff. It starts now and runs until ${fmtDate(end.toUtc().toIso8601String())}. '
              'This takes no payment and makes no invoice.',
              muted: true),
        );
      },
      submit: 'Change plan',
      onSubmit: (v) async => done = asJson(await api.post('/superadmin/subscriptions/gyms/${g['id']}/change-plan', {
        'plan_code': v['plan_code'],
        'billing_cycle': v['billing_cycle'] ?? 'monthly',
        'add_period': v['add_period'] == true,
        'reason': v['reason'],
      })),
    );
    if (ok && mounted) toast('${g['name']} is on ${done['plan_name']} until ${fmtDate(done['paid_until'])}');
  }

  Future<void> _free(Json g) async {
    final paid = _paidUntil(g);
    Json done = {};
    final ok = await ask(
      'Free access for ${g['name']}',
      fields: [
        const AdminField('is_indefinite', 'Free for life', type: AdminInput.toggle),
        AdminField('days', 'Free days',
            type: AdminInput.number, initial: 30, required: true, min: 1, max: 3650, showIf: (v) => v['is_indefinite'] != true),
        AdminField.reason(),
      ],
      extra: (v) {
        final days = int.tryParse('${v['days'] ?? ''}') ?? 0;
        final end = fmtDate((paid ?? DateTime.now()).add(Duration(days: days.clamp(0, 3650))).toUtc().toIso8601String());
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AdminText(
              v['is_indefinite'] == true
                  ? "It moves to the largest plan and is never asked to pay. You can end this on the gym's own page."
                  : paid != null
                      ? 'It keeps its paid plan, and the end date moves to $end.'
                      : 'It is free on ${or(g['plan_name'], 'its plan')} until $end. Then it becomes read-only until the owner chooses a plan.',
              muted: true),
        );
      },
      submit: 'Give free access',
      onSubmit: (v) async => done = asJson(await api.post('/superadmin/subscriptions/gyms/${g['id']}/complimentary', {
        if (v['is_indefinite'] != true) 'days': num.parse('${v['days']}').round(),
        'is_indefinite': v['is_indefinite'] == true,
        'reason': v['reason'],
      })),
    );
    if (ok && mounted) toast(done['until'] == null ? '${g['name']} is free for life' : '${g['name']} has ${done['plan_name']} until ${fmtDate(done['until'])}');
  }

  void _limits(Json g) {
    final plan = asJson(g['plan_limits']), own = asJson(g['custom_limits']);
    AdminField field(String key, String label) {
      final cap = asNum(plan[key]), now = asNum(own[key]);
      return AdminField('custom_${key}_limit', label,
          type: AdminInput.number,
          // An older number below a bigger plan has no effect, so it isn't shown.
          initial: cap >= 0 && now > cap ? now : '',
          min: cap + 1,
          max: 1000000,
          example: '$cap',
          hint: 'The plan allows ${fmtNum(cap)}.');
    }

    final fields = [
      for (final (key, label) in const [('members', 'Members'), ('trainers', 'Trainers'), ('staff', 'Staff')])
        if (asNum(plan[key]) >= 0) field(key, label),
    ];
    if (fields.isEmpty) return toast('${or(g['plan_name'], 'This plan')} has no limits to raise.');
    Object? value(Json v, String key) => '${v['custom_${key}_limit'] ?? ''}'.isEmpty ? null : num.parse('${v['custom_${key}_limit']}').round();
    ask(
      'Limits for ${g['name']}',
      text: "Give this gym more than ${or(g['plan_name'], 'its plan')} allows. Leave a box empty to use the plan's own limit.",
      fields: [...fields, AdminField.reason()],
      submit: 'Save limits',
      done: 'Limits saved for ${g['name']}',
      onSubmit: (v) => api.post('/superadmin/subscriptions/gyms/${g['id']}/override', {
        'custom_member_limit': value(v, 'members'),
        'custom_trainer_limit': value(v, 'trainers'),
        'custom_staff_limit': value(v, 'staff'),
        'reason': v['reason'],
      }),
    );
  }

  Future<void> _stop(Json g, bool suspend) async {
    Json done = {};
    final ok = await ask(
      suspend ? 'Suspend ${g['name']}?' : 'Restore ${g['name']}?',
      text: suspend
          ? 'Everyone can still sign in and look. Check-ins, member payments and exports keep working. Nothing else can be changed until you restore it. '
              'Paid days and trial days keep running while it is suspended.'
          : 'It goes back to its plan or trial if it has days left. If not, it stays read-only until the owner chooses a plan.',
      fields: [AdminField.reason()],
      submit: suspend ? 'Suspend' : 'Restore',
      danger: suspend,
      onSubmit: (v) async => done = asJson(
          await api.post('/superadmin/subscriptions/gyms/${g['id']}/status', {'status': suspend ? 'suspended' : 'active', 'reason': v['reason']})),
    );
    if (ok && mounted) toast('${g['name']}: ${or(done['message'], suspend ? 'suspended' : 'restored')}');
  }

  void _history(Json g) => showAdminModal<void>(context, maxWidth: 640, (_) => _GymHistory(g));

  void _editPlan(Json p) {
    AdminField limit(String key, String label) => AdminField(key, label, initial: p[key], required: true, hint: '-1 means unlimited.');
    ask(
      'Edit ${p['name']}',
      fields: [
        AdminField('name', 'Name', initial: p['name'], required: true),
        limit('member_limit', 'Members'),
        limit('trainer_limit', 'Trainers'),
        limit('staff_limit', 'Staff'),
        AdminField('is_active', 'On sale', type: AdminInput.toggle, initial: p['is_active']),
      ],
      check: (v) => [for (final k in const ['member_limit', 'trainer_limit', 'staff_limit']) int.tryParse('${v[k]}')].any((n) => n == null || n < -1)
          ? 'Limits are whole numbers, or -1 for unlimited.'
          : null,
      submit: 'Save plan',
      done: 'Plan saved',
      onSubmit: (v) => api.put('/superadmin/subscriptions/plans/${p['id']}', {
        'name': v['name'],
        for (final k in const ['member_limit', 'trainer_limit', 'staff_limit']) k: int.parse('${v[k]}'),
        'is_active': v['is_active'],
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats.data;
    String? n(String key) => s == null ? null : fmtNum(asNum(s[key]));
    return AdminPage(
      title: 'Subscriptions',
      description: 'Which plan every gym is on. Every change is written to its history.',
      onRefresh: () => Future.wait([_stats.reload(), _gyms.reload(), _plans.reload()]),
      actions: [if (can('billing.write')) AdminTaskButton('Check trials now', icon: LucideIcons.refreshCw, onPressed: _checkTrials)],
      children: [
        AdminStats([
          AdminStat('Gyms', n('total_businesses'), hint: '${n('active_paid') ?? none} paying'),
          AdminStat('On trial', n('active_trials'), hint: '${asNum(s?['conversion_rate_pct'])}% go on to pay'),
          AdminStat('Trials ending in 3 days', n('trials_expiring_3_days'),
              hint: '${n('trials_expiring_today') ?? none} today', warn: asNum(s?['trials_expiring_3_days']) > 0),
          AdminStat('Ended trials', n('expired_trials')),
        ]),
        const SizedBox(height: 16),
        AdminTabs(
          tabs: [('gyms', 'Gyms', null), ('plans', 'Plans', _plans.data?.length)],
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        if (_tab == 'gyms') ..._gymList() else ..._planList(),
      ],
    );
  }

  List<Widget> _gymList() => [
        AdminChoices(
          value: _kind,
          options: const {'': 'All', 'active_trial': 'On trial', 'expiring_soon': 'Ending soon', 'expired': 'Ended', 'paid': 'Paid'},
          onChanged: (v) => _filter(() => _kind = v),
        ),
        const SizedBox(height: 12),
        AdminFilters([
          AdminSearchBox(hint: 'Gym, owner or email', onChanged: (v) => _filter(() => _q = v)),
          AdminSelect(
              label: 'Status',
              value: _status,
              options: const {
                '': 'Any status',
                'trialing': 'Trial',
                'active': 'Active',
                'grace_period': 'Grace period',
                'expired': 'Expired',
                'suspended': 'Suspended',
                'cancelled': 'Cancelled',
              },
              onChanged: (v) => _filter(() => _status = v)),
          AdminSelect(
              label: 'Plan',
              value: _plan,
              options: {'': 'Any plan', for (final p in _sale.data ?? const <Json>[]) '${p['code']}': '${p['name']}', 'older': 'Older plans'},
              onChanged: (v) => _filter(() => _plan = v)),
        ]),
        AdminTable.of(
          _gyms,
          empty: 'No gyms match',
          onTap: (g) => context.go('/admin/gyms/${g['id']}'),
          columns: [
            AdminColumn('Gym', (g) => AdminTwoLines(or(g['name']), '${or(g['owner_name'])} · ${or(g['owner_email'])}'), flex: 3, kind: AdminCell.title),
            AdminColumn('Plan', (g) => AdminTwoLines(or(g['plan_name'], 'None'), _billing(g))),
            AdminColumn('Members', (g) => _used(g, 'members'), from: 900),
            AdminColumn('Trainers', (g) => _used(g, 'trainers'), from: 1060),
            AdminColumn('Ends', (g) {
              final end = parseApiDateTime(g['ends']);
              if (end == null) return 'No end date';
              final left = (end.difference(DateTime.now()).inHours / 24).ceil();
              return AdminTwoLines(fmtDate(g['ends']), g['status'] == 'trialing' ? '${left < 0 ? 0 : left} days left' : null);
            }, from: 720),
            AdminColumn('Status', (g) => AdminBadge.status(g['status']), width: 120, kind: AdminCell.status),
            AdminColumn(
                '',
                (g) => Row(mainAxisSize: MainAxisSize.min, children: [
                      if (can('billing.write')) AdminButton('Change plan', onPressed: () => _changePlan(g)),
                      AdminMenu([
                        if (can('billing.write')) ...[
                          (LucideIcons.clock, 'Extend trial', () => _extend(g), false),
                          (LucideIcons.gift, 'Give free access', () => _free(g), false),
                          (LucideIcons.slidersHorizontal, 'Raise limits', () => _limits(g), false),
                        ],
                        (LucideIcons.history, 'History', () => _history(g), false),
                        if (can('billing.write'))
                          g['status'] == 'suspended'
                              ? (LucideIcons.lockOpen, 'Restore', () => _stop(g, false), false)
                              : (LucideIcons.lock, 'Suspend', () => _stop(g, true), true),
                      ]),
                    ]),
                width: 180,
                kind: AdminCell.actions),
          ],
        ),
      ];

  List<Widget> _planList() => [
        const AdminText('Prices are fixed here, so what you see is what gyms pay. To give a gym a lower price, make a coupon under Payments.', muted: true),
        const SizedBox(height: 14),
        AdminResult(
          _plans,
          (plans) => AdminGrid(columns: (w) => w >= 980 ? 3 : w >= 620 ? 2 : 1, children: [
            for (final p in plans)
              AdminPanel(
                title: '${p['name']}',
                trailing: AdminBadge(p['is_active'] == true ? 'On sale' : 'Not on sale',
                    tone: p['is_active'] == true ? RepsiBadgeVariant.success : RepsiBadgeVariant.neutral),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AdminRows([
                    ('Monthly', asNum(p['monthly_price_inr']) > 0 ? fmtMoney(p['monthly_price_inr']) : 'Custom'),
                    ('Yearly', fmtMoney(asNum(p['annual_price_inr']))),
                    ('Members', _limitOf(p['member_limit'])),
                    ('Trainers', _limitOf(p['trainer_limit'])),
                    ('Staff', _limitOf(p['staff_limit'])),
                    ('Code', '${p['code']}'),
                  ]),
                  if (asJson(p['features']).isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final f in asJson(p['features']).entries)
                        if (f.value != false) AdminBadge(words(f.key)),
                    ]),
                  ],
                  if (can('billing.write')) ...[
                    const SizedBox(height: 14),
                    AdminButton('Edit plan', icon: LucideIcons.pencil, onPressed: () => _editPlan(p)),
                  ],
                ]),
              ),
          ]),
        ),
      ];
}

class _GymHistory extends ConsumerStatefulWidget {
  const _GymHistory(this.gym);
  final Json gym;
  @override
  ConsumerState<_GymHistory> createState() => _GymHistoryState();
}

class _GymHistoryState extends ConsumerState<_GymHistory> with AdminScreen {
  late final _detail = query(() => api.map('/superadmin/subscriptions/gyms/${widget.gym['id']}'));

  /// The stored values are JSON text, or already plain words.
  static String _plain(Object? v) {
    Object? d = v;
    if (v is String) {
      try {
        d = jsonDecode(v);
      } on FormatException {
        return v;
      }
    }
    if (d is! Map) return d == null ? '' : '$d';
    return [
      for (final e in d.entries)
        if (e.value != null) '${words(e.key)}: ${RegExp(r'^\d{4}-\d\d-\d\dT').hasMatch('${e.value}') ? fmtDate('${e.value}') : e.value}',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) => AdminModalFrame(
        title: 'History of ${widget.gym['name']}',
        child: AdminResult(_detail, (d) {
          final rows = asList(d['history']);
          if (rows.isEmpty) return const AdminEmpty('No changes yet');
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final h in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AdminTwoLines(words(h['action']), fmtDateTime(h['created_at'])),
                  if (or(h['reason'], '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: AdminText('“${h['reason']}”')),
                  if (_plain(h['old_value']).isNotEmpty) AdminNote('Before: ${_plain(h['old_value'])}', top: 4),
                  if (_plain(h['new_value']).isNotEmpty) AdminNote('After: ${_plain(h['new_value'])}', top: 2),
                ]),
              ),
          ]);
        }),
      );
}
