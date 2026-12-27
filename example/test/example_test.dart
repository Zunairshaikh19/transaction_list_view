import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaction_list_view/transaction_list_view.dart';
import 'package:transaction_list_view_example/demo_server.dart';
import 'package:transaction_list_view_example/main.dart';

void main() {
  testWidgets('loads, opens details and switches state', (tester) async {
    // Spinners never settle, so pump a fixed time instead.
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        home: HistoryScreen(
          server: DemoServer(now: DateTime(2026, 12, 27, 21)),
        ),
      ),
    );
    await settle();
    await tester.tap(find.byType(TransactionTile).first);
    await settle();
    expect(find.text('Reference'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await settle();

    await tester.tap(find.byTooltip('Try another state'));
    await settle();
    await tester.tap(find.text('Offline'));
    await settle();
    expect(find.text("Couldn't load transactions"), findsOneWidget);
  });
}
