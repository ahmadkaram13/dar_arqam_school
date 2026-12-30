import 'design_foundation.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'fee_aging.dart';
import 'fee_ledger_screen.dart';
import 'school_finance.dart';
import 'school_records.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class DefaulterListScreen extends StatefulWidget {
  const DefaulterListScreen({super.key});

  @override
  State<DefaulterListScreen> createState() => _DefaulterListScreenState();
}

class _DefaulterListScreenState extends State<DefaulterListScreen> {
  DateTime month = DateTime.now().toUtc().add(const Duration(hours: 5));
  bool cumulative = true;
  String search = '';
  String grade = '';
  String filter = 'All';
  final money = SchoolFinance.pkr;

  String get period =>
      "${cumulative ? 'Through' : 'Only'} ${SchoolFinance.monthLabel(month)}";

  void notify(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> reminder(String name, FeeAging row) async {
    final text = [
      'Assalamualaikum,',
      'Our records show an outstanding fee balance of ${money(row.total)} for $name.',
      'Billing period: $period.',
      if (row.overdue > 0)
        'Of this, ${money(row.overdue)} is past its due date.',
      'If you have already paid, please share your receipt with the school office.',
      'Dar-e-Arqam School',
    ].join('\n');
    final copy = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: const Text('Review reminder'),
        content: SelectableText(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Copy text'),
          ),
        ],
      ),
    );
    if (copy == true && mounted) {
      try {
        await Clipboard.setData(ClipboardData(text: text));
        notify('Copied. Verify the recipient before sharing.');
      } catch (_) {
        notify('Unable to copy. Select the text manually.');
      }
    }
  }

  Future<void> report(
    List<MapEntry<String, FeeAging>> rows,
    Map<String, SchoolStudent> students,
    String summary,
  ) async {
    try {
      final doc = pw.Document();
      final blue = PdfColor.fromHex('#174A8B');
      final date = DateTime.now()
          .toUtc()
          .add(const Duration(hours: 5))
          .toIso8601String()
          .split('T')
          .first;
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          maxPages: 250,
          header: (_) => pw.Text(
            'DAR-E-ARQAM SCHOOL    /    OUTSTANDING FEES',
            style: pw.TextStyle(
              color: blue,
              fontSize: 17,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          footer: (ctx) => pw.Text(
            'Confidential   |   $date PKT   |   Page ${ctx.pageNumber}',
          ),
          build: (_) => [
            pw.SizedBox(height: 12),
            pw.Text(
              "$period   |   ${grade.isEmpty ? 'All classes' : grade}   |   $filter   |   ${rows.length} students",
            ),
            pw.Text(summary),
            pw.SizedBox(height: 12),
            pw.TableHelper.fromTextArray(
              headers: [
                'Admission',
                'Student',
                'Class',
                'Open bills',
                'Due (PKR)',
                'Overdue',
                'Undated',
                'Days late',
              ],
              data: [
                for (final e in rows)
                  [
                    e.key,
                    students[e.key]?.name ?? 'Unavailable',
                    students[e.key]?.grade ?? '-',
                    '${e.value.open.length}',
                    '${e.value.total}',
                    '${e.value.overdue}',
                    '${e.value.undated}',
                    '${e.value.oldestDays}',
                  ],
              ],
              headerDecoration: pw.BoxDecoration(color: blue),
              headerStyle: pw.TextStyle(color: PdfColors.white, fontSize: 10),
              cellStyle: const pw.TextStyle(fontSize: 9),
            ),
            pw.Text(
              'Days late uses the oldest overdue invoice. Undated invoices are excluded from overdue totals.',
            ),
          ],
        ),
      );
      final bytes = await doc.save();
      await Printing.layoutPdf(
        name: 'Outstanding-fees-$date.pdf',
        onLayout: (_) async => bytes,
      );
    } catch (_) {
      notify(
        'Could not print this report. Try a smaller class or month range.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => SchoolPage(
    title: 'Fee defaulters',
    child: StreamBuilder<List<SchoolStudent>>(
      stream: SchoolRecords.students(),
      builder: (context, people) {
        if (people.hasError) {
          return const Center(child: Text('Unable to load students.'));
        }
        if (!people.hasData) return const Center(child: SchoolProgress());
        final students = {for (final s in people.data!) s.id: s};
        final grades =
            students.values
                .map((s) => s.grade)
                .where((g) => g.isNotEmpty)
                .toSet()
                .toList()
              ..sort();
        final key = SchoolFinance.monthKey(month);
        return StreamBuilder<List<SchoolInvoice>>(
          key: ValueKey('$key-$cumulative'),
          stream: SchoolFinance.invoices(key, includePrior: cumulative),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('Unable to load invoices.'));
            }
            if (!snapshot.hasData) return const Center(child: SchoolProgress());
            final groups = FeeAging.group(snapshot.data!, DateTime.now());
            final rows = groups.entries.where((e) {
              final s = students[e.key];
              if (grade.isNotEmpty && s?.grade != grade) return false;
              if (filter == 'Overdue' && e.value.overdue == 0) return false;
              if (filter == '30+ days' && e.value.oldestDays < 30) return false;
              if (filter == 'No due date' && e.value.undated == 0) return false;
              return "${s?.name ?? ''} ${e.key}".toLowerCase().contains(search);
            }).toList()..sort((a, b) => b.value.total.compareTo(a.value.total));
            final total = rows.fold<int>(0, (n, e) => n + e.value.total);
            final late = rows.fold<int>(0, (n, e) => n + e.value.overdue);
            final summary =
                'Outstanding ${money(total)}   |   Overdue ${money(late)}';
            return PageContent(
              title: 'Outstanding fees',
              subtitle: 'Current unpaid balances for the selected billing period. Overdue amounts use recorded due dates and today’s date in Pakistan.',
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => setState(
                        () => month = DateTime(month.year, month.month - 1),
                      ),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(child: Text(period, textAlign: TextAlign.center)),
                    IconButton(
                      onPressed: () => setState(
                        () => month = DateTime(month.year, month.month + 1),
                      ),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                SwitchListTile(
                  title: const Text('Include previous months'),
                  value: cumulative,
                  onChanged: (v) => setState(() => cumulative = v),
                ),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Name or admission number',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) =>
                      setState(() => search = v.trim().toLowerCase()),
                ),
                const SizedBox(height: 18),
                DropdownButtonFormField<String>(
                  itemHeight: null,
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  isDense: false,
                  isExpanded: true,
                  initialValue: grade,
                  decoration: const InputDecoration(labelText: 'Class'),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('All classes'),
                    ),
                    for (final g in {...grades, if (grade.isNotEmpty) grade})
                      DropdownMenuItem(value: g, child: Text(g)),
                  ],
                  onChanged: (v) => setState(() => grade = v ?? ''),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final f in [
                      'All',
                      'Overdue',
                      '30+ days',
                      'No due date',
                    ])
                      ChoiceChip(
                        label: Text(f),
                        selected: filter == f,
                        onSelected: (_) => setState(() => filter = f),
                      ),
                  ],
                ),
                Text(
                  '${rows.length} students • $summary',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                OutlinedButton.icon(
                  onPressed: rows.isEmpty
                      ? null
                      : () => report(rows, students, summary),
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('Print filtered report'),
                ),
                if (rows.isEmpty) const Text('No matching unpaid balances.'),
                for (final e in rows)
                  card(e.key, e.value, students[e.key], key),
              ],
            );
          },
        );
      },
    ),
  );

  Widget card(String id, FeeAging row, SchoolStudent? student, String key) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${student?.name ?? 'Student unavailable'} • $id • ${student?.grade ?? '-'}",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              'Outstanding ${money(row.total)} • ${row.open.length} open invoices',
            ),
            if (row.overdue > 0)
              Text(
                'Overdue ${money(row.overdue)} • Oldest ${row.oldestDays} days late',
              ),
            if (row.undated > 0)
              Text('No due date recorded for ${money(row.undated)}'),
            if (student != null)
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            FeeLedgerScreen(student: student, month: key),
                      ),
                    ),
                    child: const Text('Full ledger'),
                  ),
                  TextButton(
                    onPressed: () => reminder(student.name, row),
                    child: const Text('Review reminder'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
