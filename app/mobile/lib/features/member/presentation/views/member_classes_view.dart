import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../owner_tools/finance_tools/owner_tools_common.dart';
import '../../../owner_tools/records/records_kit.dart';

/// Members book a class, join the waiting list and cancel, for the next 7 days.
class MemberClassesView extends StatelessWidget {
  const MemberClassesView({super.key});

  @override
  Widget build(BuildContext context) {
    List<Json> mine = const [];
    return RecordPage(
      title: 'Classes',
      empty: 'No classes in the next 7 days.',
      load: (api) async {
        final today = DateTime.now();
        mine = [
          for (final b in jsonList((await api.get<dynamic>('/classes/my-bookings')).data))
            if (b['status'] != 'cancelled') b,
        ];
        return jsonList((await api.get<dynamic>('/classes/sessions',
                queryParameters: {'start': isoDay(today), 'end': isoDay(today.add(const Duration(days: 7)))}))
            .data);
      },
      header: (c, _, run) => mine.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const OwnerSectionHeader('My bookings'),
                OwnerListPanel(children: [
                  for (final b in mine)
                    RecordRow(
                      title: '${b['class_name']}',
                      details: when(b['starts_at']),
                      status: b['status'] == 'waitlisted' ? 'Waiting list, no. ${b['waitlist_position']}' : words(b['status']),
                      tone: b['status'] == 'waitlisted' ? PillTone.warning : PillTone.success,
                      menu: {
                        if (b['status'] == 'booked' || b['status'] == 'waitlisted')
                          'Cancel booking': () => run(() async {
                                final r = (await run.api.post<dynamic>('/classes/bookings/${b['id']}/cancel', data: const <String, dynamic>{})).data as Map;
                                if (c.mounted) {
                                  showSnack(c, r['late_cancel'] == true ? 'Cancelled late, so it still counts as a class.' : 'Booking cancelled');
                                }
                              }),
                      },
                    ),
                ]),
                const SizedBox(height: AppSpacing.lg),
                const OwnerSectionHeader('Next 7 days'),
              ]),
            ),
      row: (c, s, run) {
        final booked = s['my_booking'] as Map?;
        final full = s['spots_left'] == 0;
        return RecordRow(
          title: '${s['class_name']}',
          details: [
            when(s['starts_at']),
            if ('${s['room'] ?? ''}'.isNotEmpty) '${s['room']}',
            if (booked == null) full ? 'Tap to join the waiting list' : 'Tap to book',
          ].join('\n'),
          status: booked != null
              ? (booked['status'] == 'waitlisted' ? 'On waiting list' : 'Booked')
              : (full ? 'Full' : (s['spots_left'] == null ? null : '${s['spots_left']} places left')),
          tone: booked != null ? PillTone.success : (full ? PillTone.warning : PillTone.neutral),
          onTap: booked != null
              ? null
              : () => run(() async {
                    final b = (await run.api.post<dynamic>('/classes/sessions/${s['id']}/book', data: const <String, dynamic>{})).data as Map;
                    if (c.mounted) {
                      showSnack(c, b['status'] == 'waitlisted' ? 'You are no. ${b['waitlist_position']} on the waiting list' : 'You are booked');
                    }
                  }),
        );
      },
    );
  }
}
