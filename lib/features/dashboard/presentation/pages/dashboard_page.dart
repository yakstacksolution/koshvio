import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/network/sync_cubit.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/sync_status_banner.dart';
import '../../../../injection_container.dart';
import '../../../inventory/domain/services/stock_reconciler.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../inventory/presentation/pages/inventory_dashboard_page.dart';
import '../../../members/domain/entities/member_entity.dart';
import '../../../reports/presentation/pages/reports_dashboard_page.dart';
import '../../../shop/domain/entities/shop_entity.dart';
import '../../../sales/presentation/pages/sales_dashboard_page.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../shop/presentation/bloc/shop_event.dart';
import '../../../shop/presentation/bloc/shop_state.dart';
import '../../../shop/presentation/widgets/shop_access_locked_view.dart';
import '../widgets/koshvio_bottom_nav_bar.dart';
import 'tabs/home_tab.dart';
import 'tabs/profile_tab.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  late final PageController _pageController;
  late final List<Widget> _tabs;
  bool _navIconsPrecached = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController();
    _tabs = [
      _RetainedDashboardTab(child: HomeTab(onSelectTab: _selectTab)),
      const _RetainedDashboardTab(child: SalesDashboardPage()),
      const _RetainedDashboardTab(child: InventoryDashboardPage()),
      const _RetainedDashboardTab(child: ReportsDashboardPage()),
      const _RetainedDashboardTab(child: ProfileTab()),
    ];

    context.read<ShopBloc>().add(const LoadUserShopsRequested());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_navIconsPrecached) return;
    _navIconsPrecached = true;

    for (final item in _navItems) {
      precacheImage(AssetImage(item.iconAsset), context);
      precacheImage(AssetImage(item.activeIconAsset), context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<ShopBloc>().add(const LoadUserShopsRequested());
    }
  }

  static const _navItems = [
    KoshvioNavItem(
      iconAsset: 'assets/icons/home.png',
      activeIconAsset: 'assets/icons/home_fill.png',
      label: 'Home',
    ),
    KoshvioNavItem(
      iconAsset: 'assets/icons/sales.png',
      activeIconAsset: 'assets/icons/sales_fill.png',
      label: 'Sales',
    ),
    KoshvioNavItem(
      iconAsset: 'assets/icons/Inventory.png',
      activeIconAsset: 'assets/icons/inventory_fill.png',
      label: 'Inventory',
    ),
    KoshvioNavItem(
      iconAsset: 'assets/icons/report.png',
      activeIconAsset: 'assets/icons/report_fill.png',
      label: 'Reports',
    ),
    KoshvioNavItem(
      iconAsset: 'assets/icons/user.png',
      activeIconAsset: 'assets/icons/user_fill.png',
      label: 'Profile',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is Unauthenticated) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginPage()),
                (_) => false,
              );
            }
          },
        ),
        // When the active shop changes, the PageView is rebuilt (see its key)
        // and resets to the first page — keep the nav bar index in sync.
        BlocListener<ShopBloc, ShopState>(
          listenWhen: (previous, current) =>
              previous.activeShopId != current.activeShopId,
          listener: (context, state) {
            if (_currentIndex != 0) {
              setState(() => _currentIndex = 0);
            }
            if (_pageController.hasClients) {
              _pageController.jumpToPage(0);
            }
          },
        ),
        // On reconnect, re-derive product stock from the movement ledger to
        // repair any drift from offline writes (best-effort, non-destructive).
        BlocListener<SyncCubit, SyncState>(
          listenWhen: (previous, current) => !previous.online && current.online,
          listener: (context, _) {
            final shopId = context.read<ShopBloc>().state.activeShopId;
            if (shopId != null) sl<StockReconciler>().reconcile(shopId);
          },
        ),
      ],
      child: BlocBuilder<ShopBloc, ShopState>(
        builder: (context, shopState) {
          final activeShop = shopState.activeShop;
          if (activeShop != null && !activeShop.canUseBusinessFeatures) {
            return ShopAccessLockedView(shop: activeShop);
          }
          return Scaffold(
            backgroundColor: AppColors.background,
            body: Column(
              children: [
                // Offline / syncing status strip; collapses to nothing when
                // everything is synced (it manages its own top safe-area).
                const SyncStatusBanner(),
                // Rebuild the entire tab tree (and every shop-scoped bloc) when
                // the active shop changes, so all data is refreshed per shop.
                Expanded(
                  child: PageView(
                    key: ValueKey(activeShop?.id),
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    onPageChanged: (index) {
                      if (index != _currentIndex) {
                        setState(() => _currentIndex = index);
                      }
                    },
                    children: _tabs,
                  ),
                ),
              ],
            ),
            bottomNavigationBar: RepaintBoundary(
              child: KoshvioBottomNavBar(
                currentIndex: _currentIndex,
                items: _navItems,
                onTap: _selectTab,
              ),
            ),
          );
        },
      ),
    );
  }

  void _selectTab(int index) {
    if (index < 0 || index >= _navItems.length || index == _currentIndex) {
      return;
    }
    final activeShop = context.read<ShopBloc>().state.activeShop;
    if (activeShop != null && !_canOpenTab(activeShop, index)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You do not have permission to access this section.'),
        ),
      );
      return;
    }
    setState(() => _currentIndex = index);

    if (!_pageController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pageController.hasClients) {
          _pageController.jumpToPage(index);
        }
      });
      return;
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pageController.jumpToPage(index);
      return;
    }

    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  bool _canOpenTab(ShopEntity shop, int index) {
    if (index == 1) return shop.can(MemberPermission.stockOut);
    if (index == 2) {
      return shop.can(MemberPermission.manageProducts) ||
          shop.can(MemberPermission.manageCategories) ||
          shop.can(MemberPermission.stockIn) ||
          shop.can(MemberPermission.stockOut) ||
          shop.can(MemberPermission.adjustStock);
    }
    if (index == 3) return shop.can(MemberPermission.viewReports);
    return true;
  }
}

class _RetainedDashboardTab extends StatefulWidget {
  const _RetainedDashboardTab({required this.child});

  final Widget child;

  @override
  State<_RetainedDashboardTab> createState() => _RetainedDashboardTabState();
}

class _RetainedDashboardTabState extends State<_RetainedDashboardTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(child: widget.child);
  }
}
