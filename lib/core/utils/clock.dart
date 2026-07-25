import 'package:cloud_firestore/cloud_firestore.dart';

/// A client-side timestamp for Firestore writes.
///
/// Offline-first: we deliberately use a client clock instead of
/// [FieldValue.serverTimestamp], which resolves to `null` in the local cache
/// until a write reaches the server. A null `created_at` breaks
/// `orderBy('created_at')` and any date logic while the device is offline, so
/// every shopkeeper write stamps a real value immediately with this helper.
///
/// Pair it with a separate server-stamped field (e.g. `synced_at`) when you
/// need a "confirmed by server" marker — that field staying null is the signal
/// that a document has not yet synced.
Timestamp nowTs() => Timestamp.now();
