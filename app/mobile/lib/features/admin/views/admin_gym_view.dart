import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/web/classic_web.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// One gym from outside: its numbers, tools, public website, Repsi payments and the people in it.
class AdminGymView extends ConsumerStatefulWidget {
  const AdminGymView(this.id, {super.key});
  final String id;
  @override
  ConsumerState<AdminGymView> createState() => _AdminGymViewState();
}

class _AdminGymViewState extends ConsumerState<AdminGymView> with AdminScreen {
  String get _path => '/superadmin/gym-ops/${widget.id}';
  late final _gym = query(() => api.map(_path));
  String _tab = 'overview';

  Future<Object?> _decide(String decision, [Object? reason]) => api.post('$_path/approval', {'decision': decision, 'reason': reason});

  Future<void> _stop(bool reject) => ask(
        reject ? 'Reject and suspend this gym?' : 'Put this gym on hold?',
        text: 'The gym is deactivated immediately. Its data is kept and you can approve it again later.',
        fields: [AdminField.reason()],
        submit: reject ? 'Reject gym' : 'Put on hold',
        danger: reject,
        done: reject ? 'Gym rejected and suspended' : 'Gym set to pending',
        onSubmit: (v) => _decide(reject ? 'reject' : 'pending', v['reason']),
      );

  Future<void> _edit(Json g) => ask(
        'Edit gym',
        fields: [
          AdminField('name', 'Name', initial: g['name'], required: true),
          AdminField('email', 'Email', type: AdminInput.email, initial: g['email']),
          AdminField('phone', 'Phone', initial: g['phone'], half: true),
          AdminField('city', 'City', initial: g['city'], half: true),
        ],
        submit: 'Save',
        done: 'Gym updated',
        onSubmit: (v) => api.patch(_path, {
          for (final e in v.entries)
            if ('${e.value}'.isNotEmpty && e.value != (g[e.key] ?? '')) e.key: e.value,
        }),
      );

  Future<void> _lifetime(Json g, bool on) => ask(
        on ? 'Make ${g['name']} free for life?' : 'End lifetime-free access for ${g['name']}?',
        text: on
            ? 'The gym moves to the top plan with no end date. No trial expiry, renewal reminders or lockouts apply.'
            : 'The gym keeps its plan for 30 more days, then the normal subscription rules apply.',
        fields: [AdminField.reason()],
        submit: on ? 'Make lifetime free' : 'End lifetime free',
        danger: !on,
        done: on ? 'This gym is now free for life' : 'Lifetime-free access ended',
        onSubmit: (v) => api.post('$_path/lifetime-free', {'enabled': on, 'reason': v['reason']}),
      );

