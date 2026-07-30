import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../media/presentation/media_library_sheet.dart';
import '../../domain/entities/shop_entity.dart';
import '../bloc/shop_bloc.dart';
import '../bloc/shop_event.dart';
import '../bloc/shop_state.dart';
import 'shop_subscription_plan_page.dart';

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
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _registrationController = TextEditingController();
  final TextEditingController _panVatController = TextEditingController();
  String? _logoUrl;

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
    _phoneController.text = shop.phone;
    _registrationController.text = shop.registrationNumber;
    _panVatController.text = shop.panVatNumber ?? '';
    _logoUrl = shop.logoUrl;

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

  Future<void> _pickLogo() async {
    final currentUrl = _logoUrl;
    final selected = await showVendorMediaLibrarySheet(
      context: context,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      allowMultiple: false,
      title: 'Select Company Picture',
      subtitle: 'Choose a logo or company profile picture from your media.',
      initiallySelected: currentUrl == null || currentUrl.isEmpty
          ? const <UploadRef>[]
          : <UploadRef>[
              UploadRef(name: 'Company picture', remoteUrl: currentUrl),
            ],
    );
    if (!mounted || selected == null || selected.isEmpty) return;
    setState(() => _logoUrl = selected.first.remoteUrl);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _categoryController.dispose();
    _customCategoryController.dispose();
    _shopTypeController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _registrationController.dispose();
    _panVatController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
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
          phone: _phoneController.text.trim(),
          registrationNumber: _registrationController.text.trim(),
          panVatNumber: _panVatController.text.trim(),
          logoUrl: _logoUrl,
        ),
      );
    } else {
      final shop = await Navigator.of(context).push<ShopEntity>(
        MaterialPageRoute(
          builder: (_) => ShopSubscriptionPlanPage(
            name: _nameController.text.trim(),
            category: category,
            shopType: _shopTypeController.text.trim(),
            address: _addressController.text.trim(),
            phone: _phoneController.text.trim(),
            registrationNumber: _registrationController.text.trim(),
            panVatNumber: _panVatController.text.trim(),
            logoUrl: _logoUrl,
          ),
        ),
      );
      if (shop != null && mounted) Navigator.of(context).pop(shop);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);

    return BlocListener<ShopBloc, ShopState>(
      listener: (context, state) {
        if (state.status == ShopStatus.updated) {
          AppUtils.showSnackBar(
            context,
            MsgType.success,
            'Shop updated successfully',
          );
          Navigator.of(context).pop(state.shops.first);
        } else if (_isEditing && state.status == ShopStatus.failure) {
          AppUtils.showSnackBar(
            context,
            MsgType.error,
            state.errorMessage ?? 'Something went wrong',
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomAppBar(title: _isEditing ? 'Edit Shop' : 'Create Shop'),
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
                  const SizedBox(height: 22),
                  _CompanyPicturePicker(
                    imageUrl: _logoUrl,
                    onTap: _pickLogo,
                    onRemove: _logoUrl == null
                        ? null
                        : () => setState(() => _logoUrl = null),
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
                    controller: _phoneController,
                    labelText: 'Phone number',
                    hintText: 'Enter shop phone number',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      final phone = value?.trim() ?? '';
                      if (phone.isEmpty) return 'Phone number is required';
                      if (!RegExp(r'^\+?[0-9\s-]{7,20}$').hasMatch(phone)) {
                        return 'Enter a valid phone number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _registrationController,
                    labelText: 'Company registration number',
                    hintText: 'Enter registration number',
                    icon: Icons.business_outlined,
                    isRequired: false,
                    textInputAction: TextInputAction.next,
                    validator: (_) => null,
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _panVatController,
                    labelText: 'PAN / VAT number',
                    hintText: 'Enter PAN or VAT number',
                    icon: Icons.receipt_long_outlined,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    isRequired: false,
                    textInputAction: TextInputAction.done,
                    validator: (_) => null,
                  ),
                  const SizedBox(height: 28),
                  BlocBuilder<ShopBloc, ShopState>(
                    builder: (context, state) {
                      return CustomButton(
                        text: _isEditing ? 'Save Changes' : 'Continue',
                        icon: _isEditing
                            ? Icons.save_outlined
                            : Icons.arrow_forward_rounded,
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

class _CompanyPicturePicker extends StatelessWidget {
  const _CompanyPicturePicker({
    required this.imageUrl,
    required this.onTap,
    required this.onRemove,
  });

  final String? imageUrl;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: hasImage
                ? 'Change company profile picture'
                : 'Add company profile picture',
            child: Material(
              color: AppColors.primaryLight,
              shape: const CircleBorder(),
              child: InkWell(
                onTap: onTap,
                customBorder: const CircleBorder(),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      clipBehavior: Clip.antiAlias,
                      decoration: const BoxDecoration(shape: BoxShape.circle),
                      child: hasImage
                          ? Image.network(
                              imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const _CompanyImagePlaceholder(),
                            )
                          : const _CompanyImagePlaceholder(),
                    ),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 25,
                        height: 25,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Company picture',
                  style: textTheme.bodyTextMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hasImage
                      ? 'Tap to choose a different image'
                      : 'Add a logo customers can recognize',
                  style: textTheme.bodyTextSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    TextButton(
                      onPressed: onTap,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(hasImage ? 'Change picture' : 'Choose media'),
                    ),
                    if (onRemove != null) ...[
                      const SizedBox(width: 16),
                      TextButton(
                        onPressed: onRemove,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('Remove'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompanyImagePlaceholder extends StatelessWidget {
  const _CompanyImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.primaryLight,
      child: Icon(
        Icons.storefront_rounded,
        size: 31,
        color: AppColors.primaryDark,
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
