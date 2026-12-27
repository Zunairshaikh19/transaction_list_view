import 'package:material_ui/material_ui.dart';
import 'package:transaction_list_view/transaction_list_view.dart';

import 'demo_server.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Transaction list',
    debugShowCheckedModeBanner: false,
    theme: exampleTheme(Brightness.light),
    darkTheme: exampleTheme(Brightness.dark),
    home: HistoryScreen(server: DemoServer()),
  );
}

ThemeData exampleTheme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF0F766E),
    brightness: brightness,
  ),
  // Keeps the app bar the same colour as the pinned day headers.
  appBarTheme: const AppBarTheme(scrolledUnderElevation: 0),
);

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.server});

  final DemoServer server;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late TransactionListController _controller = _newController();
  bool _hideAmounts = false;

  TransactionListController _newController() =>
      TransactionListController(loader: widget.server.fetch);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setMode(ServerMode mode) {
    final old = _controller;
    setState(() {
      widget.server.mode = mode;
      _controller = _newController();
    });
    // The list lets go of the old one while rebuilding.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _showDetails(TransactionItem item) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatAmount(item.amountMinor, item.currency),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text(item.title),
          ListTile(
            title: const Text('Reference'),
            trailing: Text(item.reference ?? '-'),
          ),
          ListTile(
            title: const Text('Status'),
            trailing: Text(const TransactionListLabels().ofStatus(item.status)),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Transactions'),
      actions: [
        IconButton(
          tooltip: _hideAmounts ? 'Show amounts' : 'Hide amounts',
          icon: Icon(_hideAmounts ? Icons.visibility_off : Icons.visibility),
          onPressed: () => setState(() => _hideAmounts = !_hideAmounts),
        ),
        PopupMenuButton<ServerMode>(
          tooltip: 'Try another state',
          initialValue: widget.server.mode,
          onSelected: _setMode,
          itemBuilder: (_) => [
            for (final mode in ServerMode.values)
              PopupMenuItem(value: mode, child: Text(mode.label)),
          ],
        ),
      ],
    ),
    body: TransactionListView(
      controller: _controller,
      categories: demoCategories,
      hideAmounts: _hideAmounts,
      onTap: _showDetails,
    ),
  );
}
