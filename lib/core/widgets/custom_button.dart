import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/koshvio_theme.dart';

class CustomButton extends StatelessWidget {
  const CustomButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.backgroundColor = AppColors.primary,
    this.foregroundColor = Colors.white,
    this.borderColor,
    this.isOutlined = false,
    this.widthFactor,
    this.minHeight = 46,
    this.minWidth = 100,
    this.verticalPadding = 4,
    this.borderRadius = 8,
    this.fontSize = 13,
    this.fontWeight = FontWeight.w600,
    this.margin,
  });

  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final bool isOutlined;
  final double? widthFactor;
  final double minHeight;
  final double minWidth;
  final double verticalPadding;
  final double borderRadius;
  final double fontSize;
  final FontWeight fontWeight;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final resolvedBackground = isOutlined
        ? Colors.transparent
        : backgroundColor;
    final resolvedForeground = isOutlined ? backgroundColor : foregroundColor;
    final resolvedBorderColor =
        borderColor ?? (isOutlined ? backgroundColor : null);

    final content = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: resolvedForeground,
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 18, color: resolvedForeground),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KoshvioTheme.getTextTheme(context).bodyTextSmall
                      ?.copyWith(
                        color: resolvedForeground,
                        fontWeight: fontWeight,
                        fontSize: fontSize,
                      ),
                ),
              ),
            ],
          );

    final button = TextButton(
      onPressed: isLoading ? null : onPressed,
      style: ButtonStyle(
        padding: WidgetStateProperty.all<EdgeInsets>(EdgeInsets.zero),
        minimumSize: WidgetStateProperty.all<Size>(Size(minWidth, minHeight)),
        overlayColor: WidgetStateProperty.all(
          resolvedForeground.withValues(alpha: isOutlined ? 0.08 : 0.12),
        ),
        textStyle: WidgetStateProperty.all<TextStyle?>(
          KoshvioTheme.getTextTheme(context).bodyTextLarge?.copyWith(
            color: resolvedForeground,
            fontWeight: fontWeight,
            fontSize: fontSize,
          ),
        ),
        shape: WidgetStateProperty.all<RoundedRectangleBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
        side: WidgetStateProperty.all<BorderSide?>(
          resolvedBorderColor == null
              ? null
              : BorderSide(color: resolvedBorderColor, width: 1.4),
        ),
        backgroundColor: WidgetStateProperty.all<Color>(resolvedBackground),
        foregroundColor: WidgetStateProperty.all<Color>(resolvedForeground),
      ),
      child: Container(
        alignment: Alignment.center,
        width: widthFactor != null
            ? MediaQuery.sizeOf(context).width * widthFactor!
            : double.infinity,
        padding: EdgeInsets.symmetric(
          vertical: verticalPadding,
          horizontal: 12,
        ),
        child: content,
      ),
    );

    if (margin == null) return button;
    return Padding(padding: margin!, child: button);
  }
}
