import 'package:flutter/material.dart';
import 'school_shell.dart';
import 'school_theme.dart';
import 'school_records.dart';
import 'school_finance.dart';

class DefaulterListScreen extends StatefulWidget {
  const DefaulterListScreen({super.key});
  @override
  State<DefaulterListScreen> createState() => _DefaulterListScreenState();
}
class _DefaulterListScreenState extends State<DefaulterListScreen> {
  DateTime month = DateTime.now();
  @override
  Widget build(BuildContext context) => SchoolPage(title: 'Fee defaulters',
    child: StreamBuilder<List<SchoolStudent>>(stream: SchoolRecords.students(), builder: (context, students) {
      if (students.hasError) return const Center(child: Text('Unable to load students.'));
      if (!students.hasData) return const Center(child: CircularProgressIndicator());
      final names = {for (final student in students.data!) student.id: student.name};
      return StreamBuilder<List<SchoolInvoice>>(stream: SchoolFinance.invoices(SchoolFinance.monthKey(month)), builder: (context, invoices) {
        if (invoices.hasError) return const Center(child: Text('Unable to load invoices.'));
        if (!invoices.hasData) return const Center(child: CircularProgressIndicator());
        final due = invoices.data!.where((i) => i.balance > 0).toList()..sort((a,b) => b.balance.compareTo(a.balance));
        return PageContent(title: 'Outstanding fees', subtitle: 'Unpaid balances for the selected billing month.', children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)), icon: const Icon(Icons.chevron_left)),
            Text(SchoolFinance.monthLabel(month)),
            IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)), icon: const Icon(Icons.chevron_right)),
          ]),
          Text('Total outstanding: ${SchoolFinance.pkr(due.fold<int>(0, (sum, i) => sum + i.balance))}'),
          if (due.isEmpty) const ListTile(title: Text('No outstanding invoices for this month.')),
          for (final invoice in due) Card(child: ListTile(title: Text(names[invoice.studentId] ?? invoice.studentId), subtitle: Text('Admission: ${invoice.studentId}'), trailing: Text(SchoolFinance.pkr(invoice.balance)))),
        ]);
      });
    }));
}
