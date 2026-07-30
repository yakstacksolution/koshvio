import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/services/cloudinary_service.dart';
import '../../domain/entities/shop_entity.dart';
import '../../../admin/domain/entities/subscription_plan.dart';
import '../models/shop_model.dart';

abstract class ShopRemoteDataSource {
  Future<ShopModel> createShop({
    required String name,
    required String category,
    required String shopType,
    required String address,
    String phone = '',
    String registrationNumber = '',
    String panVatNumber = '',
    String? logoUrl,
    required String registrationProofPath,
    required SubscriptionPlan plan,
  });

  Future<ShopRegistrationConfig> getRegistrationConfig();
  Future<List<SubscriptionPlan>> getRegistrationPlans();
  Future<void> submitSubscriptionRenewal({
    required ShopEntity shop,
    required String proofPath,
    required SubscriptionPlan plan,
  });

  Future<List<ShopModel>> getUserShops();

  Future<ShopModel> getShopById(String shopId);

  Future<void> updateShop({
    required String shopId,
    required Map<String, dynamic> data,
  });

  Future<void> deleteShop(String shopId);

  Future<void> setActiveShop(String shopId);

  Future<String?> getActiveShopId();
}

class ShopRemoteDataSourceImpl implements ShopRemoteDataSource {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final CloudinaryService cloudinary;

  ShopRemoteDataSourceImpl({
    required this.auth,
    required this.firestore,
    required this.cloudinary,
  });

  @override
  Future<ShopRegistrationConfig> getRegistrationConfig() async {
    final doc = await firestore
        .collection('admin_settings')
        .doc('qr_payment')
        .get();
    final data = doc.data();
    return ShopRegistrationConfig(
      qrUrl: data?['qr_url'] as String?,
      instructions: data?['instructions'] as String?,
    );
  }

  @override
  Future<List<SubscriptionPlan>> getRegistrationPlans() async {
    final snapshot = await firestore.collection('subscription_plans').get();
    final plans =
        snapshot.docs
            .map((doc) {
              final data = doc.data();
              final hasUnit = data['duration_unit'] != null;
              return SubscriptionPlan(
                id: doc.id,
                label: data['label'] as String? ?? 'Subscription',
                durationValue: hasUnit
                    ? (data['duration_value'] as num?)?.toInt() ?? 1
                    : (data['duration_months'] as num?)?.toInt() ?? 1,
                durationUnit: hasUnit
                    ? planDurationUnitFromString(
                        data['duration_unit'] as String?,
                      )
                    : PlanDurationUnit.month,
                price: (data['price'] as num?)?.toDouble() ?? 0,
                currency: data['currency'] as String? ?? 'Rs.',
                active: data['active'] as bool? ?? true,
                sortOrder: (data['sort_order'] as num?)?.toInt() ?? 0,
              );
            })
            .where((plan) => plan.active)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return plans;
  }

