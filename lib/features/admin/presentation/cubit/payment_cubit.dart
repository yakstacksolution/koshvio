import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/subscription_payment.dart';
import '../../domain/repositories/admin_repository.dart';

class PaymentState extends Equatable {
  const PaymentState({
    this.loading = true,
    this.payments = const [],
    this.qrConfig,
    this.error,
  });

  final bool loading;
  final List<SubscriptionPayment> payments;
  final QrPaymentConfig? qrConfig;
  final String? error;

  List<SubscriptionPayment> get pending =>
      payments.where((p) => p.status == PaymentStatus.pending).toList();

  List<SubscriptionPayment> get history =>
      payments.where((p) => p.status != PaymentStatus.pending).toList();

  PaymentState copyWith({
    bool? loading,
    List<SubscriptionPayment>? payments,
    QrPaymentConfig? qrConfig,
    String? error,
  }) {
    return PaymentState(
      loading: loading ?? this.loading,
      payments: payments ?? this.payments,
      qrConfig: qrConfig ?? this.qrConfig,
      error: error,
    );
  }

  @override
  List<Object?> get props => [
    loading,
    payments,
    qrConfig?.qrUrl,
    qrConfig?.instructions,
    error,
  ];
}

class PaymentCubit extends Cubit<PaymentState> {
  PaymentCubit(this.repository) : super(const PaymentState());

  final AdminRepository repository;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: null));
    final paymentsResult = await repository.getPayments();
    final qrResult = await repository.getQrConfig();

    emit(
      state.copyWith(
        loading: false,
        payments: paymentsResult.getOrElse(() => const []),
        qrConfig: qrResult.getOrElse(() => const QrPaymentConfig()),
        error: paymentsResult.fold((l) => l.message, (_) => null),
      ),
    );
  }

  /// Reviews a payment (approve/reject). Throws on failure for the dialog.
  Future<void> review({
    required SubscriptionPayment payment,
    required bool approve,
    String? remarks,
  }) async {
    final result = await repository.reviewPayment(
      payment: payment,
      approve: approve,
      remarks: remarks,
    );
    result.fold((failure) => throw Exception(failure.message), (_) => load());
  }

  Future<void> saveQr({String? qrImagePath, String? instructions}) async {
    final result = await repository.saveQrConfig(
      qrImagePath: qrImagePath,
      instructions: instructions,
    );
    result.fold((failure) => throw Exception(failure.message), (_) {
      repository.getQrConfig().then(
        (r) => emit(
          state.copyWith(qrConfig: r.getOrElse(() => const QrPaymentConfig())),
        ),
      );
    });
  }
}
