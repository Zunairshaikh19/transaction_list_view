import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:transaction_list_view/transaction_list_view.dart';

const _groceries = TransactionCategory(
  id: 'groceries',
  label: 'Groceries',
  icon: Icons.shopping_basket_outlined,
  color: Color(0xFF2E9E6B),
);
const _eatingOut = TransactionCategory(
  id: 'eating_out',
  label: 'Eating out',
  icon: Icons.restaurant_outlined,
  color: Color(0xFFE0743A),
);
const _transport = TransactionCategory(
  id: 'transport',
  label: 'Transport',
  icon: Icons.directions_car_outlined,
  color: Color(0xFF3F7BE0),
);
const _bills = TransactionCategory(
  id: 'bills',
  label: 'Bills',
  icon: Icons.bolt_outlined,
  color: Color(0xFFB8860B),
);
const _shopping = TransactionCategory(
  id: 'shopping',
  label: 'Shopping',
  icon: Icons.shopping_bag_outlined,
  color: Color(0xFFC2519B),
);
const _transfers = TransactionCategory(
  id: 'transfers',
  label: 'Transfers',
  icon: Icons.swap_horiz,
  color: Color(0xFF7A5CE0),
);

const demoCategories = [
  _groceries,
  _eatingOut,
  _transport,
  _bills,
  _shopping,
  _transfers,
];

/// How the pretend server behaves.
enum ServerMode {
  normal('Normal'),
  neverAnswers('Loading'),
  empty('New account'),
  offline('Offline'),
  secondPageFails('Fail on page 2');

  const ServerMode(this.label);

  final String label;
}

/// Stands in for your backend: it searches, filters and pages by cursor.
class DemoServer {
  DemoServer({DateTime? now}) : _all = _history(now ?? DateTime.now());

  final List<TransactionItem> _all;
  ServerMode mode = ServerMode.normal;

  Future<TransactionPage> fetch(TransactionPageRequest request) async {
    if (mode == ServerMode.neverAnswers) {
      await Future<void>.delayed(const Duration(days: 1));
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (mode == ServerMode.offline ||
        mode == ServerMode.secondPageFails && request.cursor != null) {
      throw Exception('No connection');
    }
    if (mode == ServerMode.empty) return const TransactionPage(items: []);

    final search = request.search.toLowerCase();
    final matches = _all
        .where(
          (item) =>
              request.filter.matches(item) &&
              '${item.title} ${item.category?.label} ${item.reference}'
                  .toLowerCase()
                  .contains(search),
        )
        .toList();

    // Carry on after the last row sent, so new payments can't shift pages.
    final start = matches.indexWhere((item) => item.id == request.cursor) + 1;
    final items = matches.skip(start).take(request.pageSize).toList();
    final more = start + items.length < matches.length;
    return TransactionPage(
      items: items,
      nextCursor: more ? items.last.id : null,
    );
  }
}

List<TransactionItem> _history(DateTime now) {
  const spending = [
    ('Green Basket', _groceries, 1840, 9400),
    ('Corner Bakery', _eatingOut, 350, 1650),
    ('City Cabs', _transport, 780, 2900),
    ('Noodle House', _eatingOut, 1200, 4800),
    ('Metro Card', _transport, 500, 2000),
    ('Bright Energy', _bills, 5400, 12800),
    ('Page & Spine Books', _shopping, 990, 4200),
    ('Sara Malik', _transfers, 2000, 15000),
    ('Fibre Internet', _bills, 3900, 3900),
    ('Loom Clothing', _shopping, 2500, 11900),
  ];
  // Seeded, so the demo looks the same on every run.
  final random = Random(7);
  final items = <TransactionItem>[];
  for (var day = 0; day < 120; day++) {
    final count = 2 + random.nextInt(3);
    for (var i = 0; i < count; i++) {
      final (title, category, min, max) =
          spending[random.nextInt(spending.length)];
      final cents = min + random.nextInt(max - min + 1);
      final date = DateTime(
        now.year,
        now.month,
        now.day - day,
        20 - i * 4,
        random.nextInt(60),
      );
      if (date.isAfter(now)) continue;
      items.add(
        TransactionItem(
          id: 'tx-$day-$i',
          title: title,
          category: category,
          amountMinor: -cents,
          currency: 'USD',
          date: date,
          reference: 'FT${100000 + random.nextInt(900000)}',
          status: day == 0
              ? TransactionStatus.pending
              : random.nextInt(14) == 0
              ? TransactionStatus.failed
              : TransactionStatus.completed,
        ),
      );
    }
    if (day % 14 == 1) {
      items.add(
        TransactionItem(
          id: 'salary-$day',
          title: 'Northwind Payroll',
          subtitle: 'Salary',
          category: _transfers,
          amountMinor: 215000,
          currency: 'USD',
          date: DateTime(now.year, now.month, now.day - day, 6),
          reference: 'PAY${2000 + day}',
        ),
      );
    }
  }
  return items;
}
