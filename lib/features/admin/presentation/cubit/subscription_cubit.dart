import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/admin_shop.dart';
import '../../domain/entities/subscription.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../domain/repositories/admin_repository.dart';

class SubscriptionState extends Equatable {
  const SubscriptionState({
    this.loading = true,
    this.plans = const [],
    this.shops = const [],
    this.error,
  });

  final bool loading;
  final List<SubscriptionPlan> plans;
  final List<AdminShop> shops;
  final String? error;

  List<AdminShop> shopsByStatus(SubscriptionStatus status) {
    final now = DateTime.now();
    return shops
        .where((s) => s.subscription.effectiveStatus(now) == status)
        .toList();
  }

  SubscriptionState copyWith({
    bool? loading,
    List<SubscriptionPlan>? plans,
    List<AdminShop>? shops,
    String? error,
  }) {
    return SubscriptionState(
      loading: loading ?? this.loading,
      plans: plans ?? this.plans,
      shops: shops ?? this.shops,
      error: error,
    );
  }

  @override
  List<Object?> get props => [loading, plans, shops, error];
}

class SubscriptionCubit extends Cubit<SubscriptionState> {
  SubscriptionCubit(this.repository) : super(const SubscriptionState());

  final AdminRepository repository;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: null));
    final plansFuture = repository.getPlans();
    final shopsFuture = repository.getSubscriptionShops();
    final plansResult = await plansFuture;
    final shopsResult = await shopsFuture;

    final plans = plansResult.getOrElse(() => const []);
    final shops = shopsResult.getOrElse(() => const []);
    final failure =
        plansResult.fold((l) => l.message, (_) => null) ??
        shopsResult.fold((l) => l.message, (_) => null);

    emit(
      state.copyWith(
        loading: false,
        plans: plans,
        shops: shops,
        error: failure,
      ),
    );
  }

  /// Persists a plan edit. Throws on failure for inline dialog handling.
  Future<void> savePlan(SubscriptionPlan plan) async {
    final result = await repository.savePlan(plan);
    result.fold((failure) => throw Exception(failure.message), (_) {
      final plans = state.plans.map((p) => p.id == plan.id ? plan : p).toList();
      emit(state.copyWith(plans: plans));
    });
  }

  /// Creates a new plan (id generated server-side). Throws on failure.
  Future<void> createPlan(SubscriptionPlan plan) async {
    final result = await repository.createPlan(plan);
    result.fold((failure) => throw Exception(failure.message), (created) {
      final plans = [...state.plans, created]
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      emit(state.copyWith(plans: plans));
    });
  }
}
