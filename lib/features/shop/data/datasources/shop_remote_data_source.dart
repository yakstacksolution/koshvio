import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/shop_model.dart';

abstract class ShopRemoteDataSource {
  Future<ShopModel> createShop({
    required String name,
    required String category,
    required String shopType,
    required String address,
    required String registrationNumber,
    String? logoUrl,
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

  ShopRemoteDataSourceImpl({required this.auth, required this.firestore});

  @override
  Future<ShopModel> createShop({
    required String name,
    required String category,
    required String shopType,
    required String address,
    required String registrationNumber,
    String? logoUrl,
  }) async {
    try {
      final user = auth.currentUser;
      final userId = user?.uid;
      if (userId == null) {
        throw Exception('Please log in to create a shop');
      }

      final batch = firestore.batch();

      // 1) Business that owns this shop (one business per shop for now).
      final businessRef = firestore.collection('businesses').doc();
      batch.set(businessRef, {
        'name': name,
        'logo_url': logoUrl,
        'owner_id': userId,
        'created_by': userId,
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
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

      // 3) The shop, stamped with its business id.
      final shopRef = firestore.collection('shops').doc();
      final now = DateTime.now();
      final shopModel = ShopModel(
        id: shopRef.id,
        businessId: businessRef.id,
        name: name,
        category: category,
        shopType: shopType,
        address: address,
        registrationNumber: registrationNumber,
        logoUrl: logoUrl,
        userId: userId,
        createdAt: now,
      );
      batch.set(shopRef, shopModel.toFirestore());

      // 4) Seed system units for this shop.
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
          'shop_id': shopRef.id,
          'name': unit[0],
          'short_name': unit[1],
          'is_system': true,
          'active': true,
          'created_by': userId,
          'created_at': FieldValue.serverTimestamp(),
          'updated_at': FieldValue.serverTimestamp(),
        });
      }

      // 5) Default inventory settings (doc id == shop id).
      final settingsRef = firestore
          .collection('inventory_settings')
          .doc(shopRef.id);
      batch.set(settingsRef, {
        'business_id': businessRef.id,
        'shop_id': shopRef.id,
        'allow_negative_stock': false,
        'expiry_alert_days': 7,
        'sku_prefix': '',
        'auto_sku': true,
        'default_valuation_method': 'weighted_average',
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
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

      final querySnapshot = await firestore
          .collection('shops')
          .where('user_id', isEqualTo: userId)
          .get();

      var shops = querySnapshot.docs
          .map((doc) => ShopModel.fromFirestore(doc.data(), doc.id))
          .toList();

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
        shops = refreshed.docs
            .map((doc) => ShopModel.fromFirestore(doc.data(), doc.id))
            .toList();
      }

      // Sort newest first (client-side to avoid a composite index).
      shops.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return shops;
    } catch (e) {
      throw Exception('Failed to fetch user shops: $e');
    }
  }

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

      return ShopModel.fromFirestore(doc.data()!, doc.id);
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
}
