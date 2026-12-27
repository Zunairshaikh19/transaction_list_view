import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaction_list_view/transaction_list_view.dart';

import 'helpers.dart';

void main() {
  Future<TransactionListController> show(
    WidgetTester tester,
    TransactionListController controller, {
    ValueChanged<TransactionItem>? onTap,
    bool hideAmounts = false,
    Locale locale = const Locale('en'),
    double textScale = 1,
    List<TransactionCategory> categories = const [],
  }) async {
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: TransactionListView(
            controller: controller,
            onTap: onTap,
            hideAmounts: hideAmounts,
            categories: categories,
            clock: () => now,
          ),
        ),
      ),
    );
    return controller;
  }

  Future<void> settle(WidgetTester tester) async {
    // The footer spinner never settles, so pump a fixed time instead.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('skeleton, then rows under day headers', (tester) async {
    final answer = Completer<TransactionPage>();
    await show(tester, TransactionListController(loader: (_) => answer.future));
    await tester.pump();
    expect(find.byType(TransactionListSkeleton), findsOneWidget);

    answer.complete(
      TransactionPage(
        items: [
          tx('1', amount: 500),
          tx('2', date: DateTime(2026, 12, 26)),
          tx('3', date: DateTime(2026, 12, 20)),
          tx('4', date: DateTime(2025, 12, 20)),
        ],
      ),
    );
    await settle(tester);
    expect(find.byType(TransactionListSkeleton), findsNothing);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Sun, Dec 20'), findsOneWidget);
    expect(find.text('Sat, Dec 20, 2025'), findsOneWidget);
    expect(find.text('No more transactions'), findsOneWidget);
  });

  testWidgets('fills a tall screen, then loads more on scroll', (tester) async {
    final c = await show(
      tester,
      TransactionListController.fromList(history(100), pageSize: 3),
    );
    await settle(tester);
    final initial = c.itemCount;
    expect(initial, greaterThan(8), reason: 'three rows cannot be scrolled');
    expect(initial, lessThan(60), reason: 'must not load everything');

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await settle(tester);
    expect(c.itemCount, greaterThan(initial));
  });

  testWidgets('no total for a day that may be cut off', (tester) async {
    final next = Completer<TransactionPage>();
    await show(
      tester,
      TransactionListController(
        loader: (request) async => request.cursor == null
            ? TransactionPage(
                items: [tx('1', amount: -700), tx('2', amount: -100)],
                nextCursor: 'n',
              )
            : next.future,
      ),
    );
    await settle(tester);
    expect(find.text('−\$8.00'), findsNothing);

    next.complete(TransactionPage(items: [tx('3', amount: -200)]));
    await settle(tester);
    expect(find.text('−\$10.00'), findsOneWidget);
    // Lines up with the amounts below it.
    expect(tester.getTopRight(find.text('−\$10.00')).dx, 800 - 16);
  });

  testWidgets('first page error, then retry', (tester) async {
    var down = true;
    await show(
      tester,
      TransactionListController(
        loader: (_) async =>
            down ? throw Exception() : TransactionPage(items: [tx('1')]),
      ),
    );
    await settle(tester);
    expect(find.text("Couldn't load transactions"), findsOneWidget);
    down = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Shop 1'), findsOneWidget);
  });

  testWidgets('next page error shows at the end, then retry', (tester) async {
    var down = true;
    await show(
      tester,
      TransactionListController(
        loader: (request) async => request.cursor == null
            ? TransactionPage(items: [tx('1')], nextCursor: 'n')
            : down
            ? throw Exception()
            : TransactionPage(items: [tx('2')]),
      ),
    );
    await settle(tester);
    expect(find.text('Shop 1'), findsOneWidget);
    expect(find.text("Couldn't load more"), findsOneWidget);
    down = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Shop 2'), findsOneWidget);
  });

  testWidgets('search, no matches, clear', (tester) async {
    await show(
      tester,
      TransactionListController.fromList([
        tx('1', title: 'Coffee'),
        tx('2', title: 'Rent'),
      ]),
    );
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'cof');
    await settle(tester);
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('Rent'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    expect(find.text('No matches'), findsOneWidget);
    await tester.tap(find.text('Clear search and filters'));
    await settle(tester);
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('zzz'), findsNothing);
  });

  testWidgets('filter sheet applies, counts and resets', (tester) async {
    const food = TransactionCategory(id: 'food', label: 'Food');
    final c = await show(
      tester,
      TransactionListController.fromList([
        tx('1', category: food, amount: -5000),
        tx('2', amount: -5000),
        tx('3', category: food, date: DateTime(2026, 12, 1), amount: -5000),
        tx('4', category: food, amount: -100),
      ]),
      categories: [food],
    );
    await settle(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Food'));
    await tester.tap(find.text('Last 7 days'));
    final minimum = find.widgetWithText(TextField, 'Minimum');
    final maximum = find.widgetWithText(TextField, 'Maximum');
    await tester.ensureVisible(minimum);
    await tester.enterText(minimum, '10,5');
    await tester.enterText(maximum, '5');
    await tester.pumpAndSettle();
    expect(find.text('Maximum is less than minimum'), findsOneWidget);
    await tester.enterText(maximum, '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show results'));
    await tester.pumpAndSettle();

    expect(
      c.filter,
      TransactionFilter(
        categoryIds: {'food'},
        from: DateTime(2026, 12, 21),
        to: DateTime(2026, 12, 27),
        minAmount: 10.5,
      ),
    );
    expect(find.byType(TransactionTile), findsOneWidget);
    expect(find.text('Shop 1'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.tap(find.text('Show results'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionTile), findsNWidgets(4));
  });

  testWidgets('direction chips', (tester) async {
    await show(
      tester,
      TransactionListController.fromList([tx('1'), tx('2', amount: 900)]),
    );
    await settle(tester);
    await tester.tap(find.text('Money in'));
    await settle(tester);
    expect(find.text('Shop 1'), findsNothing);
    expect(find.text('Shop 2'), findsOneWidget);
  });

  testWidgets('pull to refresh', (tester) async {
    var calls = 0;
    await show(
      tester,
      TransactionListController(
        loader: (_) async => TransactionPage(items: [tx('${++calls}')]),
      ),
    );
    await settle(tester);
    await tester.fling(find.text('Shop 1'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Shop 2'), findsOneWidget);
  });

  testWidgets('day header stays pinned', (tester) async {
    await show(
      tester,
      TransactionListController.fromList(history(40, perDay: 40)),
    );
    await settle(tester);
    final before = tester.getTopLeft(find.text('Today'));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Today')).dy, closeTo(before.dy, 13));
  });

  testWidgets('tap hands back the item; rows read as one sentence', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    TransactionItem? tapped;
    final item = tx('1', status: TransactionStatus.pending);
    await show(
      tester,
      TransactionListController.fromList([item]),
      onTap: (value) => tapped = value,
    );
    await settle(tester);
    await tester.tap(find.text('Shop 1'));
    expect(tapped, same(item));
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Shop 1, 3:00.PM, Money out, \$10\.00, Pending$'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('hidden amounts are hidden everywhere', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(
      tester,
      TransactionListController.fromList([tx('1')]),
      hideAmounts: true,
    );
    await settle(tester);
    expect(find.textContaining('10.00'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('10.00')), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Amount hidden')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('fits a small Arabic screen with huge text', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(
      tester,
      TransactionListController.fromList([
        tx(
          '1',
          title: 'A merchant with a very long name indeed',
          amount: -123456789012,
          status: TransactionStatus.pending,
        ),
        tx('2', amount: 5, currency: 'AED'),
      ]),
      locale: const Locale('ar'),
      textScale: 2.5,
    );
    await settle(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
