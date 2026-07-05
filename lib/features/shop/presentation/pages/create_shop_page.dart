import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../domain/entities/shop_entity.dart';
import '../bloc/shop_bloc.dart';
import '../bloc/shop_event.dart';
import '../bloc/shop_state.dart';

class CreateShopPage extends StatefulWidget {
  const CreateShopPage({super.key, this.shop});

  final ShopEntity? shop;

  @override
  State<CreateShopPage> createState() => _CreateShopPageState();
}

class _CreateShopPageState extends State<CreateShopPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _customCategoryController =
      TextEditingController();
  final TextEditingController _shopTypeController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _registrationController = TextEditingController();

  static const List<String> _storeCategories = [
    'Grocery',
    'Clothing',
    'Electronics',
    'Beauty',
    'Home & Living',
    'Other',
  ];

  static const List<String> _shopTypes = ['Public', 'Private'];

  bool get _isEditing => widget.shop != null;

  @override
  void initState() {
    super.initState();

    final shop = widget.shop;
    if (shop == null) return;

    _nameController.text = shop.name;
    _addressController.text = shop.address;
    _registrationController.text = shop.registrationNumber;

    if (_shopTypes.contains(shop.shopType)) {
      _shopTypeController.text = shop.shopType;
    }

    // Custom categories map back to 'Other' + the custom field.
    if (_storeCategories.contains(shop.category)) {
      _categoryController.text = shop.category;
    } else if (shop.category.isNotEmpty) {
      _categoryController.text = 'Other';
      _customCategoryController.text = shop.category;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _categoryController.dispose();
    _customCategoryController.dispose();
    _shopTypeController.dispose();
    _addressController.dispose();
    _registrationController.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final category = _categoryController.text.trim() == 'Other'
        ? _customCategoryController.text.trim()
        : _categoryController.text.trim();

    if (_isEditing) {
      context.read<ShopBloc>().add(
        UpdateShopRequested(
          shopId: widget.shop!.id,
          name: _nameController.text.trim(),
          category: category,
          shopType: _shopTypeController.text.trim(),
          address: _addressController.text.trim(),
          registrationNumber: _registrationController.text.trim(),
        ),
      );
    } else {
      context.read<ShopBloc>().add(
        CreateShopRequested(
          name: _nameController.text.trim(),
          category: category,
          shopType: _shopTypeController.text.trim(),
          address: _addressController.text.trim(),
          registrationNumber: _registrationController.text.trim(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);

    return BlocListener<ShopBloc, ShopState>(
      listener: (context, state) {
        if (state.status == ShopStatus.created ||
            state.status == ShopStatus.updated) {
          AppUtils.showSnackBar(
            context,
            MsgType.success,
            state.status == ShopStatus.updated
                ? 'Shop updated successfully'
                : 'Shop created successfully',
          );
          Navigator.of(context).pop(state.shops.first);
        } else if (state.status == ShopStatus.failure) {
          AppUtils.showSnackBar(
            context,
            MsgType.error,
            state.errorMessage ?? 'Something went wrong',
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit Shop' : 'Create Shop'),
          elevation: 0,
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isEditing ? 'Update shop details' : 'Enter shop details',
                    style: textTheme.bodyTextLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isEditing
                        ? 'Change the information below and save your shop.'
                        : 'Fill the required information to create your shop.',
                    style: textTheme.bodyTextSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  CustomTextField(
                    controller: _nameController,
                    labelText: 'Shop name',
                    hintText: 'Enter shop name',
                    icon: Icons.storefront_outlined,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Shop name is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomDropdown<String>(
                    labelText: 'Shop category',
                    hintText: 'Select shop category',
                    icon: Icons.category_outlined,
                    value: _categoryController.text.isEmpty
                        ? null
                        : _categoryController.text,
                    items: _storeCategories,
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _categoryController.text = value;
                        if (value != 'Other') {
                          _customCategoryController.clear();
                        }
                      });
                    },
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please select shop category';
                      }
                      return null;
                    },
                  ),
                  if (_categoryController.text == 'Other') ...[
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _customCategoryController,
                      labelText: 'Custom category',
                      hintText: 'Enter your shop category',
                      icon: Icons.edit_outlined,
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (_categoryController.text == 'Other' &&
                            (value == null || value.trim().isEmpty)) {
                          return 'Please enter a category';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 16),
                  CustomDropdown<String>(
                    labelText: 'Shop type',
                    hintText: 'Select shop type',
                    icon: Icons.lock_outline_rounded,
                    value: _shopTypeController.text.isEmpty
                        ? null
                        : _shopTypeController.text,
                    items: _shopTypes,
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _shopTypeController.text = value;
                      });
                    },
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please select shop type';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _addressController,
                    labelText: 'Address',
                    hintText: 'Enter shop address',
                    icon: Icons.location_on_outlined,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Address is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _registrationController,
                    labelText: 'Registration number',
                    hintText: 'Enter registration number',
                    icon: Icons.confirmation_number_outlined,
                    textInputAction: TextInputAction.done,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Registration number is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 28),
                  BlocBuilder<ShopBloc, ShopState>(
                    builder: (context, state) {
                      return CustomButton(
                        text: _isEditing ? 'Save Changes' : 'Create Shop',
                        icon: _isEditing
                            ? Icons.save_outlined
                            : Icons.check_circle_outline,
                        onPressed: _submitForm,
                        isLoading:
                            state.status == ShopStatus.creating ||
                            state.status == ShopStatus.updating,
                        minHeight: 54,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// import 'package:flutter/material.dart';
// import '../../../../core/theme/app_theme.dart';
// import '../../../../core/theme/koshvio_theme.dart';
// import '../../../../core/widgets/custom_button.dart';
// import '../../../../core/widgets/custom_dropdown.dart';
// import '../../../../core/widgets/custom_text_field.dart';

// class CreateShopPage extends StatefulWidget {
//   const CreateShopPage({super.key});

//   @override
//   State<CreateShopPage> createState() => _CreateShopPageState();
// }

// class _CreateShopPageState extends State<CreateShopPage> {
//   final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
//   final TextEditingController _nameController = TextEditingController();
//   final TextEditingController _typeController = TextEditingController();
//   final TextEditingController _addressController = TextEditingController();
//   final TextEditingController _registrationController = TextEditingController();
//   String _visibility = 'Public';
//   bool _isSaving = false;

//   static const List<String> _storeTypes = [
//     'Grocery',
//     'Clothing',
//     'Electronics',
//     'Beauty',
//     'Home & Living',
//     'Other',
//   ];

//   @override
//   void dispose() {
//     _nameController.dispose();
//     _typeController.dispose();
//     _addressController.dispose();
//     _registrationController.dispose();
//     super.dispose();
//   }

//   Future<void> _submitForm() async {
//     if (!_formKey.currentState!.validate()) return;

//     setState(() {
//       _isSaving = true;
//     });

//     await Future<void>.delayed(const Duration(milliseconds: 650));

//     if (!mounted) return;

//     setState(() {
//       _isSaving = false;
//     });

//     Navigator.of(context).pop({
//       'name': _nameController.text.trim(),
//       'type': _typeController.text.trim(),
//       'visibility': _visibility,
//       'address': _addressController.text.trim(),
//       'registration': _registrationController.text.trim(),
//     });
//   }

//   @override
//   Widget build(BuildContext context) {
//     final textTheme = KoshvioTheme.getTextTheme(context);
//     final size = MediaQuery.sizeOf(context);

//     return Scaffold(
//       backgroundColor: AppColors.background,
//       appBar: AppBar(title: const Text('Create Shop'), elevation: 0),
//       body: SafeArea(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.stretch,
//             children: [
//               Container(
//                 width: double.infinity,
//                 padding: const EdgeInsets.all(22),
//                 decoration: BoxDecoration(
//                   borderRadius: BorderRadius.circular(20),
//                   gradient: const LinearGradient(
//                     colors: [AppColors.gradientStart, AppColors.gradientEnd],
//                     begin: Alignment.topLeft,
//                     end: Alignment.bottomRight,
//                   ),
//                   boxShadow: const [
//                     BoxShadow(
//                       color: AppColors.cardShadow,
//                       blurRadius: 16,
//                       offset: Offset(0, 10),
//                     ),
//                   ],
//                 ),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Text(
//                       'Open your shop on Koshvio',
//                       style: textTheme.headingLarge?.copyWith(
//                         color: Colors.white,
//                         fontWeight: FontWeight.w700,
//                       ),
//                     ),
//                     const SizedBox(height: 12),
//                     Text(
//                       'Fill in the details below to get your shop listed and ready for customers.',
//                       style: textTheme.bodyTextMedium?.copyWith(
//                         color: Colors.white.withOpacity(0.9),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//               const SizedBox(height: 24),
//               Form(
//                 key: _formKey,
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.stretch,
//                   children: [
//                     CustomTextField(
//                       controller: _nameController,
//                       labelText: 'Shop name',
//                       hintText: 'Enter shop name',
//                       icon: Icons.storefront_outlined,
//                       textInputAction: TextInputAction.next,
//                       validator: (value) {
//                         if (value == null || value.trim().isEmpty) {
//                           return 'Shop name is required';
//                         }
//                         return null;
//                       },
//                     ),
//                     const SizedBox(height: 16),
//                     CustomDropdown<String>(
//                       labelText: 'Shop type',
//                       hintText: 'Select shop type',
//                       icon: Icons.category_outlined,
//                       value: _typeController.text.isEmpty
//                           ? null
//                           : _typeController.text,
//                       items: _storeTypes,
//                       onChanged: (value) {
//                         if (value != null) {
//                           setState(() {
//                             _typeController.text = value;
//                           });
//                         }
//                       },
//                       validator: (value) {
//                         if (value == null || value.trim().isEmpty) {
//                           return 'Please select a shop type';
//                         }
//                         return null;
//                       },
//                     ),
//                     const SizedBox(height: 16),
//                     _buildPrivacyCard(),
//                     const SizedBox(height: 16),
//                     CustomTextField(
//                       controller: _addressController,
//                       labelText: 'Address',
//                       hintText: 'Enter shop address',
//                       icon: Icons.location_on_outlined,
//                       textInputAction: TextInputAction.next,
//                       validator: (value) {
//                         if (value == null || value.trim().isEmpty) {
//                           return 'Address is required';
//                         }
//                         return null;
//                       },
//                     ),
//                     const SizedBox(height: 16),
//                     CustomTextField(
//                       controller: _registrationController,
//                       labelText: 'Registration number',
//                       hintText: 'Enter registration number',
//                       icon: Icons.confirmation_number_outlined,
//                       textInputAction: TextInputAction.done,
//                       validator: (value) {
//                         if (value == null || value.trim().isEmpty) {
//                           return 'Registration number is required';
//                         }
//                         return null;
//                       },
//                     ),
//                     const SizedBox(height: 28),
//                     CustomButton(
//                       text: 'Create Shop',
//                       icon: Icons.check_circle_outline,
//                       onPressed: _submitForm,
//                       isLoading: _isSaving,
//                       minHeight: 54,
//                     ),
//                     const SizedBox(height: 16),
//                     Text(
//                       'Private shops are only visible to you, while public shops are available to all app users.',
//                       textAlign: TextAlign.center,
//                       style: textTheme.bodyTextSmall?.copyWith(
//                         color: AppColors.textSecondary,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildPrivacyCard() {
//     return Container(
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: AppColors.card,
//         borderRadius: BorderRadius.circular(16),
//         border: Border.all(color: AppColors.border),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.stretch,
//         children: [
//           Text(
//             'Visibility',
//             style: KoshvioTheme.getTextTheme(
//               context,
//             ).bodyTextMedium?.copyWith(fontWeight: FontWeight.w700),
//           ),
//           const SizedBox(height: 12),
//           ToggleButtons(
//             isSelected: [_visibility == 'Public', _visibility == 'Private'],
//             onPressed: (index) {
//               setState(() {
//                 _visibility = index == 0 ? 'Public' : 'Private';
//               });
//             },
//             borderRadius: BorderRadius.circular(12),
//             selectedColor: Colors.white,
//             fillColor: AppColors.primary,
//             color: AppColors.textPrimary,
//             borderColor: AppColors.border,
//             selectedBorderColor: AppColors.primary,
//             constraints: const BoxConstraints(minHeight: 48),
//             children: const [
//               Padding(
//                 padding: EdgeInsets.symmetric(horizontal: 18),
//                 child: Text('Public'),
//               ),
//               Padding(
//                 padding: EdgeInsets.symmetric(horizontal: 18),
//                 child: Text('Private'),
//               ),
//             ],
//           ),
//           const SizedBox(height: 12),
//           Text(
//             _visibility == 'Public'
//                 ? 'Public shop means customers can discover your shop.'
//                 : 'Private shop means only you can access it.',
//             style: KoshvioTheme.getTextTheme(
//               context,
//             ).bodyTextSmall?.copyWith(color: AppColors.textSecondary),
//           ),
//         ],
//       ),
//     );
//   }
// }