  @override
  Widget build(BuildContext context) {
    final g = _gym.data;
    if (g == null) {
      return AdminPage(title: 'Gym', back: ('All gyms', '/admin/gyms'), children: [AdminResult(_gym, rows: 6, (_) => const SizedBox())]);
    }
    final approval = asJson(g['approval']), sub = asJson(g['subscription']), n = asJson(g['analytics']), team = asList(g['team']);
    final decided = '${approval['status']}';
    return AdminPage(
      title: '${g['name']}',
      description: or([g['city'], g['email'], g['phone']].where((v) => '${v ?? ''}'.isNotEmpty).join(' · '), 'No contact details'),
      back: ('All gyms', '/admin/gyms'),
      onRefresh: _gym.reload,
      titleExtra: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          AdminBadge.status(decided),
          AdminBadge.status(g['is_active'] == true ? 'active' : 'suspended'),
          if (sub['plan'] != null) AdminBadge('${sub['plan']}', tone: RepsiBadgeVariant.info),
          if (sub['status'] != null) AdminBadge.status(sub['status']),
          if (sub['lifetime_free'] == true)
            const AdminBadge('Lifetime free', tone: RepsiBadgeVariant.success)
          else if (sub['complimentary'] == true)
            const AdminBadge('Complimentary'),
        ]),
        if ('${approval['reason'] ?? ''}'.isNotEmpty) AdminNote('Last decision: ${approval['reason']}', top: 8),
      ]),
      actions: [
        if (can('gyms.write')) ...[
          AdminButton('Edit details', onPressed: () => _edit(g)),
          if (decided != 'approved')
            AdminTaskButton('Approve', primary: true, onPressed: () => attempt(() => _decide('approve'), 'Gym approved')),
          if (decided == 'approved') AdminButton('Put on hold', onPressed: () => _stop(false)),
          if (decided != 'rejected') AdminButton('Reject and suspend', danger: true, onPressed: () => _stop(true)),
        ],
      ],
      children: [
        AdminStats([
          AdminStat('Members', fmtNum(n['members_total']), hint: '${fmtNum(n['members_active'])} active'),
          AdminStat('Team', fmtNum(n['team_size']), hint: '${fmtNum(n['trainers'])} ${n['trainers'] == 1 ? 'trainer' : 'trainers'}'),
          AdminStat('Revenue (30 days)', fmtMoney(n['revenue_30d']), hint: '${fmtMoney(n['revenue_total'])} all time'),
          AdminStat('Check-ins (30 days)', fmtNum(n['checkins_30d']), hint: 'Joined ${fmtDate(g['created_at'])}'),
        ]),
        const SizedBox(height: 16),
        AdminTabs(
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
          tabs: [
            ('overview', 'Overview', null),
            ('tools', 'Tools', null),
            ('website', 'Website', null),
            if (can('billing.read')) ('payments', 'Payments', null),
            ('team', 'Owners and staff', team.length),
            ('members', 'Members', null),
            ('trainers', 'Trainers', null),
          ],
        ),
        switch (_tab) {
          'tools' => _GymTools(_path, '${g['name']}'),
          'website' => _GymWebsite(_path),
          'payments' => _GymPayments(_path),
          'team' => AdminTable(
              rows: team,
              idKey: 'user_id',
              empty: 'No team members',
              onTap: (t) => context.go('/admin/users/${t['user_id']}'),
              columns: [
                AdminColumn('Name', (t) => AdminText(or(t['name']), bold: true), kind: AdminCell.title),
                AdminColumn('Email', (t) => t['email'], flex: 3),
                AdminColumn('Role', (t) => AdminBadge(words(t['role']), tone: RepsiBadgeVariant.info)),
                AdminColumn('Access', (t) => AdminBadge.status(t['active'] == true ? 'active' : 'suspended'), width: 120, kind: AdminCell.status),
              ],
            ),
          'members' || 'trainers' => _GymPeople(_path, _tab, key: ValueKey(_tab)),
          _ => AdminSplit(
              left: [AdminPanel(title: 'New members per month', child: AdminBars(asList(n['member_growth']), x: 'month', y: 'new_members'))],
              right: [_subscription(g, sub)],
            ),
        },
      ],
    );
  }

  Widget _subscription(Json g, Json sub) {
    final free = sub['lifetime_free'] == true;
    return AdminPanel(
      title: 'Subscription',
      trailing: can('billing.read') ? AdminLink('Open in Subscriptions', onTap: () => context.go('/admin/subscriptions')) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AdminRows([
          ('Plan', or(sub['plan'], 'None')),
          ('Status', or(words(sub['status']))),
          ('Renews or ends', fmtDate(sub['period_end'])),
          ('Trial ends', fmtDate(sub['trial_ends_at'])),
          ('Kind of place', or(words(g['gym_type']))),
          ('Lifetime free', free ? 'Yes' : 'No'),
        ]),
        if (can('billing.write')) ...[
          AdminNote(free
              ? 'This gym uses Repsi free forever on the top plan. Ending it gives them 30 days before normal billing applies.'
              : 'Partner or pilot gym? Make it free forever on the top plan. Payment history is kept and the change is recorded.'),
          const SizedBox(height: 10),
          AdminButton(free ? 'End lifetime free' : 'Make lifetime free', onPressed: () => _lifetime(g, !free)),
        ],
      ]),
    );
  }
}

class _GymTools extends ConsumerStatefulWidget {
  const _GymTools(this.path, this.gym);
  final String path;
  final String gym;
  @override
  ConsumerState<_GymTools> createState() => _GymToolsState();
}

