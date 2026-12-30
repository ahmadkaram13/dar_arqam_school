import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final theme in [schoolTheme, schoolDarkTheme]) {
    testWidgets('Form on narrow display in ${theme.brightness}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey<FormState>();
      var selected = 'a';
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 700), textScaler: TextScaler.linear(1.5),
          ),
          child: Scaffold(body: AlertDialog(
            scrollable: true,
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            actionsOverflowButtonSpacing: 8,
            title: const Text('Add class'),
            content: Form(
              key: key,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  itemHeight: null,
                  menuMaxHeight: 360,
                  isExpanded: true,
                  isDense: false,
                  initialValue: selected,
                  decoration: const InputDecoration(labelText: 'Class'),
                  items: const [
                    DropdownMenuItem(value: 'a', child: Text('Grade 1')),
                    DropdownMenuItem(value: 'b', child: Text('Grade 2 morning section')),
                  ],
                  onChanged: (v) => selected = v!,
                ),
                const SizedBox(height: 18),
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Section'),
                  validator: (_) => 'Choose a section before saving this class.',
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () {}, child: const Text('Cancel')),
              FilledButton(
                onPressed: () => key.currentState!.validate(),
                child: const Text('Save class'),
              ),
            ],
          )),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grade 1').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grade 2 morning section').last);
      await tester.pumpAndSettle();
      expect(selected, 'b');
      await tester.tap(find.text('Save class'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a section before saving this class.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
