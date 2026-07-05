import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/koshvio_text.dart';
import '../theme/koshvio_theme.dart';
import 'custom_text_field.dart';

/// Dropdown styled to match [CustomTextField] — same label with required
/// asterisk, fill, borders, and error treatment.
class CustomDropdown<T> extends StatelessWidget {
  const CustomDropdown({
    super.key,
    required this.labelText,
    required this.items,
    required this.onChanged,
    this.value,
    this.icon,
    this.hintText,
    this.validator,
    this.autovalidateMode,
    this.isRequired = true,
    this.enabled = true,
    this.itemLabelBuilder,
  });

  final String labelText;
  final List<T> items;
  final ValueChanged<T?>? onChanged;
  final T? value;
  final IconData? icon;
  final String? hintText;
  final FormFieldValidator<T>? validator;
  final AutovalidateMode? autovalidateMode;
  final bool isRequired;
  final bool enabled;

  /// How to render each item as text. Defaults to `toString()`.
  final String Function(T item)? itemLabelBuilder;

  String _labelFor(T item) => itemLabelBuilder?.call(item) ?? item.toString();

  @override
  Widget build(BuildContext context) {
    final fieldStyle = KoshvioTheme.getTextTheme(context).bodyTextLarge
        ?.copyWith(
          color: AppColors.textPrimary,
          fontSize: AppFontSizes.bodySubTitle,
          fontWeight: FontWeight.w400,
        );
    return DropdownButtonFormField<T>(
      initialValue: value,
      items: items
          .map(
            (item) => DropdownMenuItem<T>(
              value: item,
              child: Text(
                _labelFor(item),
                overflow: TextOverflow.ellipsis,
                style: fieldStyle,
              ),
            ),
          )
          .toList(),
      onChanged: enabled ? onChanged : null,
      validator: validator,
      autovalidateMode: autovalidateMode,
      isExpanded: true,
      dropdownColor: AppColors.surface,
      borderRadius: BorderRadius.circular(8),
      iconEnabledColor: AppColors.textSecondary,
      iconDisabledColor: AppColors.muted,
      icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
      style: fieldStyle,
      decoration: customTextFieldDecoration(
        context: context,
        labelText: labelText,
        isRequired: isRequired,
        hintText: hintText,
        icon: icon,
      ),
    );
  }
}
