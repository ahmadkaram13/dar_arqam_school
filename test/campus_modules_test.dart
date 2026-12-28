import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dar_arqam_school/screens/campus_controls.dart';

void main() {
  for (final role in ['admin', 'owner', 'teacher', 'student', 'parent', 'accountant', 'unknown']) {
    testWidgets('Module visibility and taps for $role', (tester) async {
      final taps = <String>[];
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(body: CampusModules(
          role: role,
          results: () => taps.add('results'),
          operations: () => taps.add('operations'),
          documents: () => taps.add('documents'),
        )),
      ));
      final admin = role == 'admin' || role == 'owner';
      final academic = admin || ['teacher', 'student', 'parent'].contains(role);
      expect(find.text('Inventory and payroll'), admin ? findsOneWidget : findsNothing);
      expect(find.text('Student documents'), admin ? findsOneWidget : findsNothing);
      expect(find.byType(ListTile), findsNWidgets(admin ? 3 : academic ? 1 : 0));
      if (academic) {
        await tester.tap(find.text(role == 'parent' ? 'Parent portal' :
          role == 'student' ? 'My results' : 'Examinations'));
      }
      if (admin) {
        await tester.tap(find.text('Inventory and payroll'));
        await tester.tap(find.text('Student documents'));
      }
      expect(taps, [if (academic) 'results', if (admin) ...['operations', 'documents']]);
    });
  }
}
