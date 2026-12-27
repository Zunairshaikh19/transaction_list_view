# transaction_list_view

A transaction history list for banking and wallet apps. Give it a function that
fetches a page, and it handles date grouping, search, filters, loading states
and infinite scroll.

![The list in light and dark mode, the filter sheet, search results and the error state](doc/screenshots/overview.png)

## Features

- Day headers that stay pinned while you scroll, with each day's net total
- Search that waits for a pause in typing
- Filters for type, date, status, category and amount
- Infinite scroll by cursor, plus pull to refresh
- Loading placeholders, empty states, and errors with a retry button
- Exact amounts, stored as whole minor units, with the right decimals for each currency
- Dark mode, right-to-left layouts, large text and screen reader labels
- A switch to hide amounts

## Getting started

It needs Flutter 3.50 or newer. Until it is on pub.dev, add it from GitHub:

```yaml
dependencies:
  transaction_list_view:
    git: https://github.com/Zunairshaikh19/transaction_list_view.git
```

## Usage

```dart
class _HistoryPageState extends State<HistoryPage> {
  late final controller = TransactionListController(
    loader: (request) async {
      final response = await api.transactions(
        cursor: request.cursor, // null for the first page
        limit: request.pageSize,
        search: request.search,
        type: request.filter.direction?.name,
      );
      return TransactionPage(
        items: [
          for (final t in response.items)
            TransactionItem(
              id: t.id,
              title: t.merchant,
              amountMinor: t.amountInCents, // -1250 is $12.50 out
              currency: 'USD',
              date: t.createdAt,
            ),
        ],
        nextCursor: response.nextCursor, // null on the last page
      );
    },
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Transactions')),
    body: TransactionListView(
      controller: controller,
      onTap: (transaction) => openDetails(transaction),
    ),
  );
}
```

Your loader does the searching and filtering, using `request.search` and
`request.filter`. Send every filter your users can pick, or its results won't
match what they chose.

Already have all the data on the device? Paging, search and filters then work
with no loader:

```dart
final controller = TransactionListController.fromList(transactions);
```

### Live updates

When a push message says a payment has settled, update that row in place:

```dart
controller.upsert(updatedTransaction);
```

### Make it yours

| To change | Use |
| --- | --- |
| Money in, pending, failed and header colours | `TransactionListTheme` in `ThemeData.extensions` |
| Any text, or its language | `labels: TransactionListLabels(...)` |
| Categories in the filter sheet | `categories` |
| The row or the day header | `itemBuilder`, `dayHeaderBuilder` |
| Loading, empty and error screens | `loadingBuilder`, `emptyBuilder`, `errorBuilder` |

Dates and numbers follow your app's locale.

## Good to know

- Days follow the device's time zone.
- Failed transactions don't count towards a day's total. Search and filters do
  affect it, because it adds up the rows on show.
- The oldest loaded day shows no total until the next page arrives, since part
  of that day may still be missing.
- Amount filters compare the number alone, so 10 matches both $10 and AED 10.

## Example

The [example app](example) has a pretend server and a menu for trying each state.

## License

MIT
