import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../injection_container.dart';
import '../../cubit/payment_cubit.dart';
import '../../widgets/admin_widgets.dart';
import '../payments/qr_config_page.dart';
import '../subscriptions/subscription_page.dart';
import 'system_settings_page.dart';
import 'taxonomy_page.dart';

class ConfigPage extends StatelessWidget {
  const ConfigPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tiles = <_ConfigTile>[
      _ConfigTile(
        Icons.category_rounded,
        'Category management',
        'Global product categories',
        (_) => const TaxonomyPage(kind: TaxonomyKind.category),
        AppColors.primary,
      ),
      _ConfigTile(
        Icons.straighten_rounded,
        'Unit management',
        'Measurement units',
        (_) => const TaxonomyPage(kind: TaxonomyKind.unit),
        AppColors.success,
      ),
      _ConfigTile(
        Icons.qr_code_rounded,
        'QR payment configuration',
        'Admin payment QR & instructions',
        null, // handled specially (needs PaymentCubit)
        AppColors.warning,
      ),
      _ConfigTile(
        Icons.price_change_rounded,
        'Subscription pricing',
        'Configure plan prices',
        (_) => const SubscriptionPage(),
        AppColors.primaryDark,
      ),
      _ConfigTile(
        Icons.settings_rounded,
        'System settings',
        'Platform defaults',
        (_) => const SystemSettingsPage(),
        AppColors.muted,
      ),
    ];

    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: const CustomAppBar(title: 'Configuration'),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth >= 640
                    ? (constraints.maxWidth - 12) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final tile in tiles)
                      SizedBox(
                        width: width,
                        child: _ConfigTileCard(tile: tile),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfigTileCard extends StatelessWidget {
  const _ConfigTileCard({required this.tile});

  final _ConfigTile tile;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      onTap: () {
        if (tile.builder != null) {
          Navigator.of(context).push(MaterialPageRoute(builder: tile.builder!));
        } else {
          final cubit = sl<PaymentCubit>()..load();
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => QrConfigPage(cubit: cubit)));
        }
      },
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tile.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(tile.icon, color: tile.accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tile.title,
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
                  tile.subtitle,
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

class _ConfigTile {
  const _ConfigTile(
    this.icon,
    this.title,
    this.subtitle,
    this.builder,
    this.accent,
  );

  final IconData icon;
  final String title;
  final String subtitle;
  final WidgetBuilder? builder;
  final Color accent;
}