  @override
  Future<ShopModel> createShop({
    required String name,
    required String category,
    required String shopType,
    required String address,
    String phone = '',
    String registrationNumber = '',
    String panVatNumber = '',
    String? logoUrl,
    required String registrationProofPath,
    required SubscriptionPlan plan,
  }) async {
    try {
      final user = auth.currentUser;
      final userId = user?.uid;
      if (userId == null) {
        throw Exception('Please log in to create a shop');
      }

      final proof = await cloudinary.uploadImage(
        registrationProofPath,
        folder: 'shop_registration_proofs/$userId',
      );
      final batch = firestore.batch();

      // 1) Business that owns this shop (one business per shop for now).
      final businessRef = firestore.collection('businesses').doc();
      final shopRef = firestore.collection('shops').doc();
      final paymentRef = firestore.collection('subscription_payments').doc();
      batch.set(businessRef, {
        'name': name,
        'logo_url': logoUrl,
        'owner_id': userId,
        'created_by': userId,
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
        'subscription': {
          'plan_id': plan.id,
          'plan_label': plan.label,
          'duration_months': plan.durationMonths,
          'duration_value': plan.durationValue,
          'duration_unit': planDurationUnitToString(plan.durationUnit),
          'amount': plan.price,
          'status': 'pending',
          'last_payment_id': paymentRef.id,
        },
      });

      // 2) Owner membership document.
      final memberRef = businessRef.collection('members').doc(userId);
      batch.set(memberRef, {
        'uid': userId,
        'name': user?.displayName ?? '',
        'email': user?.email ?? '',
        'role': 'owner',
        'active': true,
        'created_at': FieldValue.serverTimestamp(),
      });

      // Mirror the owner membership under the user so shop resolution at login
      // uses the same path for owners and staff.
      final ownerMirrorRef = firestore
          .collection('users')
          .doc(userId)
          .collection('business_memberships')
          .doc(businessRef.id);
      batch.set(ownerMirrorRef, {
        'business_id': businessRef.id,
        'uid': userId,
        'role': 'owner',
        'permissions': <String>[],
        'active': true,
        'updated_at': FieldValue.serverTimestamp(),
      });

      // 3) The shop, stamped with its business id.
      final now = DateTime.now();
      final shopModel = ShopModel(
        id: shopRef.id,
        businessId: businessRef.id,
        name: name,
        category: category,
        shopType: shopType,
        address: address,
        phone: phone,
        registrationNumber: registrationNumber,
        panVatNumber: panVatNumber,
        logoUrl: logoUrl,
        userId: userId,
        createdAt: now,
        status: 'pending',
        registrationProofUrl: proof.secureUrl,
      );
      batch.set(shopRef, shopModel.toFirestore());

      batch.set(paymentRef, {
        'business_id': businessRef.id,
        'shop_id': shopRef.id,
        'type': 'shop_registration',
        'plan_id': plan.id,
        'plan_label': plan.label,
        'duration_months': plan.durationMonths,
        'duration_value': plan.durationValue,
        'duration_unit': planDurationUnitToString(plan.durationUnit),
        'amount': plan.price,
        'proof_url': proof.secureUrl,
        'proof_public_id': proof.publicId,
        'status': 'pending',
        'submitted_by': userId,
        'submitted_at': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      return shopModel;
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<List<ShopModel>> getUserShops() async {
    try {
      final userId = auth.currentUser?.uid;
      if (userId == null) throw Exception('User not authenticated');

      final ownedShopsSnap = await firestore
          .collection('shops')
          .where('user_id', isEqualTo: userId)
          .get();

      final memberByBusiness = <String, Map<String, dynamic>>{};
      try {
        final mirrorSnap = await firestore
            .collection('users')
            .doc(userId)
            .collection('business_memberships')
            .get();
        for (final doc in mirrorSnap.docs) {
          final data = doc.data();
          if (data['active'] == false) continue;
          final businessId = data['business_id'] as String? ?? doc.id;
          if (businessId.isEmpty) continue;
          memberByBusiness[businessId] = {
            ...data,
            'uid': data['uid'] ?? userId,
          };
        }
      } catch (e) {
        // Fall back to collection-group lookup below. Surface the reason so a
        // rules/permission gap does not silently hide a member's shops.
        debugPrint('getUserShops: business_memberships read failed: $e');
      }
      if (memberByBusiness.isEmpty) {
        try {
          final memberSnap = await firestore
              .collectionGroup('members')
              .where('uid', isEqualTo: userId)
              .get();

          for (final doc in memberSnap.docs) {
            final data = doc.data();
            if (data['active'] == false) continue;
            final businessId = doc.reference.parent.parent?.id;
            if (businessId == null || businessId.isEmpty) continue;
            memberByBusiness[businessId] = {
              ...data,
              'uid': data['uid'] ?? userId,
            };
            await _ensureUserMembershipMirror(
              userId: userId,
              businessId: businessId,
              member: memberByBusiness[businessId]!,
            );
          }
        } catch (e) {
          // A missing collection-group index or a legacy rules edge should not
          // hide shops owned by the signed-in account. Log it so the cause (most
          // often a missing `members.uid` collection-group index) is diagnosable
          // instead of showing "No shops yet".
          debugPrint(
            'getUserShops: collectionGroup(members) lookup failed: $e',
          );
        }
      }

      final ownedBusinessIds = ownedShopsSnap.docs
          .map((doc) => doc.data()['business_id'] as String? ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
      await _ensureOwnedBusinessMemberships(
        businessIds: ownedBusinessIds,
        userId: userId,
      );
      final businessIds = {...ownedBusinessIds, ...memberByBusiness.keys};
      final businesses = await _getBusinessesById(businessIds);

      var shops = ownedShopsSnap.docs.map((doc) {
        final data = doc.data();
        final businessId = data['business_id'] as String? ?? '';
        return ShopModel.fromFirestore(
          data,
          doc.id,
          business: businesses[businessId],
          member: memberByBusiness[businessId] ?? _ownerMemberData(userId),
        );
      }).toList();

      final memberBusinessIds = memberByBusiness.keys
          .where((id) => !ownedBusinessIds.contains(id))
          .toSet();
      if (memberBusinessIds.isNotEmpty) {
        final memberShopDocs = await _getShopsByBusinessIds(memberBusinessIds);
        shops = [
          ...shops,
          ...memberShopDocs.map((doc) {
            final data = doc.data();
            final businessId = data['business_id'] as String? ?? '';
            return ShopModel.fromFirestore(
              data,
              doc.id,
              business: businesses[businessId],
              member: memberByBusiness[businessId],
            );
          }),
        ];
      }

      // One-time upgrade: shops created before the business/roles layer have
      // no business_id. Give each a business, owner membership, and seeded
      // units + settings so inventory & members work for them too.
      final needsUpgrade = shops.where((s) => s.businessId.isEmpty).toList();
      if (needsUpgrade.isNotEmpty) {
        for (final shop in needsUpgrade) {
          await _backfillBusiness(shop, userId);
        }
        // Re-read so the returned models carry their new business_id.
        final refreshed = await firestore
            .collection('shops')
            .where('user_id', isEqualTo: userId)
            .get();
        final refreshedBusinessIds = refreshed.docs
            .map((doc) => doc.data()['business_id'] as String? ?? '')
            .where((id) => id.isNotEmpty)
            .toSet();
        final refreshedBusinesses = await _getBusinessesById(
          refreshedBusinessIds,
        );
        shops = refreshed.docs.map((doc) {
          final data = doc.data();
          final businessId = data['business_id'] as String? ?? '';
          return ShopModel.fromFirestore(
            data,
            doc.id,
            business: refreshedBusinesses[businessId],
            member: _ownerMemberData(userId),
          );
        }).toList();
      }

      final unique = <String, ShopModel>{
        for (final shop in shops) shop.id: shop,
      };
      // Sort newest first (client-side to avoid a composite index).
      final result = unique.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return result;
    } catch (e) {
      throw Exception('Failed to fetch user shops: $e');
    }
  }

  Future<Map<String, Map<String, dynamic>>> _getBusinessesById(
    Set<String> businessIds,
  ) async {
    final businesses = <String, Map<String, dynamic>>{};
    for (final id in businessIds) {
      try {
        final doc = await firestore.collection('businesses').doc(id).get();
        final data = doc.data();
        if (data != null) businesses[id] = data;
      } catch (_) {
        // Older shops can have a business_id before the owner member document
        // exists, which makes the business unreadable by rules. Keep the shop
        // visible and let owner/member defaults preserve access.
      }
    }
    return businesses;
  }

  Future<void> _ensureOwnedBusinessMemberships({
    required Set<String> businessIds,
    required String userId,
  }) async {
    if (businessIds.isEmpty) return;

    final user = auth.currentUser;
    for (final businessId in businessIds) {
      try {
        await firestore
            .collection('businesses')
            .doc(businessId)
            .collection('members')
            .doc(userId)
            .set({
              'uid': userId,
              'name': user?.displayName ?? '',
              'email': user?.email ?? '',
              'role': 'owner',
              'active': true,
              'updated_at': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      } catch (_) {
        // If the membership already exists but is not writable by this user,
        // keep loading the owned shop with owner defaults.
      }
    }
  }

  Future<void> _ensureUserMembershipMirror({
    required String userId,
    required String businessId,
    required Map<String, dynamic> member,
  }) async {
    try {
      await firestore
          .collection('users')
          .doc(userId)
          .collection('business_memberships')
          .doc(businessId)
          .set({
            'business_id': businessId,
            'uid': userId,
            'role': member['role'] as String? ?? 'staff',
            'permissions': member['permissions'] as List<dynamic>? ?? [],
            'active': member['active'] as bool? ?? true,
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (_) {
      // The collection-group result already contains the permission payload,
      // so mirror repair is nice-to-have for this load.
    }
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
  _getShopsByBusinessIds(Set<String> businessIds) async {
    final docs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    final ids = businessIds.toList();
    for (var start = 0; start < ids.length; start += 10) {
      final end = (start + 10).clamp(0, ids.length);
      final chunk = ids.sublist(start, end);
      try {
        final snap = await firestore
            .collection('shops')
            .where('business_id', whereIn: chunk)
            .get();
        docs.addAll(snap.docs);
      } catch (_) {
        // Owned shops are already loaded. If member-shop lookup cannot run,
        // keep the owner flow working and return the shops we do have.
      }
    }
    return docs;
  }

  Map<String, dynamic> _ownerMemberData(String userId) => {
    'uid': userId,
    'role': 'owner',
    'active': true,
  };

  /// Creates the business/owner/units/settings for a legacy shop that predates
  /// the business layer, then stamps its business_id.
  Future<void> _backfillBusiness(ShopModel shop, String userId) async {
    final user = auth.currentUser;
    final batch = firestore.batch();

    final businessRef = firestore.collection('businesses').doc();
    batch.set(businessRef, {
      'name': shop.name,
      'owner_id': userId,
      'created_by': userId,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });

    final memberRef = businessRef.collection('members').doc(userId);
    batch.set(memberRef, {
      'uid': userId,
      'name': user?.displayName ?? '',
      'email': user?.email ?? '',
      'role': 'owner',
      'active': true,
      'created_at': FieldValue.serverTimestamp(),
    });

    batch.update(firestore.collection('shops').doc(shop.id), {
      'business_id': businessRef.id,
      'updated_at': FieldValue.serverTimestamp(),
    });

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
        'business_id': businessRef.id,
        'shop_id': shop.id,
        'name': unit[0],
        'short_name': unit[1],
        'is_system': true,
        'active': true,
        'created_by': userId,
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
    }

    final settingsRef = firestore.collection('inventory_settings').doc(shop.id);
    batch.set(settingsRef, {
      'business_id': businessRef.id,
      'shop_id': shop.id,
      'allow_negative_stock': false,
      'expiry_alert_days': 7,
      'sku_prefix': '',
      'auto_sku': true,
      'default_valuation_method': 'weighted_average',
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  @override
  Future<ShopModel> getShopById(String shopId) async {
    try {
      final doc = await firestore.collection('shops').doc(shopId).get();

      if (!doc.exists) throw Exception('Shop not found');

      final data = doc.data()!;
      Map<String, dynamic>? business;
      final businessId = data['business_id'] as String? ?? '';
      if (businessId.isNotEmpty) {
        try {
          final businessDoc = await firestore
              .collection('businesses')
              .doc(businessId)
              .get();
          business = businessDoc.data();
        } catch (_) {
          business = null;
        }
      }

      return ShopModel.fromFirestore(data, doc.id, business: business);
    } catch (e) {
      throw Exception('Failed to fetch shop: $e');
    }
  }

  @override
  Future<void> updateShop({
    required String shopId,
    required Map<String, dynamic> data,
  }) async {
    try {
      data['updated_at'] = DateTime.now();
      await firestore.collection('shops').doc(shopId).update(data);
    } catch (e) {
      throw Exception('Failed to update shop: $e');
    }
  }

  @override
  Future<void> deleteShop(String shopId) async {
    try {
      await firestore.collection('shops').doc(shopId).delete();
    } catch (e) {
      throw Exception('Failed to delete shop: $e');
    }
  }

  @override
  Future<void> setActiveShop(String shopId) async {
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');

    await firestore.collection('users').doc(userId).set({
      'active_shop_id': shopId,
    }, SetOptions(merge: true));
  }

  @override
  Future<String?> getActiveShopId() async {
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');

    final doc = await firestore.collection('users').doc(userId).get();
    return doc.data()?['active_shop_id'] as String?;
  }

  @override
  Future<void> submitSubscriptionRenewal({
    required ShopEntity shop,
    required String proofPath,
    required SubscriptionPlan plan,
  }) async {
    final user = auth.currentUser;
    final userId = user?.uid;
    if (userId == null) throw Exception('Please log in first');
    if (shop.businessId.isEmpty) {
      throw Exception('Shop subscription cannot be renewed yet');
    }

    final existingPending = await firestore
        .collection('subscription_payments')
        .where('business_id', isEqualTo: shop.businessId)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (existingPending.docs.isNotEmpty) {
      throw Exception('A subscription payment is already pending review');
    }

    final proof = await cloudinary.uploadImage(
      proofPath,
      folder: 'subscription_renewal_proofs/$userId',
    );
    final paymentRef = firestore.collection('subscription_payments').doc();
    final businessRef = firestore.collection('businesses').doc(shop.businessId);
    final batch = firestore.batch();

    batch.set(paymentRef, {
      'business_id': shop.businessId,
      'shop_id': shop.id,
      'type': 'subscription_renewal',
      'plan_id': plan.id,
      'plan_label': plan.label,
      'duration_months': plan.durationMonths,
      'duration_value': plan.durationValue,
      'duration_unit': planDurationUnitToString(plan.durationUnit),
      'amount': plan.price,
      'proof_url': proof.secureUrl,
      'proof_public_id': proof.publicId,
      'status': 'pending',
      'submitted_by': userId,
      'submitted_at': FieldValue.serverTimestamp(),
    });
    // Preserve the current expiry while the renewal is under review.
    batch.update(businessRef, {
      'subscription.plan_id': plan.id,
      'subscription.plan_label': plan.label,
      'subscription.duration_months': plan.durationMonths,
      'subscription.duration_value': plan.durationValue,
      'subscription.duration_unit': planDurationUnitToString(plan.durationUnit),
      'subscription.amount': plan.price,
      'subscription.status': 'pending',
      'subscription.last_payment_id': paymentRef.id,
      'updated_at': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }
}
