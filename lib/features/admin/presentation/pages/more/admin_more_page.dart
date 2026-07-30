import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../../auth/presentation/bloc/auth_event.dart';
import '../../widgets/admin_widgets.dart';
import '../activity/activity_logs_page.dart';
import '../config/config_page.dart';
import '../notifications/notifications_page.dart';
import '../payments/subscription_requests_page.dart';
import '../profile/admin_profile_page.dart';
import '../users/user_list_page.dart';

class _MoreItem {
  const _MoreItem(
    this.icon,
    this.title,
    this.subtitle,
    this.builder, {
    this.accent = AppColors.primary,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final WidgetBuilder builder;
  final Color accent;
}

class AdminMorePage extends StatelessWidget {
  const AdminMorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <_MoreItem>[
      _MoreItem(
        Icons.people_alt_rounded,
        'Users',
        'Manage platform users',
        (_) => const UserListPage(),
        accent: AppColors.primary,
      ),
      _MoreItem(
        Icons.receipt_long_rounded,
        'Subscription requests',
        'Approve registrations & renewals',
        (_) => const SubscriptionRequestsPage(),
        accent: AppColors.success,
      ),
      _MoreItem(
        Icons.tune_rounded,
        'Configuration',
        'Plans, categories, units & QR',
        (_) => const ConfigPage(),
        accent: AppColors.warning,
      ),
      _MoreItem(
        Icons.history_rounded,
        'Activity logs',
        'Audit trail & login history',
        (_) => const ActivityLogsPage(),
        accent: AppColors.primaryDark,
      ),
      _MoreItem(
        Icons.notifications_rounded,
        'Notifications',
        'Platform events',
        (_) => const NotificationsPage(),
        accent: AppColors.danger,
      ),
      _MoreItem(
        Icons.person_rounded,
        'Admin profile',
        'Account, theme & sign out',
        (_) => const AdminProfilePage(),
        accent: AppColors.muted,
      ),
    ];

    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: CustomAppBar(
        title: 'More',
        backgroundColor: adminScaffold(context),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final tileWidth = constraints.maxWidth >= 640
                    ? (constraints.maxWidth - 12) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in items)
                      SizedBox(
                        width: tileWidth,
                        child: _MoreTile(item: item),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            _LogoutTile(),
          ],
        ),
      ),
    );
  }
}

class _LogoutTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      onTap: () => showConfirmActionDialog(
        context,
        title: 'Sign out',
        message: 'Are you sure you want to sign out?',
        confirmLabel: 'Sign out',
        confirmColor: AppColors.danger,
        action: () async => context.read<AuthBloc>().add(SignOutRequested()),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.logout_rounded,
              color: AppColors.danger,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Logout',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: adminPrimaryText(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Sign out from super admin',
                  style: TextStyle(
                    fontSize: 12,
                    color: adminMutedText(context),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.power_settings_new_rounded, color: AppColors.danger),
        ],
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.item});

  final _MoreItem item;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute(builder: item.builder)),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: item.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(item.icon, color: item.accent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: adminPrimaryText(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    color: adminMutedText(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: adminMutedText(context)),
        ],
      ),
    );
  }
}
