// import 'package:flutter/material.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';

// import '../../../../../core/theme/app_theme.dart';
// import '../../../../../core/utils/formatters.dart';
// import '../../../../../injection_container.dart';
// import '../../../domain/entities/subscription_payment.dart';
// import '../../cubit/payment_cubit.dart';
// import '../../widgets/admin_widgets.dart';
// import 'payment_detail_page.dart';
// import 'qr_config_page.dart';

// Color paymentStatusColor(PaymentStatus status) => switch (status) {
//   PaymentStatus.pending => AppColors.warning,
//   PaymentStatus.approved => AppColors.success,
//   PaymentStatus.rejected => AppColors.danger,
// };

// class PaymentListPage extends StatelessWidget {
//   const PaymentListPage({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return BlocProvider(
//       create: (_) => sl<PaymentCubit>()..load(),
//       child: const _PaymentListView(),
//     );
//   }
// }

// class _PaymentListView extends StatelessWidget {
//   const _PaymentListView();

//   @override
//   Widget build(BuildContext context) {
//     return DefaultTabController(
//       length: 2,
//       child: Scaffold(
//         backgroundColor: adminScaffold(context),
//         appBar: AppBar(
//           backgroundColor: adminScaffold(context),
//           title: const Text('Payments'),
//           actions: [
//             IconButton(
//               tooltip: 'QR configuration',
//               icon: const Icon(Icons.qr_code_rounded),
//               onPressed: () {
//                 final cubit = context.read<PaymentCubit>();
//                 Navigator.of(context).push(
//                   MaterialPageRoute(builder: (_) => QrConfigPage(cubit: cubit)),
//                 );
//               },
//             ),
//           ],
//           bottom: const TabBar(
//             tabs: [
//               Tab(text: 'Pending'),
//               Tab(text: 'History'),
//             ],
//           ),
//         ),
//         body: BlocBuilder<PaymentCubit, PaymentState>(
//           builder: (context, state) {
//             final cubit = context.read<PaymentCubit>();
//             if (state.loading && state.payments.isEmpty) {
//               return const AdminLoading();
//             }
//             if (state.error != null && state.payments.isEmpty) {
//               return AdminErrorState(
//                 message: state.error!,
//                 onRetry: cubit.load,
//               );
//             }
//             return TabBarView(
//               children: [
//                 _PaymentList(payments: state.pending, onRefresh: cubit.load),
//                 _PaymentList(payments: state.history, onRefresh: cubit.load),
//               ],
//             );
//           },
//         ),
//       ),
//     );
//   }
// }

// class _PaymentList extends StatelessWidget {
//   const _PaymentList({required this.payments, required this.onRefresh});

//   final List<SubscriptionPayment> payments;
//   final Future<void> Function() onRefresh;

//   @override
//   Widget build(BuildContext context) {
//     if (payments.isEmpty) {
//       return const AdminEmptyState(
//         icon: Icons.receipt_long_rounded,
//         title: 'No payments here',
//       );
//     }
//     return RefreshIndicator(
//       onRefresh: onRefresh,
//       child: ListView.separated(
//         padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
//         itemCount: payments.length,
//         separatorBuilder: (_, _) => const SizedBox(height: 10),
//         itemBuilder: (_, i) => _PaymentTile(payment: payments[i]),
//       ),
//     );
//   }
// }

// class _PaymentTile extends StatelessWidget {
//   const _PaymentTile({required this.payment});
//   final SubscriptionPayment payment;

//   @override
//   Widget build(BuildContext context) {
//     return AdminCard(
//       onTap: () {
//         final cubit = context.read<PaymentCubit>();
//         Navigator.of(context).push(
//           MaterialPageRoute(
//             builder: (_) => PaymentDetailPage(payment: payment, cubit: cubit),
//           ),
//         );
//       },
//       child: Row(
//         children: [
//           Container(
//             padding: const EdgeInsets.all(10),
//             decoration: BoxDecoration(
//               color: AppColors.primary.withValues(alpha: 0.12),
//               borderRadius: BorderRadius.circular(12),
//             ),
//             child: const Icon(Icons.payments_rounded, color: AppColors.primary),
//           ),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   payment.businessName ?? 'Business',
//                   style: TextStyle(
//                     fontSize: 14.5,
//                     fontWeight: FontWeight.w700,
//                     color: adminPrimaryText(context),
//                   ),
//                 ),
//                 const SizedBox(height: 2),
//                 Text(
//                   '${payment.planLabel ?? 'Plan'} · ${formatShortDate(payment.submittedAt)}',
//                   style: TextStyle(
//                     fontSize: 12,
//                     color: adminMutedText(context),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           Column(
//             crossAxisAlignment: CrossAxisAlignment.end,
//             children: [
//               Text(
//                 formatCurrency(payment.amount),
//                 style: TextStyle(
//                   fontSize: 14,
//                   fontWeight: FontWeight.w700,
//                   color: adminPrimaryText(context),
//                 ),
//               ),
//               const SizedBox(height: 4),
//               StatusBadge(
//                 label: payment.status.label,
//                 color: paymentStatusColor(payment.status),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }
// }
