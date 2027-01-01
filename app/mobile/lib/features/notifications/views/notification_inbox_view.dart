import '../../coach/views/form_checks_view.dart';
import '../../coach/views/my_sessions_view.dart';
import 'package:flutter/material.dart';
import '../../events/events_view.dart';
import 'package:go_router/go_router.dart';
import '../../admin/admin_nav.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/animations/repsi_press.dart';
import '../../../shared/animations/repsi_stagger.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../models/notification_model.dart';
import '../../personal/views/join_gym_sheet.dart' show JoinGymView;
import '../../gym_admin/views/payment_approvals_view.dart' show PaymentApprovalsView;
import '../../member/presentation/views/membership_payments_view.dart' show MembershipPaymentsView;
import '../providers/notification_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/repsi_palette.dart';

class NotificationInboxView extends ConsumerStatefulWidget {
  const NotificationInboxView({super.key});

  @override
  ConsumerState<NotificationInboxView> createState() => _NotificationInboxViewState();
}

class _NotificationInboxViewState extends ConsumerState<NotificationInboxView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  IconData _getTypeIcon(NotificationType type) {
    switch (type) {
      case NotificationType.billing:
        return LucideIcons.receipt;
      case NotificationType.announcement:
        return LucideIcons.megaphone;
      case NotificationType.attendance:
        return LucideIcons.flame;
      case NotificationType.classBooking:
        return LucideIcons.calendarCheck;
      case NotificationType.workout:
        return LucideIcons.dumbbell;
      case NotificationType.system:
        return LucideIcons.bell;
    }
  }

  Color _getTypeColor(NotificationType type) {
    switch (type) {
      case NotificationType.billing:
        return context.palette.warning;
      case NotificationType.announcement:
        return context.palette.info;
      case NotificationType.attendance:
        return AppColors.primary;
      case NotificationType.classBooking:
        return AppColors.accentViolet;
      case NotificationType.workout:
        return context.palette.success;
      case NotificationType.system:
        return context.palette.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationProvider);
    final notifier = ref.read(notificationProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : context.palette.background,
      appBar: AppBar(
        title: Text(
          context.l10n.commonNotifications,
          style: AppTypography.headingSmall.copyWith(
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.darkText : context.palette.text,
          ),
        ),
        actions: [
          if (state.unreadCount > 0)
            TextButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                notifier.markAllAsRead();
              },
              child: Text(
                context.l10n.markAllRead,
                style: TextStyle(
                  color: context.palette.primaryDark,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: isDark ? AppColors.darkBorder : context.palette.border,
                  width: 1,
                ),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelPadding: const EdgeInsets.symmetric(horizontal: 16),
              tabs: [
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.l10n.commonAll),
                      if (state.unreadCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                          ),
                          child: Text(
                            '${state.unreadCount}',
                            style: const TextStyle(
                              color: AppColors.onPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Tab(text: context.l10n.unread),
                Tab(text: context.l10n.billing),
                Tab(text: context.l10n.announcements),
              ],
            ),
          ),
        ),
      ),
      body: state.items.isEmpty && state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.items.isEmpty && state.error != null
              ? RepsiErrorState(
                  title: context.l10n.notificationsUnavailable,
                  message: state.error!,
                  onRetry: notifier.fetchNotifications,
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildNotificationList(state.items, notifier, isDark),
                    _buildNotificationList(
                      state.items.where((n) => !n.isRead).toList(),
                      notifier,
                      isDark,
                    ),
                    _buildNotificationList(
                      state.items.where((n) => n.type == NotificationType.billing).toList(),
                      notifier,
                      isDark,
                    ),
                    _buildNotificationList(
                      state.items.where((n) => n.type == NotificationType.announcement).toList(),
                      notifier,
                      isDark,
                    ),
                  ],
                ),
    );
  }

  Widget _buildNotificationList(
    List<NotificationItem> items,
    NotificationNotifier notifier,
    bool isDark,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: RepsiEmptyState(
            icon: LucideIcons.bellOff,
            title: context.l10n.noNotifications,
            message:
                context.l10n.noNotificationsDesc,
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => notifier.fetchNotifications(),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageHorizontalPadding,
          vertical: 14,
        ),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = items[index];
          final typeColor = _getTypeColor(item.type);

          return RepsiStaggerItem(
            index: index,
            child: Dismissible(
              key: Key(item.id),
              direction: item.isRead ? DismissDirection.none : DismissDirection.endToStart,
              // Swiping marks as read (the server keeps every notification; nothing is deleted).
              confirmDismiss: (_) async {
                notifier.markAsRead(item.id);
                return false;
              },
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSuccess : context.palette.success,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                ),
                child: const Icon(LucideIcons.check, color: Colors.white, size: 22),
              ),
              child: RepsiPress(
                onTap: () {
                  if (!item.isRead) {
                    notifier.markAsRead(item.id);
                  }
                  // Open the screen the notification is about.
                  final url = item.actionUrl ?? '';
                  if (isAdminLink(url)) {
                    context.go(adminPath(url)); // a page of the platform team
                    return;
                  }
                  Widget? target;
                  if (url.startsWith('/invites')) {
                    target = const JoinGymView(); // a gym invitation is accepted there
                  } else if (url.startsWith('/member/payments')) {
                    target = const MembershipPaymentsView(); // dues reminder, proof approved/rejected
                  } else if (url.startsWith('/member/events')) {
                    target = const EventsView(manage: false);
                  } else if (url.startsWith('/member/sessions')) {
                    target = const MySessionsView();
                  } else if (url.startsWith('/member/form-checks') || url.startsWith('/coach/form-checks')) {
                    target = const FormChecksView();
                  } else if (url.startsWith('/coach/sessions')) {
                    target = const MySessionsView(asTrainer: true);
                  } else if (url.startsWith('/payments')) {
                    target = const PaymentApprovalsView(); // a member sent payment proof
                  }
                  if (target != null) {
                    final page = target;
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: item.isRead
                        ? (isDark ? AppColors.darkSurface : context.palette.surface)
                        : (isDark ? AppColors.darkPrimarySoft : context.palette.primarySoft),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                    border: Border.all(
                      color: item.isRead
                          ? (isDark ? AppColors.darkBorder : context.palette.border)
                          : AppColors.primary.withValues(alpha: 0.35),
                      width: item.isRead ? 1 : 1.2,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Type Icon Container
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: typeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                        ),
                        child: Icon(
                          _getTypeIcon(item.type),
                          color: typeColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Text Content
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: AppTypography.headingSmall.copyWith(
                                      fontSize: 14.5,
                                      fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w700,
                                      color: isDark ? AppColors.darkText : context.palette.text,
                                    ),
                                  ),
                                ),
                                if (!item.isRead) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.message,
                              style: AppTypography.bodySecondary.copyWith(
                                fontSize: 13,
                                color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.timeAgo(),
                              style: AppTypography.caption.copyWith(
                                fontSize: 11,
                                color: isDark ? AppColors.darkTextMuted : context.palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
