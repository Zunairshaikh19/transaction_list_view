import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'formatting.dart';

/// Where a transaction is in its lifecycle.
enum TransactionStatus { completed, pending, failed }

/// Whether money came in or went out.
enum TransactionDirection { incoming, outgoing }

/// A spending category, used for the row icon and the category filter.
@immutable
class TransactionCategory {
  const TransactionCategory({
    required this.id,
    required this.label,
    this.icon,
    this.color,
  });

  final String id;
  final String label;
  final IconData? icon;
  final Color? color;

  @override
  bool operator ==(Object other) =>
      other is TransactionCategory && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// One row in the list.
@immutable
class TransactionItem {
  const TransactionItem({
    required this.id,
    required this.title,
    required this.amountMinor,
    required this.currency,
    required this.date,
    this.subtitle,
    this.reference,
    this.category,
    this.status = TransactionStatus.completed,
    this.data,
  });

  /// Unique and stable. Repeated ids across pages are shown once.
  final String id;

  /// Usually the merchant or the other person's name.
  final String title;

  /// Signed amount in the currency's smallest unit, so `-1250` is $12.50 out.
  ///
  /// Integers keep daily totals exact, which doubles can't promise.
  final int amountMinor;

  /// ISO 4217 code, such as `USD`, `AED` or `PKR`.
  final String currency;

  /// When it happened. Shown and grouped in the device's time zone.
  final DateTime date;

  final String? subtitle;

  /// Bank reference. Not shown in the row, but matched by search.
  final String? reference;

  final TransactionCategory? category;
  final TransactionStatus status;

  /// Your own object, handed back untouched in callbacks and builders.
  final Object? data;

  TransactionDirection get direction => amountMinor < 0
      ? TransactionDirection.outgoing
      : TransactionDirection.incoming;
}

/// What the user has narrowed the list to. An empty set means "any".
@immutable
class TransactionFilter {
  const TransactionFilter({
    this.direction,
    this.statuses = const {},
    this.categoryIds = const {},
    this.from,
    this.to,
    this.minAmount,
    this.maxAmount,
  });

  final TransactionDirection? direction;
  final Set<TransactionStatus> statuses;
  final Set<String> categoryIds;

  /// First day to include. The time of day is ignored.
  final DateTime? from;

  /// Last day to include. The time of day is ignored.
  final DateTime? to;

  /// Smallest amount in major units (12.5 is $12.50), ignoring the sign.
  final double? minAmount;

  /// Largest amount in major units, ignoring the sign.
  final double? maxAmount;

  /// How many kinds of filter are set. A date range counts once.
  int get activeCount => [
    direction != null,
    statuses.isNotEmpty,
    categoryIds.isNotEmpty,
    from != null || to != null,
    minAmount != null || maxAmount != null,
  ].where((active) => active).length;

  bool get isEmpty => activeCount == 0;

  /// Returns the same filter with [direction] replaced, or cleared by null.
  TransactionFilter withDirection(TransactionDirection? direction) =>
      TransactionFilter(
        direction: direction,
        statuses: statuses,
        categoryIds: categoryIds,
        from: from,
        to: to,
        minAmount: minAmount,
        maxAmount: maxAmount,
      );

  /// Whether [item] passes. Use it for local data; a server does its own.
  bool matches(TransactionItem item) {
    if (direction != null && item.direction != direction) return false;
    if (statuses.isNotEmpty && !statuses.contains(item.status)) return false;
    if (categoryIds.isNotEmpty && !categoryIds.contains(item.category?.id)) {
      return false;
    }

    final day = dayOf(item.date);
    if (from != null && day.isBefore(dayOf(from!))) return false;
    if (to != null && day.isAfter(dayOf(to!))) return false;

    final scale = math.pow(10, currencyFractionDigits(item.currency));
    final amount = item.amountMinor.abs();
    if (minAmount != null && amount < (minAmount! * scale).round()) {
      return false;
    }
    if (maxAmount != null && amount > (maxAmount! * scale).round()) {
      return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is TransactionFilter &&
      other.direction == direction &&
      setEquals(other.statuses, statuses) &&
      setEquals(other.categoryIds, categoryIds) &&
      other.from == from &&
      other.to == to &&
      other.minAmount == minAmount &&
      other.maxAmount == maxAmount;

  @override
  int get hashCode => Object.hash(
    direction,
    Object.hashAllUnordered(statuses),
    Object.hashAllUnordered(categoryIds),
    from,
    to,
    minAmount,
    maxAmount,
  );
}

/// What the list asks your loader for.
@immutable
class TransactionPageRequest {
  const TransactionPageRequest({
    required this.pageSize,
    this.cursor,
    this.search = '',
    this.filter = const TransactionFilter(),
  });

  /// Null for the first page, then whatever the last page returned.
  final String? cursor;
  final int pageSize;

  /// Trimmed search text. Empty when the user isn't searching.
  final String search;
  final TransactionFilter filter;
}

/// One page of results, newest first.
@immutable
class TransactionPage {
  const TransactionPage({required this.items, this.nextCursor});

  final List<TransactionItem> items;

  /// Null when there is nothing after this page.
  final String? nextCursor;
}
