import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:transaction_list_view/transaction_list_view.dart';

import 'helpers.dart';

void main() {
  List<String> ids(TransactionListController c) => [
    for (final group in c.groups)
      for (final item in group.items) item.id,
  ];

  test('fromList pages through everything, in order', () async {
    final c = TransactionListController.fromList(
      history(45).reversed.toList(),
      pageSize: 20,
    );
    await c.start();
    expect(c.itemCount, 20);
    await c.loadMore();
    await c.loadMore();
    expect(ids(c), [for (var i = 0; i < 45; i++) '$i']);
    expect(c.hasMore, isFalse);
    await c.loadMore();
    expect(c.phase, TransactionListPhase.ready);
  });

  test('ignores a slow answer to an outdated filter', () async {
    final answers = <Completer<TransactionPage>>[];
    final c = TransactionListController(
      loader: (_) {
        answers.add(Completer());
        return answers.last.future;
      },
    );
    unawaited(c.start());
    c.setFilter(
      const TransactionFilter(direction: TransactionDirection.incoming),
    );
    answers[1].complete(TransactionPage(items: [tx('new')]));
    await pumpEventQueue();
    answers[0].complete(TransactionPage(items: [tx('stale')]));
    await pumpEventQueue();
    expect(ids(c), ['new']);
  });

  test('loadMore while busy sends one request', () async {
    var calls = 0;
    final c = TransactionListController(
      loader: (request) async {
        calls++;
        return TransactionPage(items: [tx('$calls')], nextCursor: '$calls');
      },
    );
    await c.start();
    await Future.wait([c.loadMore(), c.loadMore(), c.loadMore()]);
    expect(calls, 2);
  });

  test('a failed page keeps the rows and retries the same cursor', () async {
    final cursors = <String?>[];
    var down = false;
    final c = TransactionListController(
      loader: (request) async {
        cursors.add(request.cursor);
        if (down) throw Exception('offline');
        return TransactionPage(
          items: [tx('${request.cursor}')],
          nextCursor: request.cursor == null ? 'p2' : null,
        );
      },
    );
    await c.start();
    down = true;
    await c.loadMore();
    expect(c.phase, TransactionListPhase.failed);
    expect(c.failedLoadingMore, isTrue);
    expect(c.error, isException);
    expect(c.itemCount, 1);

    await c.loadMore();
    expect(cursors, [null, 'p2'], reason: 'must not retry by itself');

    down = false;
    await c.retry();
    expect(cursors, [null, 'p2', 'p2']);
    expect(c.itemCount, 2);
    expect(c.error, isNull);
  });

  test('a loader that throws before returning a future is caught', () async {
    final c = TransactionListController(loader: (_) => throw StateError('x'));
    await c.start();
    expect(c.phase, TransactionListPhase.failed);
    expect(c.failedLoadingMore, isFalse);
  });

  test('a failed refresh keeps the rows', () async {
    var down = false;
    final c = TransactionListController(
      loader: (_) async =>
          down ? throw Exception() : TransactionPage(items: [tx('1')]),
    );
    await c.start();
    down = true;
    await c.refresh();
    expect(c.phase, TransactionListPhase.failed);
    expect(ids(c), ['1']);
  });

  test('rows repeated by a shifted page appear once', () async {
    final c = TransactionListController(
      loader: (request) async => request.cursor == null
          ? TransactionPage(items: [tx('1'), tx('2')], nextCursor: 'n')
          : TransactionPage(items: [tx('2'), tx('3')]),
    );
    await c.start();
    await c.loadMore();
    expect(ids(c), unorderedEquals(['1', '2', '3']));
  });

  test('skips empty pages, but not forever', () async {
    var calls = 0;
    final skips = TransactionListController(
      loader: (_) async => ++calls < 4
          ? TransactionPage(items: const [], nextCursor: '$calls')
          : TransactionPage(items: [tx('found')]),
    );
    await skips.start();
    expect(ids(skips), ['found']);

    calls = 0;
    final endless = TransactionListController(
      loader: (_) async =>
          TransactionPage(items: const [], nextCursor: '${++calls}'),
    );
    await endless.start();
    expect(calls, 10);
    expect(endless.hasMore, isFalse);
  });

  test('search waits for a pause and sends the final text', () async {
    final searches = <String>[];
    final c = TransactionListController(
      searchDebounce: const Duration(milliseconds: 20),
      loader: (request) async {
        searches.add(request.search);
        return const TransactionPage(items: []);
      },
    );
    await c.start();
    c
      ..setSearch('c')
      ..setSearch('co')
      ..setSearch(' cof ');
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(searches, ['', 'cof']);

    c.clearSearchAndFilter();
    await pumpEventQueue();
    expect(searches, ['', 'cof', '']);
  });

  test('upsert replaces, and drops what no longer matches', () async {
    const pending = TransactionStatus.pending;
    final c = TransactionListController.fromList([
      tx('1', status: pending),
      tx('2', status: pending),
    ], filter: const TransactionFilter(statuses: {pending}));
    await c.start();
    c.upsert(tx('1', title: 'Renamed', status: pending));
    expect(c.groups.single.items.first.title, 'Renamed');
    c.upsert(tx('2'));
    expect(ids(c), ['1']);
  });

  test('disposing mid-request is safe', () async {
    final answer = Completer<TransactionPage>();
    final c = TransactionListController(loader: (_) => answer.future);
    unawaited(c.start());
    c.dispose();
    answer.complete(TransactionPage(items: [tx('1')]));
    await pumpEventQueue();
  });
}
