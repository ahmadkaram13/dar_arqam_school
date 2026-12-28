import 'dart:io';

import 'package:dar_arqam_school/screens/design_foundation.dart';
import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('device theme survives closing and reopening Hive', () async {
    final dir = await Directory.systemTemp.createTemp('appearance_test_');
    try {
      Hive.init(dir.path);
      await restoreSchoolMode();
      expect(schoolMode.value, ThemeMode.system);
      await saveSchoolMode(ThemeMode.dark);
      await Hive.close();
      schoolMode.value = ThemeMode.system;
      await restoreSchoolMode();
      expect(schoolMode.value, ThemeMode.dark);
    } finally {
      schoolMode.value = ThemeMode.system;
      await Hive.close();
      await dir.delete(recursive: true);
    }
  });

  test('body and secondary text contrast against cards', () {
    for (final theme in [schoolTheme, schoolDarkTheme]) {
      final c = theme.colorScheme;
      for (final ink in [c.onSurface, c.onSurfaceVariant]) {
        final values = [ink.computeLuminance(), c.surface.computeLuminance()]..sort();
        expect((values.last + .05) / (values.first + .05), greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('button blocks loading and disabled taps', (tester) async {
    var taps = 0;
    Future<void> show(bool busy, bool enabled) => tester.pumpWidget(
      MaterialApp(
        theme: schoolDarkTheme,
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: SchoolButton(
              label: 'Continue',
              busy: busy,
              onPressed: enabled ? () { taps++; } : null,
            ),
          ),
        ),
      ),
    );
    await show(false, true);
    await tester.tap(find.byType(FilledButton));
    await show(true, true);
    expect(find.text('Please wait…'), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await show(false, false);
    await tester.tap(find.byType(FilledButton));
    expect(taps, 1);
  });
}
