// import 'package:flutter/material.dart';

// import '../../../../../core/theme/app_theme.dart';
// import '../../../../../core/utils/app_utils.dart';
// import '../../../../../core/utils/formatters.dart';
// import '../../../../../core/widgets/confirm_action_dialog.dart';
// import '../../../domain/entities/subscription_payment.dart';
// import '../../cubit/payment_cubit.dart';
// import '../../widgets/admin_widgets.dart';
// import 'payment_list_page.dart';

// class PaymentDetailPage extends StatelessWidget {
//   const PaymentDetailPage({
//     super.key,
//     required this.payment,
//     required this.cubit,
//   });

//   final SubscriptionPayment payment;
//   final PaymentCubit cubit;

//   Future<void> _review(BuildContext context, bool approve) async {
//     final remarksController = TextEditingController();
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (dialogContext) => AlertDialog(
//         title: Text(approve ? 'Approve payment' : 'Reject payment'),
//         content: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             Text(
//               approve
//                   ? 'Approve this payment and extend the subscription?'
//                   : 'Reject this payment submission?',
//             ),
//             const SizedBox(height: 12),
//             TextField(
//               controller: remarksController,
//               decoration: const InputDecoration(
//                 labelText: 'Remarks (optional)',
//                 isDense: true,
//               ),
//               maxLines: 2,
//             ),
//           ],
//         ),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.of(dialogContext).pop(false),
//             child: const Text('Cancel'),
//           ),
//           FilledButton(
//             style: FilledButton.styleFrom(
//               backgroundColor: approve ? AppColors.success : AppColors.danger,
//             ),
//             onPressed: () => Navigator.of(dialogContext).pop(true),
//             child: Text(approve ? 'Approve' : 'Reject'),
//           ),
//         ],
//       ),
//     );
//     if (confirmed != true || !context.mounted) return;

//     final ok = await showConfirmActionDialog(
//       context,
//       title: approve ? 'Approving' : 'Rejecting',
//       message: 'Confirm ${approve ? 'approval' : 'rejection'}?',
//       confirmLabel: 'Confirm',
//       confirmColor: approve ? AppColors.success : AppColors.danger,
//       action: () => cubit.review(
//         payment: payment,
//         approve: approve,
//         remarks: remarksController.text.trim().isEmpty
//             ? null
//             : remarksController.text.trim(),
//       ),
//     );
//     if (ok && context.mounted) {
//       AppUtils.showSnackBar(
//         context,
//         MsgType.success,
//         approve ? 'Payment approved' : 'Payment rejected',
//       );
//       Navigator.of(context).pop();
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final isPending = payment.status == PaymentStatus.pending;
//     return Scaffold(
//       appBar: AppBar(title: const Text('Payment details')),
//       body: ListView(
//         padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
//         children: [
//           AdminSection(
//             title: 'Details',
//             trailing: StatusBadge(
//               label: payment.status.label,
//               color: paymentStatusColor(payment.status),
//             ),
//             child: Column(
//               children: [
//                 _row(context, 'Business', payment.businessName ?? '—'),
//                 _row(context, 'Plan', payment.planLabel ?? '—'),
//                 _row(context, 'Amount', formatCurrency(payment.amount)),
//                 _row(context, 'Submitted', formatShortDate(payment.submittedAt)),
//                 if (payment.remarks != null && payment.remarks!.isNotEmpty)
//                   _row(context, 'Remarks', payment.remarks!),
//               ],
//             ),
//           ),
//           const SizedBox(height: 14),
//           AdminSection(
//             title: 'Payment proof',
//             child: payment.proofUrl != null
//                 ? ClipRRect(
//                     borderRadius: BorderRadius.circular(12),
//                     child: Image.network(
//                       payment.proofUrl!,
//                       fit: BoxFit.contain,
//                       loadingBuilder: (context, child, progress) =>
//                           progress == null
//                               ? child
//                               : const SizedBox(
//                                   height: 180,
//                                   child: AdminLoading(),
//                                 ),
//                       errorBuilder: (_, _, _) => const SizedBox(
//                         height: 120,
//                         child: AdminEmptyState(
//                           icon: Icons.broken_image_rounded,
//                           title: 'Could not load proof',
//                         ),
//                       ),
//                     ),
//                   )
//                 : const SizedBox(
//                     height: 120,
//                     child: AdminEmptyState(
//                       icon: Icons.image_not_supported_rounded,
//                       title: 'No proof uploaded',
//                     ),
//                   ),
//           ),
//           if (isPending) ...[
//             const SizedBox(height: 20),
//             Row(
//               children: [
//                 Expanded(
//                   child: FilledButton.icon(
//                     style: FilledButton.styleFrom(
//                       backgroundColor: AppColors.danger,
//                     ),
//                     onPressed: () => _review(context, false),
//                     icon: const Icon(Icons.close_rounded, size: 18),
//                     label: const Text('Reject'),
//                   ),
//                 ),
//                 const SizedBox(width: 12),
//                 Expanded(
//                   child: FilledButton.icon(
//                     style: FilledButton.styleFrom(
//                       backgroundColor: AppColors.success,
//                     ),
//                     onPressed: () => _review(context, true),
//                     icon: const Icon(Icons.check_rounded, size: 18),
//                     label: const Text('Approve'),
//                   ),
//                 ),
//               ],
//             ),
//           ],
//         ],
//       ),
//     );
//   }

//   Widget _row(BuildContext context, String label, String value) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 6),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           SizedBox(
//             width: 96,
//             child: Text(
//               label,
//               style: TextStyle(fontSize: 13, color: adminMutedText(context)),
//             ),
//           ),
//           Expanded(
//             child: Text(
//               value,
//               style: TextStyle(
//                 fontSize: 13.5,
//                 fontWeight: FontWeight.w600,
//                 color: adminPrimaryText(context),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
