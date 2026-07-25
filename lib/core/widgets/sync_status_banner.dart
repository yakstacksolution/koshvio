import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../network/sync_cubit.dart';
import '../theme/app_theme.dart';

/// A slim status strip shown at the top of shopkeeper screens:
/// - offline  → amber "you're offline, changes will sync" note
/// - syncing  → primary "syncing changes…" note with a spinner
/// - synced   → nothing (collapses to zero height)
class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SyncCubit, SyncState>(
      builder: (context, state) {
        final offline = !state.online;
        final syncing = state.online && state.syncing;

        final Widget child;
        if (offline) {
          child = const _Strip(
            key: ValueKey('offline'),
            color: AppColors.warning,
            icon: Icons.cloud_off_rounded,
            label: 'Offline — changes are saved and will sync automatically',
          );
        } else if (syncing) {
          child = const _Strip(
            key: ValueKey('syncing'),
            color: AppColors.primary,
            icon: Icons.sync_rounded,
            label: 'Syncing changes…',
            showSpinner: true,
          );
        } else {
          child = const SizedBox.shrink(key: ValueKey('synced'));
        }

        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: child,
          ),
        );
      },
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({
    super.key,
    required this.color,
    required this.icon,
    required this.label,
    this.showSpinner = false,
  });

  final Color color;
  final IconData icon;
  final String label;
  final bool showSpinner;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.12),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Row(
            children: [
              if (showSpinner)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              else
                Icon(icon, size: 15, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
