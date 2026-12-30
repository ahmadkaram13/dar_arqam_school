import 'design_foundation.dart';
import '../services/financial_account_picker.dart';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'school_finance.dart';
import 'school_records.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class CashReceiptsScreen extends StatefulWidget {
  const CashReceiptsScreen({super.key});
  @override
  State<CashReceiptsScreen> createState() => _CashReceiptsScreenState();
}

class _CashReceiptsScreenState extends State<CashReceiptsScreen> {
  DateTimeRange? _range;
  bool _printing = false;
  static final _date = DateFormat('dd MMM yyyy, hh:mm a');

  DateTime? _parsed(Map<String, dynamic> data) =>
      DateTime.tryParse((data['createdAt'] ?? '').toString());

  Future<void> _selectDates() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range,
    );
    if (selected != null && mounted) setState(() => _range = selected);
  }

  Future<void> _print(
    Map<String, dynamic> item,
    List<SchoolStudent> students,
  ) async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      final studentId = (item['studentId'] ?? '').toString();
      final matches = students.where((student) => student.id == studentId);
      final student = matches.isEmpty ? null : matches.first;
      final amount = (item['amount'] as num?)?.toInt() ?? 0;
      final when = _parsed(item);
      final pdf = pw.Document();
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(18),
                color: PdfColor.fromHex('#174A8B'),
                child: pw.Text(
                  'DAR-E-ARQAM SCHOOL',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
              ),
              pw.SizedBox(height: 22),
              pw.Text(
                'PAYMENT RECEIPT',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Text('Receipt: ${item['id']}'),
              pw.Text('Student: ${student?.name ?? studentId}'),
              pw.Text('Admission: $studentId'),
              pw.Text('Class: ${student?.grade ?? 'N/A'}'),
              pw.Text('Month: ${item['month']}'),
              pw.Text(
                'Reversed: ${SchoolFinance.pkr((item['reversed'] as num?)?.toInt() ?? 0)}',
              ),
              pw.Text('Date: ${when == null ? 'N/A' : _date.format(when)}'),
              pw.SizedBox(height: 18),
              pw.Text(
                SchoolFinance.pkr(amount),
                style: pw.TextStyle(
                  fontSize: 25,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'Recorded in the school ledger. Not an independent bank confirmation.',
              ),
            ],
          ),
        ),
      );
      await Printing.layoutPdf(onLayout: (_) async => pdf.save());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not print receipt: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  bool _reversing = false;
  Future<void> _reverse(Map<String, dynamic> item) async {
    if (_reversing) return;

    final amount = (item['amount'] as num?)?.toInt() ?? 0;

    final reversed = (item['reversed'] as num?)?.toInt() ?? 0;

    final remaining = amount - reversed;

    if (remaining <= 0) return;

    setState(() => _reversing = true);

    try {
      final form = GlobalKey<FormState>();

      String reason = '';
      String? reversalType;

      final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            actionsOverflowButtonSpacing: 8,
            title: const Text('Reverse Payment'),

            content: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Amount: ${SchoolFinance.pkr(remaining)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),

                    const SizedBox(height: 16),

                    DropdownButtonFormField<String>(
                      itemHeight: null,
                      menuMaxHeight: 360,
                      borderRadius: const BorderRadius.all(Radius.circular(14)),
                      isDense: false,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Reversal type',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'refund',
                          child: Text('Actual refund'),
                        ),
                        DropdownMenuItem(
                          value: 'payment_correction',
                          child: Text('Payment correction'),
                        ),
                      ],
                      onChanged: (value) {
                        update(() {
                          reversalType = value;
                        });
                      },
                      validator: (value) {
                        if (value == null) {
                          return 'Select reversal type.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 12),

                    if (reversalType != null)
                      Text(
                        reversalType == 'refund'
                            ? 'Record money already returned to the parent. This does not transfer money.'
                            : 'Remove an incorrectly recorded payment from its original account.',
                      ),

                    const SizedBox(height: 16),

                    TextFormField(
                      maxLength: 500,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Reason',
                        alignLabelWithHint: true,
                      ),
                      onChanged: (value) {
                        reason = value.trim();
                      },
                      validator: (value) {
                        if ((value ?? '').trim().length < 3) {
                          return 'Enter a valid reason.';
                        }

                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),

            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),

              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      );

      final selectedType = reversalType;

      if (result != true || !mounted || selectedType == null) {
        return;
      }

      String? accountId;

      if (selectedType == 'refund') {
        accountId = await FinancialAccountPicker.select(
          context,
          title: 'Select Refund Account',
          amount: remaining,
          isDebit: true,
        );

        if (accountId == null || !mounted) return;
      }

      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          actionsOverflowButtonSpacing: 8,
          scrollable: true,
          title: const Text('Confirm Reversal'),
          content: Text(
            'Reverse ${SchoolFinance.pkr(remaining)}?\n\n'
            'The invoice paid amount and recorded '
            'account balance will decrease.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;

      await SchoolFinance.reversePayment(
        paymentId: item['id'].toString(),
        reason: reason,
        amount: remaining,
        reversalType: selectedType,
        accountId: accountId,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment reversal recorded.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Reversal could not be confirmed. '
              'Check tracking status, account balance '
              'and transaction history.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _reversing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => SchoolPage(
    title: 'Payment receipts',
    action: IconButton(
      tooltip: 'Filter by date',
      icon: const Icon(Icons.date_range_outlined),
      onPressed: _selectDates,
    ),
    child: StreamBuilder<List<Map<String, dynamic>>>(
      stream: SchoolFinance.payments(),
      builder: (context, paymentsSnapshot) {
        if (paymentsSnapshot.hasError) {
          return Center(
            child: Text('Unable to load receipts: ${paymentsSnapshot.error}'),
          );
        }
        if (!paymentsSnapshot.hasData) {
          return const Center(child: SchoolProgress());
        }
        final payments = paymentsSnapshot.data!.where((item) {
          if (_range == null) return true;
          final date = _parsed(item);
          if (date == null) return false;
          final day = DateUtils.dateOnly(date);
          return !day.isBefore(DateUtils.dateOnly(_range!.start)) &&
              !day.isAfter(DateUtils.dateOnly(_range!.end));
        }).toList();
        final total = payments.fold<int>(
          0,
          (acc, item) =>
              acc +
              ((item['amount'] as num?)?.toInt() ?? 0) -
              ((item['reversed'] as num?)?.toInt() ?? 0),
        );
        return StreamBuilder<List<SchoolStudent>>(
          stream: SchoolRecords.students(),
          builder: (context, studentSnapshot) {
            final students = studentSnapshot.data ?? const <SchoolStudent>[];
            return PageContent(
              title: 'Payment receipts',
              subtitle: 'Cloud payment history · Net of reversals',
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: SchoolColors.ink,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TOTAL RECORDED PAYMENTS',
                        style: TextStyle(
                          color: SchoolColors.gold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        SchoolFinance.pkr(total),
                        style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '${payments.length} receipt(s)',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    Text(
                      _range == null
                          ? 'All payment dates'
                          : '${DateFormat('dd MMM').format(_range!.start)} – ${DateFormat('dd MMM yyyy').format(_range!.end)}',
                    ),
                    TextButton.icon(
                      onPressed: _selectDates,
                      icon: const Icon(Icons.filter_alt_outlined),
                      label: const Text('Filter'),
                    ),
                    if (_range != null)
                      TextButton(
                        onPressed: () => setState(() => _range = null),
                        child: const Text('Clear'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (payments.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: Text('No payments recorded yet.')),
                    ),
                  ),
                for (final item in payments) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Color(0xFFFFE9A6),
                        child: Icon(
                          Icons.receipt_long_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      title: Text(
                        SchoolFinance.pkr(
                          (item['amount'] as num?)?.toInt() ?? 0,
                        ),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${item['studentId']} · ${item['month']} · Reversed: ${item['reversed']} · ${_parsed(item) == null ? 'Unknown date' : _date.format(_parsed(item)!)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Reverse remaining payment',
                            onPressed:
                                _reversing ||
                                    (item['reversed'] as int) >=
                                        (item['amount'] as int)
                                ? null
                                : () => _reverse(item),
                            icon: const Icon(Icons.undo),
                          ),
                          IconButton(
                            tooltip: 'Print receipt',
                            onPressed: _printing
                                ? null
                                : () => _print(item, students),
                            icon: Icon(
                              Icons.print_outlined,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
        );
      },
    ),
  );
}
