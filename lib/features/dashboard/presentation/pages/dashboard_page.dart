import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../inventory/presentation/pages/inventory_dashboard_page.dart';
import '../../../reports/presentation/pages/reports_dashboard_page.dart';
import '../../../sales/presentation/pages/sales_dashboard_page.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../shop/presentation/bloc/shop_event.dart';
import '../../../shop/presentation/bloc/shop_state.dart';
import '../widgets/koshvio_bottom_nav_bar.dart';
import 'tabs/home_tab.dart';
import 'tabs/profile_tab.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _currentIndex = 0;
  late final PageController _pageController;
  late final List<Widget> _tabs;
  bool _navIconsPrecached = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _tabs = [
      _RetainedDashboardTab(child: HomeTab(onSelectTab: _selectTab)),
      const _RetainedDashboardTab(child: SalesDashboardPage()),
      const _RetainedDashboardTab(child: InventoryDashboardPage()),
      const _RetainedDashboardTab(child: ReportsDashboardPage()),
      const _RetainedDashboardTab(child: ProfileTab()),
    ];

    final shopBloc = context.read<ShopBloc>();
    if (shopBloc.state.status == ShopStatus.initial) {
      shopBloc.add(const LoadUserShopsRequested());
    }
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
    _pageController.dispose();
    super.dispose();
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
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is Unauthenticated) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginPage()),
            (_) => false,
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: PageView(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          onPageChanged: (index) {
            if (index != _currentIndex) {
              setState(() => _currentIndex = index);
            }
          },
          children: _tabs,
        ),
        bottomNavigationBar: RepaintBoundary(
          child: KoshvioBottomNavBar(
            currentIndex: _currentIndex,
            items: _navItems,
            onTap: _selectTab,
          ),
        ),
      ),
    );
  }

  void _selectTab(int index) {
    if (index < 0 || index >= _navItems.length || index == _currentIndex) {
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
