import 'package:dar_arqam_school/screens/fee_aging.dart';
import 'package:dar_arqam_school/screens/school_finance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SchoolInvoice bill(String id, String? due, int paid) => SchoolInvoice(
    id: id, studentId: 'A', month: '2026-12',
    amountDue: 1000, paid: paid, dueDate: due,
  );

  test('payment is overdue only after the due date in Pakistan', () {
    final rows = [bill('1', '2026-12-10', 400)];
    expect(FeeAging.group(rows, DateTime.utc(2026, 12, 10, 18, 59))['A']!.overdue, 0);
    expect(FeeAging.group(rows, DateTime.utc(2026, 12, 10, 19))['A']!.overdue, 600);
  });

  test('partial, undated, duplicate and settled invoices', () {
    final late = bill('1', '2026-12-01', 300);
    final row = FeeAging.group([
      late, late, bill('2', null, 200), bill('3', '2026-11-01', 1000),
    ], DateTime.utc(2026, 12, 31))['A']!;
    expect(row.open.length, 2);
    expect(row.total, 1500);
    expect(row.overdue, 700);
    expect(row.oldestDays, 30);
    expect(row.undated, 800);
  });
}
