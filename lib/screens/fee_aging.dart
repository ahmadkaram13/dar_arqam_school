import 'school_finance.dart';

class FeeAging {
  final List<SchoolInvoice> open = [];
  int total = 0;
  int overdue = 0;
  int undated = 0;
  int oldestDays = 0;

  static Map<String, FeeAging> group(
    Iterable<SchoolInvoice> invoices, DateTime now,
  ) {
    final local = now.toUtc().add(const Duration(hours: 5));
    final today = DateTime.utc(local.year, local.month, local.day);
    final result = <String, FeeAging>{};
    final ids = <String>{};
    for (final invoice in invoices) {
      if (invoice.balance <= 0 || !ids.add(invoice.id)) continue;
      final row = result.putIfAbsent(invoice.studentId, FeeAging.new);
      row.open.add(invoice);
      row.total += invoice.balance;
      final due = DateTime.tryParse(invoice.dueDate ?? '');
      if (due == null) {
        row.undated += invoice.balance;
        continue;
      }
      final days = today.difference(DateTime.utc(due.year, due.month, due.day)).inDays;
      if (days > 0) {
        row.overdue += invoice.balance;
        if (days > row.oldestDays) row.oldestDays = days;
      }
    }
    return result;
  }
}
