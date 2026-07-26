import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../injection_container.dart';
import '../../../domain/entities/platform_user.dart';
import '../../cubit/user_mgmt_cubit.dart';
import '../../widgets/admin_widgets.dart';

class UserListPage extends StatelessWidget {
  const UserListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<UserMgmtCubit>()..load(),
      child: const _UserListView(),
    );
  }
}

class _UserListView extends StatelessWidget {
  const _UserListView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(title: 'Users'),
      body: BlocBuilder<UserMgmtCubit, UserMgmtState>(
        builder: (context, state) {
          final cubit = context.read<UserMgmtCubit>();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  onChanged: cubit.setQuery,
                  decoration: const InputDecoration(
                    hintText: 'Search name, email or phone',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    if (state.loading && state.users.isEmpty) {
                      return const AdminLoading();
                    }
                    if (state.error != null && state.users.isEmpty) {
                      return AdminErrorState(
                        message: state.error!,
                        onRetry: cubit.load,
                      );
                    }
                    final users = state.visibleUsers;
                    if (users.isEmpty) {
                      return const AdminEmptyState(
                        icon: Icons.people_outline_rounded,
                        title: 'No users found',
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: cubit.load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: users.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _UserTile(user: users[i]),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user});
  final PlatformUser user;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
            backgroundImage: user.photoUrl != null
                ? NetworkImage(user.photoUrl!)
                : null,
            child: user.photoUrl == null
                ? Text(
                    initialsFrom(user.displayName, user.email),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.displayName ?? user.email.split('@').first,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: adminPrimaryText(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (user.isSuperAdmin) ...[
                      const SizedBox(width: 8),
                      const StatusBadge(
                        label: 'Super Admin',
                        color: AppColors.primary,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: adminMutedText(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${user.shopCount}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: adminPrimaryText(context),
                ),
              ),
              Text(
                'shops',
                style: TextStyle(fontSize: 11, color: adminMutedText(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
