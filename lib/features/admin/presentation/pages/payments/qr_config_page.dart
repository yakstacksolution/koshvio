import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/app_utils.dart';
import '../../../../../core/widgets/custom_button.dart';
import '../../cubit/payment_cubit.dart';
import '../../widgets/admin_widgets.dart';

class QrConfigPage extends StatelessWidget {
  const QrConfigPage({super.key, required this.cubit});
  final PaymentCubit cubit;

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(value: cubit, child: const _QrConfigView());
  }
}

class _QrConfigView extends StatefulWidget {
  const _QrConfigView();

  @override
  State<_QrConfigView> createState() => _QrConfigViewState();
}

class _QrConfigViewState extends State<_QrConfigView> {
  final _instructionsController = TextEditingController();
  String? _pickedPath;
  bool _saving = false;
  bool _prefilled = false;

  @override
  void dispose() {
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked != null) setState(() => _pickedPath = picked.path);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<PaymentCubit>().saveQr(
        qrImagePath: _pickedPath,
        instructions: _instructionsController.text.trim(),
      );
      if (mounted) {
        AppUtils.showSnackBar(
          context,
          MsgType.success,
          'QR configuration saved',
        );
        setState(() => _pickedPath = null);
      }
    } catch (e) {
      if (mounted) AppUtils.showSnackBar(context, MsgType.error, '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: const CustomAppBar(title: 'QR payment config'),
      body: SafeArea(
        top: false,
        child: BlocBuilder<PaymentCubit, PaymentState>(
          builder: (context, state) {
            final qr = state.qrConfig;
            if (state.loading && qr == null) return const AdminLoading();
            if (!_prefilled && qr?.instructions != null) {
              _instructionsController.text = qr!.instructions!;
              _prefilled = true;
            }
            final hasQr = _pickedPath != null || qr?.qrUrl != null;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                AdminCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.qr_code_2_rounded,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Payment QR',
                                  style: TextStyle(
                                    color: adminPrimaryText(context),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  hasQr
                                      ? 'QR is ready for subscription payments'
                                      : 'Upload QR before accepting payments',
                                  style: TextStyle(
                                    color: adminMutedText(context),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Container(
                          height: 230,
                          width: 230,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: adminBorderColor(context),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _pickedPath != null
                              ? Image.file(
                                  File(_pickedPath!),
                                  fit: BoxFit.contain,
                                )
                              : (qr?.qrUrl != null
                                    ? Image.network(
                                        qr!.qrUrl!,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, _, _) => const Icon(
                                          Icons.broken_image_outlined,
                                          size: 64,
                                          color: AppColors.muted,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.qr_code_2_rounded,
                                        size: 92,
                                        color: AppColors.muted,
                                      )),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _pick,
                          icon: const Icon(Icons.upload_rounded, size: 18),
                          label: Text(hasQr ? 'Replace QR' : 'Upload QR'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AdminSection(
                  title: 'Payment instructions',
                  child: TextField(
                    controller: _instructionsController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText:
                          'Scan the QR, pay the plan amount, then upload '
                          'your payment screenshot as proof.',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                CustomButton(
                  text: 'Save configuration',
                  icon: Icons.save_outlined,
                  onPressed: _save,
                  isLoading: _saving,
                  minHeight: 52,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
