import 'package:dar_arqam_school/screens/school_finance.dart';
import 'package:dar_arqam_school/screens/student_fee_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SchoolInvoice invoice(String month, int billed, int paid, {String admission = 'A'}) =>
      SchoolInvoice(
        id: '$admission-$month',
        studentId: admission,
        month: month,
        amountDue: billed,
        paid: paid,
      );
  StudentFeeLedger ledger(List<SchoolInvoice> rows) =>
      StudentFeeLedger('A', '2027-01', rows);

  test('empty account has no payable invoice', () {
    final data = ledger([]);
    expect(data.total, 0);
    expect(data.oldest, isNull);
    expect(data.current, isNull);
  });

  test('prior dues survive a missing current invoice', () {
    final data = ledger([invoice('2026-12', 8000, 1500)]);
    expect(data.current, isNull);
    expect(data.total, 6500);
    expect(data.oldest?.month, '2026-12');
  });

  test('counts each invoice once across years and isolates students', () {
    final december = invoice('2026-12', 8000, 2000);
    final data = ledger([
      invoice('2027-01', 10000, 3000),
      december,
      invoice('2026-11', 4000, 4000),
      december,
      invoice('2026-10', 5000, 0, admission: 'B'),
      invoice('2027-02', 12000, 0),
    ]);
    expect(data.entries.length, 3);
    expect(data.prior, 6000);
    expect(data.currentBalance, 7000);
    expect(data.total, 13000);
    expect(data.oldest, same(december));
    expect(StudentFeeLedger.status(december), 'Partial');
  });

  test('settling the previous invoice moves payment to the next open month', () {
    final data = ledger([
      invoice('2026-12', 5500, 5500),
      invoice('2027-01', 7000, 0),
    ]);
    expect(data.oldest?.month, '2027-01');
    expect(data.total, 7000);
    expect(StudentFeeLedger.status(data.oldest!), 'Unpaid');
  });

  test('paid current month does not hide an older balance reopened by reversal', () {
    final data = ledger([
      invoice('2026-11', 5000, 4000),
      invoice('2027-01', 7000, 7000),
    ]);
    expect(data.total, 1000);
    expect(data.oldest?.month, '2026-11');
    expect(StudentFeeLedger.status(data.current!), 'Settled');
  });

  test('a fully discounted invoice has no payment action', () {
    expect(ledger([invoice('2027-01', 0, 0)]).oldest, isNull);
  });

  test('inconsistent paid amounts cannot mask other dues', () {
    expect(() => ledger([invoice('2026-12', 1000, 1200)]), throwsStateError);
  });
}
