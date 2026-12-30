import 'design_foundation.dart';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../services/financial_account_picker.dart';
import 'school_finance.dart';
import 'school_records.dart';
import 'student_fee_ledger.dart';

class FeeLedgerScreen extends StatefulWidget {
  const FeeLedgerScreen({
    super.key,
    required this.student,
    required this.month,
  });

  final SchoolStudent student;
  final String month;

  @override
  State<FeeLedgerScreen> createState() => _FeeLedgerScreenState();
}

class _FeeLedgerScreenState extends State<FeeLedgerScreen> {
  StudentFeeLedger? ledger;
  bool busy = false;
  String? error;
  final money = SchoolFinance.pkr;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<StudentFeeLedger> read() async {
    final admission = widget.student.id;
    final rows = await SchoolFinance.loadInvoices(
      widget.month,
      admission: admission,
    );
    return StudentFeeLedger(admission, widget.month, rows);
  }

  Future<void> refresh() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      ledger = await read();
    } catch (_) {
      ledger = null;
      error = 'Unable to load the full ledger. Refresh to try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String monthName(String key) =>
      SchoolFinance.monthLabel(DateTime.parse('$key-01'));

  String localTime(DateTime time) =>
      DateFormat('dd MMM yyyy, HH:mm')
          .format(time.toUtc().add(const Duration(hours: 5)));

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<int?> askPayment(SchoolInvoice invoice) {
    final form = GlobalKey<FormState>();
    var value = invoice.balance.toString();
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: const Text('Record payment received'),
        content: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${widget.student.name} • ${widget.student.id}'),
              Text('Oldest open invoice • ${monthName(invoice.month)}'),
              Text('Remaining balance ${money(invoice.balance)}'),
              const SizedBox(height: 18),
              TextFormField(
                initialValue: value,
                decoration: const InputDecoration(labelText: 'Received (PKR)'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (v) => value = v,
                validator: (v) {
                  final amount = int.tryParse(v ?? '') ?? 0;
                  if (amount < 1) return 'Enter a positive amount';
                  if (amount > invoice.balance) {
                    return 'Exceeds this invoice balance';
                  }
                  return null;
                },
              ),
              const Text(
                'Only this invoice will be credited. Enter the amount actually received.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, int.parse(value));
              }
            },
            child: const Text('Choose account'),
          ),
        ],
      ),
    );
  }

  Future<void> pay(SchoolInvoice invoice) async {
    if (busy) return;
    setState(() => busy = true);
    var reload = false;
    try {
      final amount = await askPayment(invoice);
      if (!mounted || amount == null) return;
      final account = await FinancialAccountPicker.select(
        context,
        title: 'Receiving account',
        amount: amount,
      );
      if (!mounted || account == null) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          actionsOverflowButtonSpacing: 8,
          scrollable: true,
          title: const Text('Confirm receipt'),
          content: Text(
            'Record ${money(amount)} for ${widget.student.name} '
            '(${widget.student.id}) against ${monthName(invoice.month)}? '
            'This leaves ${money(invoice.balance - amount)} on that invoice.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Record'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      reload = true;
      final latest = (await read()).oldest;
      if (!mounted) return;
      if (latest == null ||
          latest.id != invoice.id ||
          latest.amountDue != invoice.amountDue ||
          latest.paid != invoice.paid) {
        message(
          'The ledger changed. Review the refreshed balance before recording payment.',
        );
        return;
      }
      await SchoolFinance.recordPayment(
        invoice: latest,
        amount: amount,
        accountId: account,
      );
      message('Recorded ${money(amount)} for ${monthName(invoice.month)}.');
    } catch (_) {
      reload = true;
      message('Could not confirm payment. Check receipts before trying again.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (reload) {
          await refresh();
        }
      }
    }
  }

  Future<void> printLedger() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final data = await read();
      if (!mounted) return;
      ledger = data;
      final pdf = pw.Document();
      final blue = PdfColor.fromHex('#174A8B');
      final printed = localTime(DateTime.now());
      final student = widget.student;
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (ctx) => pw.Container(
            padding: const pw.EdgeInsets.all(14),
            width: double.infinity,
            color: blue,
            child: pw.Text(
              'DAR-E-ARQAM SCHOOL     |     STUDENT FEE STATEMENT',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          footer: (ctx) => pw.Text(
            'Generated $printed PKT     |     Page ${ctx.pageNumber} of ${ctx.pagesCount}',
          ),
          build: (ctx) => [
            pw.SizedBox(height: 16),
            pw.Text(
              student.name,
              style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text('Admission ${student.id}     |     Class ${student.grade}'),
            pw.Text(
              'Through ${monthName(data.month)}     |     Amounts in PKR',
            ),
            pw.SizedBox(height: 16),
            if (data.entries.isEmpty)
              pw.Text('No invoices issued.')
            else
              pw.TableHelper.fromTextArray(
                headers: [
                  'Month',
                  'Due date',
                  'Net billed',
                  'Paid',
                  'Balance',
                  'Status',
                ],
                data: [
                  for (final row in data.entries)
                    [
                      row.month,
                      row.dueDate ?? '-',
                      '${row.amountDue}',
                      '${row.paid}',
                      '${row.balance}',
                      StudentFeeLedger.status(row),
                    ],
                ],
                headerDecoration: pw.BoxDecoration(color: blue),
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: const pw.TextStyle(fontSize: 10),
                cellPadding: const pw.EdgeInsets.all(5),
              ),
            pw.SizedBox(height: 16),
            pw.Text('Prior dues: ${money(data.prior)}'),
            pw.Text(
              'Current month: ${data.current == null ? 'Not billed' : money(data.currentBalance)}',
            ),
            pw.Text(
              'Total outstanding: ${money(data.total)}',
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 15,
                color: blue,
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              'Billed amounts include adjustments and concessions. Payments are net of reversals.',
            ),
          ],
        ),
      );
      final bytes = await pdf.save();
      if (mounted) {
        await Printing.layoutPdf(
          name: 'Fee-Statement-${data.month}.pdf',
          onLayout: (_) async => bytes,
        );
      }
    } catch (_) {
      message('Unable to prepare the statement. Refresh and try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget payment(Map<String, dynamic> row) {
    final reversed = (row['fee_payment_reversals'] as List? ?? const [])
        .fold<int>(0, (sum, r) => sum + (r['amount_pkr'] as num).toInt());
    final amount = (row['amount_pkr'] as num).toInt();
    final time = DateTime.parse(row['created_at'] as String);
    return ListTile(
      title: Text('${localTime(time)} PKT • ${row['method']}'),
      subtitle: Text(
        [
          'Received ${money(amount)}',
          if (reversed > 0)
            'Reversed ${money(reversed)} • Net ${money(amount - reversed)}',
          'Receipt ${row['id']}',
        ].join('\n'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ledger;
    final oldest = data?.oldest;
    final style = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fee ledger'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Print statement',
            onPressed: busy || data == null ? null : printLedger,
            icon: const Icon(Icons.print_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (busy) const SchoolProgress.line(),
            Text(widget.student.name, style: style.headlineSmall),
            Text(
              '${widget.student.id} • ${widget.student.grade} • Through ${monthName(widget.month)}',
            ),
            if (error != null) Text(error!),
            if (data != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Prior dues   ${money(data.prior)}'),
                      Text(
                        'Current month   ${data.current == null ? 'Not billed' : money(data.currentBalance)}',
                      ),
                      const Divider(),
                      Text(
                        'Total due   ${money(data.total)}',
                        style: style.titleLarge,
                      ),
                      if (oldest != null)
                        FilledButton(
                          onPressed: busy ? null : () => pay(oldest),
                          child: Text(
                            'Pay oldest • ${monthName(oldest.month)}',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Monthly invoices', style: style.titleMedium),
              if (data.entries.isEmpty) const Text('No invoices issued.'),
              for (final row in data.entries.reversed)
                Card(
                  child: ExpansionTile(
                    key: ValueKey(row.id),
                    title: Text(
                      '${monthName(row.month)} • ${StudentFeeLedger.status(row)}',
                    ),
                    subtitle: Text(
                      'Billed ${money(row.amountDue)} • Paid ${money(row.paid)}\n'
                      'Balance ${money(row.balance)}',
                    ),
                    children: [
                      if (row.dueDate != null) Text('Due ${row.dueDate}'),
                      if (row.recurringDiscount > 0)
                        Text(
                          'Recurring concession included: ${money(row.recurringDiscount)}',
                        ),
                      if (row.payments.isEmpty)
                        const Text('No payment entries.'),
                      for (final item in row.payments) payment(item),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
