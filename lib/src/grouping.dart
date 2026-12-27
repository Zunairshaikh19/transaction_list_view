import 'package:flutter/foundation.dart';

import 'formatting.dart';
import 'models.dart';

/// All the loaded transactions of one calendar day.
@immutable
class TransactionDayGroup {
  const TransactionDayGroup({required this.day, required this.items});

  /// Midnight at the start of the day, in the device's time zone.
  final DateTime day;

  /// Newest first.
  final List<TransactionItem> items;

  /// Net amount per currency in minor units. Failed transactions don't count.
  Map<String, int> get totals {
    final totals = <String, int>{};
    for (final item in items) {
      if (item.status == TransactionStatus.failed) continue;
      totals.update(
        item.currency,
        (sum) => sum + item.amountMinor,
        ifAbsent: () => item.amountMinor,
      );
    }
    return totals;
  }
}

/// Sorts [items] newest first and splits them into days.
List<TransactionDayGroup> groupTransactionsByDay(
  Iterable<TransactionItem> items,
) {
  // List.sort isn't stable, so ties fall back to the order they arrived in.
  final sorted = items.indexed.toList()
    ..sort((a, b) {
      final byDate = b.$2.date.compareTo(a.$2.date);
      return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
    });

  final groups = <TransactionDayGroup>[];
  for (final (_, item) in sorted) {
    final day = dayOf(item.date);
    if (groups.isEmpty || groups.last.day != day) {
      groups.add(TransactionDayGroup(day: day, items: [item]));
    } else {
      groups.last.items.add(item);
    }
  }
  return groups;
}
