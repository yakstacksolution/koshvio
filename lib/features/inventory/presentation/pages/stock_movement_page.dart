import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/entities/stock_movement_entity.dart';
import '../../domain/repositories/inventory_ledger_repository.dart';
import '../inventory_context.dart';

class StockMovementPage extends StatefulWidget {
  const StockMovementPage({super.key, this.product});

  final ProductEntity? product;

  @override
  State<StockMovementPage> createState() => _StockMovementPageState();
}

class _StockMovementPageState extends State<StockMovementPage> {
  List<StockMovementEntity> _movements = const [];
  StockMovementType? _type;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final shopId = InventoryContext.of(context).shopId;
    final result = await sl<InventoryLedgerRepository>().getMovements(
      shopId: shopId,
      productId: widget.product?.id,
      type: _type,
      limit: 200,
    );
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (movements) => setState(() {
        _loading = false;
        _movements = movements;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.product == null
              ? 'Stock Movements'
              : '${widget.product!.name} History',
        ),
        backgroundColor: AppColors.background,
      ),
      body: Column(
        children: [
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _chip('All', null),
                for (final type in StockMovementType.values) ...[
                  const SizedBox(width: 7),
                  _chip(_label(type), type),
                ],
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _chip(String label, StockMovementType? type) {
    return ChoiceChip(
      label: Text(label),
      selected: _type == type,
      onSelected: (_) {
        _type = type;
        _load();
      },
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: OutlinedButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(_error!),
        ),
      );
    }
    if (_movements.isEmpty) {
      return const Center(
        child: Text(
          'No stock movements found',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        itemCount: _movements.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, index) {
          final movement = _movements[index];
          final gain = movement.quantityDelta > 0;
          return Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: (gain ? AppColors.success : AppColors.danger)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    gain ? Icons.south_west_rounded : Icons.north_east_rounded,
                    color: gain ? AppColors.success : AppColors.danger,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _label(movement.type),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatShortDate(movement.createdAt.toLocal())} • '
                        '${_qty(movement.quantityBefore)} → '
                        '${_qty(movement.quantityAfter)}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      if (movement.reason?.isNotEmpty == true)
                        Text(
                          movement.reason!,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  '${gain ? '+' : ''}${_qty(movement.quantityDelta)}',
                  style: TextStyle(
                    color: gain ? AppColors.success : AppColors.danger,
                    fontWeight: FontWeight.w800,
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

String _label(StockMovementType type) => switch (type) {
  StockMovementType.openingStock => 'Opening stock',
  StockMovementType.purchasePost => 'Purchase posted',
  StockMovementType.purchaseVoid => 'Purchase void',
  StockMovementType.purchaseReturn => 'Purchase return',
  StockMovementType.sale => 'Sale',
  StockMovementType.saleVoid => 'Sale void',
  StockMovementType.adjustmentGain => 'Adjustment gain',
  StockMovementType.adjustmentLoss => 'Adjustment loss',
};

String _qty(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);
