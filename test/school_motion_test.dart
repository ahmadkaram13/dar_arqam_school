import 'package:dar_arqam_school/screens/design_foundation.dart';
import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('welcome clears and the dashboard action fires once', (tester) async {
    var count = 0;
    await tester.pumpWidget(MaterialApp(
      theme: schoolDarkTheme,
      home: AccessEntrance(child: Scaffold(
        body: SchoolActionCard(
          onTap: () { count++; },
          child: const Text('Open fees'),
        ),
      )),
    ));
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsNothing);
    await tester.tap(find.text('Open fees'));
    await tester.pumpAndSettle();
    expect(count, 1);
  });

  testWidgets('reduced motion skips welcome and entrance', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: AccessEntrance(child: SchoolEntrance(child: Text('Ready'))),
      ),
    ));
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);
  });
}
