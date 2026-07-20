import 'package:cloud_firestore/cloud_firestore.dart';

/// Request for a single page of a Firestore-backed list.
class PageQuery {
  /// How many documents to fetch for this page.
  final int limit;

  /// The last document of the previous page. `null` fetches the first page.
  final DocumentSnapshot? startAfter;

  const PageQuery({this.limit = 20, this.startAfter});
}

/// The result of loading one page: the items plus the cursor and whether more
/// pages likely exist. The cursor is an opaque Firestore [DocumentSnapshot]
/// that callers hand back via [PageQuery.startAfter] to load the next page.
class PageResult<T> {
  final List<T> items;
  final DocumentSnapshot? cursor;
  final bool hasMore;

  const PageResult({required this.items, this.cursor, this.hasMore = false});

  /// Maps the items while carrying the cursor/hasMore through unchanged — used
  /// by repositories to convert a page of models into a page of entities.
  PageResult<R> map<R>(R Function(T item) convert) => PageResult<R>(
    items: items.map(convert).toList(),
    cursor: cursor,
    hasMore: hasMore,
  );
}
