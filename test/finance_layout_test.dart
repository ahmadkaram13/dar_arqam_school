import 'package:dar_arqam_school/screens/finance_widgets.dart';
import 'package:dar_arqam_school/screens/school_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final theme in [schoolTheme, schoolDarkTheme]) {
    for (final width in [320.0, 820.0]) {
      testWidgets('Finance layout at $width in ${theme.brightness}', (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var tapped = false;
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 800),
              textScaler: TextScaler.linear(width < 400 ? 2 : 1),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  const FinanceSummary(
                    icon: Icons.receipt_long_outlined,
                    title: 'Collected on this month’s invoices',
                    amount: 'Rs. 1,234,567,890',
                    note: 'No prior dues',
                    progress: 0.75,
                  ),
                  const MoneyLine('Current balance', 'Rs. 12,345,678'),
                  FinanceEntry(
                    title: 'School administration and payroll account',
                    icon: Icons.account_balance,
                    detail: 'Current account',
                    label: 'Balance',
                    amount: 'Rs. 9,876,543,210',
                    action: IconButton(
                      onPressed: () => tapped = true,
                      icon: const Icon(Icons.edit),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator)).value, 0.75);
        await tester.ensureVisible(find.byIcon(Icons.edit));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.edit));
        expect(tapped, isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
