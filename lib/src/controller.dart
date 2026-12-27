import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'formatting.dart';
import 'grouping.dart';
import 'models.dart';

/// Fetches one page. Throw to show the error state.
typedef TransactionPageLoader = Future<TransactionPage> Function(
  TransactionPageRequest request,
);

/// What the list is doing right now.
enum TransactionListPhase {
  /// Nothing has been asked for yet.
  idle,

  /// Loading a first page with nothing to show meanwhile.
  loading,

  /// Reloading the first page while the old rows stay on screen.
  refreshing,

  /// Loading the next page.
  loadingMore,

  /// Settled, successfully.
  ready,

  /// The last request failed. See [TransactionListController.error].
  failed,
}

/// Loads pages and holds the search text, the filter and the results.
///
/// Dispose it when you're done, as with any [ChangeNotifier].
class TransactionListController extends ChangeNotifier {
  TransactionListController({
    required this.loader,
    this.pageSize = 20,
    this.searchDebounce = const Duration(milliseconds: 350),
    this._filter = const TransactionFilter(),
  }) : assert(pageSize > 0);

  /// Pages, searches and filters a list you already have in memory.
  factory TransactionListController.fromList(
    List<TransactionItem> items, {
    int pageSize = 20,
    Duration searchDebounce = const Duration(milliseconds: 150),
    TransactionFilter filter = const TransactionFilter(),
  }) {
    final sorted = [
      for (final group in groupTransactionsByDay(items)) ...group.items,
    ];
    return TransactionListController(
      pageSize: pageSize,
      searchDebounce: searchDebounce,
      filter: filter,
      loader: (request) async {
        final matches = sorted
            .where(
              (item) =>
                  request.filter.matches(item) &&
                  matchesSearch(item, request.search),
            )
            .toList();
        final start = int.parse(request.cursor ?? '0');
        final end = math.min(start + request.pageSize, matches.length);
        return TransactionPage(
          items: matches.sublist(start, end),
          nextCursor: end < matches.length ? '$end' : null,
        );
      },
    );
  }

  final TransactionPageLoader loader;
  final int pageSize;

  /// How long to wait after the last keystroke before searching.
  final Duration searchDebounce;

  /// Empty pages to skip in a row before giving up on finding a match.
  static const _maxEmptyPages = 10;

  final Map<String, TransactionItem> _items = {};
  List<TransactionDayGroup> _groups = const [];
  TransactionListPhase _phase = TransactionListPhase.idle;
  TransactionFilter _filter;
  String _search = '';
  String? _nextCursor;
  Object? _error;
  bool _failedLoadingMore = false;
  Timer? _debounce;
  bool _disposed = false;

  // Goes up with every reload, so answers to older requests can be ignored.
  int _generation = 0;

  TransactionListPhase get phase => _phase;
  TransactionFilter get filter => _filter;
  String get search => _search;

  /// Loaded transactions by day, newest first.
  List<TransactionDayGroup> get groups => _groups;
  int get itemCount => _items.length;
  bool get isEmpty => _items.isEmpty;
  bool get hasMore => _nextCursor != null;

  /// What the loader threw, while [phase] is [TransactionListPhase.failed].
  Object? get error => _error;

  /// Whether the failed request was for a further page, not the first one.
  bool get failedLoadingMore => _failedLoadingMore;

  /// Whether a search or a filter is narrowing the list.
  bool get isNarrowed => _search.isNotEmpty || !_filter.isEmpty;

  /// Loads the first page, if nothing has been loaded yet.
  Future<void> start() async {
    if (_phase == TransactionListPhase.idle) await _reload(keepItems: false);
  }

  /// Loads the first page again, keeping the current rows until it arrives.
  Future<void> refresh() => _reload(keepItems: true);

  /// Loads the next page. Does nothing if there isn't one, or if busy.
  ///
  /// After a failure it also does nothing: call [retry], so that a list
  /// resting at its end doesn't hammer a server that is down.
  Future<void> loadMore() async {
    if (_phase != TransactionListPhase.ready || !hasMore) return;
    await _loadNext();
  }

  /// Repeats the request that failed.
  Future<void> retry() async {
    if (_phase != TransactionListPhase.failed) return;
    await (_failedLoadingMore ? _loadNext() : _reload(keepItems: true));
  }

  /// Searches once typing pauses for [searchDebounce].
  void setSearch(String value) {
    final search = value.trim();
    _debounce?.cancel();
    if (search == _search) return;
    _debounce = Timer(searchDebounce, () {
      _search = search;
      _reload(keepItems: false);
    });
  }

  /// Applies [filter] and reloads, unless it is already applied.
  void setFilter(TransactionFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    _reload(keepItems: false);
  }

  /// Clears the search and the filter together, with a single reload.
  void clearSearchAndFilter() {
    _debounce?.cancel();
    if (!isNarrowed) return;
    _search = '';
    _filter = const TransactionFilter();
    _reload(keepItems: false);
  }

  /// Adds a transaction, or replaces the one with the same id.
  ///
  /// For live updates, such as a push message saying a payment has settled.
  /// It is left out if it doesn't match the current search and filter.
  void upsert(TransactionItem item) {
    if (_filter.matches(item) && matchesSearch(item, _search)) {
      _items[item.id] = item;
    } else {
      _items.remove(item.id);
    }
    _regroup();
    notifyListeners();
  }

  Future<void> _reload({required bool keepItems}) async {
    final generation = ++_generation;
    if (!keepItems) {
      _items.clear();
      _nextCursor = null;
      _regroup();
    }
    _setPhase(
      _items.isEmpty
          ? TransactionListPhase.loading
          : TransactionListPhase.refreshing,
    );
    await _fetch(generation, cursor: null, replace: true);
  }

  Future<void> _loadNext() async {
    _setPhase(TransactionListPhase.loadingMore);
    await _fetch(_generation, cursor: _nextCursor, replace: false);
  }

  Future<void> _fetch(
    int generation, {
    required String? cursor,
    required bool replace,
  }) async {
    try {
      var next = cursor;
      final fresh = <TransactionItem>[];
      // A server that filters after paging can send empty pages midway.
      for (var i = 0; i < _maxEmptyPages; i++) {
        final page = await loader(
          TransactionPageRequest(
            cursor: next,
            pageSize: pageSize,
            search: _search,
            filter: _filter,
          ),
        );
        if (_disposed || generation != _generation) return;
        next = page.nextCursor;
        fresh.addAll(
          page.items.where((item) => replace || !_items.containsKey(item.id)),
        );
        if (fresh.isNotEmpty || next == null) break;
      }
      // Still nothing after that many pages: stop, rather than loop forever.
      _nextCursor = fresh.isEmpty ? null : next;

      if (replace) _items.clear();
      for (final item in fresh) {
        _items[item.id] = item;
      }
      _regroup();
      _setPhase(TransactionListPhase.ready);
    } catch (error) {
      if (_disposed || generation != _generation) return;
      _failedLoadingMore = !replace;
      _setPhase(TransactionListPhase.failed, error: error);
    }
  }

  void _regroup() => _groups = groupTransactionsByDay(_items.values);

  void _setPhase(TransactionListPhase phase, {Object? error}) {
    _phase = phase;
    _error = error;
    if (phase != TransactionListPhase.failed) _failedLoadingMore = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }
}
