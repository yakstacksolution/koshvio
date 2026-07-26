import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../injection_container.dart';
import '../../../domain/services/admin_analytics.dart';
import '../../cubit/admin_dashboard_cubit.dart';
import '../../widgets/admin_widgets.dart';

const _chartPalette = [
  AppColors.primary,
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFFF59E0B),
  Color(0xFF0F766E),
  Color(0xFFDB2777),
];

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AdminDashboardCubit>()..load(),
      child: const _AdminDashboardView(),
    );
  }
}

class _AdminDashboardView extends StatelessWidget {
  const _AdminDashboardView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: CustomAppBar(
        backgroundColor: adminScaffold(context),
        title: 'Dashboard',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => context.read<AdminDashboardCubit>().load(),
          ),
        ],
      ),
      body: BlocBuilder<AdminDashboardCubit, AdminDashboardState>(
        builder: (context, state) {
          if (state.loading && state.stats == null) return const AdminLoading();
          if (state.error != null && state.stats == null) {
            return AdminErrorState(
              message: state.error!,
              onRetry: () => context.read<AdminDashboardCubit>().load(),
            );
          }
          final stats = state.stats;
          if (stats == null) return const AdminLoading();
          return RefreshIndicator(
            onRefresh: () => context.read<AdminDashboardCubit>().load(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _HeroHeader(stats: stats),
                const SizedBox(height: 16),
                const AdminGroupLabel('Overview'),
                _StatGrid(stats: stats),
                const SizedBox(height: 18),
                const AdminGroupLabel('Analytics'),
                AdminSection(
                  title: 'Shop registration growth',
                  child: _ShopGrowthChart(points: stats.shopGrowth),
                ),
                const SizedBox(height: 14),
                AdminSection(
                  title: 'Subscription distribution',
                  child: _SubscriptionChart(
                    data: stats.subscriptionDistribution,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.stats});
  final AdminStats stats;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.admin_panel_settings_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Super admin dashboard',
                  style: TextStyle(
                    color: adminPrimaryText(context),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${stats.totalShops} shops · ${stats.totalUsers} users',
                  style: TextStyle(
                    color: adminMutedText(context),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          StatusBadge(
            label: '${stats.activeShops} approved',
            color: AppColors.success,
          ),
        ],
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.stats});
  final AdminStats stats;

  @override
  Widget build(BuildContext context) {
    final cards = [
      AdminStatCard(
        label: 'Total shops',
        value: '${stats.totalShops}',
        icon: Icons.storefront_rounded,
        caption: '${stats.activeShops} active',
      ),
      AdminStatCard(
        label: 'Total users',
        value: '${stats.totalUsers}',
        icon: Icons.people_alt_rounded,
        accent: const Color(0xFF2563EB),
      ),
      AdminStatCard(
        label: 'Blocked / Suspended',
        value: '${stats.blockedShops + stats.suspendedShops}',
        icon: Icons.block_rounded,
        accent: AppColors.danger,
      ),
      AdminStatCard(
        label: 'Expired subs',
        value: '${stats.expiredShops}',
        icon: Icons.timer_off_rounded,
        accent: AppColors.warning,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final width = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }
}

// ── Charts ────────────────────────────────────────────────────────────────

EdgeInsets get _chartMargin => EdgeInsets.zero;

SfCartesianChart _cartesian(
  BuildContext context,
  List<CartesianSeries> series,
) {
  final muted = adminMutedText(context);
  return SfCartesianChart(
    margin: _chartMargin,
    plotAreaBorderWidth: 0,
    primaryXAxis: CategoryAxis(
      majorGridLines: const MajorGridLines(width: 0),
      axisLine: AxisLine(width: 0.5, color: adminBorderColor(context)),
      labelStyle: TextStyle(fontSize: 10, color: muted),
      labelIntersectAction: AxisLabelIntersectAction.hide,
    ),
    primaryYAxis: NumericAxis(
      majorGridLines: MajorGridLines(
        width: 0.5,
        color: adminBorderColor(context),
      ),
      axisLine: const AxisLine(width: 0),
      majorTickLines: const MajorTickLines(width: 0),
      labelStyle: TextStyle(fontSize: 10, color: muted),
    ),
    legend: const Legend(
      isVisible: true,
      position: LegendPosition.bottom,
      overflowMode: LegendItemOverflowMode.wrap,
    ),
    tooltipBehavior: TooltipBehavior(enable: true),
    series: series,
  );
}

class _ShopGrowthChart extends StatelessWidget {
  const _ShopGrowthChart({required this.points});
  final List<AdminTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220,
      child: _cartesian(context, [
        SplineAreaSeries<AdminTrendPoint, String>(
          name: 'Total shops',
          dataSource: points,
          xValueMapper: (p, _) => p.label,
          yValueMapper: (p, _) => p.primary,
          borderColor: AppColors.primary,
          borderWidth: 2,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.primary.withValues(alpha: 0.32),
              AppColors.primary.withValues(alpha: 0.02),
            ],
          ),
        ),
      ]),
    );
  }
}

class _SubscriptionChart extends StatelessWidget {
  const _SubscriptionChart({required this.data});
  final List<AdminCategoryCount> data;

  @override
  Widget build(BuildContext context) {
    final nonZero = data.where((d) => d.value > 0).toList();
    if (nonZero.isEmpty) {
      return const SizedBox(
        height: 180,
        child: AdminEmptyState(
          icon: Icons.pie_chart_outline_rounded,
          title: 'No subscription data yet',
        ),
      );
    }
    return SizedBox(
      height: 240,
      child: SfCircularChart(
        margin: EdgeInsets.zero,
        legend: const Legend(
          isVisible: true,
          position: LegendPosition.bottom,
          overflowMode: LegendItemOverflowMode.wrap,
        ),
        tooltipBehavior: TooltipBehavior(enable: true),
        series: [
          DoughnutSeries<AdminCategoryCount, String>(
            dataSource: data,
            xValueMapper: (d, _) => d.label,
            yValueMapper: (d, _) => d.value,
            pointColorMapper: (d, i) => _chartPalette[i % _chartPalette.length],
            innerRadius: '64%',
            dataLabelSettings: const DataLabelSettings(isVisible: true),
          ),
        ],
      ),
    );
  }
}
