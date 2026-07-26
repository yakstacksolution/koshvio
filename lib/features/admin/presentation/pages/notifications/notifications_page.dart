import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../injection_container.dart';
import '../../../domain/entities/admin_notification.dart';
import '../../cubit/notification_cubit.dart';
import '../../widgets/admin_widgets.dart';

IconData _typeIcon(String type) => switch (type) {
  'payment_approved' => Icons.check_circle_rounded,
  'payment_rejected' => Icons.cancel_rounded,
  'subscription_expiring' => Icons.timelapse_rounded,
  'subscription_expired' => Icons.timer_off_rounded,
  'shop_blocked' => Icons.block_rounded,
  'shop_approved' => Icons.verified_rounded,
  _ => Icons.notifications_rounded,
};

Color _typeColor(String type) {
  if (type.contains('rejected') ||
      type.contains('blocked') ||
      type.contains('expired')) {
    return AppColors.danger;
  }
  if (type.contains('expiring')) return AppColors.warning;
  if (type.contains('approved') || type.contains('activated')) {
    return AppColors.success;
  }
  return AppColors.primary;
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<NotificationCubit>()..load(),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: const CustomAppBar(title: 'Notifications'),
      body: SafeArea(
        top: false,
        child: BlocBuilder<NotificationCubit, NotificationState>(
          builder: (context, state) {
            final cubit = context.read<NotificationCubit>();
            if (state.loading && state.notifications.isEmpty) {
              return const AdminLoading();
            }
            if (state.error != null && state.notifications.isEmpty) {
              return AdminErrorState(
                message: state.error!,
                onRetry: cubit.load,
              );
            }
            if (state.notifications.isEmpty) {
              return const AdminEmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'No notifications',
                subtitle: 'Payment, shop and subscription alerts appear here.',
              );
            }
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: state.notifications.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return _NotificationsSummary(
                      notifications: state.notifications,
                    );
                  }
                  return _NotificationTile(
                    notification: state.notifications[i - 1],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NotificationsSummary extends StatelessWidget {
  const _NotificationsSummary({required this.notifications});

  final List<AdminNotification> notifications;

  @override
  Widget build(BuildContext context) {
    final unread = notifications.where((item) => !item.read).length;
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          _NotificationMetric(
            icon: Icons.notifications_rounded,
            label: 'Total',
            value: '${notifications.length}',
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          _NotificationMetric(
            icon: Icons.mark_email_unread_outlined,
            label: 'Unread',
            value: '$unread',
            color: unread > 0 ? AppColors.warning : AppColors.success,
          ),
        ],
      ),
    );
  }
}

class _NotificationMetric extends StatelessWidget {
  const _NotificationMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: adminPrimaryText(context),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    color: adminMutedText(context),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification});
  final AdminNotification notification;

  @override
  Widget build(BuildContext context) {
    final color = _typeColor(notification.type);
    return AdminCard(
      padding: const EdgeInsets.all(13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(_typeIcon(notification.type), color: color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notification.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: adminPrimaryText(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  notification.body,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: adminMutedText(context),
                    height: 1.35,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    StatusBadge(
                      label: _typeLabel(notification.type),
                      color: color,
                    ),
                    const Spacer(),
                    Text(
                      formatShortDate(notification.createdAt),
                      style: TextStyle(
                        fontSize: 11,
                        color: adminMutedText(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!notification.read) ...[
            const SizedBox(width: 8),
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
    );
  }
}

String _typeLabel(String type) {
  final words = type
      .split('_')
      .where((word) => word.trim().isNotEmpty)
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}');
  return words.join(' ');
}
