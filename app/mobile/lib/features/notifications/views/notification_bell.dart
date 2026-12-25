import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/notify/system_alert.dart';
import '../../../l10n/l10n.dart';
import '../providers/notification_provider.dart';
import '../../../app/theme/app_spacing.dart';

/// Bell button with the live unread badge. Used on every home screen so the count is always visible.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final unread = ref.watch(notificationProvider.select((s) => s.unreadCount));
    return IconButton.outlined(
      tooltip: unread > 0 ? context.l10n.dashNotificationsUnread(unread) : context.l10n.commonNotifications,
      style: IconButton.styleFrom(
          backgroundColor: palette.surface, side: BorderSide(color: palette.border), minimumSize: const Size(48, 48)),
      onPressed: () {
        requestSystemAlertPermission(); // a user gesture: browsers only allow the prompt here
        context.push(RouteNames.notifications);
      },
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 9 ? '9+' : '$unread'),
        child: Icon(LucideIcons.bell, color: palette.text, size: 20),
      ),
    );
  }
}

/// Wraps the app: when a new notification arrives it slides in a pop-up, plays a chime, vibrates
/// and (in a hidden browser tab, with permission) shows a system notification.
class NotificationAlertsHost extends ConsumerStatefulWidget {
  final Widget child;
  final void Function(String route) onOpen;
  const NotificationAlertsHost({super.key, required this.child, required this.onOpen});

  @override
  ConsumerState<NotificationAlertsHost> createState() => _NotificationAlertsHostState();
}

class _NotificationAlertsHostState extends ConsumerState<NotificationAlertsHost> {
  String? _title;
  String? _body;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    // Phones: ask once (Android 13+) so alerts reach the notification shade while REPSI is in the
    // background. Browsers only allow the prompt on a tap (the bell does that).
    if (!kIsWeb) Future.microtask(requestSystemAlertPermission);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(notificationProvider.select((s) => s.arrivalSeq), (prev, next) {
      final n = ref.read(notificationProvider).latestArrival;
      if (n == null || next == 0) return;
      playAlertChime();
      showSystemAlert(n.title, n.message);
      final id = ++_shown;
      setState(() {
        _title = n.title;
        _body = n.message;
      });
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted && _shown == id) setState(() => _title = null);
      });
    });
    final visible = _title != null;
    return Stack(children: [
      widget.child,
      AnimatedPositioned(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        top: visible ? MediaQuery.paddingOf(context).top + 12 : -140,
        left: 16,
        right: 16,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                onTap: () {
                  setState(() => _title = null);
                  widget.onOpen(RouteNames.notifications);
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    const Icon(LucideIcons.bell, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(_title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        if ((_body ?? '').isNotEmpty)
                          Text(_body!, maxLines: 2, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() => _title = null),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