class _GymToolsState extends ConsumerState<_GymTools> with AdminScreen {
  late final _tools = query(() => api.map('${widget.path}/tools'));

  String _why(Json t) => switch (t['why']) {
        'blocked' => 'Turned off on ${fmtDate(t['since'])}: ${t['reason']}',
        'not_released' => 'Not released to this gym yet. Change that under Features.',
        'gym_only' => 'Coaching spaces never have this tool.',
        _ => '',
      };

  void _flip(Json t) {
    final on = t['on'] == true;
    ask(
      on ? 'Turn off ${t['label']}?' : 'Turn on ${t['label']}?',
      text: on ? "${widget.gym} can't use it from now on. The owner sees the reason you write here." : '${widget.gym} can use it again straight away.',
      fields: [AdminField.reason(hint: on ? 'The owner sees this.' : null)],
      submit: on ? 'Turn off' : 'Turn on',
      danger: on,
      done: '${t['label']} is ${on ? 'off' : 'on'}',
      onSubmit: (v) => api.put('${widget.path}/tools/${t['key']}', {'enabled': !on, 'reason': v['reason']}),
    );
  }

  @override
  Widget build(BuildContext context) => AdminResult(
        _tools,
        rows: 6,
        (d) => AdminSplit(
          left: [
            AdminPanel(
              title: 'What this gym can use',
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const AdminText('Turning a tool off deletes nothing they have saved. The owner sees “Turned off by Repsi”, your reason and how to get in touch.',
                    muted: true),
                const SizedBox(height: 8),
                for (final t in asList(d['tools']))
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: AdminText('${t['label']}', bold: true),
                    subtitle: t['on'] == true ? null : AdminText(_why(t), small: true, muted: true),
                    value: t['on'] == true,
                    onChanged: !can('gyms.write') || (t['on'] != true && t['why'] != 'blocked') ? null : (_) => _flip(t),
                  ),
              ]),
            ),
          ],
          right: [
            AdminPanel(
              title: 'Changes',
              child: asList(d['history']).isEmpty
                  ? const AdminEmpty('No tool has been turned off for this gym')
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final h in asList(d['history']))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: AdminTwoLines(
                            '${h['tool']} off since ${fmtDateTime(h['turned_off_at'])}${h['turned_off_by'] == null ? '' : ' by ${h['turned_off_by']}'}. ${h['reason']}',
                            h['turned_on_at'] == null
                                ? null
                                : 'On again ${fmtDateTime(h['turned_on_at'])}${h['turned_on_by'] == null ? '' : ' by ${h['turned_on_by']}'}. ${h['note'] ?? ''}',
                          ),
                        ),
                    ]),
            ),
          ],
        ),
      );
}

class _GymWebsite extends ConsumerStatefulWidget {
  const _GymWebsite(this.path);
  final String path;
  @override
  ConsumerState<_GymWebsite> createState() => _GymWebsiteState();
}

class _GymWebsiteState extends ConsumerState<_GymWebsite> with AdminScreen {
  late final _site = query(() => api.map('${widget.path}/website'));
  static const _acts = <String, (String label, String title, String text, String done, bool danger)>{
    'block': ('Block website', 'Block this website?',
        "Visitors can't open it and the owner can't publish it. The gym's app and check-in keep working.", 'Website blocked', true),
    'restore': ('Restore website', 'Restore this website?', 'It goes back to how it was before the block.', 'Website restored', false),
    'launch': ('Launch website', 'Launch this website for the gym?', 'Everyone can open it with what the owner has filled in so far.', 'Website is live', false),
    'take_down': ('Take down', 'Take this website down?', 'It becomes a draft. The owner can publish it again.', 'Website is a draft again', true),
  };

