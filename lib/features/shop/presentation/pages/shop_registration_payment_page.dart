import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../injection_container.dart';
import '../../../admin/domain/entities/subscription_plan.dart';
import '../../domain/entities/shop_entity.dart';
import '../../domain/repositories/shop_repository.dart';
import '../bloc/shop_bloc.dart';
import '../bloc/shop_event.dart';
import '../bloc/shop_state.dart';

class ShopRegistrationPaymentPage extends StatefulWidget {
  const ShopRegistrationPaymentPage({
    super.key,
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    required this.phone,
    required this.registrationNumber,
    required this.panVatNumber,
    required this.plan,
    this.logoUrl,
    this.renewalShop,
  });

  final String name;
  final String category;
  final String shopType;
  final String address;
  final String phone;
  final String registrationNumber;
  final String panVatNumber;
  final SubscriptionPlan plan;
  final String? logoUrl;
  final ShopEntity? renewalShop;

  bool get isRenewal => renewalShop != null;

  @override
  State<ShopRegistrationPaymentPage> createState() =>
      _ShopRegistrationPaymentPageState();
}

class _ShopRegistrationPaymentPageState
    extends State<ShopRegistrationPaymentPage> {
  late Future<ShopRegistrationConfig> _configFuture;
  String? _proofPath;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  void _loadConfig() {
    _configFuture = sl<ShopRepository>().getRegistrationConfig().then(
      (result) =>
          result.fold((failure) => throw Exception(failure.message), (v) => v),
    );
  }

  Future<void> _pickProof() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (picked != null && mounted) setState(() => _proofPath = picked.path);
  }

  void _submit() {
    final proofPath = _proofPath;
    if (proofPath == null) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Please upload your payment proof.',
      );
      return;
    }
    if (widget.isRenewal) {
      context.read<ShopBloc>().add(
        RenewSubscriptionRequested(
          shop: widget.renewalShop!,
          proofPath: proofPath,
          plan: widget.plan,
        ),
      );
    } else {
      context.read<ShopBloc>().add(
        CreateShopRequested(
          name: widget.name,
          category: widget.category,
          shopType: widget.shopType,
          address: widget.address,
          phone: widget.phone,
          registrationNumber: widget.registrationNumber,
          panVatNumber: widget.panVatNumber,
          logoUrl: widget.logoUrl,
          registrationProofPath: proofPath,
          plan: widget.plan,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return BlocListener<ShopBloc, ShopState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status == ShopStatus.created) {
          AppUtils.showSnackBar(
            context,
            MsgType.success,
            'Shop submitted for admin verification.',
          );
          Navigator.of(context).pop(state.shops.first);
        } else if (widget.isRenewal &&
            state.status == ShopStatus.renewalSubmitted) {
          AppUtils.showSnackBar(
            context,
            MsgType.success,
            'Renewal submitted for admin verification.',
          );
          Navigator.of(context).pop(widget.renewalShop);
        } else if (state.status == ShopStatus.failure) {
          AppUtils.showSnackBar(
            context,
            MsgType.error,
            state.errorMessage ?? 'Could not submit shop registration.',
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomAppBar(
          title: widget.isRenewal ? 'Renewal payment' : 'Registration payment',
        ),
        body: FutureBuilder<ShopRegistrationConfig>(
          future: _configFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || snapshot.data?.isConfigured != true) {
              return _ConfigurationUnavailable(
                onRetry: () => setState(_loadConfig),
              );
            }
            final config = snapshot.data!;
            return SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.workspace_premium_outlined,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${widget.plan.label} · ${widget.plan.durationLabel}',
                            style: const TextStyle(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${widget.plan.currency} ${widget.plan.price.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Scan and pay',
                    style: textTheme.headingSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    config.instructions?.trim().isNotEmpty == true
                        ? config.instructions!.trim()
                        : 'Scan the QR code, complete the payment, then upload a screenshot as proof.',
                    style: textTheme.bodyTextMedium?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Container(
                      width: 260,
                      height: 260,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Image.network(
                        config.qrUrl!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(Icons.broken_image_outlined, size: 48),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Payment proof',
                    style: textTheme.bodyTextLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: _pickProof,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      height: 170,
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _proofPath == null
                          ? const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.upload_file_rounded, size: 38),
                                SizedBox(height: 8),
                                Text('Select payment screenshot'),
                              ],
                            )
                          : Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.file(
                                  File(_proofPath!),
                                  fit: BoxFit.cover,
                                ),
                                Positioned(
                                  right: 8,
                                  top: 8,
                                  child: IconButton.filled(
                                    tooltip: 'Replace proof',
                                    onPressed: _pickProof,
                                    icon: const Icon(Icons.edit_rounded),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  BlocBuilder<ShopBloc, ShopState>(
                    builder: (context, state) => CustomButton(
                      text: 'Submit for verification',
                      icon: Icons.verified_user_outlined,
                      onPressed: _submit,
                      isLoading: state.status == ShopStatus.creating,
                      minHeight: 54,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ConfigurationUnavailable extends StatelessWidget {
  const _ConfigurationUnavailable({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.qr_code_2_rounded, size: 56),
            const SizedBox(height: 16),
            const Text(
              'Subscription payment is not configured yet.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Please contact support or try again after the administrator adds a payment QR.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
