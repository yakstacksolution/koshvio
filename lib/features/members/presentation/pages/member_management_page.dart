import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../injection_container.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/member_entity.dart';
import '../bloc/member_bloc.dart';
import '../bloc/member_event.dart';
import '../bloc/member_state.dart';
import 'member_editor_sheet.dart';

class MemberManagementPage extends StatelessWidget {
  const MemberManagementPage({super.key, required this.businessId});

  final String businessId;

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    final currentUid = authState is Authenticated ? authState.user.uid : '';

    return BlocProvider(
      create: (_) => sl<MemberBloc>()..add(LoadMembersRequested(businessId)),
      child: _MemberView(businessId: businessId, currentUid: currentUid),
    );
  }
}

class _MemberView extends StatelessWidget {
  const _MemberView({required this.businessId, required this.currentUid});

  final String businessId;
  final String currentUid;

  bool _canManage(MemberState state) {
    final me = state.members.where((m) => m.uid == currentUid);
    if (me.isEmpty) return true; // fallback for the owner before list loads
    return me.first.isPrivileged;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Members'),
        elevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
      ),
      floatingActionButton: BlocBuilder<MemberBloc, MemberState>(
        builder: (context, state) {
          if (!_canManage(state)) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            onPressed: () => _openEditor(context),
            backgroundColor: AppColors.primary,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Add member'),
          );
        },
      ),
      body: BlocConsumer<MemberBloc, MemberState>(
        listener: (context, state) {
          if (state.status == MemberStatus.failure) {
            AppUtils.showSnackBar(
              context,
              MsgType.error,
              state.errorMessage ?? 'Error',
            );
          } else if (state.status == MemberStatus.success) {
            AppUtils.showSnackBar(context, MsgType.success, 'Members updated');
          }
        },
        builder: (context, state) {
          if (state.status == MemberStatus.loading && state.members.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.members.isEmpty) {
            return Center(
              child: Text(
                'No members yet.',
                style: KoshvioTheme.getTextTheme(
                  context,
                ).bodyTextMedium?.copyWith(color: AppColors.textSecondary),
              ),
            );
          }
          final canManage = _canManage(state);
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: state.members.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final member = state.members[i];
              return _MemberCard(
                member: member,
                isYou: member.uid == currentUid,
                onTap: canManage && member.role != MemberRole.owner
                    ? () => _openEditor(context, member: member)
                    : null,
              );
            },
          );
        },
      ),
    );
  }

  void _openEditor(BuildContext context, {MemberEntity? member}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: context.read<MemberBloc>(),
        child: MemberEditorSheet(businessId: businessId, member: member),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.isYou,
    required this.onTap,
  });

  final MemberEntity member;
  final bool isYou;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final hasPhoto = member.photoUrl != null && member.photoUrl!.isNotEmpty;

    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primaryLight,
                foregroundImage: hasPhoto
                    ? NetworkImage(member.photoUrl!)
                    : null,
                child: hasPhoto
                    ? null
                    : Text(
                        initialsFrom(member.name, member.email),
                        style: textTheme.bodyTextMedium?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
                            member.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyTextMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isYou)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Text(
                              '(You)',
                              style: textTheme.bodyTextSmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      member.email,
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
              _RoleChip(role: member.role, active: member.active),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.role, required this.active});

  final MemberRole role;
  final bool active;

  @override
  Widget build(BuildContext context) {
    Color fg;
    Color bg;
    switch (role) {
      case MemberRole.owner:
        fg = AppColors.primaryDark;
        bg = AppColors.primaryLight;
        break;
      case MemberRole.admin:
        fg = const Color(0xFF7C3AED);
        bg = const Color(0xFFEDE9FE);
        break;
      case MemberRole.staff:
        fg = AppColors.textSecondary;
        bg = AppColors.border;
        break;
    }
    if (!active) {
      fg = AppColors.textSecondary;
      bg = AppColors.border;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        active ? role.label : 'Inactive',
        style: KoshvioTheme.getTextTheme(
          context,
        ).bodyTextSmall?.copyWith(color: fg, fontWeight: FontWeight.w700),
      ),
    );
  }
}