  @override
  Widget build(BuildContext context) => AdminResult(_site, rows: 3, (s) {
        final live = s['live'] == true, blocked = s['blocked'] == true, published = s['published'] == true;
        return AdminPanel(
          title: 'Public website',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              AdminText('repsi.app/${s['address']}', bold: true),
              AdminBadge(
                  live
                      ? 'Live'
                      : blocked
                          ? 'Blocked'
                          : published
                              ? 'Not showing'
                              : 'Draft',
                  tone: live
                      ? RepsiBadgeVariant.success
                      : blocked
                          ? RepsiBadgeVariant.error
                          : RepsiBadgeVariant.neutral),
              if (live) AdminLink('Open it', external: true, onTap: () => adminOpen('${ClassicWeb.origin}/site/${s['address']}')),
            ]),
            for (final line in [
              if (blocked) 'Blocked on ${fmtDate(s['blocked_at'])}: ${s['blocked_reason']}',
              if (published) 'Published on ${fmtDate(s['published_at'])}',
              if (s['in_plan'] != true) "The gym's plan doesn't include a website, so it can't go live.",
              if (s['tool_off'] == true) 'The website tool is off for this gym. Turn it on under Tools first.',
              if (s['exists'] != true) "The owner hasn't started a website yet.",
            ])
              Padding(padding: const EdgeInsets.only(top: 6), child: AdminText(line, muted: true)),
            if (can('gyms.write'))
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final a in blocked ? ['restore'] : [published ? 'take_down' : 'launch', 'block'])
                    AdminButton(
                      _acts[a]!.$1,
                      primary: !_acts[a]!.$5,
                      onPressed: a == 'launch' && (s['in_plan'] != true || s['tool_off'] == true)
                          ? null
                          : () => ask(_acts[a]!.$2,
                              text: _acts[a]!.$3,
                              fields: [AdminField.reason()],
                              submit: _acts[a]!.$1,
                              danger: _acts[a]!.$5,
                              done: _acts[a]!.$4,
                              onSubmit: (v) => api.post('${widget.path}/website', {'action': a, 'reason': v['reason']})),
                    ),
                ]),
              ),
          ]),
        );
      });
}

class _GymPayments extends ConsumerStatefulWidget {
  const _GymPayments(this.path);
  final String path;
  @override
  ConsumerState<_GymPayments> createState() => _GymPaymentsState();
}

class _GymPaymentsState extends ConsumerState<_GymPayments> with AdminScreen {
  late final _orders = query(() => api.list('${widget.path}/orders'));

  void _refund(Json o) {
    final left = asNum(o['amount_minor']) - asNum(o['refunded_minor']);
    ask(
      'Record a refund',
      text: "This writes down money you have already sent back from the payment provider or the bank. It doesn't send any money.",
      fields: [
        AdminField('amount', 'Amount given back (${o['currency']})', type: AdminInput.number, required: true, min: 0.01, max: left / 100, initial: left / 100),
        const AdminField('reference', 'Refund reference', required: true, minLength: 3, hint: 'From the payment provider or the bank.'),
        AdminField.reason(),
      ],
      submit: 'Record refund',
      done: 'Refund recorded',
      onSubmit: (v) => api.post('${widget.path}/orders/${Uri.encodeComponent('${o['order_ref']}')}/refund',
          {'amount': num.parse('${v['amount']}'), 'reference': v['reference'], 'reason': v['reason']}),
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const AdminText('What this gym paid Repsi. A payment is never edited or erased: a refund is added next to it.', muted: true),
        const SizedBox(height: 12),
        AdminTable.of(
          _orders,
          idKey: 'order_ref',
          empty: 'No payments yet',
          columns: [
            AdminColumn(
                'For',
                (o) => Wrap(spacing: 6, runSpacing: 4, children: [
                      AdminText(
                          or(asList(o['line_items']).map((l) => '${l['name']}').where((l) => !l.startsWith('Coupon ')).join(', '), words(o['kind'])),
                          bold: true),
                      if (o['needs_review'] == true) const AdminBadge('Check this one', tone: RepsiBadgeVariant.warning),
                    ]),
                flex: 3,
                kind: AdminCell.title),
            AdminColumn(
                'Paid',
                (o) => AdminTwoLines(fmtMinor(o['amount_minor'], o['currency']),
                    asNum(o['refunded_minor']) > 0 ? '${fmtMinor(o['refunded_minor'], o['currency'])} given back' : null)),
            AdminColumn('Coupon', (o) => o['coupon_code'] == null ? null : '${o['coupon_code']} (${fmtMinor(o['discount_minor'], o['currency'])} off)', from: 860),
            AdminColumn('Date', (o) => fmtDate(o['paid_at'] ?? o['created_at'])),
            AdminColumn('Status', (o) => AdminBadge.status(o['status']), width: 110, kind: AdminCell.status),
            AdminColumn(
                '',
                (o) => can('billing.write') && o['status'] == 'paid' && asNum(o['refunded_minor']) < asNum(o['amount_minor'])
                    ? AdminButton('Record refund', onPressed: () => _refund(o))
                    : null,
                width: 150,
                kind: AdminCell.actions),
          ],
        ),
      ]);
}

