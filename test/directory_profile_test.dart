import 'package:dar_arqam_school/screens/directory_profile.dart';
import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final theme in [schoolTheme, schoolDarkTheme]) {
    for (final width in [320.0, 920.0]) {
      testWidgets('Profile at $width in ${theme.brightness}', (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 760));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var requests = 0;
        bool? edit;
        const name = 'A very long full name for a school directory entry';
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(width < 400 ? 1.8 : 1),
            ),
            child: child!,
          ),
          home: Scaffold(body: Builder(builder: (context) => SingleChildScrollView(
            child: DirectoryEntry(
              name: name, subtitle: 'Grade 1 • Section A', caption: 'Admission 003',
              action: const Icon(Icons.more_vert),
              onOpen: () async {
                edit = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
                  builder: (_) => DirectoryProfile(
                    title: 'Student profile', name: name, subtitle: 'Grade 1',
                    section: 'Enrolment', fields: const {'Admission number': '003'},
                    editLabel: 'Edit student',
                    loadContacts: () async {
                      if (++requests == 1) throw Exception('Offline');
                      return {'Mobile': '', 'Address': 'A longer residential address'};
                    },
                  ),
                ));
              },
            ),
          ))),
        ));
        expect(requests, 0);
        await tester.tap(find.text('View profile'));
        await tester.pumpAndSettle();
        expect(find.text('003'), findsOneWidget);
        await tester.ensureVisible(find.text('Retry'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(requests, 2);
        expect(find.text('Not provided'), findsOneWidget);
        await tester.ensureVisible(find.text('Edit student'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit student'));
        await tester.pumpAndSettle();
        expect(edit, true);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
