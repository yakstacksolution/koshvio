import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../injection_container.dart';
import '../../../domain/entities/activity_log.dart';
import '../../cubit/activity_cubit.dart';
import '../../widgets/admin_widgets.dart';

IconData _actionIcon(String action) {
  if (action.startsWith('shop')) return Icons.storefront_rounded;
  if (action.startsWith('payment')) return Icons.payments_rounded;
  if (action.startsWith('subscription')) return Icons.card_membership_rounded;
  if (action.startsWith('login')) return Icons.login_rounded;
  return Icons.bolt_rounded;
}

Color _actionColor(String action) {
  if (action.contains('blocked') || action.contains('rejected')) {
    return AppColors.danger;
  }
  if (action.contains('suspended')) return AppColors.warning;
  if (action.contains('approved') || action.contains('activated')) {
    return AppColors.success;
  }
  return AppColors.primary;
}

String _humanize(String action) => action
    .split('_')
    .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
    .join(' ');

class ActivityLogsPage extends StatelessWidget {
  const ActivityLogsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ActivityCubit>()..load(),
      child: const _ActivityView(),
    );
  }
}

class _ActivityView extends StatelessWidget {
  const _ActivityView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: const CustomAppBar(title: 'Activity logs'),
      body: SafeArea(
        top: false,
        child: BlocBuilder<ActivityCubit, ActivityState>(
          builder: (context, state) {
            final cubit = context.read<ActivityCubit>();
            if (state.loading && state.logs.isEmpty) {
              return const AdminLoading();
            }
            if (state.error != null && state.logs.isEmpty) {
              return AdminErrorState(
                message: state.error!,
                onRetry: cubit.load,
              );
            }
            if (state.logs.isEmpty) {
              return const AdminEmptyState(
                icon: Icons.history_rounded,
                title: 'No activity yet',
                subtitle: 'Admin actions and logins will appear here.',
              );
            }
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: state.logs.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i == 0) return _ActivitySummary(logs: state.logs);
                  return _LogTile(log: state.logs[i - 1]);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ActivitySummary extends StatelessWidget {
  const _ActivitySummary({required this.logs});

  final List<ActivityLog> logs;

  @override
  Widget build(BuildContext context) {
    final riskCount = logs
        .where(
          (log) =>
              log.action.contains('blocked') || log.action.contains('rejected'),
        )
        .length;
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          _SummaryChip(
            icon: Icons.history_rounded,
            label: 'Total',
            value: '${logs.length}',
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          _SummaryChip(
            icon: Icons.warning_amber_rounded,
            label: 'Needs review',
            value: '$riskCount',
            color: riskCount > 0 ? AppColors.warning : AppColors.success,
          ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log});
  final ActivityLog log;

  @override
  Widget build(BuildContext context) {
    final color = _actionColor(log.action);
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
            child: Icon(_actionIcon(log.action), color: color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _humanize(log.action),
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
                  '${log.targetLabel ?? log.targetType}'
                  '${log.actorName != null ? ' · by ${log.actorName}' : ''}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: adminMutedText(context),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  formatShortDate(log.createdAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: adminMutedText(context),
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
