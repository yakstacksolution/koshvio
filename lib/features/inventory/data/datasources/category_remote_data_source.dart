import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/clock.dart';
import '../models/category_model.dart';

abstract class CategoryRemoteDataSource {
  Future<List<CategoryModel>> getCategories(String shopId);
  Future<CategoryModel> addCategory({
    required String businessId,
    required String shopId,
    required String name,
  });
  Future<void> updateCategory(String categoryId, Map<String, dynamic> data);
  Future<void> deleteCategory(String categoryId);
}

class CategoryRemoteDataSourceImpl implements CategoryRemoteDataSource {
  final FirebaseFirestore firestore;

  CategoryRemoteDataSourceImpl({required this.firestore});

  CollectionReference<Map<String, dynamic>> get _col =>
      firestore.collection('categories');

  @override
  Future<List<CategoryModel>> getCategories(String shopId) async {
    final snap = await _col.where('shop_id', isEqualTo: shopId).get();
    final cats = snap.docs
        .map((d) => CategoryModel.fromFirestore(d.data(), d.id))
        .toList();
    cats.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return cats;
  }

  @override
  Future<CategoryModel> addCategory({
    required String businessId,
    required String shopId,
    required String name,
  }) async {
    // Prevent duplicate category names within the same shop.
    final existing = await _col
        .where('shop_id', isEqualTo: shopId)
        .where('name_lower', isEqualTo: name.toLowerCase())
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw Exception('A category with this name already exists');
    }

    final ref = _col.doc();
    final model = CategoryModel(
      id: ref.id,
      businessId: businessId,
      shopId: shopId,
      name: name,
    );
    final createdTs = nowTs();
    unawaited(
      ref.set({
        ...model.toFirestore(),
        'created_at': createdTs,
        'updated_at': createdTs,
        'synced_at': FieldValue.serverTimestamp(),
      }),
    );
    return model;
  }

  @override
  Future<void> updateCategory(
    String categoryId,
    Map<String, dynamic> data,
  ) async {
    final patch = {...data, 'updated_at': nowTs()};
    if (data.containsKey('name')) {
      patch['name_lower'] = (data['name'] as String).toLowerCase();
    }
    unawaited(_col.doc(categoryId).update(patch));
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    final doc = await _col.doc(categoryId).get();
    if (((doc.data()?['product_count'] as num?)?.toInt() ?? 0) > 0) {
      throw Exception('Cannot delete a category that still has products');
    }
    unawaited(_col.doc(categoryId).delete());
  }
}
