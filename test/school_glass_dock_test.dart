import 'package:dar_arqam_school/screens/school_shell.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('hold and slide previews until release, outside cancels', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      bottomNavigationBar: SchoolGlassDock(
        items: const [0, 2, 3], selected: 0, onTap: calls.add,
      ),
    )));
    final start = tester.getCenter(find.byIcon(Icons.grid_view_rounded));
    final end = tester.getCenter(find.byIcon(Icons.account_balance_wallet_outlined));
    final touch = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 650));
    await touch.moveTo(end);
    await tester.pump(const Duration(milliseconds: 150));
    expect(calls, isEmpty);
    await touch.up();
    await tester.pumpAndSettle();
    expect(calls, [2]);
    final outside = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 650));
    await outside.moveTo(end - const Offset(0, 130));
    await outside.up();
    await tester.pumpAndSettle();
    expect(calls, [2]);
    await tester.tap(find.byIcon(Icons.fact_check_outlined));
    await tester.pumpAndSettle();
    expect(calls, [2, 1]);
    await tester.dragFrom(start, end - start);
    await tester.pumpAndSettle();
    expect(calls, [2, 1, 2]);
  });
}
