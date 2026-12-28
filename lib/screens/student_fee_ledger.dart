import 'school_finance.dart';

class StudentFeeLedger {
  StudentFeeLedger(this.admission, this.month, Iterable<SchoolInvoice> source) {
    final seen = <String>{};
    for (final item in source) {
      if (item.studentId != admission || item.month.compareTo(month) > 0) {
        continue;
      }
      if (!seen.add(item.id)) continue;
      if (item.balance < 0 || item.paid < 0) {
        throw StateError('Invalid invoice balance');
      }
      entries.add(item);
      if (item.month == month) {
        current = item;
      } else {
        prior += item.balance;
      }
    }
    entries.sort((a, b) => a.month.compareTo(b.month));
  }

  final String admission;
  final String month;
  final entries = <SchoolInvoice>[];
  SchoolInvoice? current;
  int prior = 0;
  int get currentBalance => current?.balance ?? 0;
  int get total => prior + currentBalance;

  SchoolInvoice? get oldest {
    for (final invoice in entries) {
      if (invoice.balance > 0) return invoice;
    }
    return null;
  }

  static String status(SchoolInvoice invoice) {
    if (invoice.balance == 0) return 'Settled';
    return invoice.paid == 0 ? 'Unpaid' : 'Partial';
  }
}
