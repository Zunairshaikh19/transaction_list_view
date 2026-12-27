import 'package:flutter_test/flutter_test.dart';
import 'package:transaction_list_view/src/formatting.dart';
import 'package:transaction_list_view/transaction_list_view.dart';

import 'helpers.dart';

void main() {
  group('formatAmount', () {
    test('uses ISO decimals, not display habits', () {
      expect(formatAmount(-125000, 'PKR'), '−Rs\u00A01,250.00');
      expect(formatAmount(1500, 'JPY'), '+¥1,500');
      expect(formatAmount(1234567, 'KWD'), endsWith('1,234.567'));
    });

    test('signs', () {
      expect(formatAmount(1250, 'USD'), '+\$12.50');
      expect(formatAmount(-1250, 'usd'), '−\$12.50');
      expect(formatAmount(-1250, 'USD', showSign: false), '\$12.50');
      expect(formatAmount(0, 'USD'), '\$0.00');
    });
  });

  group('groupTransactionsByDay', () {
    test('sorts newest first and splits at midnight', () {
      final groups = groupTransactionsByDay([
        tx('old', date: DateTime(2026, 12, 26, 23, 59)),
        tx('late', date: DateTime(2026, 12, 27, 18)),
        tx('early', date: DateTime(2026, 12, 27, 0, 0)),
      ]);
      expect(groups.map((g) => g.day), [
        DateTime(2026, 12, 27),
        DateTime(2026, 12, 26),
      ]);
      expect(groups.first.items.map((i) => i.id), ['late', 'early']);
    });

    test('groups UTC dates by the local day', () {
      final local = DateTime(2026, 12, 27, 0, 30);
      final groups = groupTransactionsByDay([
        tx('a', date: local.toUtc()),
        tx('b', date: local),
      ]);
      expect(groups, hasLength(1));
    });

    test('keeps arrival order for identical times', () {
      final groups = groupTransactionsByDay([
        for (var i = 0; i < 100; i++) tx('$i'),
      ]);
      expect(groups.single.items.map((i) => i.id), [
        for (var i = 0; i < 100; i++) '$i',
      ]);
    });

    test('totals skip failures and keep currencies apart', () {
      final group = groupTransactionsByDay([
        tx('1', amount: -1000),
        tx('2', amount: 2500),
        tx('3', amount: -9999, status: TransactionStatus.failed),
        tx('4', amount: -300, currency: 'AED'),
      ]).single;
      expect(group.totals, {'USD': 1500, 'AED': -300});
    });
  });

  group('TransactionFilter', () {
    test('includes the whole of the first and last day', () {
      final filter = TransactionFilter(
        from: DateTime(2026, 12, 25, 18),
        to: DateTime(2026, 12, 26),
      );
      bool on(DateTime d) => filter.matches(tx('x', date: d));
      expect(on(DateTime(2026, 12, 24, 23, 59)), isFalse);
      expect(on(DateTime(2026, 12, 25)), isTrue);
      expect(on(DateTime(2026, 12, 26, 23, 59)), isTrue);
      expect(on(DateTime(2026, 12, 27)), isFalse);
    });

    test('compares amounts in major units, whatever the currency', () {
      const filter = TransactionFilter(minAmount: 10, maxAmount: 20.1);
      expect(filter.matches(tx('a', amount: -1000)), isTrue);
      expect(filter.matches(tx('b', amount: 2010)), isTrue);
      expect(filter.matches(tx('c', amount: 2011)), isFalse);
      expect(filter.matches(tx('d', amount: 15, currency: 'JPY')), isTrue);
      expect(filter.matches(tx('e', amount: 9999, currency: 'KWD')), isFalse);
    });

    test('direction, status and category', () {
      const food = TransactionCategory(id: 'food', label: 'Food');
      const filter = TransactionFilter(
        direction: TransactionDirection.outgoing,
        statuses: {TransactionStatus.pending},
        categoryIds: {'food'},
      );
      const pending = TransactionStatus.pending;
      expect(filter.matches(tx('a', status: pending, category: food)), isTrue);
      expect(filter.matches(tx('b', status: pending)), isFalse);
      expect(filter.matches(tx('c', category: food)), isFalse);
      expect(
        filter.matches(tx('d', amount: 1, status: pending, category: food)),
        isFalse,
      );
      expect(filter.activeCount, 3);
    });

    test('equality ignores set order', () {
      final a = TransactionFilter(categoryIds: {'a', 'b'});
      final b = TransactionFilter(categoryIds: {'b', 'a'});
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.withDirection(TransactionDirection.incoming), isNot(b));
    });
  });

  test('search covers names, references and amounts', () {
    final item = tx(
      '1',
      title: 'Blue Bottle Coffee',
      amount: -120050,
      reference: 'FT-9921',
    );
    for (final hit in [
      '',
      'coffee',
      'coffee blue',
      'ft-99',
      '1,200',
      '1200.5',
    ]) {
      expect(matchesSearch(item, hit), isTrue, reason: hit);
    }
    expect(matchesSearch(item, 'tea'), isFalse);
  });
}
