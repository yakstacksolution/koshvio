import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/widgets/custom_text_field.dart';

class SupplierOption {
  const SupplierOption({required this.name, this.phone});

  final String name;
  final String? phone;
}

class SupplierValue {
  const SupplierValue({required this.name, required this.phone});

  final String name;
  final String phone;
}

/// Searchable supplier input. Existing suppliers are suggested, while any new
/// name can still be entered directly.
class SupplierFields extends StatefulWidget {
  const SupplierFields({
    super.key,
    required this.suppliers,
    required this.onChanged,
    this.initialName = '',
    this.initialPhone = '',
  });

  final List<SupplierOption> suppliers;
  final String initialName;
  final String initialPhone;
  final ValueChanged<SupplierValue> onChanged;

  @override
  State<SupplierFields> createState() => _SupplierFieldsState();
}

class _SupplierFieldsState extends State<SupplierFields> {
  final _focusNode = FocusNode();
  late final TextEditingController _name;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialName);
    _phone = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _notify() {
    widget.onChanged(SupplierValue(name: _name.text, phone: _phone.text));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        RawAutocomplete<SupplierOption>(
          textEditingController: _name,
          focusNode: _focusNode,
          displayStringForOption: (option) => option.name,
          optionsBuilder: (textValue) {
            final query = textValue.text.trim().toLowerCase();
            final matches = query.isEmpty
                ? widget.suppliers
                : widget.suppliers.where((supplier) {
                    return supplier.name.toLowerCase().contains(query) ||
                        (supplier.phone?.toLowerCase().contains(query) ??
                            false);
                  });
            return matches.take(8);
          },
          onSelected: (supplier) {
            _name.text = supplier.name;
            _phone.text = supplier.phone ?? '';
            _notify();
            setState(() {});
          },
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
            return TextFormField(
              controller: controller,
              focusNode: focusNode,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              onChanged: (_) => _notify(),
              style: KoshvioTheme.getTextTheme(context).bodyTextLarge?.copyWith(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
              decoration: customTextFieldDecoration(
                context: context,
                labelText: 'Supplier name',
                isRequired: false,
                hintText: widget.suppliers.isEmpty
                    ? 'Type a new supplier'
                    : 'Search existing or type new',
                icon: Icons.business_outlined,
                suffixIcon: widget.suppliers.isEmpty
                    ? null
                    : const Icon(Icons.arrow_drop_down_rounded),
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            final list = options.toList();
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(12),
                color: AppColors.card,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: 230,
                    maxWidth: 360,
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, index) {
                      final supplier = list[index];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.local_shipping_outlined),
                        title: Text(supplier.name),
                        subtitle: supplier.phone == null
                            ? null
                            : Text(supplier.phone!),
                        onTap: () => onSelected(supplier),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        CustomTextField(
          controller: _phone,
          labelText: 'Supplier phone',
          hintText: 'Optional contact number',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          isRequired: false,
          ensureVisibleOnFocus: true,
          validator: (_) => null,
          onChanged: (_) => _notify(),
        ),
      ],
    );
  }
}
