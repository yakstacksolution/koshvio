import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Thin wrapper over `connectivity_plus` that reports whether the device has a
/// network interface up. It reflects *interface* connectivity, not guaranteed
/// internet reachability — enough to drive the offline/sync UI. Firestore
/// itself is the source of truth for whether writes have actually flushed.
class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _isOnline(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  /// Emits `true` when at least one network interface is available.
  Stream<bool> get onlineStatus =>
      _connectivity.onConnectivityChanged.map(_isOnline);

  /// One-shot current online state.
  Future<bool> get isOnline async =>
      _isOnline(await _connectivity.checkConnectivity());
}
