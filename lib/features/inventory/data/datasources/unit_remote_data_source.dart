import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/clock.dart';
import '../models/unit_model.dart';

abstract class UnitRemoteDataSource {
  Future<List<UnitModel>> getUnits(String shopId);
  Future<UnitModel> addUnit({
    required String businessId,
    required String shopId,
    required String name,
    required String shortName,
  });
  Future<void> updateUnit(String unitId, Map<String, dynamic> data);
  Future<void> deleteUnit(String unitId);
}

class UnitRemoteDataSourceImpl implements UnitRemoteDataSource {
  final FirebaseFirestore firestore;

  UnitRemoteDataSourceImpl({required this.firestore});

  CollectionReference<Map<String, dynamic>> get _col =>
      firestore.collection('units');

  @override
  Future<List<UnitModel>> getUnits(String shopId) async {
    final snap = await _col.where('shop_id', isEqualTo: shopId).get();
    final units = snap.docs
        .map((d) => UnitModel.fromFirestore(d.data(), d.id))
        .toList();
    units.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return units;
  }

  @override
  Future<UnitModel> addUnit({
    required String businessId,
    required String shopId,
    required String name,
    required String shortName,
  }) async {
    final ref = _col.doc();
    final model = UnitModel(
      id: ref.id,
      businessId: businessId,
      shopId: shopId,
      name: name,
      shortName: shortName,
      isSystem: false,
      active: true,
    );
    final createdTs = nowTs();
    // Not awaited: offline the write queues and the cache updates immediately.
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
  Future<void> updateUnit(String unitId, Map<String, dynamic> data) async {
    unawaited(_col.doc(unitId).update({...data, 'updated_at': nowTs()}));
  }

  @override
  Future<void> deleteUnit(String unitId) async {
    final doc = await _col.doc(unitId).get();
    if ((doc.data()?['is_system'] as bool? ?? false)) {
      throw Exception('System units cannot be deleted');
    }
    unawaited(_col.doc(unitId).delete());
  }
}
