import 'package:dar_arqam_school/screens/campus_controls.dart';
import 'package:dar_arqam_school/screens/design_foundation.dart';
import 'package:dar_arqam_school/screens/onboarding_screen.dart';
import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:dar_arqam_school/screens/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final theme in [schoolTheme, schoolDarkTheme]) {
    for (final size in [
      const Size(320, 568),
      const Size(640, 320),
      const Size(1024, 768),
    ]) {
      testWidgets('School surfaces at $size in ${theme.brightness}', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        Future<void> show(Widget page) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: const TextScaler.linear(1.6),
                  disableAnimations: true,
                ),
                child: page,
              ),
            ),
          );
          if (page is SplashScreen) {
            await tester.pump(const Duration(milliseconds: 100));
          } else {
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
        }

        await show(const SplashScreen(destination: OnboardingScreen()));
        expect(find.text('Ahmad Bullar'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.text('Student Management'), findsOneWidget);
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Attendance Tracking'), findsOneWidget);
        await show(
          Scaffold(
            body: CampusModules(
              role: 'admin',
              results: () {},
              operations: () {},
              documents: () {},
            ),
          ),
        );
        await show(
          const Scaffold(
            body: PageContent(
              title: 'Financial overview',
              children: [
                SchoolStatsGrid(
                  children: [
                    MetricTile(
                      label: 'Monthly fees',
                      value: 'PKR 1,234,567',
                      note: 'Collected',
                    ),
                    MetricTile(
                      label: 'Outstanding',
                      value: 'PKR 12,345',
                      note: 'Unpaid invoices',
                    ),
                  ],
                ),
                SchoolNotice('No matching records.'),
              ],
            ),
          ),
        );
      });
    }
    testWidgets('Tactile actions fire once in ${theme.brightness}', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                FilledButton(
                  onPressed: () => taps++,
                  child: const Text('Save'),
                ),
                OutlinedButton(
                  onPressed: () => taps++,
                  child: const Text('Edit'),
                ),
                IconButton(
                  onPressed: () => taps++,
                  icon: const Icon(Icons.search),
                ),
                const TextButton(onPressed: null, child: Text('Blocked')),
              ],
            ),
          ),
        ),
      );
      for (final type in [
        FilledButton,
        OutlinedButton,
        IconButton,
        TextButton,
      ]) {
        final item = find.byType(type);
        expect(tester.getSize(item).height, greaterThanOrEqualTo(48));
        final gesture = await tester.startGesture(tester.getCenter(item));
        await tester.pumpAndSettle();
        await gesture.up();
        await tester.pumpAndSettle();
      }
      expect(taps, 3);
    });
  }
}
