import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/services/cloudinary_service.dart';
import '../../domain/entities/activity_log.dart';
import '../../domain/entities/admin_notification.dart';
import '../../domain/entities/admin_shop.dart';
import '../../domain/entities/platform_user.dart';
import '../../domain/entities/subscription.dart';
import '../../domain/entities/subscription_payment.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../domain/repositories/admin_repository.dart';
import '../../domain/services/admin_analytics.dart';

DateTime? _toDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

const _defaultSubscriptionPlans = [
  ('1 Month', 1, 200.0, 0),
  ('3 Months', 3, 500.0, 1),
  ('6 Months', 6, 1000.0, 2),
  ('1 Year', 12, 1800.0, 3),
];

String? _toStringOrNull(dynamic value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

Map<String, dynamic>? _toStringMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, value) => MapEntry('$key', value));
  return null;
}

/// Reads a plan from a Firestore doc, preferring the unit/value model and
/// falling back to the legacy month-only `duration_months` field.
SubscriptionPlan _planFromData(String id, Map<String, dynamic> data) {
  final hasUnit = data['duration_unit'] != null;
  final unit = hasUnit
      ? planDurationUnitFromString(data['duration_unit'] as String?)
      : PlanDurationUnit.month;
  final value = hasUnit
      ? (data['duration_value'] as num?)?.toInt() ?? 1
      : (data['duration_months'] as num?)?.toInt() ?? 1;
  return SubscriptionPlan(
    id: id,
    label: data['label'] as String? ?? '',
    durationValue: value,
    durationUnit: unit,
    price: _toDouble(data['price']),
    currency: data['currency'] as String? ?? 'Rs.',
    active: data['active'] as bool? ?? true,
    sortOrder: (data['sort_order'] as num?)?.toInt() ?? 0,
  );
}

/// Firestore payload for a plan. Always writes the unit/value pair, and mirrors
/// `duration_months` (0 for sub-month units) for backward-compatible readers.
Map<String, dynamic> _planToData(SubscriptionPlan plan) {
  return {
    'label': plan.label,
    'duration_value': plan.durationValue,
    'duration_unit': planDurationUnitToString(plan.durationUnit),
    'duration_months': plan.durationMonths,
    'price': plan.price,
    'currency': plan.currency,
    'active': plan.active,
    'sort_order': plan.sortOrder,
  };
}

/// Platform-wide Firestore access for the super admin panel.
class AdminRemoteDataSource {
  AdminRemoteDataSource({
    required this.firestore,
    required this.auth,
    required this.cloudinary,
  });

  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final CloudinaryService cloudinary;

  // ── Shops (joined with businesses + owners) ────────────────────────────────
  Future<List<AdminShop>> getShops() async {
    final shopsFuture = firestore.collection('shops').get();
    final businessFuture = firestore.collection('businesses').get();
    final usersFuture = firestore.collection('users').get();
    final shopsSnap = await shopsFuture;
    final businessSnap = await businessFuture;
    final usersSnap = await usersFuture;

    final businesses = {for (final d in businessSnap.docs) d.id: d.data()};
    final users = {for (final d in usersSnap.docs) d.id: d.data()};

    final shops = shopsSnap.docs.map((doc) {
      final data = doc.data();
      final businessId = data['business_id'] as String? ?? '';
      final ownerId = data['user_id'] as String? ?? '';
      final business = businesses[businessId];
      final owner = users[ownerId];
      final sub = _toStringMap(business?['subscription']);

      return AdminShop(
        id: doc.id,
        businessId: businessId,
        name: _toStringOrNull(data['name']) ?? 'Unnamed shop',
        category: _toStringOrNull(data['category']) ?? '',
        shopType: _toStringOrNull(data['shop_type']) ?? '',
        address: _toStringOrNull(data['address']) ?? '',
        ownerId: ownerId,
        ownerName: _toStringOrNull(owner?['displayName']),
        ownerEmail: _toStringOrNull(owner?['email']),
        ownerPhone: _toStringOrNull(owner?['phone']),
        logoUrl: _toStringOrNull(data['logo_url']),
        registrationProofUrl: _toStringOrNull(data['registration_proof_url']),
        status: shopAccessStatusFromString(_toStringOrNull(data['status'])),
        statusReason: _toStringOrNull(data['status_reason']),
        createdAt: _toDate(data['created_at']) ?? DateTime(2020),
        subscription: _subscriptionFrom(sub),
      );
    }).toList();

    shops.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return shops;
  }

