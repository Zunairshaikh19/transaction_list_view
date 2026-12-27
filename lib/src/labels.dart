import 'package:flutter/foundation.dart';

import 'models.dart';

/// Every piece of text the list shows. Pass your own to translate it.
///
/// Dates and amounts aren't here: they follow the app's locale.
@immutable
class TransactionListLabels {
  const TransactionListLabels({
    this.searchHint = 'Search transactions',
    this.clearSearch = 'Clear search',
    this.filters = 'Filters',
    this.all = 'All',
    this.moneyIn = 'Money in',
    this.moneyOut = 'Money out',
    this.today = 'Today',
    this.yesterday = 'Yesterday',
    this.completed = 'Completed',
    this.pending = 'Pending',
    this.failed = 'Failed',
    this.type = 'Type',
    this.status = 'Status',
    this.category = 'Category',
    this.date = 'Date',
    this.anyTime = 'Any time',
    this.last7Days = 'Last 7 days',
    this.last30Days = 'Last 30 days',
    this.last90Days = 'Last 90 days',
    this.customDates = 'Choose dates',
    this.amount = 'Amount',
    this.minimum = 'Minimum',
    this.maximum = 'Maximum',
    this.amountOrderError = 'Maximum is less than minimum',
    this.reset = 'Reset',
    this.apply = 'Show results',
    this.loading = 'Loading transactions',
    this.emptyTitle = 'No transactions yet',
    this.emptyMessage = 'Your payments and transfers will show up here.',
    this.noResultsTitle = 'No matches',
    this.noResultsMessage = 'Try a different search or fewer filters.',
    this.clearAll = 'Clear search and filters',
    this.errorTitle = "Couldn't load transactions",
    this.errorMessage = 'Check your connection and try again.',
    this.refreshError = "Couldn't refresh",
    this.loadMoreError = "Couldn't load more",
    this.retry = 'Try again',
    this.end = 'No more transactions',
    this.hiddenAmount = 'Amount hidden',
  });

  final String searchHint;
  final String clearSearch;
  final String filters;
  final String all;
  final String moneyIn;
  final String moneyOut;
  final String today;
  final String yesterday;
  final String completed;
  final String pending;
  final String failed;
  final String type;
  final String status;
  final String category;
  final String date;
  final String anyTime;
  final String last7Days;
  final String last30Days;
  final String last90Days;
  final String customDates;
  final String amount;
  final String minimum;
  final String maximum;
  final String amountOrderError;
  final String reset;
  final String apply;
  final String loading;
  final String emptyTitle;
  final String emptyMessage;
  final String noResultsTitle;
  final String noResultsMessage;
  final String clearAll;
  final String errorTitle;
  final String errorMessage;
  final String refreshError;
  final String loadMoreError;
  final String retry;
  final String end;
  final String hiddenAmount;

  String ofStatus(TransactionStatus status) => switch (status) {
    TransactionStatus.completed => completed,
    TransactionStatus.pending => pending,
    TransactionStatus.failed => failed,
  };

  String ofDirection(TransactionDirection direction) => switch (direction) {
    TransactionDirection.incoming => moneyIn,
    TransactionDirection.outgoing => moneyOut,
  };
}
