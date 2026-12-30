import 'package:dar_arqam_school/screens/design_foundation.dart';
import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Loading honors reduced motion and releases its ticker', (tester) async {
    Widget screen(bool reduced) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Scaffold(body: SchoolSkeleton(label: 'Loading fee records')),
      ),
    );
    await tester.pumpWidget(screen(false));
    await tester.pump(const Duration(milliseconds: 400));
    final fade = find.descendant(
      of: find.byType(SchoolSkeleton), matching: find.byType(FadeTransition),
    ).first;
    expect(tester.widget<FadeTransition>(fade).opacity.value, lessThan(1));
    await tester.pumpWidget(screen(true));
    await tester.pumpAndSettle();
    expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('Clear filters does not trigger a reload', (tester) async {
    var cleared = 0;
    await tester.pumpWidget(MaterialApp(
      theme: schoolDarkTheme,
      home: Scaffold(body: SchoolNotice(
        'No matching records.',
        clearFilters: () => cleared++,
      )),
    ));
    expect(find.text('Reload records'), findsNothing);
    await tester.tap(find.text('Clear filters'));
    expect(cleared, 1);
  });
}
