import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/koshvio_text.dart';
import '../theme/koshvio_theme.dart';

/// The app's standard top bar.
///
/// - Title is left-aligned by default ([centerTitle] is `false`).
/// - The back icon is optional via [showBackButton]; when enabled it only
///   appears if the route can actually be popped.
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppBar({
    super.key,
    required this.title,
    this.showBackButton = true,
    this.onBack,
    this.actions,
    this.centerTitle = false,
    this.titleWidget,
    this.leading,
    this.backgroundColor,
    this.foregroundColor,
    this.elevation = 0,
    this.bottom,
  });

  final String title;

  /// Whether to show a back icon. Only rendered when the route can be popped.
  final bool showBackButton;
  final VoidCallback? onBack;
  final List<Widget>? actions;
  final bool centerTitle;

  /// Overrides [title] rendering when provided.
  final Widget? titleWidget;

  /// Overrides the auto-resolved leading (back button) when provided.
  final Widget? leading;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double elevation;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final fg = foregroundColor ?? AppColors.textPrimary;

    Widget? resolvedLeading = leading;
    if (resolvedLeading == null &&
        showBackButton &&
        Navigator.of(context).canPop()) {
      resolvedLeading = IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        color: fg,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: onBack ?? () => Navigator.of(context).maybePop(),
      );
    }

    return AppBar(
      automaticallyImplyLeading: false,
      leading: resolvedLeading,
      centerTitle: centerTitle,
      backgroundColor: backgroundColor ?? AppColors.background,
      foregroundColor: fg,
      elevation: elevation,
      scrolledUnderElevation: elevation,
      title:
          titleWidget ??
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KoshvioTheme.getTextTheme(context).headingSubTitle?.copyWith(
              color: fg,
              fontSize: AppFontSizes.headingSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
      actions: actions,
      bottom: bottom,
    );
  }
}
