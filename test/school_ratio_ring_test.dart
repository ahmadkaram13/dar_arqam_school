import 'package:dar_arqam_school/screens/school_ratio_ring.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('module rings handle empty, partial and complete totals', (tester) async {
    for (final example in [(0, 0, '—'), (0, 4, '0%'), (3, 4, '75%'), (4, 4, '100%')]) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
        child: SizedBox(width: 240, child: SchoolRatioRing(
          value: example.$1, total: example.$2, label: 'Progress',
          details: const Text('Details'),
        )),
      ))));
      await tester.pumpAndSettle();
      expect(find.text(example.$3), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
