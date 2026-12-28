import 'package:dar_arqam_school/screens/fee_concession.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int? calculate(int billed, int paid, int value, {bool percent = false}) =>
      concessionAmount(
        billed: billed,
        paid: paid,
        value: value,
        percentage: percent,
      );

  test('fixed concessions can cover the remaining balance', () {
    expect(calculate(10000, 2500, 7500), 7500);
    expect(calculate(10000, 2500, 7501), isNull);
  });

  test('percentages use the billed total and round half rupees up', () {
    expect(calculate(10000, 2500, 10, percent: true), 1000);
    expect(calculate(1005, 0, 10, percent: true), 101);
    expect(calculate(1004, 0, 10, percent: true), 100);
    expect(calculate(10000, 0, 100, percent: true), 10000);
    expect(calculate(10000, 1, 100, percent: true), isNull);
  });

  test('invalid or out-of-range requests are rejected', () {
    expect(calculate(10000, 10000, 1), isNull);
    expect(calculate(10000, 0, 0), isNull);
    expect(calculate(10000, 0, -1), isNull);
    expect(calculate(10000, 0, 101, percent: true), isNull);
    expect(calculate(1, 0, 1, percent: true), isNull);
    expect(calculate(100000001, 0, 100000001), isNull);
  });
}
