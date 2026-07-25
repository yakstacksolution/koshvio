// Private fields are assigned from named params via the initializer list;
// they cannot be named initializing formals (named params can't be private).
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'connectivity_service.dart';

/// App-wide connectivity + sync status for offline-first UX.
///
/// - [online]: a network interface is available.
/// - [syncing]: we are online and Firestore still has writes queued locally
///   that have not been acknowledged by the server yet.
///
/// `pendingSync` is the user-facing "not everything is saved to the cloud yet"
/// signal (offline with local changes, or actively flushing on reconnect).
class SyncState extends Equatable {
  const SyncState({required this.online, required this.syncing});

  final bool online;
  final bool syncing;

  const SyncState.initial() : online = true, syncing = false;

  bool get pendingSync => !online || syncing;

  SyncState copyWith({bool? online, bool? syncing}) => SyncState(
    online: online ?? this.online,
    syncing: syncing ?? this.syncing,
  );

  @override
  List<Object?> get props => [online, syncing];
}

class SyncCubit extends Cubit<SyncState> {
  SyncCubit({
    required ConnectivityService connectivity,
    required FirebaseFirestore firestore,
  }) : _connectivity = connectivity,
       _firestore = firestore,
       super(const SyncState.initial()) {
    _init();
  }

  final ConnectivityService _connectivity;
  final FirebaseFirestore _firestore;
  StreamSubscription<bool>? _sub;

  Future<void> _init() async {
    final online = await _connectivity.isOnline;
    if (!isClosed) emit(state.copyWith(online: online));
    if (online) _watchPendingWrites();

    _sub = _connectivity.onlineStatus.listen((online) {
      if (isClosed) return;
      final wasOnline = state.online;
      emit(state.copyWith(online: online, syncing: false));
      // Just reconnected → flush queued writes and reflect progress.
      if (online && !wasOnline) _watchPendingWrites();
    });
  }

  /// Reflects "Syncing…" while Firestore drains its local write queue.
  /// [waitForPendingWrites] completes once every queued write is acknowledged
  /// (or immediately when the queue is empty).
  Future<void> _watchPendingWrites() async {
    if (isClosed) return;
    emit(state.copyWith(syncing: true));
    try {
      await _firestore.waitForPendingWrites();
    } catch (_) {
      // Ignore — a subsequent connectivity change will re-evaluate.
    }
    if (!isClosed) emit(state.copyWith(syncing: false));
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
