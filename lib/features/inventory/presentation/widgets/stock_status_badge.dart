import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../domain/entities/product_entity.dart';

class StockStatusBadge extends StatelessWidget {
  const StockStatusBadge({super.key, required this.status});

  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    late final Color fg;
    late final Color bg;
    late final String label;

    switch (status) {
      case StockStatus.inStock:
        fg = AppColors.primaryDark;
        bg = AppColors.primaryLight;
        label = 'In stock';
        break;
      case StockStatus.low:
        fg = const Color(0xFFB45309); // amber-700
        bg = const Color(0xFFFEF3C7); // amber-100
        label = 'Low';
        break;
      case StockStatus.outOfStock:
        fg = AppColors.dangerDark;
        bg = AppColors.cashOutLight;
        label = 'Out';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: KoshvioTheme.getTextTheme(
          context,
        ).bodyTextSmall?.copyWith(color: fg, fontWeight: FontWeight.w700),
      ),
    );
  }
}
