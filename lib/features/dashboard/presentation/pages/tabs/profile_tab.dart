import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/theme/koshvio_theme.dart';
import '../../../../../core/utils/app_utils.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../../auth/presentation/bloc/auth_event.dart';
import '../../../../auth/presentation/bloc/auth_state.dart';
import '../../../../auth/presentation/pages/edit_profile_page.dart';
import '../../../../inventory/presentation/pages/category_management_page.dart';
import '../../../../inventory/presentation/pages/unit_management_page.dart';
import '../../../../members/domain/entities/member_entity.dart';
import '../../../../members/presentation/pages/member_management_page.dart';
import '../../../../shop/domain/entities/shop_entity.dart';
import '../../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../../shop/presentation/bloc/shop_event.dart';
import '../../../../shop/presentation/bloc/shop_state.dart';
import '../../../../shop/presentation/pages/create_shop_page.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _shopsExpanded = false;

  @override
  void initState() {
    super.initState();
    final shopState = context.read<ShopBloc>().state;
    if (shopState.status == ShopStatus.initial) {
      context.read<ShopBloc>().add(const LoadUserShopsRequested());
    }
  }

  Future<void> _openCreateShopPage() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CreateShopPage()));

    if (!mounted) return;
    setState(() => _shopsExpanded = true);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AuthBloc>().state;
    final user = state is Authenticated ? state.user : null;

    final shopState = context.watch<ShopBloc>().state;
    final activeShop = shopState.activeShop;

    final String name = (user?.displayName ?? '').trim().isNotEmpty
        ? (user?.displayName ?? '').trim()
        : 'Koshvio user';

    final String email = (user?.email ?? '').trim().isNotEmpty
        ? (user?.email ?? '').trim()
        : 'No email available';

    return BlocListener<ShopBloc, ShopState>(
      listenWhen: (previous, current) =>
          current.status == ShopStatus.selectionBlocked &&
          current.errorMessage != null,
      listener: (context, state) {
        AppUtils.showSnackBar(context, MsgType.info, state.errorMessage!);
      },
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _PageHeader(title: 'Profile'),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 28),
                children: [
                  _ProfileRow(
                    name: name,
                    email: email,
                    photoUrl: user?.photoUrl,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const EditProfilePage(),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  _SectionGroup(
                    label: 'General',
                    items: [
                      _ProfileItem(
                        title: 'Edit Profile',
                        icon: Icons.person_outline_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const EditProfilePage(),
                          ),
                        ),
                      ),
                      _ProfileItem(
                        title: 'Create Shop',
                        icon: Icons.add_business_rounded,
                        onTap: _openCreateShopPage,
                      ),
                      _ProfileItem(
                        title: 'My Shops',
                        icon: Icons.storefront_outlined,
                        trailingText: shopState.status == ShopStatus.loading
                            ? '…'
                            : '${shopState.shops.length}',
                        trailingIcon: _shopsExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        onTap: () =>
                            setState(() => _shopsExpanded = !_shopsExpanded),
                      ),
                    ],
                  ),

                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    alignment: Alignment.topCenter,
                    child: !_shopsExpanded
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: _MyShopsSection(shopState: shopState),
                          ),
                  ),

                  const SizedBox(height: 20),

                  if (activeShop == null ||
                      activeShop.can(MemberPermission.manageCategories))
                    _SectionGroup(
                      label: 'Configuration',
                      items: [
                        _ProfileItem(
                          title: 'Categories',
                          icon: Icons.category_outlined,
                          onTap: () => _openInventoryConfiguration(
                            const CategoryManagementPage(),
                          ),
                        ),
                        _ProfileItem(
                          title: 'Units',
                          icon: Icons.straighten_rounded,
                          onTap: () => _openInventoryConfiguration(
                            const UnitManagementPage(),
                          ),
                        ),
                      ],
                    ),

                  const SizedBox(height: 20),

                  if (activeShop == null || activeShop.isOwnerOrAdmin)
                    _SectionGroup(
                      label: 'Team',
                      items: [
                        _ProfileItem(
                          title: 'Members',
                          icon: Icons.group_outlined,
                          onTap: _openMembers,
                        ),
                      ],
                    ),

                  const SizedBox(height: 20),

                  _SectionGroup(
                    label: 'Settings',
                    items: [
                      _ProfileItem(
                        title: 'Notifications',
                        icon: Icons.notifications_none_rounded,
                        onTap: () {},
                      ),
                      _ProfileItem(
                        title: 'Privacy & Security',
                        icon: Icons.lock_outline_rounded,
                        onTap: () {},
                      ),
                      _ProfileItem(
                        title: 'Help & Support',
                        icon: Icons.help_outline_rounded,
                        onTap: () {},
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  _SectionGroup(
                    label: 'Account',
                    items: [
                      _ProfileItem(
                        title: 'Sign Out',
                        icon: Icons.logout_rounded,
                        destructive: true,
                        onTap: () => _confirmSignOut(context),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  Center(
                    child: Text(
                      'Koshvio v1.0.0',
                      style: KoshvioTheme.getTextTheme(context).bodyTextSmall
                          ?.copyWith(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMembers() {
    final shop = context.read<ShopBloc>().state.activeShop;
    if (shop == null || shop.businessId.isEmpty) {
      AppUtils.showSnackBar(
        context,
        MsgType.info,
        'Create or select a shop first',
      );
      return;
    }
    if (!shop.isOwnerOrAdmin) {
      AppUtils.showSnackBar(
        context,
        MsgType.info,
        'You do not have permission to manage members',
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MemberManagementPage(businessId: shop.businessId),
      ),
    );
  }

  void _openInventoryConfiguration(Widget page) {
    final shop = context.read<ShopBloc>().state.activeShop;
    if (shop == null) {
      AppUtils.showSnackBar(
        context,
        MsgType.info,
        'Create or select a shop first',
      );
      return;
    }
    if (!shop.can(MemberPermission.manageCategories)) {
      AppUtils.showSnackBar(
        context,
        MsgType.info,
        'You do not have permission to manage configuration',
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final bloc = context.read<AuthBloc>();
    final shopBloc = context.read<ShopBloc>();

    await showConfirmActionDialog(
      context,
      title: 'Sign out',
      message: 'Are you sure you want to sign out of Koshvio?',
      confirmLabel: 'Sign Out',
      action: () async {
        shopBloc.add(const ShopsReset());
        bloc.add(SignOutRequested());
      },
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Text(
        title,
        style: textTheme.headingSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.name,
    required this.email,
    required this.photoUrl,
    required this.onTap,
  });

  final String name;
  final String email;
  final String? photoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final bool hasPhoto = photoUrl != null && photoUrl!.trim().isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primaryLight,
                foregroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
                child: hasPhoto
                    ? null
                    : Text(
                        initialsFrom(name, email),
                        style: textTheme.bodyTextLarge?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'View',
                style: textTheme.bodyTextSmall?.copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.primaryDark,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionGroup extends StatelessWidget {
  const _SectionGroup({required this.label, required this.items});

  final String label;
  final List<_ProfileItem> items;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            label.toUpperCase(),
            style: textTheme.bodyTextSmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  _SettingsRow(item: items[i]),
                  if (i != items.length - 1)
                    const Padding(
                      padding: EdgeInsets.only(left: 54),
                      child: Divider(
                        height: 1,
                        thickness: 0.5,
                        color: AppColors.border,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.item});

  final _ProfileItem item;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);

    final Color contentColor = item.destructive
        ? AppColors.danger
        : AppColors.textSecondary;

    final Color titleColor = item.destructive
        ? AppColors.danger
        : Colors.black87;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(item.icon, color: contentColor, size: 21),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  item.title,
                  style: textTheme.bodyTextMedium?.copyWith(
                    color: titleColor,
                    fontWeight: item.destructive
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ),
              if (item.trailingText != null)
                Text(
                  item.trailingText!,
                  style: textTheme.bodyTextSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (!item.destructive) ...[
                const SizedBox(width: 4),
                Icon(
                  item.trailingIcon ?? Icons.chevron_right_rounded,
                  color: AppColors.muted,
                  size: 22,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MyShopsSection extends StatelessWidget {
  const _MyShopsSection({required this.shopState});

  final ShopState shopState;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            'MY SHOPS',
            style: textTheme.bodyTextSmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: _buildContent(context, textTheme),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, dynamic textTheme) {
    if (shopState.status == ShopStatus.loading && !shopState.hasShops) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      );
    }

    if (!shopState.hasShops) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        child: Column(
          children: [
            const Icon(
              Icons.storefront_outlined,
              color: AppColors.muted,
              size: 30,
            ),
            const SizedBox(height: 10),
            Text(
              'No shops yet',
              style: textTheme.bodyTextMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Create your first shop to get started.',
              textAlign: TextAlign.center,
              style: textTheme.bodyTextSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final shops = shopState.shops;

    return Column(
      children: [
        for (int i = 0; i < shops.length; i++) ...[
          _ShopRow(
            shop: shops[i],
            isActive: shops[i].id == shopState.activeShop?.id,
            onTap: () {
              if (!shops[i].isActive) {
                AppUtils.showSnackBar(
                  context,
                  MsgType.info,
                  'You need to verify your shop. Please wait.',
                );
                return;
              }
              context.read<ShopBloc>().add(SelectShopRequested(shops[i].id));
            },
            onEdit: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => CreateShopPage(shop: shops[i])),
            ),
          ),
          if (i != shops.length - 1)
            const Padding(
              padding: EdgeInsets.only(left: 68),
              child: Divider(
                height: 1,
                thickness: 0.5,
                color: AppColors.border,
              ),
            ),
        ],
      ],
    );
  }
}

class _ShopRow extends StatelessWidget {
  const _ShopRow({
    required this.shop,
    required this.isActive,
    required this.onTap,
    required this.onEdit,
  });

  final ShopEntity shop;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final selectable = shop.isActive;
    final statusLabel = switch (shop.status) {
      'approved' || 'active' => 'Verified',
      'pending' => 'Pending',
      'blocked' => 'Blocked',
      'suspended' => 'Suspended',
      _ => shop.status.isEmpty ? 'Pending' : shop.status,
    };
    final statusColor = switch (shop.status) {
      'approved' || 'active' => AppColors.success,
      'pending' => AppColors.warning,
      'blocked' => AppColors.danger,
      'suspended' => AppColors.warning,
      _ => AppColors.textSecondary,
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: isActive ? AppColors.primary : AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: shop.logoUrl != null && shop.logoUrl!.trim().isNotEmpty
                    ? Image.network(
                        shop.logoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.storefront_rounded,
                          color: isActive
                              ? Colors.white
                              : AppColors.primaryDark,
                          size: 21,
                        ),
                      )
                    : Icon(
                        Icons.storefront_rounded,
                        color: isActive ? Colors.white : AppColors.primaryDark,
                        size: 21,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: selectable
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${shop.category} • ${shop.address}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _ShopStatusBadge(label: statusLabel, color: statusColor),
              const SizedBox(width: 8),
              if (isActive)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.primaryDark,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Active',
                        style: textTheme.bodyTextSmall?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Icon(
                  selectable
                      ? Icons.radio_button_unchecked_rounded
                      : Icons.lock_outline_rounded,
                  color: AppColors.muted,
                  size: selectable ? 20 : 18,
                ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: onEdit,
                tooltip: 'Edit shop',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.edit_outlined,
                  color: AppColors.textSecondary,
                  size: 19,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShopStatusBadge extends StatelessWidget {
  const _ShopStatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodyTextSmall?.copyWith(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ProfileItem {
  _ProfileItem({
    required this.title,
    required this.icon,
    required this.onTap,
    this.trailingText,
    this.trailingIcon,
    this.destructive = false,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final String? trailingText;
  final IconData? trailingIcon;
  final bool destructive;
}
