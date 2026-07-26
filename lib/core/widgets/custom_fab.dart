import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The app's standard extended floating action button — primary background,
/// white icon + label, compact padding. Use this everywhere instead of a raw
/// [FloatingActionButton.extended] so every screen's primary action matches.
class CustomFab extends StatelessWidget {
  const CustomFab({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.label,
    this.heroTag,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String label;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: onPressed,
      heroTag: heroTag,
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 2,
      extendedPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      icon: Icon(icon, size: 18, color: Colors.white),
      label: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w500,
          fontSize: 12,
        ),
      ),
    );
  }
}
