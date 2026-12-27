import 'package:transaction_list_view/transaction_list_view.dart';

final now = DateTime(2026, 12, 27, 15);

TransactionItem tx(
  String id, {
  String? title,
  int amount = -1000,
  String currency = 'USD',
  DateTime? date,
  TransactionStatus status = TransactionStatus.completed,
  TransactionCategory? category,
  String? reference,
}) => TransactionItem(
  id: id,
  title: title ?? 'Shop $id',
  amountMinor: amount,
  currency: currency,
  date: date ?? now,
  status: status,
  category: category,
  reference: reference,
);

/// [count] transactions, [perDay] to a day, newest first.
List<TransactionItem> history(int count, {int perDay = 4}) => [
  for (var i = 0; i < count; i++)
    tx(
      '$i',
      date: DateTime(now.year, now.month, now.day - i ~/ perDay, 12, -i),
    ),
];