  Future<List<AdminShop>> getSubscriptionShops() async {
    final shopsFuture = firestore.collection('shops').get();
    final businessFuture = firestore.collection('businesses').get();
    final shopsSnap = await shopsFuture;
    final businessSnap = await businessFuture;
    final businesses = {for (final d in businessSnap.docs) d.id: d.data()};

    final shops = shopsSnap.docs.map((doc) {
      final data = doc.data();
      final businessId = data['business_id'] as String? ?? '';
      final sub = _toStringMap(businesses[businessId]?['subscription']);

      return AdminShop(
        id: doc.id,
        businessId: businessId,
        name: _toStringOrNull(data['name']) ?? 'Unnamed shop',
        category: _toStringOrNull(data['category']) ?? '',
        shopType: _toStringOrNull(data['shop_type']) ?? '',
        address: _toStringOrNull(data['address']) ?? '',
        ownerId: _toStringOrNull(data['user_id']) ?? '',
        logoUrl: _toStringOrNull(data['logo_url']),
        registrationProofUrl: _toStringOrNull(data['registration_proof_url']),
        status: shopAccessStatusFromString(_toStringOrNull(data['status'])),
        statusReason: _toStringOrNull(data['status_reason']),
        createdAt: _toDate(data['created_at']) ?? DateTime(2020),
        subscription: _subscriptionFrom(sub),
      );
    }).toList();

    shops.sort((a, b) {
      final aExpiry = a.subscription.expiresAt;
      final bExpiry = b.subscription.expiresAt;
      if (aExpiry == null && bExpiry == null) {
        return b.createdAt.compareTo(a.createdAt);
      }
      if (aExpiry == null) return 1;
      if (bExpiry == null) return -1;
      return aExpiry.compareTo(bExpiry);
    });
    return shops;
  }

  BusinessSubscription _subscriptionFrom(Map<String, dynamic>? sub) {
    if (sub == null) return const BusinessSubscription();
    return BusinessSubscription(
      planId: _toStringOrNull(sub['plan_id']),
      planLabel: _toStringOrNull(sub['plan_label']),
      startsAt: _toDate(sub['starts_at']),
      expiresAt: _toDate(sub['expires_at']),
      status: BusinessSubscription.statusFromString(
        _toStringOrNull(sub['status']),
      ),
      lastPaymentId: _toStringOrNull(sub['last_payment_id']),
    );
  }

  Future<int> getUserCount() async {
    final snap = await firestore.collection('users').count().get();
    return snap.count ?? 0;
  }

  Future<List<SaleSummary>> getSales() async {
    final snap = await firestore.collection('sales').get();
    return snap.docs
        .where((d) => (d.data()['status'] as String?) != 'voided')
        .map((d) {
          final data = d.data();
          return SaleSummary(
            amount: _toDouble(data['totalAmount'] ?? data['total_amount']),
            cost: _toDouble(
              data['costOfGoodsSold'] ?? data['cost_of_goods_sold'],
            ),
            profit: _toDouble(data['grossProfit'] ?? data['gross_profit']),
            createdAt:
                _toDate(data['createdAt'] ?? data['created_at']) ??
                DateTime(2020),
          );
        })
        .toList();
  }

  Future<List<PurchaseSummary>> getPurchases() async {
    final snap = await firestore
        .collection('stock_movements')
        .where('type', whereIn: ['purchase', 'restock'])
        .get();
    return snap.docs.map((d) {
      final data = d.data();
      final total = data['total_cost'] ?? data['value'];
      final amount = total != null
          ? _toDouble(total)
          : _toDouble(data['quantity']) * _toDouble(data['unit_cost']);
      return PurchaseSummary(
        amount: amount,
        createdAt:
            _toDate(data['created_at'] ?? data['createdAt']) ?? DateTime(2020),
      );
    }).toList();
  }

