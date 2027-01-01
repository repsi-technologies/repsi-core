import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// What the AI answers, what it costs, and the free limits.
class AdminAiView extends ConsumerStatefulWidget {
  const AdminAiView({super.key});
  @override
  ConsumerState<AdminAiView> createState() => _AdminAiViewState();
}

class _AdminAiViewState extends ConsumerState<AdminAiView> with AdminScreen {
  late final _usage = query(() => api.map('/ai/admin/usage', {'days': 30}));

  static String _credit(Json config, String key) {
    final s = or(asJson(config['credit_labels'])[key], words(key));
    return s[0].toUpperCase() + s.substring(1);
  }

  void _limits(Json config) {
    final credits = asJson(config['free_monthly_credits']);
    ask(
      'Change AI limits',
      text: "Free answers each member or person without a gym gets in a month. Saved and worked-out answers, and a person's own AI key, don't use them up. "
          'They start again on the 1st.',
      fields: [
        for (final e in credits.entries)
          AdminField('c_${e.key}', _credit(config, e.key), type: AdminInput.number, required: true, min: 0, initial: e.value, half: true),
        AdminField('budget', 'Most to spend in a month (₹)',
            type: AdminInput.number, required: true, min: 0, initial: config['monthly_budget_inr'], hint: 'At this amount, answers use the standard version.'),
      ],
      submit: 'Save limits',
      done: 'Saved. They count from the next question.',
      onSubmit: (v) => api.put('/ai/admin/limits', {
        'free_monthly_credits': {for (final k in credits.keys) k: num.parse('${v['c_$k']}').round()},
        'monthly_budget_inr': num.parse('${v['budget']}'),
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = asJson(_usage.data?['config']);
    return AdminPage(
      title: 'AI usage',
      description: 'Only questions sent to Gemini cost money. Saved, worked-out and help-article answers are free.',
      onRefresh: _usage.reload,
      titleExtra: _usage.data == null
          ? null
          : AdminBadge(config['configured'] == true ? 'Gemini connected' : 'Gemini not set up',
              tone: config['configured'] == true ? RepsiBadgeVariant.success : RepsiBadgeVariant.warning),
      actions: [
        AdminTaskButton('Refresh', icon: LucideIcons.refreshCw, onPressed: _usage.reload),
        // The server refuses anyone who may not, and says so.
        if (_usage.data != null) AdminButton('Change limits', icon: LucideIcons.slidersHorizontal, primary: true, onPressed: () => _limits(config)),
      ],
      children: [AdminResult(_usage, rows: 10, (d) => _body(d, config))],
    );
  }

  Widget _body(Json d, Json config) {
    final today = asJson(d['today']), period = asJson(d['period']), month = asJson(d['month']), modes = asJson(d['by_mode']), price = asJson(config['pricing']);
    String n(Object? v) => fmtNum(asNum(v));
    final asked = asNum(period['requests']);
    final over = asNum(month['spend_inr']) >= asNum(month['budget_inr']);
    final byTool = <String, Json>{};
    for (final r in asList(d['by_feature'])) {
      (byTool['${r['feature']}'] ??= {})['${r['status']}'] = r['count'];
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (over) const AdminBanner('The budget for this month is used up', detail: 'Answers use the standard version until the 1st, or until you raise it.'),
      AdminStats([
        AdminStat('Spent this month', fmtPaise(month['spend_inr']), hint: 'of ${fmtPaise(month['budget_inr'])}, estimated', warn: over),
        AdminStat('Sent to Gemini today', n(today['model_calls']), hint: 'of ${n(config['global_daily_calls'])} a day'),
        AdminStat('Questions (30 days)', n(asked), hint: '${asked > 0 ? (asNum(period['free_answers']) / asked * 100).round() : 0}% answered for free'),
        AdminStat('Cost per person (30 days)', fmtPaise(d['cost_per_active_user_inr']), hint: '${n(d['active_users'])} people used AI'),
        AdminStat('Failed (30 days)', n(d['failed_requests']), warn: asNum(d['failed_requests']) > 0),
        AdminStat('Gyms / people without a gym', '${n(asJson(modes['gym'])['model_calls'])} / ${n(asJson(modes['independent'])['model_calls'])}', hint: 'Sent to Gemini'),
        AdminStat('Tokens in (30 days)', n(period['input_tokens'])),
        AdminStat('Tokens out (30 days)', n(period['output_tokens'])),
      ]),
      const SizedBox(height: 16),
      AdminSplit(left: [
        AdminPanel(
          title: 'What costs the most (30 days)',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            asList(d['feature_cost']).isEmpty
                ? const AdminText('Nothing sent to Gemini yet.', muted: true)
                : AdminRows([
                    for (final f in asList(d['feature_cost']))
                      (
                        '${aiTool(f['feature'])}\n${n(f['model_calls'])} sent · ${n(f['input_tokens'])} tokens in, ${n(f['output_tokens'])} out',
                        fmtPaise(f['cost_inr'])
                      ),
                  ]),
            AdminNote('Estimated at \$${price['input_usd_per_million']} in and \$${price['output_usd_per_million']} out per million tokens, '
                '₹${price['usd_to_inr']} a dollar. Before tax; backup models have their own prices.'),
            AdminLink("See Google's own bill", external: true, onTap: () => adminOpen('https://aistudio.google.com/spend')),
          ]),
        ),
        AdminPanel(
          title: 'Gyms that use it most',
          child: asList(d['top_workspaces']).isEmpty
              ? const AdminText('No usage yet.', muted: true)
              : AdminRows([for (final w in asList(d['top_workspaces'])) ('${w['name']}', '${n(w['model_calls'])} of ${n(w['requests'])} sent to Gemini')]),
        ),
      ], right: [
        AdminPanel(
          title: 'Free answers each month',
          child: AdminRows([
            for (final e in asJson(config['free_monthly_credits']).entries) (_credit(config, e.key), n(e.value)),
          ]),
        ),
        AdminPanel(
          title: 'How questions ended (30 days)',
          child: byTool.isEmpty
              ? const AdminText('No questions yet.', muted: true)
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final e in byTool.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        AdminText(aiTool(e.key), bold: true),
                        const SizedBox(height: 4),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final s in e.value.entries)
                            AdminBadge('${words(s.key)}: ${n(s.value)}', tone: s.key == 'error' ? RepsiBadgeVariant.error : statusTone(s.key)),
                        ]),
                      ]),
                    ),
                ]),
        ),
        AdminPanel(
          title: 'Model and daily limits',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminRows([
              ('Model', or(config['model'])),
              ('If it is busy', or(config['fallback_model'])),
              ('Everyone together', '${n(config['global_daily_calls'])} a day, ${n(config['global_calls_per_minute'])} a minute'),
              ('One member', '${n(config['member_daily_calls'])} a day'),
              ('One staff member', '${n(config['staff_daily_calls'])} a day'),
              for (final e in asJson(config['plan_daily_calls']).entries) ('A gym on ${words(e.key)}', '${n(e.value)} a day'),
            ]),
            const AdminNote('These are changed on the server, with the GEMINI_ and AI_ settings.'),
          ]),
        ),
      ]),
    ]);
  }
}