class _GymPeople extends ConsumerStatefulWidget {
  const _GymPeople(this.path, this.kind, {super.key});
  final String path;

  /// `members` or `trainers`.
  final String kind;
  @override
  ConsumerState<_GymPeople> createState() => _GymPeopleState();
}

class _GymPeopleState extends ConsumerState<_GymPeople> with AdminScreen {
  String _q = '';
  int _offset = 0;
  bool get _members => widget.kind == 'members';
  late final _people =
      query(() => api.page('${widget.path}/people', {'kind': widget.kind, 'q': _q, 'limit': 25, 'offset': _offset}));

  void _edit(Json p) {
    final name = '${p['name']}'.split(' ');
    final now = {
      if (_members) ...{'first_name': name.first, 'last_name': name.skip(1).join(' ')} else 'name': '${p['name']}',
      'email': '${p['email'] ?? ''}',
      'phone': '${p['phone'] ?? ''}',
      if (!_members) 'specialization': '${p['specialization'] ?? ''}',
    };
    Json changes(Json v) => {
          for (final e in now.entries)
            if ('${v[e.key]}'.isNotEmpty && v[e.key] != e.value) e.key: v[e.key],
        };
    ask(
      'Edit ${p['name']}',
      fields: [
        if (_members) ...[
          AdminField('first_name', 'First name', initial: now['first_name'], half: true),
          AdminField('last_name', 'Last name', initial: now['last_name'], half: true),
        ] else
          AdminField('name', 'Name', initial: now['name']),
        AdminField('email', 'Email', type: AdminInput.email, initial: now['email']),
        AdminField('phone', 'Phone', initial: now['phone']),
        if (!_members) AdminField('specialization', 'Specialisation', initial: now['specialization']),
        AdminField.reason(),
      ],
      extra: (_) => const AdminNote("This changes the gym's record. The email or phone they sign in with is changed under Users.", top: 0),
      check: (v) => changes(v).isEmpty ? 'Change something first.' : null,
      submit: 'Save',
      done: 'Details updated',
      onSubmit: (v) => api.patch('${widget.path}/people/${widget.kind}/${p['id']}', {...changes(v), 'reason': v['reason']}),
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_members)
          AdminFilters([
            AdminSearchBox(
                hint: 'Search members',
                onChanged: (v) {
                  _q = v;
                  _offset = 0;
                  _people.reload();
                }),
          ]),
        AdminTable.paged(
          _people,
          limit: 25,
          offset: _offset,
          onOffset: (o) {
            _offset = o;
            _people.reload();
          },
          empty: 'No ${widget.kind}',
          columns: [
            AdminColumn('Name', (p) => AdminText(or(p['name']), bold: true), kind: AdminCell.title),
            AdminColumn('Email', (p) => p['email'], flex: 3),
            AdminColumn('Phone', (p) => p['phone'], from: 860),
            AdminColumn(_members ? 'Plan' : 'Specialisation', (p) => p['plan'] ?? p['specialization'], from: 760),
            AdminColumn('Status', (p) => AdminBadge.status(p['status']), width: 120, kind: AdminCell.status),
            AdminColumn('', (p) => can('gyms.write') ? AdminButton('Edit', onPressed: () => _edit(p)) : null, width: 90, kind: AdminCell.actions),
          ],
        ),
      ]);
}
