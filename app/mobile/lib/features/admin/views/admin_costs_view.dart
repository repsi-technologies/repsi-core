import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// What Repsi spends, and who visits repsi.app.
class AdminCostsView extends ConsumerStatefulWidget {
  const AdminCostsView({super.key});
  @override
  ConsumerState<AdminCostsView> createState() => _AdminCostsViewState();
}

class _AdminCostsViewState extends ConsumerState<AdminCostsView> with AdminScreen {
  static const _path = '/superadmin/control/costs';
  String _start = isoDaysAgo(29), _end = isoDaysAgo(0);
  late final _costs = query(() => api.map(_path, {'start': _start, 'end': _end}));

  Future<void> _checkWallet() => attempt(() async {
        final w = asJson(await api.post('$_path/wallet'));
        if (mounted) toast(w['error'] == null ? '${fmtPaise(w['balance_inr'])} in the wallet' : '${w['error']}', error: w['error'] != null);
      });

  void _settings(Json f) => ask(
        'Fast2SMS settings',
        fields: [
          AdminField('low_balance_inr', 'Warn me when the wallet is under (₹)',
              type: AdminInput.number, required: true, min: 0, initial: asJson(f['wallet'])['low_limit_inr']),
          AdminField('rate_inr', 'Price of one WhatsApp message (₹)',
              type: AdminInput.number,
              min: 0,
              max: 100,
              initial: f['rate_inr'],
              hint: 'From your Fast2SMS plan. Left empty, the cost is what leaves the wallet.'),
        ],
        submit: 'Save',
        done: 'Saved',
        onSubmit: (v) =>
            api.put('$_path/settings', {'rate_inr': num.tryParse('${v['rate_inr']}'), 'low_balance_inr': num.parse('${v['low_balance_inr']}')}),
      );

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Costs and traffic',
        description: 'What Repsi spends, and who visits repsi.app.',
        onRefresh: _costs.reload,
        actions: [
          AdminDateRange(
              start: _start,
              end: _end,
              onChanged: (s, e) => setState(() {
                    _start = s;
                    _end = e;
                    _costs.reload();
                  })),
        ],
        children: [AdminResult(_costs, rows: 10, _body)],
      );

  Widget _body(Json d) {
    final g = asJson(d['gemini']), f = asJson(d['fast2sms']), m = asJson(d['messages']), site = asJson(d['site']);
    final wallet = asJson(f['wallet']);
    final hint = f['configured'] != true
        ? "Fast2SMS isn't connected"
        : wallet['checked_at'] != null
            ? 'Checked ${timeAgo(wallet['checked_at']).toLowerCase()}'
            : or(wallet['error'], 'Not checked yet');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final a in asList(d['alerts'])) AdminBanner('${a['title']}', detail: '${a['detail']}', error: a['severity'] == 'high'),
      AdminStats([
        AdminStat('Gemini this month', fmtPaise(g['month_inr']), hint: 'of your ${fmtPaise(g['month_budget_inr'])} limit', icon: LucideIcons.brainCircuit),
        AdminStat('Fast2SMS wallet', fmtPaise(wallet['balance_inr']), hint: hint, icon: LucideIcons.wallet, warn: wallet['low'] == true),
        AdminStat('Messages sent', fmtNum(asNum(m['sent'])), hint: '${fmtNum(asNum(m['failed']))} failed', icon: LucideIcons.send),
        AdminStat('Visitors on repsi.app', fmtNum(asNum(site['visitors'])),
            hint: '${fmtNum(asNum(site['visits']))} pages opened', icon: LucideIcons.mousePointerClick),
      ]),
      const SizedBox(height: 16),
      _steps(asList(d['steps']), site['since']),
      const SizedBox(height: 16),
      AdminSplit(left: [_gemini(g), _visitors(site)], right: [_fast2sms(f, wallet), _messages(m)]),
      if (d['profit'] != null) ...[const SizedBox(height: 16), _profit(asList(d['profit']))],
    ]);
  }

  Widget _steps(List<Json> steps, Object? since) {
    final p = context.palette;
    return AdminPanel(
      title: 'From visitor to customer',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AdminGrid(columns: (w) => w >= 860 ? 4 : 2, children: [
          for (final (i, s) in steps.indexed)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: p.surfaceSecondary, borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AdminText('${s['label']}', small: true),
                const SizedBox(height: 4),
                Text(fmtNum(asNum(s['value'])), style: AppTypography.heading.copyWith(fontSize: 24, color: p.text)),
                AdminText(_share(steps, i), small: true, muted: true),
              ]),
            ),
        ]),
        AdminNote('These are totals for the dates you chose, not the same people followed from step to step. Sign-ups also come straight from the app, '
            'so they can be higher than the presses.${since == null ? '' : ' Visits are counted from ${fmtDate(since)}.'}'),
      ]),
    );
  }

  static String _share(List<Json> steps, int i) {
    if (steps[i]['hint'] != null) return '${steps[i]['hint']}';
    final before = i == 0 ? 0 : asNum(steps[i - 1]['value']), now = asNum(steps[i]['value']);
    return before > 0 && before >= now ? '${(now / before * 100).round()}% of the step before' : ' ';
  }

  Widget _gemini(Json g) {
    final price = asJson(g['price']), range = asJson(g['range']);
    return AdminPanel(
      title: 'Gemini cost per day',
      trailing: AdminLink("Google's own bill", external: true, onTap: () => adminOpen('${g['bill_url']}')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (g['configured'] != true) ...[
          const AdminText("The Gemini key isn't set on the server.", muted: true),
          const SizedBox(height: 12),
        ],
        AdminTrend(asList(g['days']), name: 'Cost', format: fmtPaise),
        const SizedBox(height: 8),
        AdminRows([
          ('Today', fmtPaise(g['today_inr'])),
          ('In these dates', fmtPaise(range['cost_inr'])),
          ('Answers from Gemini', fmtNum(asNum(range['model_calls']))),
          for (final x in asList(g['features']).take(5)) (aiTool(x['feature']), fmtPaise(x['cost_inr'])),
        ]),
        AdminNote("An estimate before tax: tokens used at Google's price for ${g['model']} (\$${asNum(price['input_usd']).toStringAsFixed(2)} in and "
            '\$${asNum(price['output_usd']).toStringAsFixed(2)} out per million, ₹${price['usd_to_inr']} a dollar). '
            'Google shows the exact bill only on its own page.'),
        AdminLink('Change the limit', onTap: () => context.go('/admin/ai')),
      ]),
    );
  }

  Widget _visitors(Json site) {
    final devices = asJson(site['devices']);
    final people = devices.values.fold<num>(0, (a, b) => a + asNum(b));
    Widget part(String title, List<(String, Object)> rows) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminText(title, bold: true, small: true),
            rows.isEmpty ? const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: AdminText('No visits yet.', muted: true)) : AdminRows(rows),
          ]),
        );
    return AdminPanel(
      title: 'Visitors per day',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AdminTrend(asList(site['days']), y: 'visitors', name: 'Visitors'),
        AdminSplit(from: 480, left: [
          part('Buttons pressed', [for (final c in asList(site['clicks'])) ('${c['label']}', fmtNum(asNum(c['presses'])))]),
          part('Device', [
            for (final k in const ['phone', 'computer']) (words(k), people > 0 ? '${(asNum(devices[k]) / people * 100).round()}%' : none),
          ]),
        ], right: [
          part('Where visits came from',
              [for (final s in asList(site['sources']).take(6)) (s['source'] == 'direct' ? 'Typed in or unknown' : '${s['source']}', fmtNum(asNum(s['visits'])))]),
          part('Most opened pages', [for (final p in asList(site['pages']).take(6)) (p['path'] == '/' ? 'Home' : '${p['path']}', fmtNum(asNum(p['visits'])))]),
        ]),
        const AdminNote('Counted without cookies. Someone who comes on three days counts as three visitors.'),
      ]),
    );
  }

  Widget _fast2sms(Json f, Json wallet) {
    final cost = asJson(f['cost']), got = f['delivery'] == null ? null : asJson(f['delivery']);
    final on = f['configured'] == true;
    return AdminPanel(
      title: 'Fast2SMS',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (on) AdminTaskButton('Check wallet', icon: LucideIcons.refreshCw, onPressed: _checkWallet),
        if (can('settings.write')) IconButton(tooltip: 'Fast2SMS settings', icon: const Icon(LucideIcons.settings2, size: 18), onPressed: () => _settings(f)),
      ]),
      child: !on
          ? const AdminText('Add FAST2SMS_API_KEY on the server to see the wallet and delivery here.', muted: true)
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (wallet['error'] != null)
                AdminBanner('${wallet['error']}', detail: wallet['balance_inr'] == null ? null : 'The balance below is the last one we read.'),
              AdminRows([
                (
                  'Wallet',
                  Wrap(spacing: 8, alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (wallet['low'] == true) const AdminBadge('Low', tone: RepsiBadgeVariant.error),
                    AdminText(fmtPaise(wallet['balance_inr']), bold: true),
                  ])
                ),
                ('Spent in these dates', cost['inr'] == null ? 'Not known yet' : fmtPaise(cost['inr'])),
                if (got != null) ...[
                  ('WhatsApp messages', fmtNum(asNum(got['total']))),
                  ('Delivered', fmtNum(asNum(got['delivered']))),
                  ('Read', fmtNum(asNum(got['read']))),
                  ('On the way', fmtNum(asNum(got['on_the_way']))),
                  ('Failed', fmtNum(asNum(got['failed']))),
                ],
              ]),
              if (f['delivery_error'] != null) AdminNote('${f['delivery_error']}', top: 8),
              AdminNote('${cost['basis'] == 'rate' ? "Cost is ₹${f['rate_inr']} for each message that didn't fail." : 'Cost is what left the wallet'
                  '${cost['since'] == null ? ', once we have read it at least twice' : ' since ${fmtDate(cost['since'])}, when we began reading it'}.'} '
                  "Money you add isn't counted."),
              AdminLink('Open Fast2SMS', external: true, onTap: () => adminOpen('${f['url']}')),
            ]),
    );
  }

  Widget _messages(Json m) {
    final codes = asJson(m['codes']);
    String line(Json c) {
      final sent = asNum(c['sent']), failed = asNum(c['failed']), quiet = asNum(c['unconfirmed']);
      if (sent + failed + quiet == 0) return 'None';
      return ['${fmtNum(sent)} sent', if (failed > 0) '${fmtNum(failed)} failed', if (quiet > 0) '${fmtNum(quiet)} no answer'].join(' · ');
    }

    return AdminPanel(
      title: 'Messages sent per day',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AdminTrend(asList(m['days']), name: 'Messages'),
        const SizedBox(height: 8),
        AdminRows([for (final c in asList(m['channels'])) ('${c['label']}', line(c))]),
        AdminNote('WhatsApp sign-in codes: ${fmtNum(asNum(codes['sent']))} sent, ${fmtNum(asNum(codes['failed']) + asNum(codes['unconfirmed']))} not sent or not confirmed'
            '${m['codes_since'] == null ? '. Counting starts with the next code' : ', counted from ${fmtDate(m['codes_since'])}'}.'),
      ]),
    );
  }

  Widget _profit(List<Json> months) => AdminPanel(
        title: 'What is left each month',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AdminTable(
            rows: months.reversed.toList(),
            idKey: 'month',
            columns: [
              AdminColumn('Month', (r) => AdminText('${r['label']}', bold: true), kind: AdminCell.title),
              AdminColumn('Received', (r) {
                final other = asJson(r['other_currencies']);
                return [fmtPaise(r['received_inr']), for (final e in other.entries) 'and ${e.key} ${fmtNum(e.value)}'].join('\n');
              }, numeric: true),
              AdminColumn('Gemini', (r) => fmtPaise(r['gemini_inr']), numeric: true),
              AdminColumn('Fast2SMS', (r) => r['messages_inr'] == null ? 'Not known' : fmtPaise(r['messages_inr']), numeric: true),
              AdminColumn('Left', (r) => AdminText(fmtPaise(r['profit_inr']), bold: true), numeric: true),
            ],
          ),
          const AdminNote('Money gyms paid Repsi, less refunds, Gemini and Fast2SMS. Hosting, payment fees, tax and salaries are not taken off.'),
          AdminLink('See payments', onTap: () => context.go('/admin/payments')),
        ]),
      );
}
