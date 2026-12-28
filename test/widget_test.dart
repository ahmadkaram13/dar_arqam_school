
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dar_arqam_school/main.dart';

void main() {
  testWidgets('Dar-e-Arqam app launches successfully',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          const DarArqamApp(
            homeOverride: Scaffold(
              body: Center(
                child: Text('Dar-e-Arqam School Management System'),
              ),
            ),
          ),
        );

        expect(
          find.text('Dar-e-Arqam School Management System'),
          findsOneWidget,
        );
      });
}
