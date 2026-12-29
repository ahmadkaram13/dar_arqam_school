import "package:flutter/rendering.dart" show RenderParagraph;
import 'package:dar_arqam_school/screens/design_foundation.dart';
import 'package:dar_arqam_school/screens/detail_screen.dart';
import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final theme in [schoolTheme, schoolDarkTheme]) {
    for (final width in [320.0, 600.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Action labels at $width / $scale / ${theme.brightness}', (
          tester,
        ) async {
          await tester.binding.setSurfaceSize(Size(width, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          var taps = 0;
          Future<void> show(Widget child) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: theme,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 800),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: child,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          void fits(String label) {
            final finder = find.text(label);
            final button = find.ancestor(
              of: finder,
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            );
            final bounds = tester.getRect(button).inflate(.1);
            final text = tester.getRect(finder);
            expect(
              bounds.contains(text.topLeft) &&
                  bounds.contains(text.bottomRight),
              isTrue,
              reason: '$label $text in $bounds',
            );
            final paragraph = tester.renderObject<RenderParagraph>(finder);
            expect(paragraph.didExceedMaxLines, isFalse);
            expect(
              paragraph.getMaxIntrinsicHeight(text.width),
              lessThanOrEqualTo(text.height + 1),
            );
          }

          await show(
            const DetailScreen(
              title: 'Details',
              subtitle: 'Student',
              icon: Icons.school,
            ),
          );
          fits('Back to Dashboard');
          await show(
            Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeading(
                      'Attendance',
                      trailing: TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.check),
                        label: const Text('Mark all present'),
                      ),
                    ),
                    SchoolActionTile(
                      leading: const Icon(Icons.mail),
                      title: const Text('Fee reminder'),
                      subtitle: const Text('Payment outstanding'),
                      trailing: TextButton(
                        onPressed: () {
                          taps++;
                        },
                        child: const Text('View voucher'),
                      ),
                    ),
                    SchoolButton(
                      label: 'I have verified my email',
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          );
          fits('Mark all present');
          fits('View voucher');
          fits('I have verified my email');
          await tester.ensureVisible(find.text('View voucher'));
          await tester.tap(find.text('View voucher'));
          await tester.pumpAndSettle();
          expect(taps, 1);
        });
      }
    }
  }
}
