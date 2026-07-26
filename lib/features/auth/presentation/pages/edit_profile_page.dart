import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../media/presentation/media_library_sheet.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/user_entity.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../bloc/profile_bloc.dart';

class EditProfilePage extends StatelessWidget {
  const EditProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ProfileBloc>(),
      child: const _EditProfileView(),
    );
  }
}

class _EditProfileView extends StatefulWidget {
  const _EditProfileView();

  @override
  State<_EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<_EditProfileView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  String? _gender;
  XFile? _pickedImage;
  String? _pickedPhotoUrl;

  static const _genders = ['Male', 'Female', 'Other'];
  static final _emailRegExp = RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$');
  static final _phoneRegExp = RegExp(r'^\+?[0-9]{7,15}$');

  UserEntity? get _user {
    final state = context.read<AuthBloc>().state;
    return state is Authenticated ? state.user : null;
  }

  @override
  void initState() {
    super.initState();
    final user = _user;
    _fullNameController = TextEditingController(text: user?.displayName ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _addressController = TextEditingController(text: user?.address ?? '');
    _gender = _genders.contains(user?.gender) ? user?.gender : null;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final List<UploadRef>? selected = await showVendorMediaLibrarySheet(
      context: context,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'gif'],
      allowMultiple: false,
      title: 'Select Profile Photo',
      subtitle: 'Choose an image from your library or add a new photo.',
      initiallySelected: const <UploadRef>[],
    );
    if (!mounted || selected == null || selected.isEmpty) return;

    final UploadRef photo = selected.first;
    setState(() {
      if (_isRemoteUrl(photo.remoteUrl)) {
        _pickedImage = null;
        _pickedPhotoUrl = photo.remoteUrl;
      } else {
        _pickedImage = XFile(photo.remoteUrl);
        _pickedPhotoUrl = null;
      }
    });
  }

  bool _isRemoteUrl(String url) {
    final String normalized = url.trim().toLowerCase();
    return normalized.startsWith('http://') ||
        normalized.startsWith('https://');
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    context.read<ProfileBloc>().add(
      ProfileSaveRequested(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        gender: _gender,
        address: _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        photoPath: _pickedImage?.path ?? _pickedPhotoUrl,
      ),
    );
  }

  void _onSaved(ProfileSaved state) {
    context.read<AuthBloc>().add(AuthUserUpdated(state.user));
    AppUtils.showSnackBar(
      context,
      MsgType.success,
      'Profile updated successfully.',
    );
    if (state.emailVerificationSent) {
      AppUtils.showSnackBar(
        context,
        MsgType.info,
        'Verification link sent to your new email. It will update once confirmed.',
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(title: 'Edit Profile'),
      body: BlocConsumer<ProfileBloc, ProfileState>(
        listener: (context, state) {
          if (state is ProfileSaved) {
            _onSaved(state);
          } else if (state is ProfileSaveError) {
            AppUtils.showSnackBar(context, MsgType.error, state.message);
          }
        },
        builder: (context, state) {
          return SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _AvatarPicker(
                          pickedImage: _pickedImage,
                          pickedPhotoUrl: _pickedPhotoUrl,
                          photoUrl: user?.photoUrl,
                          initials: initialsFrom(
                            user?.displayName,
                            user?.email ?? '',
                          ),
                          onTap: _pickImage,
                        ),
                        const SizedBox(height: 28),
                        CustomTextField(
                          controller: _fullNameController,
                          labelText: 'Full Name',
                          hintText: 'Enter your full name',
                          icon: Icons.person_outline_rounded,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Please enter your full name'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          controller: _emailController,
                          labelText: 'Email Address',
                          hintText: 'Enter your email',
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Please enter your email';
                            }
                            if (!_emailRegExp.hasMatch(v.trim())) {
                              return 'Enter a valid email';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 16),
                        CustomTextField(
                          controller: _phoneController,
                          labelText: 'Phone Number',
                          hintText: 'Enter your phone number',
                          icon: Icons.phone_outlined,
                          isRequired: false,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9+]'),
                            ),
                          ],
                          validator: (v) {
                            final value = v?.trim() ?? '';
                            if (value.isEmpty) return null; // optional
                            if (!_phoneRegExp.hasMatch(value)) {
                              return 'Enter a valid phone number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        CustomDropdown<String>(
                          labelText: 'Gender',
                          hintText: 'Select your gender',
                          icon: Icons.wc_outlined,
                          isRequired: false,
                          value: _gender,
                          items: _genders,
                          onChanged: (v) => setState(() => _gender = v),
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          controller: _addressController,
                          labelText: 'Address',
                          hintText: 'Enter your address',
                          icon: Icons.location_on_outlined,
                          isRequired: false,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                        ),
                        const SizedBox(height: 28),
                        CustomButton(
                          text: 'Save Changes',
                          onPressed: _save,
                          isLoading: state is ProfileSaving,
                          minHeight: 50,
                          fontSize: 15,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AvatarPicker extends StatelessWidget {
  final XFile? pickedImage;
  final String? pickedPhotoUrl;
  final String? photoUrl;
  final String initials;
  final VoidCallback onTap;

  const _AvatarPicker({
    required this.pickedImage,
    this.pickedPhotoUrl,
    required this.photoUrl,
    required this.initials,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);

    ImageProvider? image;
    if (pickedImage != null) {
      image = FileImage(File(pickedImage!.path));
    } else if (pickedPhotoUrl != null) {
      image = NetworkImage(pickedPhotoUrl!);
    } else if (photoUrl != null) {
      image = NetworkImage(photoUrl!);
    }

    return Center(
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          children: [
            CircleAvatar(
              radius: 48,
              backgroundColor: AppColors.primaryLight,
              foregroundImage: image,
              child: Text(
                initials,
                style: textTheme.headingSmall?.copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.card, width: 2.5),
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