  Future<PlatformSnapshot> loadSnapshot() async {
    final shopsFuture = getShops();
    final userCountFuture = getUserCount();
    final salesFuture = getSales();
    final purchasesFuture = getPurchases();
    return PlatformSnapshot(
      shops: await shopsFuture,
      userCount: await userCountFuture,
      sales: await salesFuture,
      purchases: await purchasesFuture,
    );
  }

  Future<PlatformSnapshot> loadDashboardSnapshot() async {
    final shopsFuture = getSubscriptionShops();
    final userCountFuture = getUserCount();
    return PlatformSnapshot(
      shops: await shopsFuture,
      userCount: await userCountFuture,
      sales: const [],
      purchases: const [],
    );
  }

  // ── Shop access control ─────────────────────────────────────────────────────
  Future<void> updateShopStatus({
    required String shopId,
    required ShopAccessStatus status,
    String? reason,
  }) async {
    final actor = auth.currentUser;
    final shopRef = firestore.collection('shops').doc(shopId);
    final shopSnap = await shopRef.get();
    final shopData = shopSnap.data();
    final shopName = shopData?['name'] as String? ?? 'shop';
    final businessId = shopData?['business_id'] as String?;

    await shopRef.set({
      'status': status.wire,
      'status_reason': reason,
      'status_updated_at': FieldValue.serverTimestamp(),
      'status_updated_by': actor?.uid,
    }, SetOptions(merge: true));

    if (status == ShopAccessStatus.active && businessId != null) {
      await _ensureOwnerMembership(businessId: businessId, shopData: shopData);
      await _activateBusinessSubscription(businessId);
      await _ensureShopBootstrap(shopId: shopId, businessId: businessId);
      final pendingPayments = await firestore
          .collection('subscription_payments')
          .where('shop_id', isEqualTo: shopId)
          .get();
      for (final payment in pendingPayments.docs.where(
        (doc) => doc.data()['status'] == 'pending',
      )) {
        await payment.reference.set({
          'status': 'approved',
          'reviewed_by': actor?.uid,
          'reviewed_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    }

    final activated = status == ShopAccessStatus.active;
    await _log(
      action: activated ? 'shop_approved' : 'shop_${status.wire}',
      targetType: 'shop',
      targetId: shopId,
      targetLabel: shopName,
      metadata: {'status': status.wire, 'reason': ?reason},
    );
    await _notify(
      type: activated ? 'shop_approved' : 'shop_blocked',
      title: activated ? 'Shop approved' : 'Shop ${status.label}',
      body: activated
          ? '$shopName has been approved.'
          : '$shopName has been ${status.label.toLowerCase()}.'
                '${reason != null ? ' Reason: $reason' : ''}',
      recipientBusinessId: businessId,
    );
  }

  // ── Users ────────────────────────────────────────────────────────────────
  Future<List<PlatformUser>> getUsers() async {
    final usersSnap = await firestore.collection('users').get();
    final shopsSnap = await firestore.collection('shops').get();
    final shopCounts = <String, int>{};
    for (final doc in shopsSnap.docs) {
      final owner = doc.data()['user_id'] as String? ?? '';
      shopCounts[owner] = (shopCounts[owner] ?? 0) + 1;
    }
    return usersSnap.docs.map((doc) {
      final data = doc.data();
      return PlatformUser(
        uid: doc.id,
        email: data['email'] as String? ?? '',
        displayName: data['displayName'] as String?,
        phone: data['phone'] as String?,
        photoUrl: data['photoUrl'] as String?,
        role: data['role'] as String? ?? 'user',
        shopCount: shopCounts[doc.id] ?? 0,
        createdAt: _toDate(data['created_at'] ?? data['updatedAt']),
      );
    }).toList();
  }

  // ── Subscription plans ──────────────────────────────────────────────────────
  Future<List<SubscriptionPlan>> getPlans() async {
    final snap = await firestore.collection('subscription_plans').get();
    final plans = snap.docs.map((doc) {
      final data = doc.data();
      return _planFromData(doc.id, data);
    }).toList();

    if (plans.isEmpty) return _seedDefaultPlans();
    final migratedPlans = await _migrateDefaultPlanPrices(snap.docs, plans);
    if (migratedPlans != null) return migratedPlans;
    plans.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return plans;
  }

  Future<List<SubscriptionPlan>> _seedDefaultPlans() async {
    final batch = firestore.batch();
    final result = <SubscriptionPlan>[];
    for (final (label, months, price, order) in _defaultSubscriptionPlans) {
      final ref = firestore.collection('subscription_plans').doc();
      final plan = SubscriptionPlan(
        id: ref.id,
        label: label,
        durationValue: months,
        durationUnit: PlanDurationUnit.month,
        price: price,
        sortOrder: order,
      );
      batch.set(ref, _planToData(plan));
      result.add(plan);
    }
    await batch.commit();
    return result;
  }

  Future<List<SubscriptionPlan>?> _migrateDefaultPlanPrices(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    List<SubscriptionPlan> plans,
  ) async {
    final migrationRef = firestore
        .collection('admin_settings')
        .doc('subscription_plan_price_defaults_20260720');
    final migrationSnap = await migrationRef.get();
    if (migrationSnap.exists) return null;

    final pricesByMonth = {
      for (final (_, months, price, _) in _defaultSubscriptionPlans)
        months: price,
    };
    final batch = firestore.batch();
    var changed = false;
    final migrated = <SubscriptionPlan>[];

    for (var index = 0; index < plans.length; index++) {
      final plan = plans[index];
      final targetPrice = pricesByMonth[plan.durationMonths];
      if (targetPrice == null) {
        migrated.add(plan);
        continue;
      }
      if (plan.price != targetPrice) {
        changed = true;
        batch.set(docs[index].reference, {
          'price': targetPrice,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        migrated.add(plan.copyWith(price: targetPrice));
      } else {
        migrated.add(plan);
      }
    }

    batch.set(migrationRef, {
      'applied': true,
      'applied_at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    if (!changed) return null;
    migrated.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return migrated;
  }

  Future<void> savePlan(SubscriptionPlan plan) async {
    await firestore
        .collection('subscription_plans')
        .doc(plan.id)
        .set(_planToData(plan), SetOptions(merge: true));
  }

  /// Creates a brand-new plan with a generated id and returns it.
  Future<SubscriptionPlan> createPlan(SubscriptionPlan plan) async {
    final ref = firestore.collection('subscription_plans').doc();
    final created = SubscriptionPlan(
      id: ref.id,
      label: plan.label,
      durationValue: plan.durationValue,
      durationUnit: plan.durationUnit,
      price: plan.price,
      currency: plan.currency,
      active: plan.active,
      sortOrder: plan.sortOrder,
    );
    await ref.set(_planToData(created));
    return created;
  }

  // ── Payments ────────────────────────────────────────────────────────────────
  Future<List<SubscriptionPayment>> getPayments() async {
    final snap = await firestore.collection('subscription_payments').get();
    final businessSnap = await firestore.collection('businesses').get();
    final businesses = {for (final d in businessSnap.docs) d.id: d.data()};

    final payments = snap.docs.map((doc) {
      final data = doc.data();
      final businessId = data['business_id'] as String? ?? '';
      return SubscriptionPayment(
        id: doc.id,
        businessId: businessId,
        shopId: _toStringOrNull(data['shop_id']),
        type: _toStringOrNull(data['type']) ?? 'subscription',
        businessName: businesses[businessId]?['name'] as String?,
        planId: data['plan_id'] as String? ?? '',
        planLabel: data['plan_label'] as String?,
        amount: _toDouble(data['amount']),
        proofUrl: data['proof_url'] as String?,
        status: paymentStatusFromString(data['status'] as String?),
        remarks: data['remarks'] as String?,
        submittedBy: data['submitted_by'] as String?,
        submittedAt: _toDate(data['submitted_at']) ?? DateTime(2020),
        reviewedAt: _toDate(data['reviewed_at']),
      );
    }).toList();
    payments.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return payments;
  }

  Future<void> reviewPayment({
    required SubscriptionPayment payment,
    required bool approve,
    String? remarks,
  }) async {
    final actor = auth.currentUser;
    final paymentRef = firestore
        .collection('subscription_payments')
        .doc(payment.id);
    final businessRef = payment.businessId.isEmpty
        ? null
        : firestore.collection('businesses').doc(payment.businessId);
    final shopRef = payment.shopId == null || payment.shopId!.isEmpty
        ? null
        : firestore.collection('shops').doc(payment.shopId);
    final planRef = payment.planId.isEmpty
        ? null
        : firestore.collection('subscription_plans').doc(payment.planId);

    // Keep the decision, subscription state and shop access state atomic.
    // This also prevents a repeated approval from extending a plan twice.
    await firestore.runTransaction((transaction) async {
      final paymentSnap = await transaction.get(paymentRef);
      if (!paymentSnap.exists) {
        throw StateError('Payment request no longer exists.');
      }
      final paymentData = paymentSnap.data()!;
      if (paymentData['status'] != 'pending') {
        throw StateError('This payment request has already been reviewed.');
      }

      DocumentSnapshot<Map<String, dynamic>>? businessSnap;
      DocumentSnapshot<Map<String, dynamic>>? planSnap;
      if (businessRef != null) {
        businessSnap = await transaction.get(businessRef);
      }
      if (approve && planRef != null) {
        planSnap = await transaction.get(planRef);
      }

      transaction.set(paymentRef, {
        'status': approve ? 'approved' : 'rejected',
        'remarks': remarks,
        'reviewed_by': actor?.uid,
        'reviewed_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (approve) {
        if (businessRef == null ||
            businessSnap == null ||
            !businessSnap.exists) {
          throw StateError('The business for this request no longer exists.');
        }
        if (planRef == null || planSnap == null || !planSnap.exists) {
          throw StateError('The selected subscription plan no longer exists.');
        }
        final plan = _planFromData(planSnap.id, planSnap.data()!);
        final existing = _toStringMap(businessSnap.data()?['subscription']);
        final currentExpiry = _toDate(existing?['expires_at']);
        final now = DateTime.now();
        final base = currentExpiry != null && currentExpiry.isAfter(now)
            ? currentExpiry
            : now;
        transaction.set(businessRef, {
          'subscription': {
            'plan_id': plan.id,
            'plan_label': plan.label,
            'duration_months': plan.durationMonths,
            'duration_value': plan.durationValue,
            'duration_unit': planDurationUnitToString(plan.durationUnit),
            'amount': plan.price,
            'starts_at': Timestamp.fromDate(now),
            'expires_at': Timestamp.fromDate(plan.expiryFrom(base)),
            'status': 'active',
            'last_payment_id': payment.id,
          },
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        if (shopRef != null) {
          transaction.set(shopRef, {
            'status': 'approved',
            'status_reason': null,
            'status_updated_by': actor?.uid,
            'status_updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } else if (payment.type == 'shop_registration' && shopRef != null) {
        transaction.set(shopRef, {
          'status': 'blocked',
          'status_reason': remarks ?? 'Registration payment was rejected.',
          'status_updated_by': actor?.uid,
          'status_updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } else if (payment.type == 'subscription_renewal' &&
          businessRef != null &&
          businessSnap != null &&
          businessSnap.exists) {
        final existing = _toStringMap(businessSnap.data()?['subscription']);
        final expiry = _toDate(existing?['expires_at']);
        transaction.update(businessRef, {
          'subscription.status':
              expiry != null && expiry.isAfter(DateTime.now())
              ? 'active'
              : 'expired',
          'updated_at': FieldValue.serverTimestamp(),
        });
      }
    });

    // Bootstrap data is ancillary and intentionally follows the atomic access
    // decision. Retrying it cannot extend the subscription again.
    if (approve &&
        businessRef != null &&
        shopRef != null &&
        payment.shopId != null) {
      final shopSnap = await shopRef.get();
      await _ensureOwnerMembership(
        businessId: payment.businessId,
        shopData: shopSnap.data(),
      );
      await _ensureShopBootstrap(
        shopId: payment.shopId!,
        businessId: payment.businessId,
      );
    }

    await _log(
      action: approve ? 'payment_approved' : 'payment_rejected',
      targetType: 'payment',
      targetId: payment.id,
      targetLabel: payment.businessName ?? payment.businessId,
      metadata: {'amount': payment.amount, 'remarks': ?remarks},
    );
    await _notify(
      type: approve ? 'payment_approved' : 'payment_rejected',
      title: approve ? 'Payment approved' : 'Payment rejected',
      body: approve
          ? 'Your subscription payment was approved. Thank you!'
          : 'Your subscription payment was rejected.'
                '${remarks != null ? ' Reason: $remarks' : ''}',
      recipientBusinessId: payment.businessId,
    );
  }

  Future<void> _activateBusinessSubscription(
    String businessId, {
    String? planId,
    String? planLabel,
    String? paymentId,
  }) async {
    final businessRef = firestore.collection('businesses').doc(businessId);
    final businessSnap = await businessRef.get();
    final existing = _toStringMap(businessSnap.data()?['subscription']);
    final selectedPlanId = planId ?? _toStringOrNull(existing?['plan_id']);
    if (selectedPlanId == null || selectedPlanId.isEmpty) return;

    final planSnap = await firestore
        .collection('subscription_plans')
        .doc(selectedPlanId)
        .get();
    // Resolve the plan's duration (unit + value) from the plan doc, falling
    // back to the value stashed on the business subscription, then months.
    final planData = planSnap.data();
    final int durationValue;
    final PlanDurationUnit durationUnit;
    if (planData?['duration_unit'] != null) {
      durationUnit = planDurationUnitFromString(
        planData!['duration_unit'] as String?,
      );
      durationValue = (planData['duration_value'] as num?)?.toInt() ?? 1;
    } else if (existing?['duration_unit'] != null) {
      durationUnit = planDurationUnitFromString(
        existing!['duration_unit'] as String?,
      );
      durationValue = (existing['duration_value'] as num?)?.toInt() ?? 1;
    } else {
      durationUnit = PlanDurationUnit.month;
      durationValue =
          (planData?['duration_months'] as num?)?.toInt() ??
          (existing?['duration_months'] as num?)?.toInt() ??
          1;
    }
    final label =
        planData?['label'] as String? ??
        planLabel ??
        _toStringOrNull(existing?['plan_label']);
    final currentExpiry = _toDate(existing?['expires_at']);
    final now = DateTime.now();
    final base = currentExpiry != null && currentExpiry.isAfter(now)
        ? currentExpiry
        : now;
    final expiry = addPlanDuration(base, durationValue, durationUnit);

    await businessRef.set({
      'subscription': {
        'plan_id': selectedPlanId,
        'plan_label': label,
        'starts_at': Timestamp.fromDate(now),
        'expires_at': Timestamp.fromDate(expiry),
        'status': 'active',
        'last_payment_id': paymentId ?? existing?['last_payment_id'],
      },
    }, SetOptions(merge: true));
  }

  Future<void> _ensureShopBootstrap({
    required String shopId,
    required String businessId,
  }) async {
    final existingUnits = await firestore
        .collection('units')
        .where('shop_id', isEqualTo: shopId)
        .limit(1)
        .get();
    final settingsRef = firestore.collection('inventory_settings').doc(shopId);
    final settingsSnap = await settingsRef.get();
    if (existingUnits.docs.isNotEmpty && settingsSnap.exists) return;

    final actor = auth.currentUser;
    final batch = firestore.batch();

    if (existingUnits.docs.isEmpty) {
      const systemUnits = <List<String>>[
        ['Piece', 'pc'],
        ['Kilogram', 'kg'],
        ['Gram', 'g'],
        ['Litre', 'L'],
        ['Packet', 'pkt'],
        ['Box', 'box'],
        ['Dozen', 'dz'],
        ['Meter', 'm'],
      ];
      for (final unit in systemUnits) {
        final unitRef = firestore.collection('units').doc();
        batch.set(unitRef, {
          'business_id': businessId,
          'shop_id': shopId,
          'name': unit[0],
          'short_name': unit[1],
          'is_system': true,
          'active': true,
          'created_by': actor?.uid,
          'created_at': FieldValue.serverTimestamp(),
          'updated_at': FieldValue.serverTimestamp(),
        });
      }
    }

    if (!settingsSnap.exists) {
      batch.set(settingsRef, {
        'business_id': businessId,
        'shop_id': shopId,
        'allow_negative_stock': false,
        'expiry_alert_days': 7,
        'sku_prefix': '',
        'auto_sku': true,
        'default_valuation_method': 'weighted_average',
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  Future<void> _ensureOwnerMembership({
    required String businessId,
    required Map<String, dynamic>? shopData,
  }) async {
    final ownerId = shopData?['user_id'] as String?;
    if (ownerId == null || ownerId.isEmpty) return;

    final memberRef = firestore
        .collection('businesses')
        .doc(businessId)
        .collection('members')
        .doc(ownerId);
    final memberSnap = await memberRef.get();
    if (memberSnap.exists) {
      await memberRef.set({
        'uid': ownerId,
        'role': 'owner',
        'active': true,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return;
    }

    final userSnap = await firestore.collection('users').doc(ownerId).get();
    final userData = userSnap.data();
    await memberRef.set({
      'uid': ownerId,
      'name':
          userData?['displayName'] as String? ??
          userData?['name'] as String? ??
          '',
      'email': userData?['email'] as String? ?? '',
      'photo_url': userData?['photoUrl'] as String?,
      'role': 'owner',
      'permissions': const <String>[],
      'active': true,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<QrPaymentConfig> getQrConfig() async {
    final doc = await firestore
        .collection('admin_settings')
        .doc('qr_payment')
        .get();
    final data = doc.data();
    return QrPaymentConfig(
      qrUrl: data?['qr_url'] as String?,
      instructions: data?['instructions'] as String?,
    );
  }

  Future<void> saveQrConfig({String? qrImagePath, String? instructions}) async {
    final update = <String, dynamic>{
      'updated_at': FieldValue.serverTimestamp(),
    };
    if (instructions != null) update['instructions'] = instructions;
    if (qrImagePath != null) {
      final upload = await cloudinary.uploadImage(
        qrImagePath,
        folder: 'admin_qr',
      );
      update['qr_url'] = upload.secureUrl;
      update['qr_public_id'] = upload.publicId;
    }
    await firestore
        .collection('admin_settings')
        .doc('qr_payment')
        .set(update, SetOptions(merge: true));
  }

  // ── Activity logs + notifications ────────────────────────────────────────────
  Future<List<ActivityLog>> getActivityLogs() async {
    final snap = await firestore
        .collection('activity_logs')
        .orderBy('created_at', descending: true)
        .limit(200)
        .get();
    return snap.docs.map((doc) {
      final data = doc.data();
      return ActivityLog(
        id: doc.id,
        actorUid: data['actor_uid'] as String? ?? '',
        actorName: data['actor_name'] as String?,
        action: data['action'] as String? ?? '',
        targetType: data['target_type'] as String? ?? '',
        targetId: data['target_id'] as String?,
        targetLabel: data['target_label'] as String?,
        metadata: _toStringMap(data['metadata']),
        createdAt: _toDate(data['created_at']) ?? DateTime(2020),
      );
    }).toList();
  }

  Future<List<AdminNotification>> getNotifications() async {
    final snap = await firestore
        .collection('notifications')
        .orderBy('created_at', descending: true)
        .limit(100)
        .get();
    return snap.docs.map((doc) {
      final data = doc.data();
      return AdminNotification(
        id: doc.id,
        type: data['type'] as String? ?? '',
        title: data['title'] as String? ?? '',
        body: data['body'] as String? ?? '',
        recipientBusinessId: data['recipient_business_id'] as String?,
        read: data['read'] as bool? ?? false,
        createdAt: _toDate(data['created_at']) ?? DateTime(2020),
      );
    }).toList();
  }

  Future<void> _log({
    required String action,
    required String targetType,
    String? targetId,
    String? targetLabel,
    Map<String, dynamic>? metadata,
  }) async {
    final actor = auth.currentUser;
    await firestore.collection('activity_logs').add({
      'actor_uid': actor?.uid ?? '',
      'actor_name': actor?.displayName ?? actor?.email,
      'action': action,
      'target_type': targetType,
      'target_id': targetId,
      'target_label': targetLabel,
      'metadata': metadata,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _notify({
    required String type,
    required String title,
    required String body,
    String? recipientBusinessId,
  }) async {
    await firestore.collection('notifications').add({
      'type': type,
      'title': title,
      'body': body,
      'recipient_business_id': recipientBusinessId,
      'read': false,
      'created_at': FieldValue.serverTimestamp(),
    });
  }
}
