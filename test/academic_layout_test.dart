import 'package:dar_arqam_school/screens/academic_banner.dart';
import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final theme in [schoolTheme, schoolDarkTheme]) {
    testWidgets('Academic summary at large text size ${theme.brightness}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: const MediaQuery(
          data: MediaQueryData(size: Size(320, 780), textScaler: TextScaler.linear(2)),
          child: Scaffold(body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: AcademicBanner(
              icon: Icons.school_outlined,
              label: 'Grade 10 · Section A · Wednesday',
              title: '3 of 4 marked',
              detail: '1 still unmarked',
              progress: 0.75,
            ),
          )),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator)).value, 0.75);
    });
  }
}
