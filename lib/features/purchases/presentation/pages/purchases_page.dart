import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../injection_container.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../shop/presentation/bloc/shop_state.dart';
import '../../../members/domain/entities/member_entity.dart';
import '../../domain/entities/purchase_entity.dart';
import '../bloc/purchase_bloc.dart';
import 'new_purchase_page.dart';
import 'purchase_detail_page.dart';

/// Shopkeeper purchases (stock-in) list. Scoped to the active shop and rebuilt
/// when the shop changes (keyed by shop id), mirroring the sales dashboard.
class PurchasesPage extends StatelessWidget {
  const PurchasesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ShopBloc, ShopState>(
      builder: (context, shopState) {
        if (shopState.status == ShopStatus.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        final shop = shopState.activeShop;
        if (shop == null) {
          return const Center(child: Text('Create or select a shop first.'));
        }
        return BlocProvider(
          key: ValueKey(shop.id),
          create: (_) =>
              sl<PurchaseBloc>()..add(LoadPurchasesRequested(shop.id)),
          child: const _PurchasesView(),
        );
      },
    );
  }
}

class _PurchasesView extends StatefulWidget {
  const _PurchasesView();

  @override
  State<_PurchasesView> createState() => _PurchasesViewState();
}

class _PurchasesViewState extends State<_PurchasesView> {
  final _scroll = ScrollController();
  String _search = '';
  String _status = 'all';
  String _payment = 'all';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 240) {
      context.read<PurchaseBloc>().add(const LoadMorePurchasesRequested());
    }
  }

  Future<void> _newPurchase() async {
    final created = await Navigator.of(context).push<PurchaseEntity>(
      MaterialPageRoute(builder: (_) => const NewPurchasePage()),
    );
    if (created != null && mounted) {
      context.read<PurchaseBloc>().add(PurchaseCreatedApplied(created));
    }
  }

  Future<void> _openPurchase(PurchaseEntity purchase) async {
    if (purchase.status == 'draft') {
      final saved = await Navigator.of(context).push<PurchaseEntity>(
        MaterialPageRoute(
          builder: (_) => NewPurchasePage(initialPurchase: purchase),
        ),
      );
      if (saved != null && mounted) {
        context.read<PurchaseBloc>().add(PurchaseCreatedApplied(saved));
      }
      return;
    }
    final updated = await Navigator.of(context).push<PurchaseEntity>(
      MaterialPageRoute(builder: (_) => PurchaseDetailPage(purchase: purchase)),
    );
    if (updated != null && mounted) {
      context.read<PurchaseBloc>().add(PurchasePaymentApplied(updated));
    }
  }

  List<PurchaseEntity> _filtered(List<PurchaseEntity> purchases) {
    final query = _search.trim().toLowerCase();
    return purchases.where((purchase) {
      if (_status != 'all' && purchase.status != _status) return false;
      if (_payment == 'due' && purchase.balanceDue <= 0) {
        return false;
      }
      if (_payment != 'all' &&
          _payment != 'due' &&
          purchase.paymentStatus != _payment) {
        return false;
      }
      if (query.isEmpty) return true;
      return purchase.purchaseNumber.toLowerCase().contains(query) ||
          (purchase.supplierName?.toLowerCase().contains(query) ?? false) ||
          (purchase.supplierPhone?.toLowerCase().contains(query) ?? false) ||
          purchase.items.any(
            (item) =>
                item.productName.toLowerCase().contains(query) ||
                item.sku.toLowerCase().contains(query),
          );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final canStockIn =
        context.watch<ShopBloc>().state.activeShop?.can(
          MemberPermission.stockIn,
        ) ??
        true;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Purchases'),
        backgroundColor: AppColors.background,
      ),
      floatingActionButton: canStockIn
          ? FloatingActionButton.extended(
              onPressed: _newPurchase,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New purchase'),
            )
          : null,
      body: BlocBuilder<PurchaseBloc, PurchaseState>(
        builder: (context, state) {
          if (state.status == PurchaseStatus.loading &&
              state.purchases.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2.5),
            );
          }
          if (state.status == PurchaseStatus.failure &&
              state.purchases.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(state.errorMessage ?? 'Could not load purchases'),
              ),
            );
          }
          if (state.purchases.isEmpty) {
            return const _EmptyPurchases();
          }
          final purchases = _filtered(state.purchases);
          final rows = <Widget>[];
          String? previousDay;
          for (final purchase in purchases) {
            final day = _dayLabel(purchase.createdAt);
            if (day != previousDay) {
              rows.add(
                Padding(
                  padding: EdgeInsets.only(
                    top: previousDay == null ? 4 : 14,
                    bottom: 7,
                  ),
                  child: Text(
                    day,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              );
              previousDay = day;
            }
            rows.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _PurchaseTile(
                  purchase: purchase,
                  onTap: () => _openPurchase(purchase),
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => context.read<PurchaseBloc>().add(
              LoadPurchasesRequested(state.shopId!),
            ),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                TextField(
                  onChanged: (value) => setState(() => _search = value),
                  decoration: InputDecoration(
                    hintText: 'Search purchase, supplier, or product',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: AppColors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in const [
                        ('All', 'all'),
                        ('Drafts', 'draft'),
                        ('Posted', 'posted'),
                        ('Returned', 'returned'),
                        ('Voided', 'voided'),
                      ]) ...[
                        ChoiceChip(
                          label: Text(filter.$1),
                          selected: _status == filter.$2,
                          onSelected: (_) =>
                              setState(() => _status = filter.$2),
                        ),
                        const SizedBox(width: 7),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 7),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Text(
                        'Payment:',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final filter in const [
                        ('All', 'all'),
                        ('Due', 'due'),
                        ('Partial', 'partial'),
                        ('Paid', 'paid'),
                      ]) ...[
                        FilterChip(
                          label: Text(filter.$1),
                          selected: _payment == filter.$2,
                          onSelected: (_) =>
                              setState(() => _payment = filter.$2),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: Text(
                        'No purchases match these filters',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  )
                else
                  ...rows,
                if (!state.hasReachedMax)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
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

String _dayLabel(DateTime value) {
  final date = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final difference = today.difference(day).inDays;
  if (difference == 0) return 'Today';
  if (difference == 1) return 'Yesterday';
  return formatShortDate(date);
}

class _PurchaseTile extends StatelessWidget {
  const _PurchaseTile({required this.purchase, required this.onTap});

  final PurchaseEntity purchase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final supplier = purchase.supplierName?.trim();
    final unpaid = purchase.balanceDue > 0;
    final documentLabel = switch (purchase.status) {
      'draft' => 'Draft purchase',
      'partially_returned' => 'Partially returned',
      'returned' => 'Returned purchase',
      'voided' => 'Voided purchase',
      _ => 'Purchase',
    };
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.local_shipping_outlined,
                  color: AppColors.primaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      supplier == null || supplier.isEmpty
                          ? documentLabel
                          : supplier,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${purchase.items.length} items • '
                      '${formatShortDate(purchase.createdAt)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatCurrency(purchase.totalAmount),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    purchase.status == 'draft'
                        ? 'Draft'
                        : purchase.status == 'voided'
                        ? 'Voided'
                        : purchase.status == 'returned'
                        ? 'Returned'
                        : unpaid
                        ? 'Due ${formatCurrency(purchase.balanceDue)}'
                        : 'Paid',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color:
                          purchase.status == 'voided' ||
                              purchase.status == 'returned'
                          ? AppColors.danger
                          : unpaid
                          ? AppColors.warning
                          : AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyPurchases extends StatelessWidget {
  const _EmptyPurchases();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.local_shipping_outlined, size: 44, color: AppColors.muted),
          SizedBox(height: 12),
          Text(
            'No purchases yet',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 4),
          Text(
            'Record stock-in from your suppliers',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
